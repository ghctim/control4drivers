-- driver.lua
-- Garmin Connect Personal API Driver for Control4 (Headless)
-- Copyright 2026 Greenfield Solutions. Free Control4 Driver. All rights reserved.
--
-- Features:
--   * Connects directly to Garmin Connect Personal API (no cloud relay required)
--   * Automatic ApiKey -> Bearer JWT token exchange, caching, and 401 retry
--   * Fires "API Key Expired" event when PAT expires or is revoked (HTTP 401/403)
--   * Native Garmin Sleep Coach Bedtime Recommendations (Wind-Down, Start, End triggers)
--   * Morning Sleep Synced, Body Battery Low/Recovered, HRV Status Changed triggers
--   * New Activity Synced, New Run Synced, Daily Step Goal & Weekly Running Goal triggers
--   * Full suite of Control4 Driver Variables for Composer Conditionals, Announcements & LEDs

-------------------------------------------------------------------------------
-- Inlined GarminLogic module (self-contained for Control4 Director)
-------------------------------------------------------------------------------
local GarminLogic = (function()
  local M = {}

  local METERS_PER_MILE = 1609.344
  local METERS_PER_KM   = 1000.0

  function M.trim(s)
    if type(s) ~= "string" then
      return ""
    end
    return s:gsub("^%s+", ""):gsub("%s+$", "")
  end

  function M.round(n, decimals)
    local val = tonumber(n)
    if not val then return 0 end
    local mult = 10 ^ (decimals or 0)
    return math.floor(val * mult + 0.5) / mult
  end

  function M.metersToUnits(meters, units)
    local m = tonumber(meters) or 0
    if units == "Kilometers" or units == "km" then
      return m / METERS_PER_KM
    end
    return m / METERS_PER_MILE
  end

  function M.unitLabel(units)
    if units == "Kilometers" or units == "km" then
      return "km"
    end
    return "mi"
  end

  function M.normalizeMinutes(mins)
    local n = tonumber(mins)
    if not n then return nil end
    n = math.floor(n + 0.5) % 1440
    if n < 0 then
      n = n + 1440
    end
    return n
  end

  function M.parseHHMM(str)
    if type(str) ~= "string" then return nil end
    local h, m = str:match("^%s*(%d%d?):(%d%d)%s*$")
    if not h then return nil end
    h = tonumber(h)
    m = tonumber(m)
    if not h or not m or h < 0 or h > 23 or m < 0 or m > 59 then
      return nil
    end
    return h * 60 + m
  end

  function M.formatMinutes24h(mins)
    local norm = M.normalizeMinutes(mins)
    if not norm then return "" end
    local h = math.floor(norm / 60)
    local m = norm % 60
    return string.format("%02d:%02d", h, m)
  end

  function M.formatMinutes12h(mins)
    local norm = M.normalizeMinutes(mins)
    if not norm then return "" end
    local h24 = math.floor(norm / 60)
    local m = norm % 60
    local suffix = (h24 >= 12) and "PM" or "AM"
    local h12 = h24 % 12
    if h12 == 0 then h12 = 12 end
    return string.format("%d:%02d %s", h12, m, suffix)
  end

  function M.formatDurationMins(mins)
    local n = tonumber(mins)
    if not n or n <= 0 then return "0m" end
    local total = math.floor(n + 0.5)
    local h = math.floor(total / 60)
    local m = total % 60
    if h > 0 then
      return string.format("%dh %dm", h, m)
    end
    return string.format("%dm", m)
  end

  function M.formatInt(n)
    local num = math.floor((tonumber(n) or 0) + 0.5)
    local s = tostring(num)
    local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return formatted
  end

  function M.extractToken(body, jsonDecodeFn)
    local raw = M.trim(body)
    if raw == "" then return nil end

    if raw:sub(1, 1) == "{" and type(jsonDecodeFn) == "function" then
      local ok, parsed = pcall(jsonDecodeFn, raw)
      if ok and type(parsed) == "table" then
        local tok = parsed.access_token or parsed.token
        if type(tok) == "string" and M.trim(tok) ~= "" then
          return M.trim(tok)
        end
      end
      return nil
    end

    if raw:sub(1, 1) == '"' and raw:sub(-1) == '"' then
      raw = raw:sub(2, -2)
    end

    raw = M.trim(raw)
    if raw == "" then return nil end
    return raw
  end

  function M.getWeekBounds(nowTime, weekStart)
    local t = os.date("*t", nowTime)
    local offsetDays
    if weekStart == "Sunday" then
      offsetDays = t.wday - 1
    else
      offsetDays = (t.wday + 5) % 7
    end

    local noonToday = os.time({
      year = t.year, month = t.month, day = t.day,
      hour = 12, min = 0, sec = 0,
    })
    local startEpoch = noonToday - (offsetDays * 86400)
    local endEpoch   = startEpoch + (6 * 86400)

    return os.date("%Y-%m-%d", startEpoch), os.date("%Y-%m-%d", endEpoch)
  end

  function M.minutesSinceTarget(nowMins, targetMins)
    local nowN = M.normalizeMinutes(nowMins)
    local tgtN = M.normalizeMinutes(targetMins)
    if not nowN or not tgtN then return nil end
    return (nowN - tgtN) % 1440
  end

  function M.isWithinTriggerWindow(nowMins, targetMins, windowMins)
    local diff = M.minutesSinceTarget(nowMins, targetMins)
    if not diff then return false end
    return diff >= 0 and diff <= (windowMins or 15)
  end

  function M.isInsideWindow(nowMins, startMins, endMins)
    local nowN   = M.normalizeMinutes(nowMins)
    local startN = M.normalizeMinutes(startMins)
    local endN   = M.normalizeMinutes(endMins)
    if not nowN or not startN or not endN then return false end

    if startN <= endN then
      return nowN >= startN and nowN <= endN
    else
      return nowN >= startN or nowN <= endN
    end
  end

  function M.parseSleepAndBedtime(todaySleep, yesterdaySleep, windDownLeadMins, fallbackWakeHHMM)
    local result = {
      hasCompletedSleep    = false,
      sleepDate            = "",
      sleepWindowConfirmed = false,
      sleepScore           = 0,
      sleepQualifier       = "",
      sleepDurationMins    = 0,
      deepSleepMins        = 0,
      lightSleepMins       = 0,
      remSleepMins         = 0,
      awakeSleepMins       = 0,
      avgSleepStress       = 0,
      sleepAlignmentStatus = "",

      hasBedtime           = false,
      bedtimeSource        = "none",
      sleepNeedMins        = 0,
      sleepNeedBaseline    = 0,
      sleepNeedFeedback    = "",
      trainingFeedback     = "",
      sleepNeedDate        = "",
      bedtimeStartMins     = nil,
      bedtimeEndMins       = nil,
      windDownMins         = nil,
      bedtimeStart24h      = "",
      bedtimeStart12h      = "",
      bedtimeEnd24h        = "",
      bedtimeEnd12h        = "",
      windDown24h          = "",
      windDown12h          = "",
    }

    local completed = nil
    if type(todaySleep) == "table" and tonumber(todaySleep.sleepTimeSeconds) and tonumber(todaySleep.sleepTimeSeconds) > 0 then
      completed = todaySleep
    elseif type(yesterdaySleep) == "table" and tonumber(yesterdaySleep.sleepTimeSeconds) and tonumber(yesterdaySleep.sleepTimeSeconds) > 0 then
      completed = yesterdaySleep
    end

    if completed then
      result.hasCompletedSleep = true
      result.sleepDate = tostring(completed.calendarDate or "")
      result.sleepWindowConfirmed = (completed.sleepWindowConfirmed == true)
      result.sleepDurationMins = M.round((tonumber(completed.sleepTimeSeconds) or 0) / 60, 0)
      result.deepSleepMins     = M.round((tonumber(completed.deepSleepSeconds) or 0) / 60, 0)
      result.lightSleepMins    = M.round((tonumber(completed.lightSleepSeconds) or 0) / 60, 0)
      result.remSleepMins      = M.round((tonumber(completed.remSleepSeconds) or 0) / 60, 0)
      result.awakeSleepMins    = M.round((tonumber(completed.awakeSleepSeconds) or 0) / 60, 0)
      result.avgSleepStress    = M.round(tonumber(completed.avgSleepStress) or 0, 0)

      if type(completed.sleepScores) == "table" and type(completed.sleepScores.overall) == "table" then
        result.sleepScore = tonumber(completed.sleepScores.overall.value) or 0
        result.sleepQualifier = tostring(completed.sleepScores.overall.qualifierKey or "")
      end

      if type(completed.sleepAlignment) == "table" then
        result.sleepAlignmentStatus = tostring(completed.sleepAlignment.status or "")
      end
    end

    local need = nil
    if type(todaySleep) == "table" and type(todaySleep.nextSleepNeed) == "table" then
      need = todaySleep.nextSleepNeed
    elseif type(todaySleep) == "table" and type(todaySleep.sleepNeed) == "table" then
      need = todaySleep.sleepNeed
    elseif type(yesterdaySleep) == "table" and type(yesterdaySleep.nextSleepNeed) == "table" then
      need = yesterdaySleep.nextSleepNeed
    elseif type(yesterdaySleep) == "table" and type(yesterdaySleep.sleepNeed) == "table" then
      need = yesterdaySleep.sleepNeed
    end

    if need then
      result.sleepNeedMins     = tonumber(need.actual) or 0
      result.sleepNeedBaseline = tonumber(need.baseline) or 0
      result.sleepNeedFeedback = tostring(need.feedback or "")
      result.trainingFeedback  = tostring(need.trainingFeedback or "")
      result.sleepNeedDate     = tostring(need.calendarDate or "")

      local startRaw = tonumber(need.recommendedBedtimeStartMins)
      local endRaw   = tonumber(need.recommendedBedtimeEndMins)

      if startRaw then
        result.hasBedtime       = true
        result.bedtimeSource    = "garmin"
        result.bedtimeStartMins = M.normalizeMinutes(startRaw)
        result.bedtimeEndMins   = endRaw and M.normalizeMinutes(endRaw) or M.normalizeMinutes(startRaw + 60)
      elseif result.sleepNeedMins > 0 then
        local wakeMins = M.parseHHMM(fallbackWakeHHMM)
        if wakeMins then
          result.hasBedtime       = true
          result.bedtimeSource    = "calculated"
          result.bedtimeStartMins = M.normalizeMinutes(wakeMins - result.sleepNeedMins)
          result.bedtimeEndMins   = M.normalizeMinutes(result.bedtimeStartMins + 60)
        end
      end
    end

    if result.hasBedtime and result.bedtimeStartMins then
      local lead = math.max(0, tonumber(windDownLeadMins) or 30)
      result.windDownMins    = M.normalizeMinutes(result.bedtimeStartMins - lead)
      result.bedtimeStart24h = M.formatMinutes24h(result.bedtimeStartMins)
      result.bedtimeStart12h = M.formatMinutes12h(result.bedtimeStartMins)
      result.bedtimeEnd24h   = M.formatMinutes24h(result.bedtimeEndMins)
      result.bedtimeEnd12h   = M.formatMinutes12h(result.bedtimeEndMins)
      result.windDown24h     = M.formatMinutes24h(result.windDownMins)
      result.windDown12h     = M.formatMinutes12h(result.windDownMins)
    end

    return result
  end

  function M.parseDailySummary(summary)
    if type(summary) ~= "table" then
      return nil
    end

    local bbCurrent = tonumber(summary.bodyBatteryMostRecentValue)
    if not bbCurrent then bbCurrent = tonumber(summary.bodyBatteryAtWakeTime) end
    if not bbCurrent then bbCurrent = tonumber(summary.bodyBatteryHighestValue) end

    local steps = tonumber(summary.totalSteps) or 0
    local stepGoal = tonumber(summary.dailyStepGoal) or 0

    return {
      calendarDate       = tostring(summary.calendarDate or ""),
      bodyBattery        = bbCurrent,
      bodyBatteryHigh    = tonumber(summary.bodyBatteryHighestValue),
      bodyBatteryLow     = tonumber(summary.bodyBatteryLowestValue),
      bodyBatteryCharged = tonumber(summary.bodyBatteryChargedValue) or 0,
      bodyBatteryDrained = tonumber(summary.bodyBatteryDrainedValue) or 0,
      bodyBatteryAtWake  = tonumber(summary.bodyBatteryAtWakeTime),
      restingHeartRate   = tonumber(summary.restingHeartRate) or 0,
      averageStress      = tonumber(summary.averageStressLevel) or 0,
      maxStress          = tonumber(summary.maxStressLevel) or 0,
      stressQualifier    = tostring(summary.stressQualifier or ""),
      steps              = math.floor(steps + 0.5),
      dailyStepGoal      = math.floor(stepGoal + 0.5),
      stepGoalMet        = (stepGoal > 0 and steps >= stepGoal),
      totalCalories      = math.floor((tonumber(summary.totalKilocalories) or 0) + 0.5),
      activeCalories     = math.floor((tonumber(summary.activeKilocalories) or 0) + 0.5),
      floorsAscended     = M.round(tonumber(summary.floorsAscended) or 0, 1),
      lastSyncGMT        = tostring(summary.lastSyncTimestampGMT or ""),
    }
  end

  function M.parseHrv(payload)
    if type(payload) ~= "table" or type(payload.hrvSummary) ~= "table" then
      return nil
    end
    local s = payload.hrvSummary
    return {
      calendarDate = tostring(s.calendarDate or ""),
      status       = tostring(s.status or ""),
      lastNightAvg = tonumber(s.lastNightAvg) or 0,
      weeklyAvg    = tonumber(s.weeklyAvg) or 0,
    }
  end

  function M.isRunningType(typeKey)
    if type(typeKey) ~= "string" then return false end
    local k = typeKey:lower()
    return (k:find("running", 1, true) ~= nil) or (k == "run")
  end

  function M.parseActivities(activities, weekStartStr, weekEndStr, units)
    local result = {
      lastActivity      = nil,
      weeklyRunMeters   = 0,
      weeklyRunDistance = 0,
      weeklyRunSeconds  = 0,
      weeklyRunCount    = 0,
    }

    if type(activities) ~= "table" or #activities == 0 then
      return result
    end

    local first = activities[1]
    if type(first) == "table" and first.activityId ~= nil then
      local actType = ""
      if type(first.activityType) == "table" then
        actType = tostring(first.activityType.typeKey or "")
      end
      local distMeters = tonumber(first.distance) or 0
      local durSeconds = tonumber(first.duration) or 0

      result.lastActivity = {
        id               = tostring(first.activityId),
        name             = tostring(first.activityName or "Activity"),
        typeKey          = actType,
        isRunning        = M.isRunningType(actType),
        startLocal       = tostring(first.startTimeLocal or ""),
        date             = tostring(first.startTimeLocal or ""):sub(1, 10),
        distance         = M.round(M.metersToUnits(distMeters, units), 2),
        meters           = distMeters,
        durationMins     = M.round(durSeconds / 60, 1),
        seconds          = durSeconds,
        avgHR            = math.floor((tonumber(first.averageHR) or 0) + 0.5),
        calories         = math.floor((tonumber(first.calories) or 0) + 0.5),
        bodyBatteryDelta = tonumber(first.differenceBodyBattery) or 0,
      }
    end

    for _, act in ipairs(activities) do
      if type(act) == "table" then
        local actType = type(act.activityType) == "table" and tostring(act.activityType.typeKey or "") or ""
        if M.isRunningType(actType) then
          local actDate = tostring(act.startTimeLocal or ""):sub(1, 10)
          if actDate ~= "" and actDate >= weekStartStr and actDate <= weekEndStr then
            result.weeklyRunMeters  = result.weeklyRunMeters + (tonumber(act.distance) or 0)
            result.weeklyRunSeconds = result.weeklyRunSeconds + (tonumber(act.duration) or 0)
            result.weeklyRunCount   = result.weeklyRunCount + 1
          end
        end
      end
    end

    result.weeklyRunDistance = M.round(M.metersToUnits(result.weeklyRunMeters, units), 2)
    return result
  end

  return M
end)()

