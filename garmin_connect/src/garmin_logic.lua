-- garmin_logic.lua
-- Pure Lua data parsing, bedtime window calculation, and aggregation logic
-- for the Garmin Connect Personal API Control4 driver.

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

-- Normalize minutes-from-midnight to [0, 1439]
function M.normalizeMinutes(mins)
  local n = tonumber(mins)
  if not n then return nil end
  n = math.floor(n + 0.5) % 1440
  if n < 0 then
    n = n + 1440
  end
  return n
end

-- Parse "HH:MM" (24-hour) into minutes from midnight, or nil if invalid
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

-- Format minutes from midnight into "HH:MM" (24-hour)
function M.formatMinutes24h(mins)
  local norm = M.normalizeMinutes(mins)
  if not norm then return "" end
  local h = math.floor(norm / 60)
  local m = norm % 60
  return string.format("%02d:%02d", h, m)
end

-- Format minutes from midnight into "h:mm AM/PM" (12-hour)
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

-- Format duration in minutes as "Xh Ym"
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

-- Format integer with comma separators (e.g. 12345 -> "12,345")
function M.formatInt(n)
  local num = math.floor((tonumber(n) or 0) + 0.5)
  local s = tostring(num)
  local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return formatted
end

-- Parse raw token exchange response body (raw JWT, quoted JWT, or JSON object)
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

-- Given local timestamp `nowTime` (epoch seconds), compute start/end YYYY-MM-DD
-- strings for the current week (weekStart = "Monday" or "Sunday").
function M.getWeekBounds(nowTime, weekStart)
  local t = os.date("*t", nowTime)
  -- Lua os.date wday: 1 = Sunday, 2 = Monday, ..., 7 = Saturday
  local offsetDays
  if weekStart == "Sunday" then
    offsetDays = t.wday - 1
  else
    -- Monday = 0, Tuesday = 1, ..., Sunday = 6
    offsetDays = (t.wday + 5) % 7
  end

  -- Use noon to avoid DST boundary off-by-one-hour issues
  local noonToday = os.time({
    year = t.year, month = t.month, day = t.day,
    hour = 12, min = 0, sec = 0,
  })
  local startEpoch = noonToday - (offsetDays * 86400)
  local endEpoch   = startEpoch + (6 * 86400)

  return os.date("%Y-%m-%d", startEpoch), os.date("%Y-%m-%d", endEpoch)
end

-- Compute circular forward distance in minutes from targetMins to nowMins.
-- Returns a value in [0, 1439]: 0 means exact match, 5 means 5 minutes past target.
function M.minutesSinceTarget(nowMins, targetMins)
  local nowN = M.normalizeMinutes(nowMins)
  local tgtN = M.normalizeMinutes(targetMins)
  if not nowN or not tgtN then return nil end
  return (nowN - tgtN) % 1440
end

-- Return true if nowMins is within [0, windowMins] minutes AFTER targetMins
-- (handling midnight wraparound cleanly).
function M.isWithinTriggerWindow(nowMins, targetMins, windowMins)
  local diff = M.minutesSinceTarget(nowMins, targetMins)
  if not diff then return false end
  return diff >= 0 and diff <= (windowMins or 15)
end

-- Return true if nowMins falls inside [startMins, endMins] (supports midnight wraparound).
function M.isInsideWindow(nowMins, startMins, endMins)
  local nowN   = M.normalizeMinutes(nowMins)
  local startN = M.normalizeMinutes(startMins)
  local endN   = M.normalizeMinutes(endMins)
  if not nowN or not startN or not endN then return false end

  if startN <= endN then
    return nowN >= startN and nowN <= endN
  else
    -- Window crosses midnight (e.g. 23:30 -> 00:30)
    return nowN >= startN or nowN <= endN
  end
end

-- Select the active Sleep Coach recommendation object (`nextSleepNeed` / `sleepNeed`)
-- and the most recent completed sleep record from today's & yesterday's dailySleep payloads.
function M.parseSleepAndBedtime(todaySleep, yesterdaySleep, windDownLeadMins, fallbackWakeHHMM)
  local result = {
    -- Completed sleep metrics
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

    -- Bedtime & Sleep Coach metrics
    hasBedtime           = false,
    bedtimeSource        = "none", -- "garmin" | "calculated" | "none"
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

  -- 1. Pick completed sleep record: prefer today if it has sleepTimeSeconds > 0, else yesterday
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

  -- 2. Pick active Sleep Coach need for upcoming/tonight's bedtime:
  --    Priority:
  --      a) todaySleep.nextSleepNeed (after morning wake sync, Garmin puts TONIGHT's dynamically updated need here)
  --      b) todaySleep.sleepNeed     (before morning wake sync, today's record holds the latest sleepNeed)
  --      c) yesterdaySleep.nextSleepNeed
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

-- Parse daily user summary payload from /usersummary-service/usersummary/daily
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

-- Parse HRV payload from /hrv-service/hrv/{date}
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

-- Determine if a Garmin activityType.typeKey represents a running activity
function M.isRunningType(typeKey)
  if type(typeKey) ~= "string" then return false end
  local k = typeKey:lower()
  return (k:find("running", 1, true) ~= nil) or (k == "run")
end

-- Parse activity list from /activitylist-service/activities/search/activities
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
      id           = tostring(first.activityId),
      name         = tostring(first.activityName or "Activity"),
      typeKey      = actType,
      isRunning    = M.isRunningType(actType),
      startLocal   = tostring(first.startTimeLocal or ""),
      date         = tostring(first.startTimeLocal or ""):sub(1, 10),
      distance     = M.round(M.metersToUnits(distMeters, units), 2),
      meters       = distMeters,
      durationMins = M.round(durSeconds / 60, 1),
      seconds      = durSeconds,
      avgHR        = math.floor((tonumber(first.averageHR) or 0) + 0.5),
      calories     = math.floor((tonumber(first.calories) or 0) + 0.5),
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