-------------------------------------------------------------------------------
-- Constants & Event IDs (must match driver.xml <events>)
-------------------------------------------------------------------------------
local DRIVER_VERSION = "1.0.0 (Build 100)"
local TOKEN_TTL_SECS = 21600  -- Proactively refresh 24h JWT every 6 hours
local BEDTIME_CATCHUP_WINDOW_MINS = 15
local BODY_BATTERY_RECOVERY_HYSTERESIS = 10

local ENDPOINTS = {
  TOKEN       = "/personalapitoken-service/personal-api/personal-api-key/token",
  DAILY_SLEEP = "/sleep-service/sleep/dailySleep",
  SUMMARY     = "/usersummary-service/usersummary/daily",
  HRV         = "/hrv-service/hrv/",
  ACTIVITIES  = "/activitylist-service/activities/search/activities",
}

local EVENTS = {
  API_KEY_EXPIRED     = 1,
  CONNECTION_RESTORED = 2,
  WIND_DOWN_REACHED   = 3,
  BEDTIME_STARTED     = 4,
  BEDTIME_ENDED       = 5,
  MORNING_SLEEP       = 6,
  NEW_ACTIVITY        = 7,
  NEW_RUN             = 8,
  STEP_GOAL_REACHED   = 9,
  WEEKLY_RUN_GOAL     = 10,
  BODY_BATTERY_LOW    = 11,
  BODY_BATTERY_OK     = 12,
  HRV_STATUS_CHANGED  = 13,
}

-------------------------------------------------------------------------------
-- Driver Runtime & Persistent State
-------------------------------------------------------------------------------
PersistData = PersistData or {}

local State = {
  initialized       = false,
  destroyed         = false,
  pollTimer         = nil,
  bedtimeTimer      = nil,
  pollInFlight      = false,
  pollStartedAt     = 0,
  accessToken       = nil,
  tokenFetchedAt    = 0,
  tokenKeyHash      = "",
  pendingAsync      = {},
  authStatus        = "Not Configured",
  wasDegraded       = false,
  isOnline          = false,
  latestSleep       = nil,
  latestSummary     = nil,
  latestHrv         = nil,
  latestActivities  = nil,
  nowProvider       = nil, -- Optional clock injection for unit tests
}

local function getNow()
  if type(State.nowProvider) == "function" then
    return State.nowProvider()
  end
  return os.time()
end

-------------------------------------------------------------------------------
-- Logging & Safe Control4 Helpers
-------------------------------------------------------------------------------
local function dbg(msg)
  local mode = Properties and Properties["Debug Mode"] or "Off"
  if mode == "Off" then return end
  local line = string.format("[%s] [Garmin] %s", os.date("%H:%M:%S", getNow()), tostring(msg))
  if mode == "Print" or mode == "Print and Log" then
    print(line)
  end
  if (mode == "Log" or mode == "Print and Log") and C4 and C4.DebugLog then
    C4:DebugLog(line)
  end
end

local function safeUpdateProperty(name, value)
  if Properties then
    Properties[name] = tostring(value)
  end
  if C4 and C4.UpdateProperty then
    C4:UpdateProperty(name, tostring(value))
  end
end

local function safeAddVariable(name, defaultVal, varType)
  if C4 and C4.AddVariable then
    pcall(function()
      C4:AddVariable(name, tostring(defaultVal), varType or "STRING", true, false)
    end)
  end
end

local function safeSetVariable(name, value)
  if C4 and C4.SetVariable then
    C4:SetVariable(name, tostring(value))
  end
end

local function safeFireEvent(eventId, label)
  dbg("Firing Event #" .. tostring(eventId) .. " (" .. tostring(label or "") .. ")")
  if C4 and C4.FireEventByID then
    C4:FireEventByID(eventId)
  elseif C4 and C4.FireEvent and label then
    C4:FireEvent(label)
  end
end

local function jsonDecode(str)
  if not str or str == "" then return nil end
  if C4 and C4.JsonDecode then
    local ok, res = pcall(function() return C4:JsonDecode(str) end)
    if ok then return res end
  end
  if JSON and JSON.decode then
    local ok, res = pcall(function() return JSON:decode(str) end)
    if ok then return res end
  end
  return nil
end

local function killTimer(timerHandle)
  if not timerHandle then return nil end
  if type(timerHandle) == "table" and timerHandle.Cancel then
    pcall(function() timerHandle:Cancel() end)
  elseif C4 and C4.KillTimer then
    pcall(function() C4:KillTimer(timerHandle) end)
  end
  return nil
end

local function startRepeatingTimer(seconds, callback, legacyName)
  if C4 and C4.SetTimer then
    return C4:SetTimer(seconds * 1000, callback, true)
  elseif C4 and C4.AddTimer then
    return C4:AddTimer(seconds, "SECONDS", true)
  end
  return legacyName
end

-------------------------------------------------------------------------------
-- Property Accessors
-------------------------------------------------------------------------------
local function getApiKey()
  return GarminLogic.trim(Properties and Properties["Personal API Key (PAT)"] or "")
end

local function getBaseUrl()
  local region = Properties and Properties["Garmin Region"] or "Global (garmin.com)"
  if region:find("garmin.cn", 1, true) then
    return "https://personal.connectapi.garmin.cn"
  end
  return "https://personal.connectapi.garmin.com"
end

local function getPollIntervalMinutes()
  local mins = tonumber(Properties and Properties["Poll Interval (Minutes)"]) or 10
  if mins < 5 then mins = 5 end
  if mins > 120 then mins = 120 end
  return math.floor(mins)
end

local function getUnits()
  return (Properties and Properties["Distance Units"]) or "Miles"
end

local function getWeekStart()
  return (Properties and Properties["Week Starts On"]) or "Monday"
end

local function getWeeklyGoal()
  return tonumber(Properties and Properties["Weekly Running Goal"]) or 0
end

local function getBodyBatteryThreshold()
  return tonumber(Properties and Properties["Body Battery Low Threshold"]) or 25
end

local function getWindDownLeadMinutes()
  return tonumber(Properties and Properties["Wind-Down Lead Time (Minutes)"]) or 30
end

local function getFallbackWakeTime()
  return (Properties and Properties["Fallback Wake Time (HH:MM)"]) or "06:30"
end

local function isBedtimeTriggersEnabled()
  return ((Properties and Properties["Bedtime Triggers Enabled"]) or "Enabled") == "Enabled"
end

-------------------------------------------------------------------------------
-- Driver Variables Initialization
-------------------------------------------------------------------------------
local function initVariables()
  -- Auth & Status
  safeAddVariable("API_KEY_VALID", "0", "BOOL")
  safeAddVariable("ONLINE", "0", "BOOL")
  safeAddVariable("AUTH_STATUS", "Not Configured", "STRING")

  -- Bedtime & Sleep
  safeAddVariable("BEDTIME_START", "", "STRING")
  safeAddVariable("BEDTIME_START_12H", "", "STRING")
  safeAddVariable("BEDTIME_END", "", "STRING")
  safeAddVariable("BEDTIME_END_12H", "", "STRING")
  safeAddVariable("WIND_DOWN_TIME", "", "STRING")
  safeAddVariable("WIND_DOWN_TIME_12H", "", "STRING")
  safeAddVariable("IS_BEDTIME_WINDOW", "0", "BOOL")
  safeAddVariable("SLEEP_NEED_MINUTES", "0", "NUMBER")
  safeAddVariable("SLEEP_SCORE", "0", "NUMBER")
  safeAddVariable("SLEEP_QUALIFIER", "", "STRING")
  safeAddVariable("SLEEP_DURATION_MINUTES", "0", "NUMBER")
  safeAddVariable("SLEEP_ALIGNMENT_STATUS", "", "STRING")

  -- Wellness & Readiness
  safeAddVariable("BODY_BATTERY", "0", "NUMBER")
  safeAddVariable("BODY_BATTERY_HIGH", "0", "NUMBER")
  safeAddVariable("BODY_BATTERY_LOW", "0", "NUMBER")
  safeAddVariable("BODY_BATTERY_CHARGED", "0", "NUMBER")
  safeAddVariable("BODY_BATTERY_DRAINED", "0", "NUMBER")
  safeAddVariable("RESTING_HEART_RATE", "0", "NUMBER")
  safeAddVariable("AVERAGE_STRESS", "0", "NUMBER")
  safeAddVariable("HRV_STATUS", "", "STRING")
  safeAddVariable("HRV_LAST_NIGHT_AVG", "0", "NUMBER")
  safeAddVariable("HRV_WEEKLY_AVG", "0", "NUMBER")

  -- Steps & Activities
  safeAddVariable("STEPS_TODAY", "0", "NUMBER")
  safeAddVariable("DAILY_STEP_GOAL", "0", "NUMBER")
  safeAddVariable("STEP_GOAL_MET", "0", "BOOL")
  safeAddVariable("LAST_ACTIVITY_ID", "", "STRING")
  safeAddVariable("LAST_ACTIVITY_NAME", "", "STRING")
  safeAddVariable("LAST_ACTIVITY_TYPE", "", "STRING")
  safeAddVariable("LAST_ACTIVITY_DISTANCE", "0", "NUMBER")
  safeAddVariable("LAST_ACTIVITY_DURATION_MINS", "0", "NUMBER")
  safeAddVariable("LAST_ACTIVITY_AVG_HR", "0", "NUMBER")
  safeAddVariable("LAST_ACTIVITY_CALORIES", "0", "NUMBER")
  safeAddVariable("WEEKLY_RUN_DISTANCE", "0", "NUMBER")
  safeAddVariable("WEEKLY_RUN_COUNT", "0", "NUMBER")
  safeAddVariable("WEEKLY_RUN_GOAL_MET", "0", "BOOL")
end

-------------------------------------------------------------------------------
-- HTTP Transport (OS 3.3+/4 C4:url() with legacy urlGet/urlPost fallback)
-------------------------------------------------------------------------------
local function httpRequest(method, url, headers, body, callback)
  -- Never log Authorization headers (PAT or Bearer token)
  dbg(method .. " " .. url)

  local function finish(code, respBody, errMsg)
    if State.destroyed then return end
    if callback then
      callback(tonumber(code) or 0, respBody or "", errMsg)
    end
  end

  if C4 and C4.url then
    local req = C4:url()
      :SetOption("timeout", 20)
      :OnDone(function(transfer, responses, errCode, errMsg)
        if errCode and errCode ~= 0 then
          finish(0, "", errMsg or ("Network error " .. tostring(errCode)))
          return
        end
        local resp = responses and responses[#responses]
        local code = resp and resp.code or 0
        local data = resp and resp.body or ""
        finish(code, data, nil)
      end)

    if method == "POST" then
      req:Post(url, body or "", headers or {})
    else
      req:Get(url, headers or {})
    end
    return
  end

  -- Legacy DriverWorks fallback
  local ticketId = nil
  if method == "POST" and C4 and C4.urlPost then
    ticketId = C4:urlPost(url, body or "", headers or {})
  elseif C4 and C4.urlGet then
    ticketId = C4:urlGet(url, headers or {})
  end

  if ticketId then
    State.pendingAsync[ticketId] = finish
  else
    finish(0, "", "No Control4 HTTP transport available")
  end
end

function ReceivedAsync(ticketId, strData, responseCode, tHeaders, strError)
  local cb = State.pendingAsync[ticketId]
  if cb then
    State.pendingAsync[ticketId] = nil
    local err = (strError and strError ~= "") and strError or nil
    cb(responseCode or 0, strData or "", err)
  end
end

-------------------------------------------------------------------------------
-- Auth Status & API Key Expired Event Handling
-------------------------------------------------------------------------------
local function setAuthState(statusText, isValid, isOnline)
  State.authStatus = statusText
  State.isOnline = isOnline
  safeUpdateProperty("Auth Status", statusText)
  safeSetVariable("AUTH_STATUS", statusText)
  safeSetVariable("API_KEY_VALID", isValid and "1" or "0")
  safeSetVariable("ONLINE", isOnline and "1" or "0")
end

local function handleApiKeyExpired(httpCode)
  State.accessToken = nil
  State.tokenFetchedAt = 0
  State.wasDegraded = true

  local statusText = string.format("API Key Expired / Unauthorized (HTTP %d)", tonumber(httpCode) or 401)
  setAuthState(statusText, false, false)

  if not PersistData.apiKeyExpiredFired then
    PersistData.apiKeyExpiredFired = true
    safeFireEvent(EVENTS.API_KEY_EXPIRED, "API Key Expired")
  else
    dbg("API Key Expired event already fired for current key failure; suppressing duplicate.")
  end
end

local function handleConnectionSuccess()
  local shouldFireRestored = State.wasDegraded or (PersistData.apiKeyExpiredFired == true)
  State.wasDegraded = false
  PersistData.apiKeyExpiredFired = false
  PersistData.initialSyncDone = true

  setAuthState("Connected", true, true)
  safeUpdateProperty("Last Sync", os.date("%Y-%m-%d %H:%M:%S", getNow()))

  if shouldFireRestored then
    safeFireEvent(EVENTS.CONNECTION_RESTORED, "Connection Restored")
  end
end

local function handleTransientError(errText)
  State.wasDegraded = true
  setAuthState("Error: " .. tostring(errText), State.accessToken ~= nil, false)
end

local function ensureAccessToken(forceRefresh, callback)
  local pat = getApiKey()
  if pat == "" then
    State.accessToken = nil
    State.tokenFetchedAt = 0
    setAuthState("Not Configured - Enter Personal API Key", false, false)
    if callback then callback(nil, "missing_key") end
    return
  end

  local now = getNow()
  if not forceRefresh
     and State.accessToken
     and State.tokenKeyHash == pat
     and (now - State.tokenFetchedAt) < TOKEN_TTL_SECS then
    if callback then callback(State.accessToken, nil) end
    return
  end

  local url = getBaseUrl() .. ENDPOINTS.TOKEN
  local headers = {
    ["Authorization"] = "ApiKey " .. pat,
    ["Accept"]        = "*/*",
  }

  httpRequest("POST", url, headers, "", function(code, body, err)
    if err then
      dbg("Token exchange network error: " .. tostring(err))
      handleTransientError(err)
      if callback then callback(nil, "network") end
      return
    end

    if code == 401 or code == 403 then
      dbg("Token exchange rejected with HTTP " .. tostring(code))
      handleApiKeyExpired(code)
      if callback then callback(nil, "expired") end
      return
    end

    if code ~= 200 then
      dbg("Token exchange failed with HTTP " .. tostring(code))
      handleTransientError("Auth HTTP " .. tostring(code))
      if callback then callback(nil, "http_" .. tostring(code)) end
      return
    end

    local token = GarminLogic.extractToken(body, jsonDecode)
    if not token then
      dbg("Token exchange returned empty/unparseable token")
      handleTransientError("Empty token response")
      if callback then callback(nil, "empty_token") end
      return
    end

    State.accessToken = token
    State.tokenFetchedAt = getNow()
    State.tokenKeyHash = pat
    dbg("Obtained fresh Garmin Bearer token")
    if callback then callback(token, nil) end
  end)
end

local function garminGet(path, callback, retried)
  ensureAccessToken(false, function(token, err)
    if not token then
      if callback then callback(false, 0, nil, err) end
      return
    end

    local url = getBaseUrl() .. path
    local headers = {
      ["Authorization"] = "Bearer " .. token,
      ["Accept"]        = "application/json",
    }

    httpRequest("GET", url, headers, nil, function(code, body, netErr)
      if netErr then
        if callback then callback(false, 0, nil, netErr) end
        return
      end

      if code == 401 and not retried then
        dbg("Received HTTP 401 on " .. path .. "; refreshing Bearer token and retrying once")
        ensureAccessToken(true, function(newToken, refreshErr)
          if not newToken then
            if callback then callback(false, 401, nil, refreshErr or "expired") end
            return
          end
          garminGet(path, callback, true)
        end)
        return
      end

      if code == 401 or code == 403 then
        handleApiKeyExpired(code)
        if callback then callback(false, code, nil, "expired") end
        return
      end

      if code == 204 then
        if callback then callback(true, 204, nil, nil) end
        return
      end

      if code >= 200 and code < 300 then
        local parsed = jsonDecode(body)
        if callback then callback(true, code, parsed, nil) end
      else
        if callback then callback(false, code, nil, "HTTP " .. tostring(code)) end
      end
    end)
  end)
end

-------------------------------------------------------------------------------
-- Bedtime Window Clock Evaluator (runs every 60s & after each sleep poll)
-------------------------------------------------------------------------------
local function evaluateBedtimeTriggers()
  local sleep = State.latestSleep
  if not sleep or not sleep.hasBedtime or not sleep.bedtimeStartMins then
    safeSetVariable("IS_BEDTIME_WINDOW", "0")
    return
  end

  local now = getNow()
  local t = os.date("*t", now)
  local todayKey = string.format("%04d-%02d-%02d", t.year, t.month, t.day)
  local nowMins = t.hour * 60 + t.min

  -- Recompute wind-down dynamically in case lead time property changed
  local lead = math.max(0, getWindDownLeadMinutes())
  local windDownMins = GarminLogic.normalizeMinutes(sleep.bedtimeStartMins - lead)
  sleep.windDownMins = windDownMins
  sleep.windDown24h  = GarminLogic.formatMinutes24h(windDownMins)
  sleep.windDown12h  = GarminLogic.formatMinutes12h(windDownMins)
  safeSetVariable("WIND_DOWN_TIME", sleep.windDown24h)
  safeSetVariable("WIND_DOWN_TIME_12H", sleep.windDown12h)

  local inWindow = GarminLogic.isInsideWindow(nowMins, sleep.bedtimeStartMins, sleep.bedtimeEndMins)
  safeSetVariable("IS_BEDTIME_WINDOW", inWindow and "1" or "0")

  if not isBedtimeTriggersEnabled() then
    return
  end

  -- 1. Wind-Down Time Reached
  if windDownMins and GarminLogic.isWithinTriggerWindow(nowMins, windDownMins, BEDTIME_CATCHUP_WINDOW_MINS) then
    if PersistData.lastWindDownDate ~= todayKey then
      PersistData.lastWindDownDate = todayKey
      safeFireEvent(EVENTS.WIND_DOWN_REACHED, "Wind-Down Time Reached")
    end
  end

  -- 2. Recommended Bedtime Started
  if GarminLogic.isWithinTriggerWindow(nowMins, sleep.bedtimeStartMins, BEDTIME_CATCHUP_WINDOW_MINS) then
    if PersistData.lastBedtimeStartDate ~= todayKey then
      PersistData.lastBedtimeStartDate = todayKey
      safeFireEvent(EVENTS.BEDTIME_STARTED, "Recommended Bedtime Started")
    end
  end

  -- 3. Recommended Bedtime Window Ended
  if sleep.bedtimeEndMins and GarminLogic.isWithinTriggerWindow(nowMins, sleep.bedtimeEndMins, BEDTIME_CATCHUP_WINDOW_MINS) then
    if PersistData.lastBedtimeEndDate ~= todayKey then
      PersistData.lastBedtimeEndDate = todayKey
      safeFireEvent(EVENTS.BEDTIME_ENDED, "Recommended Bedtime Window Ended")
    end
  end
end

-------------------------------------------------------------------------------
-- State Application & Event Dispatch
-------------------------------------------------------------------------------
local function applySleepData(todaySleep, yesterdaySleep, todayStr)
  local parsed = GarminLogic.parseSleepAndBedtime(
    todaySleep,
    yesterdaySleep,
    getWindDownLeadMinutes(),
    getFallbackWakeTime()
  )
  State.latestSleep = parsed

  safeSetVariable("BEDTIME_START", parsed.bedtimeStart24h)
  safeSetVariable("BEDTIME_START_12H", parsed.bedtimeStart12h)
  safeSetVariable("BEDTIME_END", parsed.bedtimeEnd24h)
  safeSetVariable("BEDTIME_END_12H", parsed.bedtimeEnd12h)
  safeSetVariable("WIND_DOWN_TIME", parsed.windDown24h)
  safeSetVariable("WIND_DOWN_TIME_12H", parsed.windDown12h)
  safeSetVariable("SLEEP_NEED_MINUTES", parsed.sleepNeedMins)
  safeSetVariable("SLEEP_SCORE", parsed.sleepScore)
  safeSetVariable("SLEEP_QUALIFIER", parsed.sleepQualifier)
  safeSetVariable("SLEEP_DURATION_MINUTES", parsed.sleepDurationMins)
  safeSetVariable("SLEEP_ALIGNMENT_STATUS", parsed.sleepAlignmentStatus)

  if parsed.hasBedtime then
    local srcTag = (parsed.bedtimeSource == "calculated") and " [calc]" or ""
    local bedtimeText = string.format(
      "%s - %s (Wind-down %s | Need %s)%s",
      parsed.bedtimeStart12h,
      parsed.bedtimeEnd12h,
      parsed.windDown12h,
      GarminLogic.formatDurationMins(parsed.sleepNeedMins),
      srcTag
    )
    safeUpdateProperty("Recommended Bedtime", bedtimeText)
  else
    safeUpdateProperty("Recommended Bedtime", "Not available from Garmin")
  end

  if parsed.hasCompletedSleep then
    local hrvPart = ""
    if State.latestHrv and State.latestHrv.status ~= "" then
      hrvPart = " | HRV: " .. State.latestHrv.status
    end
    local qualPart = parsed.sleepQualifier ~= "" and (" (" .. parsed.sleepQualifier .. ")") or ""
    local sleepText = string.format(
      "Score %d%s | %s (%s)%s",
      parsed.sleepScore,
      qualPart,
      GarminLogic.formatDurationMins(parsed.sleepDurationMins),
      parsed.sleepDate,
      hrvPart
    )
    safeUpdateProperty("Sleep Summary", sleepText)

    -- Fire Morning Sleep Synced once when today's confirmed sleep first appears
    if parsed.sleepDate == todayStr and parsed.sleepWindowConfirmed then
      if PersistData.lastMorningSleepDate == nil then
        -- Seed on first run without false firing mid-day
        PersistData.lastMorningSleepDate = todayStr
      elseif PersistData.lastMorningSleepDate ~= todayStr then
        PersistData.lastMorningSleepDate = todayStr
        safeFireEvent(EVENTS.MORNING_SLEEP, "Morning Sleep Synced")
      end
    end
  else
    safeUpdateProperty("Sleep Summary", "No recent sleep data")
  end

  evaluateBedtimeTriggers()
end

local function applyHrvData(hrvPayload)
  local hrv = GarminLogic.parseHrv(hrvPayload)
  if not hrv then return end
  State.latestHrv = hrv

  safeSetVariable("HRV_STATUS", hrv.status)
  safeSetVariable("HRV_LAST_NIGHT_AVG", hrv.lastNightAvg)
  safeSetVariable("HRV_WEEKLY_AVG", hrv.weeklyAvg)

  -- Refresh sleep summary property to append HRV status if sleep was already loaded
  if State.latestSleep and State.latestSleep.hasCompletedSleep then
    local parsed = State.latestSleep
    local qualPart = parsed.sleepQualifier ~= "" and (" (" .. parsed.sleepQualifier .. ")") or ""
    local hrvPart = hrv.status ~= "" and (" | HRV: " .. hrv.status) or ""
    safeUpdateProperty("Sleep Summary", string.format(
      "Score %d%s | %s (%s)%s",
      parsed.sleepScore,
      qualPart,
      GarminLogic.formatDurationMins(parsed.sleepDurationMins),
      parsed.sleepDate,
      hrvPart
    ))
  end

  if hrv.status ~= "" then
    if PersistData.lastHrvStatus == nil then
      PersistData.lastHrvStatus = hrv.status
    elseif PersistData.lastHrvStatus ~= hrv.status then
      PersistData.lastHrvStatus = hrv.status
      safeFireEvent(EVENTS.HRV_STATUS_CHANGED, "HRV Status Changed")
    end
  end
end

local function applySummaryData(summaryPayload, todayStr)
  local summary = GarminLogic.parseDailySummary(summaryPayload)
  if not summary then return end
  State.latestSummary = summary

  if summary.bodyBattery ~= nil then
    safeSetVariable("BODY_BATTERY", summary.bodyBattery)
  end
  if summary.bodyBatteryHigh ~= nil then
    safeSetVariable("BODY_BATTERY_HIGH", summary.bodyBatteryHigh)
  end
  if summary.bodyBatteryLow ~= nil then
    safeSetVariable("BODY_BATTERY_LOW", summary.bodyBatteryLow)
  end
  safeSetVariable("BODY_BATTERY_CHARGED", summary.bodyBatteryCharged)
  safeSetVariable("BODY_BATTERY_DRAINED", summary.bodyBatteryDrained)
  safeSetVariable("RESTING_HEART_RATE", summary.restingHeartRate)
  safeSetVariable("AVERAGE_STRESS", summary.averageStress)
  safeSetVariable("STEPS_TODAY", summary.steps)
  safeSetVariable("DAILY_STEP_GOAL", summary.dailyStepGoal)
  safeSetVariable("STEP_GOAL_MET", summary.stepGoalMet and "1" or "0")

  if summary.bodyBattery ~= nil then
    safeUpdateProperty("Body Battery Summary", string.format(
      "%d (High %s / Low %s | +%d / -%d | RHR %d)",
      summary.bodyBattery,
      tostring(summary.bodyBatteryHigh or "--"),
      tostring(summary.bodyBatteryLow or "--"),
      summary.bodyBatteryCharged,
      summary.bodyBatteryDrained,
      summary.restingHeartRate
    ))

    local threshold = getBodyBatteryThreshold()
    if threshold > 0 then
      if summary.bodyBattery <= threshold and not PersistData.bodyBatteryLowActive then
        PersistData.bodyBatteryLowActive = true
        safeFireEvent(EVENTS.BODY_BATTERY_LOW, "Body Battery Low")
      elseif PersistData.bodyBatteryLowActive and summary.bodyBattery >= (threshold + BODY_BATTERY_RECOVERY_HYSTERESIS) then
        PersistData.bodyBatteryLowActive = false
        safeFireEvent(EVENTS.BODY_BATTERY_OK, "Body Battery Recovered")
      end
    end
  end

  local stepPct = summary.dailyStepGoal > 0 and GarminLogic.round((summary.steps / summary.dailyStepGoal) * 100, 0) or 0
  safeUpdateProperty("Steps Summary", string.format(
    "%s / %s (%d%%)",
    GarminLogic.formatInt(summary.steps),
    GarminLogic.formatInt(summary.dailyStepGoal),
    stepPct
  ))

  if summary.stepGoalMet then
    if not PersistData.initialSyncDone then
      PersistData.lastStepGoalDate = todayStr
    elseif PersistData.lastStepGoalDate ~= todayStr then
      PersistData.lastStepGoalDate = todayStr
      safeFireEvent(EVENTS.STEP_GOAL_REACHED, "Daily Step Goal Reached")
    end
  end
end

local function applyActivitiesData(activitiesPayload, weekStartStr, weekEndStr)
  local units = getUnits()
  local unitLbl = GarminLogic.unitLabel(units)
  local parsed = GarminLogic.parseActivities(activitiesPayload, weekStartStr, weekEndStr, units)
  State.latestActivities = parsed

  local goal = getWeeklyGoal()
  local weeklyGoalMet = (goal > 0 and parsed.weeklyRunDistance >= goal)

  safeSetVariable("WEEKLY_RUN_DISTANCE", parsed.weeklyRunDistance)
  safeSetVariable("WEEKLY_RUN_COUNT", parsed.weeklyRunCount)
  safeSetVariable("WEEKLY_RUN_GOAL_MET", weeklyGoalMet and "1" or "0")

  if goal > 0 then
    local pct = GarminLogic.round((parsed.weeklyRunDistance / goal) * 100, 0)
    safeUpdateProperty("Weekly Running Summary", string.format(
      "%.2f / %s %s (%d%% | %d runs)",
      parsed.weeklyRunDistance,
      tostring(goal),
      unitLbl,
      pct,
      parsed.weeklyRunCount
    ))
  else
    safeUpdateProperty("Weekly Running Summary", string.format(
      "%.2f %s (%d runs)",
      parsed.weeklyRunDistance,
      unitLbl,
      parsed.weeklyRunCount
    ))
  end

  if weeklyGoalMet then
    if not PersistData.initialSyncDone then
      PersistData.lastWeeklyGoalWeek = weekStartStr
    elseif PersistData.lastWeeklyGoalWeek ~= weekStartStr then
      PersistData.lastWeeklyGoalWeek = weekStartStr
      safeFireEvent(EVENTS.WEEKLY_RUN_GOAL, "Weekly Running Goal Reached")
    end
  end

  local last = parsed.lastActivity
  if last then
    safeSetVariable("LAST_ACTIVITY_ID", last.id)
    safeSetVariable("LAST_ACTIVITY_NAME", last.name)
    safeSetVariable("LAST_ACTIVITY_TYPE", last.typeKey)
    safeSetVariable("LAST_ACTIVITY_DISTANCE", last.distance)
    safeSetVariable("LAST_ACTIVITY_DURATION_MINS", last.durationMins)
    safeSetVariable("LAST_ACTIVITY_AVG_HR", last.avgHR)
    safeSetVariable("LAST_ACTIVITY_CALORIES", last.calories)

    safeUpdateProperty("Last Activity Summary", string.format(
      "%s (%s) - %.2f %s, %s, %d bpm",
      last.name,
      last.typeKey ~= "" and last.typeKey or "activity",
      last.distance,
      unitLbl,
      GarminLogic.formatDurationMins(last.durationMins),
      last.avgHR
    ))

    if PersistData.lastActivityId == nil or PersistData.lastActivityId == "" then
      -- First sync seeds the ID without false firing an old activity
      PersistData.lastActivityId = last.id
    elseif PersistData.lastActivityId ~= last.id then
      PersistData.lastActivityId = last.id
      safeFireEvent(EVENTS.NEW_ACTIVITY, "New Activity Synced")
      if last.isRunning then
        safeFireEvent(EVENTS.NEW_RUN, "New Run Synced")
      end
    end
  else
    safeUpdateProperty("Last Activity Summary", "No recent activities")
  end
end

-------------------------------------------------------------------------------
-- Main Poll Pipeline
-------------------------------------------------------------------------------
function PollGarmin(forceTokenRefresh)
  if State.destroyed then return end

  local now = getNow()
  if State.pollInFlight and (now - State.pollStartedAt) < 90 then
    dbg("Poll already in flight; skipping duplicate trigger")
    return
  end

  if getApiKey() == "" then
    setAuthState("Not Configured - Enter Personal API Key", false, false)
    return
  end

  State.pollInFlight = true
  State.pollStartedAt = now

  local todayStr = os.date("%Y-%m-%d", now)
  local t = os.date("*t", now)
  local noonToday = os.time({
    year = t.year, month = t.month, day = t.day,
    hour = 12, min = 0, sec = 0,
  })
  local yesterdayStr = os.date("%Y-%m-%d", noonToday - 86400)
  local weekStartStr, weekEndStr = GarminLogic.getWeekBounds(now, getWeekStart())

  ensureAccessToken(forceTokenRefresh == true, function(token, authErr)
    if not token then
      State.pollInFlight = false
      return
    end

    local remaining = 4
    local anySuccess = false
    local sawAuthError = false
    local lastErr = nil

    local function completeOne(ok, err)
      if ok then
        anySuccess = true
      else
        if err == "expired" then
          sawAuthError = true
        end
        lastErr = err
      end

      remaining = remaining - 1
      if remaining <= 0 then
        State.pollInFlight = false
        if sawAuthError then
          -- Already handled via handleApiKeyExpired
          return
        end
        if anySuccess then
          handleConnectionSuccess()
        else
          handleTransientError(lastErr or "Poll failed")
        end
      end
    end

    -- 1. Daily Summary (Body Battery, Steps, RHR, Stress)
    garminGet(ENDPOINTS.SUMMARY .. "?calendarDate=" .. todayStr, function(ok, code, data, err)
      if ok and type(data) == "table" then
        applySummaryData(data, todayStr)
      end
      completeOne(ok, err)
    end)

    -- 2. Sleep & Bedtime Recommendation (today, plus yesterday fallback if needed)
    garminGet(ENDPOINTS.DAILY_SLEEP .. "?date=" .. todayStr, function(ok, code, todaySleep, err)
      if not ok then
        completeOne(false, err)
        return
      end

      local needsYesterday = (type(todaySleep) ~= "table")
        or (not tonumber(todaySleep.sleepTimeSeconds))
        or (tonumber(todaySleep.sleepTimeSeconds) <= 0)
        or (type(todaySleep.nextSleepNeed) ~= "table" and type(todaySleep.sleepNeed) ~= "table")

      if needsYesterday then
        garminGet(ENDPOINTS.DAILY_SLEEP .. "?date=" .. yesterdayStr, function(okY, codeY, yestSleep, errY)
          applySleepData(todaySleep, okY and yestSleep or nil, todayStr)
          completeOne(true, nil)
        end)
      else
        applySleepData(todaySleep, nil, todayStr)
        completeOne(true, nil)
      end
    end)

    -- 3. HRV (today, with yesterday fallback on HTTP 204 / empty)
    garminGet(ENDPOINTS.HRV .. todayStr, function(ok, code, hrvToday, err)
      if not ok then
        completeOne(false, err)
        return
      end
      if code == 204 or type(hrvToday) ~= "table" or type(hrvToday.hrvSummary) ~= "table" then
        garminGet(ENDPOINTS.HRV .. yesterdayStr, function(okY, codeY, hrvYest, errY)
          if okY and type(hrvYest) == "table" then
            applyHrvData(hrvYest)
          end
          completeOne(true, nil)
        end)
      else
        applyHrvData(hrvToday)
        completeOne(true, nil)
      end
    end)

    -- 4. Activities (latest activity + weekly running totals)
    garminGet(ENDPOINTS.ACTIVITIES .. "?start=0&limit=30", function(ok, code, acts, err)
      if ok and type(acts) == "table" then
        applyActivitiesData(acts, weekStartStr, weekEndStr)
      end
      completeOne(ok, err)
    end)
  end)
end

-------------------------------------------------------------------------------
-- Timers
-------------------------------------------------------------------------------
local function restartPollTimer()
  State.pollTimer = killTimer(State.pollTimer)
  local intervalSecs = getPollIntervalMinutes() * 60
  dbg("Scheduling Garmin poll timer every " .. tostring(intervalSecs) .. "s")
  State.pollTimer = startRepeatingTimer(intervalSecs, function()
    PollGarmin(false)
  end, "POLL_TIMER")
end

local function startBedtimeClockTimer()
  State.bedtimeTimer = killTimer(State.bedtimeTimer)
  State.bedtimeTimer = startRepeatingTimer(60, function()
    evaluateBedtimeTriggers()
  end, "BEDTIME_TIMER")
end

-- Legacy timer callback support (for older C4:AddTimer)
function OnTimerExpired(idTimer)
  if idTimer == State.pollTimer then
    PollGarmin(false)
  elseif idTimer == State.bedtimeTimer then
    evaluateBedtimeTriggers()
  end
end

-------------------------------------------------------------------------------
-- Control4 Driver Lifecycle Callbacks
-------------------------------------------------------------------------------
function OnDriverInit()
  State.destroyed = false
  safeUpdateProperty("Driver Version", DRIVER_VERSION)
  initVariables()
end

function OnDriverLateInit()
  if State.initialized then return end
  State.initialized = true
  dbg("Garmin Connect driver initialized (" .. DRIVER_VERSION .. ")")

  restartPollTimer()
  startBedtimeClockTimer()

  if getApiKey() ~= "" then
    PollGarmin(false)
  else
    setAuthState("Not Configured - Enter Personal API Key", false, false)
  end
end

function OnDriverDestroyed()
  State.destroyed = true
  State.pollTimer = killTimer(State.pollTimer)
  State.bedtimeTimer = killTimer(State.bedtimeTimer)
  State.pendingAsync = {}
end

function OnPropertyChanged(strProperty)
  dbg("Property changed: " .. tostring(strProperty))

  if strProperty == "Personal API Key (PAT)" or strProperty == "Garmin Region" then
    -- Clear cached token and expired debounce flag so the new key is tested immediately
    State.accessToken = nil
    State.tokenFetchedAt = 0
    State.tokenKeyHash = ""
    PersistData.apiKeyExpiredFired = false
    if getApiKey() ~= "" then
      PollGarmin(true)
    else
      setAuthState("Not Configured - Enter Personal API Key", false, false)
    end
  elseif strProperty == "Poll Interval (Minutes)" then
    restartPollTimer()
  elseif strProperty == "Wind-Down Lead Time (Minutes)"
      or strProperty == "Bedtime Triggers Enabled" then
    evaluateBedtimeTriggers()
  elseif strProperty == "Fallback Wake Time (HH:MM)" then
    if getApiKey() ~= "" then
      PollGarmin(false)
    end
  elseif strProperty == "Distance Units"
      or strProperty == "Week Starts On"
      or strProperty == "Weekly Running Goal"
      or strProperty == "Body Battery Low Threshold" then
    if getApiKey() ~= "" then
      PollGarmin(false)
    end
  end
end

function ExecuteCommand(strCommand, tParams)
  tParams = tParams or {}
  dbg("ExecuteCommand: " .. tostring(strCommand))

  if strCommand == "LUA_ACTION" then
    local action = tParams["ACTION"]
    if action == "POLL_NOW" then
      PollGarmin(false)
    elseif action == "REFRESH_TOKEN" then
      PersistData.apiKeyExpiredFired = false
      PollGarmin(true)
    elseif action == "RESET_DAILY_TRIGGERS" then
      PersistData.lastWindDownDate = nil
      PersistData.lastBedtimeStartDate = nil
      PersistData.lastBedtimeEndDate = nil
      PersistData.lastStepGoalDate = nil
      PersistData.lastMorningSleepDate = nil
      PersistData.apiKeyExpiredFired = false
      dbg("Reset daily trigger flags")
      evaluateBedtimeTriggers()
    end
    return
  end

  if strCommand == "Poll Now" then
    PollGarmin(false)
  elseif strCommand == "Refresh Auth Token" then
    PersistData.apiKeyExpiredFired = false
    PollGarmin(true)
  elseif strCommand == "Set Wind-Down Lead Time" then
    local mins = tonumber(tParams["Minutes"])
    if mins and mins >= 0 and mins <= 180 then
      safeUpdateProperty("Wind-Down Lead Time (Minutes)", math.floor(mins))
      evaluateBedtimeTriggers()
    end
  elseif strCommand == "Set Bedtime Triggers" then
    local mode = tParams["Mode"]
    if mode == "Enabled" or mode == "Disabled" then
      safeUpdateProperty("Bedtime Triggers Enabled", mode)
      evaluateBedtimeTriggers()
    end
  end
end

-- Expose internal helpers for unit test harness (harmless on Director)
_GARMIN_TEST = {
  Logic                   = GarminLogic,
  State                   = State,
  EVENTS                  = EVENTS,
  EvaluateBedtimeTriggers = evaluateBedtimeTriggers,
  ApplySleepData          = applySleepData,
  ApplySummaryData        = applySummaryData,
  ApplyHrvData            = applyHrvData,
  ApplyActivitiesData     = applyActivitiesData,
}
