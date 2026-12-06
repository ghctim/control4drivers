-- tests/test_driver.lua
-- Unit & integration test suite for Garmin Connect Personal API Control4 driver.
-- Uses synthetic test fixtures only (no real API keys or personal data).

local scriptDir = debug.getinfo(1, "S").source:match("@(.*/)") or "./"
package.path = scriptDir .. "../src/?.lua;" .. package.path

local Logic = require("garmin_logic")

local passed = 0
local failed = 0

local function assertEq(actual, expected, label)
  if actual == expected then
    passed = passed + 1
  else
    failed = failed + 1
    print(string.format("FAIL [%s]: expected %s, got %s", label, tostring(expected), tostring(actual)))
  end
end

local function assertTrue(val, label)
  assertEq(not not val, true, label)
end

local function assertFalse(val, label)
  assertEq(not not val, false, label)
end

-------------------------------------------------------------------------------
-- 1. Pure Logic Unit Tests (garmin_logic.lua)
-------------------------------------------------------------------------------
do
  assertEq(Logic.formatMinutes24h(1220), "20:20", "1220 mins -> 20:20")
  assertEq(Logic.formatMinutes12h(1220), "8:20 PM", "1220 mins -> 8:20 PM")
  assertEq(Logic.formatMinutes24h(1290), "21:30", "1290 mins -> 21:30")
  assertEq(Logic.formatMinutes12h(1290), "9:30 PM", "1290 mins -> 9:30 PM")
  assertEq(Logic.formatMinutes24h(1450), "00:10", "1450 mins wraps past midnight to 00:10")
  assertEq(Logic.formatMinutes12h(1450), "12:10 AM", "1450 mins wraps past midnight to 12:10 AM")
  assertEq(Logic.formatMinutes12h(0), "12:00 AM", "0 mins -> 12:00 AM")
  assertEq(Logic.formatMinutes12h(720), "12:00 PM", "720 mins -> 12:00 PM")

  assertEq(Logic.parseHHMM("06:30"), 390, "parseHHMM 06:30 -> 390")
  assertEq(Logic.parseHHMM("23:59"), 1439, "parseHHMM 23:59 -> 1439")
  assertEq(Logic.parseHHMM("25:00"), nil, "parseHHMM rejects invalid hour")
  assertEq(Logic.parseHHMM("bad"), nil, "parseHHMM rejects garbage")

  assertEq(Logic.formatDurationMins(480), "8h 0m", "480m -> 8h 0m")
  assertEq(Logic.formatDurationMins(383), "6h 23m", "383m -> 6h 23m")
  assertEq(Logic.formatDurationMins(45), "45m", "45m -> 45m")
  assertEq(Logic.formatInt(28750), "28,750", "formatInt comma formatting")

  -- Midnight wraparound trigger windows
  assertTrue(Logic.isWithinTriggerWindow(10, 1450, 15), "00:10 matches 1450 (00:10)")
  assertTrue(Logic.isWithinTriggerWindow(5, 1435, 15), "00:05 is 10m after 23:55")
  assertFalse(Logic.isWithinTriggerWindow(1430, 1435, 15), "23:50 is before 23:55")
  assertTrue(Logic.isInsideWindow(15, 1410, 30), "00:15 inside 23:30-00:30 window")
  assertFalse(Logic.isInsideWindow(45, 1410, 30), "00:45 outside 23:30-00:30 window")

  -- Token extraction formats
  assertEq(Logic.extractToken("eyJabc.def.ghi\n"), "eyJabc.def.ghi", "extractToken raw JWT")
  assertEq(Logic.extractToken('"eyJabc.def.ghi"'), "eyJabc.def.ghi", "extractToken quoted JWT")
  assertEq(
    Logic.extractToken('{"access_token":"tok123"}', function() return { access_token = "tok123" } end),
    "tok123",
    "extractToken JSON object"
  )
  assertEq(Logic.extractToken("   "), nil, "extractToken empty returns nil")
end

-- Sleep & Bedtime parsing (live Garmin schema shape)
do
  local todayPreWake = {
    calendarDate = nil,
    sleepTimeSeconds = nil,
    sleepNeed = {
      calendarDate = "2026-12-06",
      baseline = 430,
      actual = 480,
      feedback = "HIGHLY_INCREASED",
      trainingFeedback = "TODAYS_LOAD_AND_CHRONIC",
      recommendedBedtimeStartMins = 1220,
      recommendedBedtimeEndMins = 1290,
    },
  }
  local yesterdaySleep = {
    calendarDate = "2026-12-05",
    sleepTimeSeconds = 22980,
    sleepWindowConfirmed = true,
    deepSleepSeconds = 6720,
    lightSleepSeconds = 11940,
    remSleepSeconds = 4320,
    awakeSleepSeconds = 0,
    avgSleepStress = 22.0,
    sleepScores = { overall = { value = 82, qualifierKey = "GOOD" } },
    sleepAlignment = { status = "BEHIND" },
  }

  local res = Logic.parseSleepAndBedtime(todayPreWake, yesterdaySleep, 30, "06:30")
  assertTrue(res.hasCompletedSleep, "Falls back to yesterday completed sleep")
  assertEq(res.sleepDate, "2026-12-05", "Completed sleep date")
  assertEq(res.sleepScore, 82, "Sleep score parsed")
  assertEq(res.sleepQualifier, "GOOD", "Sleep qualifier parsed")
  assertEq(res.sleepDurationMins, 383, "Sleep duration mins parsed")
  assertEq(res.sleepAlignmentStatus, "BEHIND", "Sleep alignment status parsed")

  assertTrue(res.hasBedtime, "Has Garmin native bedtime")
  assertEq(res.bedtimeSource, "garmin", "Bedtime source is garmin")
  assertEq(res.sleepNeedMins, 480, "Sleep need mins")
  assertEq(res.bedtimeStartMins, 1220, "Bedtime start mins")
  assertEq(res.bedtimeEndMins, 1290, "Bedtime end mins")
  assertEq(res.windDownMins, 1190, "Wind-down mins (30m before 1220)")
  assertEq(res.bedtimeStart12h, "8:20 PM", "Bedtime start 12h")
  assertEq(res.bedtimeEnd12h, "9:30 PM", "Bedtime end 12h")
  assertEq(res.windDown12h, "7:50 PM", "Wind-down 12h")

  -- Post-wake today payload where nextSleepNeed takes precedence over sleepNeed
  local todayPostWake = {
    calendarDate = "2026-12-06",
    sleepTimeSeconds = 27000,
    sleepWindowConfirmed = true,
    sleepScores = { overall = { value = 91, qualifierKey = "EXCELLENT" } },
    sleepNeed = { actual = 480, recommendedBedtimeStartMins = 1220, recommendedBedtimeEndMins = 1290 },
    nextSleepNeed = { actual = 500, recommendedBedtimeStartMins = 1200, recommendedBedtimeEndMins = 1260 },
  }
  local resPost = Logic.parseSleepAndBedtime(todayPostWake, yesterdaySleep, 45, "06:30")
  assertEq(resPost.sleepDate, "2026-12-06", "Uses today's completed sleep when available")
  assertEq(resPost.sleepScore, 91, "Today's sleep score")
  assertEq(resPost.sleepNeedMins, 500, "Uses nextSleepNeed for tonight")
  assertEq(resPost.bedtimeStart24h, "20:00", "nextSleepNeed bedtime start 20:00")
  assertEq(resPost.windDown24h, "19:15", "Wind-down 45m before 20:00 -> 19:15")

  -- Watch without recommendedBedtimeStartMins falls back to Wake Time - Sleep Need
  local watchNoBedtime = {
    sleepNeed = { actual = 480 },
  }
  local resCalc = Logic.parseSleepAndBedtime(watchNoBedtime, nil, 30, "06:30")
  assertTrue(resCalc.hasBedtime, "Calculated fallback bedtime available")
  assertEq(resCalc.bedtimeSource, "calculated", "Source marked calculated")
  assertEq(resCalc.bedtimeStart24h, "22:30", "06:30 - 8h = 22:30")
  assertEq(resCalc.windDown24h, "22:00", "Wind-down 22:00")
end

-- Activities & Weekly Running aggregation
do
  local acts = {
    {
      activityId = 9002,
      activityName = "Evening Walk",
      startTimeLocal = "2026-12-05 17:30:00",
      activityType = { typeKey = "walking" },
      distance = 2225.5,
      duration = 1350,
      averageHR = 105,
      calories = 180,
    },
    {
      activityId = 9001,
      activityName = "Morning Run",
      startTimeLocal = "2026-12-04 07:00:00",
      activityType = { typeKey = "running" },
      distance = 16093.44, -- 10.00 mi
      duration = 4800,
      averageHR = 148,
      calories = 950,
    },
    {
      activityId = 9000,
      activityName = "Trail Run",
      startTimeLocal = "2026-12-02 06:30:00",
      activityType = { typeKey = "trail_running" },
      distance = 8046.72, -- 5.00 mi
      duration = 2500,
      averageHR = 152,
      calories = 520,
    },
    {
      activityId = 8999,
      activityName = "Last Week Run",
      startTimeLocal = "2026-11-29 08:00:00",
      activityType = { typeKey = "running" },
      distance = 16093.44,
      duration = 4800,
      averageHR = 145,
      calories = 900,
    },
  }

  local parsed = Logic.parseActivities(acts, "2026-11-30", "2026-12-06", "Miles")
  assertEq(parsed.lastActivity.id, "9002", "Latest activity ID")
  assertFalse(parsed.lastActivity.isRunning, "Walking is not running")
  assertEq(parsed.weeklyRunCount, 2, "Counts running + trail_running within week only")
  assertEq(parsed.weeklyRunDistance, 15.0, "10 + 5 = 15.0 miles")
end

-------------------------------------------------------------------------------
-- 2. Full Driver Integration Tests (Mocked Control4 Director Runtime)
-------------------------------------------------------------------------------
local firedEvents = {}
local variables = {}
local debugLogs = {}
local mockHttpHandler = nil
local fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 19, min = 45, sec = 0 })

local FAKE_PAT = "GCDC_TEST_FAKE_PAT_DO_NOT_LOG_12345"
local FAKE_JWT = "eyJFAKE_BEARER_TOKEN_DO_NOT_LOG_99999"

Properties = {
  ["Driver Version"] = "",
  ["Auth Status"] = "Not Configured",
  ["Last Sync"] = "Never",
  ["Personal API Key (PAT)"] = FAKE_PAT,
  ["Garmin Region"] = "Global (garmin.com)",
  ["Poll Interval (Minutes)"] = "10",
  ["Bedtime Triggers Enabled"] = "Enabled",
  ["Wind-Down Lead Time (Minutes)"] = "30",
  ["Fallback Wake Time (HH:MM)"] = "06:30",
  ["Body Battery Low Threshold"] = "25",
  ["Distance Units"] = "Miles",
  ["Week Starts On"] = "Monday",
  ["Weekly Running Goal"] = "20",
  ["Debug Mode"] = "Log",
}

PersistData = {}

-- Minimal JSON decoder for test mock responses (uses Lua load on converted JSON or table lookup)
local mockResponseBodies = {}

C4 = {
  DebugLog = function(_, msg)
    table.insert(debugLogs, tostring(msg))
  end,
  UpdateProperty = function(_, name, val)
    Properties[name] = tostring(val)
  end,
  AddVariable = function(_, name, val)
    if variables[name] == nil then
      variables[name] = tostring(val)
    end
  end,
  SetVariable = function(_, name, val)
    variables[name] = tostring(val)
  end,
  FireEventByID = function(_, id)
    table.insert(firedEvents, id)
  end,
  SetTimer = function(_, ms, cb, repeating)
    return { ms = ms, cb = cb, repeating = repeating, Cancel = function() end }
  end,
  JsonDecode = function(_, str)
    return mockResponseBodies[str]
  end,
  url = function(_)
    local opts = {}
    local doneCb = nil
    local obj = {}
    function obj:SetOption(k, v) opts[k] = v; return self end
    function obj:OnDone(cb) doneCb = cb; return self end
    function obj:Post(url, body, headers)
      local code, respBody, errCode, errMsg = mockHttpHandler("POST", url, headers, body)
      if doneCb then
        doneCb(self, { { code = code, body = respBody } }, errCode or 0, errMsg)
      end
      return self
    end
    function obj:Get(url, headers)
      local code, respBody, errCode, errMsg = mockHttpHandler("GET", url, headers, nil)
      if doneCb then
        doneCb(self, { { code = code, body = respBody } }, errCode or 0, errMsg)
      end
      return self
    end
    return obj
  end,
}

local function encodeMock(key, tbl)
  mockResponseBodies[key] = tbl
  return key
end

local function resetFired()
  firedEvents = {}
end

local function countEvent(id)
  local c = 0
  for _, e in ipairs(firedEvents) do
    if e == id then c = c + 1 end
  end
  return c
end

-- Load actual driver.lua
dofile(scriptDir .. "../src/driver.lua")
local EVENTS = _GARMIN_TEST.EVENTS
_GARMIN_TEST.State.nowProvider = function() return fakeNow end

-- Scenario A: Initial successful sync
do
  local summaryJson = encodeMock("SUMMARY_1", {
    calendarDate = "2026-12-06",
    totalSteps = 8500,
    dailyStepGoal = 10000,
    bodyBatteryMostRecentValue = 62,
    bodyBatteryHighestValue = 88,
    bodyBatteryLowestValue = 30,
    bodyBatteryChargedValue = 58,
    bodyBatteryDrainedValue = 26,
    restingHeartRate = 47,
    averageStressLevel = 22,
  })
  local sleepTodayJson = encodeMock("SLEEP_TODAY_1", {
    calendarDate = "2026-12-06",
    sleepTimeSeconds = 26400,
    sleepWindowConfirmed = true,
    sleepScores = { overall = { value = 85, qualifierKey = "GOOD" } },
    sleepAlignment = { status = "ALIGNED" },
    nextSleepNeed = {
      calendarDate = "2026-12-07",
      baseline = 430,
      actual = 480,
      recommendedBedtimeStartMins = 1220, -- 20:20 (8:20 PM)
      recommendedBedtimeEndMins = 1290,   -- 21:30 (9:30 PM)
    },
  })
  local hrvTodayJson = encodeMock("HRV_TODAY_1", {
    hrvSummary = {
      calendarDate = "2026-12-06",
      status = "BALANCED",
      lastNightAvg = 48,
      weeklyAvg = 47,
    },
  })
  local actsJson = encodeMock("ACTS_1", {
    {
      activityId = 1001,
      activityName = "Morning Run",
      startTimeLocal = "2026-12-06 07:00:00",
      activityType = { typeKey = "running" },
      distance = 16093.44, -- 10 mi
      duration = 4800,
      averageHR = 146,
      calories = 910,
    },
  })

  mockHttpHandler = function(method, url, headers)
    if url:find("personal-api-key/token", 1, true) then
      assertEq(headers["Authorization"], "ApiKey " .. FAKE_PAT, "Token call sends ApiKey header")
      return 200, FAKE_JWT
    end
    assertEq(headers["Authorization"], "Bearer " .. FAKE_JWT, "Data call sends Bearer token")
    if url:find("/usersummary/daily", 1, true) then return 200, summaryJson end
    if url:find("/sleep/dailySleep", 1, true) then return 200, sleepTodayJson end
    if url:find("/hrv-service/hrv/", 1, true) then return 200, hrvTodayJson end
    if url:find("/activities/search/activities", 1, true) then return 200, actsJson end
    return 404, ""
  end

  OnDriverInit()
  OnDriverLateInit()

  assertEq(Properties["Auth Status"], "Connected", "Auth Status is Connected")
  assertEq(variables["API_KEY_VALID"], "1", "API_KEY_VALID = 1")
  assertEq(variables["ONLINE"], "1", "ONLINE = 1")
  assertEq(variables["BODY_BATTERY"], "62", "BODY_BATTERY = 62")
  assertEq(variables["SLEEP_SCORE"], "85", "SLEEP_SCORE = 85")
  assertEq(variables["BEDTIME_START"], "20:20", "BEDTIME_START = 20:20")
  assertEq(variables["BEDTIME_START_12H"], "8:20 PM", "BEDTIME_START_12H = 8:20 PM")
  assertEq(variables["BEDTIME_END_12H"], "9:30 PM", "BEDTIME_END_12H = 9:30 PM")
  assertEq(variables["WIND_DOWN_TIME_12H"], "7:50 PM", "WIND_DOWN_TIME_12H = 7:50 PM")
  assertEq(variables["IS_BEDTIME_WINDOW"], "0", "Not in bedtime window at 7:45 PM")
  assertEq(variables["HRV_STATUS"], "BALANCED", "HRV_STATUS = BALANCED")
  assertEq(tonumber(variables["WEEKLY_RUN_DISTANCE"]), 10, "WEEKLY_RUN_DISTANCE = 10")
  assertEq(countEvent(EVENTS.NEW_ACTIVITY), 0, "Initial poll seeds activity ID without false trigger")
  assertEq(countEvent(EVENTS.MORNING_SLEEP), 0, "Initial poll seeds morning sleep without false trigger")
end

-- Scenario B: Bedtime Triggers (Wind-Down -> Bedtime Started -> Bedtime Ended, no duplicates)
do
  resetFired()
  -- 19:50 (Wind-Down = 20:20 - 30m)
  fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 19, min = 50, sec = 0 })
  _GARMIN_TEST.EvaluateBedtimeTriggers()
  assertEq(countEvent(EVENTS.WIND_DOWN_REACHED), 1, "Wind-Down Time Reached fires at 19:50")
  assertEq(variables["IS_BEDTIME_WINDOW"], "0", "Still outside bedtime window at 19:50")

  -- Calling again at 19:53 must NOT double-fire
  fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 19, min = 53, sec = 0 })
  _GARMIN_TEST.EvaluateBedtimeTriggers()
  assertEq(countEvent(EVENTS.WIND_DOWN_REACHED), 1, "Wind-Down does not double-fire")

  -- 20:20 (Bedtime Started)
  fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 20, min = 20, sec = 0 })
  _GARMIN_TEST.EvaluateBedtimeTriggers()
  assertEq(countEvent(EVENTS.BEDTIME_STARTED), 1, "Recommended Bedtime Started fires at 20:20")
  assertEq(variables["IS_BEDTIME_WINDOW"], "1", "IS_BEDTIME_WINDOW = 1 at 20:20")

  -- 21:30 (Bedtime Window Ended)
  fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 21, min = 30, sec = 0 })
  _GARMIN_TEST.EvaluateBedtimeTriggers()
  assertEq(countEvent(EVENTS.BEDTIME_ENDED), 1, "Recommended Bedtime Window Ended fires at 21:30")

  -- 21:35 (After window closes)
  fakeNow = os.time({ year = 2026, month = 12, day = 6, hour = 21, min = 35, sec = 0 })
  _GARMIN_TEST.EvaluateBedtimeTriggers()
  assertEq(variables["IS_BEDTIME_WINDOW"], "0", "IS_BEDTIME_WINDOW = 0 at 21:35")
end

-- Scenario C: New Activity, New Run, Step Goal, Weekly Running Goal, Body Battery Low/Recovered, HRV Changed
do
  resetFired()
  -- Trigger Body Battery Low (<= 25) and Step Goal Met (>= 10000)
  _GARMIN_TEST.ApplySummaryData({
    calendarDate = "2026-12-06",
    totalSteps = 10420,
    dailyStepGoal = 10000,
    bodyBatteryMostRecentValue = 22,
    bodyBatteryHighestValue = 88,
    bodyBatteryLowestValue = 22,
    restingHeartRate = 47,
  }, "2026-12-06")
  assertEq(countEvent(EVENTS.BODY_BATTERY_LOW), 1, "Body Battery Low fires at 22 <= 25")
  assertEq(countEvent(EVENTS.STEP_GOAL_REACHED), 1, "Daily Step Goal Reached fires")

  -- Hysteresis check: 30 is above 25 but below 35 (25+10), so should NOT recover yet
  _GARMIN_TEST.ApplySummaryData({
    calendarDate = "2026-12-06",
    totalSteps = 11000,
    dailyStepGoal = 10000,
    bodyBatteryMostRecentValue = 30,
    restingHeartRate = 47,
  }, "2026-12-06")
  assertEq(countEvent(EVENTS.BODY_BATTERY_OK), 0, "Body Battery hysteresis holds at 30")
  assertEq(countEvent(EVENTS.STEP_GOAL_REACHED), 1, "Step goal does not double-fire")

  -- Recovery at 36 (>= 25 + 10)
  _GARMIN_TEST.ApplySummaryData({
    calendarDate = "2026-12-06",
    totalSteps = 11200,
    dailyStepGoal = 10000,
    bodyBatteryMostRecentValue = 36,
    restingHeartRate = 47,
  }, "2026-12-06")
  assertEq(countEvent(EVENTS.BODY_BATTERY_OK), 1, "Body Battery Recovered fires at 36")

  -- New walking activity -> fires NEW_ACTIVITY only
  _GARMIN_TEST.ApplyActivitiesData({
    {
      activityId = 1002,
      activityName = "Dog Walk",
      startTimeLocal = "2026-12-06 12:00:00",
      activityType = { typeKey = "walking" },
      distance = 1609.344,
      duration = 1200,
      averageHR = 98,
      calories = 120,
    },
  }, "2026-11-30", "2026-12-06")
  assertEq(countEvent(EVENTS.NEW_ACTIVITY), 1, "New walking activity fires NEW_ACTIVITY")
  assertEq(countEvent(EVENTS.NEW_RUN), 0, "Walking does NOT fire NEW_RUN")

  -- New running activity pushing weekly total to 22 mi (>= 20 mi goal)
  _GARMIN_TEST.ApplyActivitiesData({
    {
      activityId = 1003,
      activityName = "Long Run",
      startTimeLocal = "2026-12-06 16:00:00",
      activityType = { typeKey = "running" },
      distance = 19312.128, -- 12 mi
      duration = 5600,
      averageHR = 151,
      calories = 1120,
    },
    {
      activityId = 1001,
      activityName = "Morning Run",
      startTimeLocal = "2026-12-06 07:00:00",
      activityType = { typeKey = "running" },
      distance = 16093.44, -- 10 mi
      duration = 4800,
      averageHR = 146,
      calories = 910,
    },
  }, "2026-11-30", "2026-12-06")
  assertEq(countEvent(EVENTS.NEW_ACTIVITY), 2, "New run fires NEW_ACTIVITY")
  assertEq(countEvent(EVENTS.NEW_RUN), 1, "New run fires NEW_RUN")
  assertEq(countEvent(EVENTS.WEEKLY_RUN_GOAL), 1, "Weekly Running Goal Reached fires at 22 >= 20 mi")

  -- HRV Status Changed
  _GARMIN_TEST.ApplyHrvData({
    hrvSummary = { calendarDate = "2026-12-06", status = "UNBALANCED", lastNightAvg = 36, weeklyAvg = 44 },
  })
  assertEq(countEvent(EVENTS.HRV_STATUS_CHANGED), 1, "HRV Status Changed fires BALANCED -> UNBALANCED")

  -- Next morning sleep synced
  _GARMIN_TEST.ApplySleepData({
    calendarDate = "2026-12-07",
    sleepTimeSeconds = 27600,
    sleepWindowConfirmed = true,
    sleepScores = { overall = { value = 88, qualifierKey = "GOOD" } },
  }, nil, "2026-12-07")
  assertEq(countEvent(EVENTS.MORNING_SLEEP), 1, "Morning Sleep Synced fires on next day confirmed sleep")
end

-- Scenario D: 401 Mid-Poll Auto-Retry & API Key Expired + Connection Restored
do
  resetFired()
  local dataAttempts = 0
  mockHttpHandler = function(method, url)
    if url:find("personal-api-key/token", 1, true) then
      return 200, "eyJREFRESHED_TOKEN_OK"
    end
    dataAttempts = dataAttempts + 1
    if dataAttempts == 1 then
      -- Simulate expired 24h JWT on first data request; retry should succeed seamlessly
      return 401, '{"error":"UNAUTHORIZED"}'
    end
    if url:find("/hrv-service/hrv/", 1, true) then return 204, "" end
    return 200, encodeMock("EMPTY_OK", {})
  end

  PollGarmin(false)
  assertEq(countEvent(EVENTS.API_KEY_EXPIRED), 0, "Transient JWT 401 auto-refreshes without firing API Key Expired")
  assertEq(variables["API_KEY_VALID"], "1", "Key remains valid after JWT refresh")

  -- Now simulate actual PAT expiration (token exchange returns 401)
  resetFired()
  mockHttpHandler = function(method, url)
    if url:find("personal-api-key/token", 1, true) then
      return 401, '{"error":"API_KEY_EXPIRED"}'
    end
    return 401, '{"error":"UNAUTHORIZED"}'
  end

  PollGarmin(true)
  assertEq(countEvent(EVENTS.API_KEY_EXPIRED), 1, "Expired PAT fires API Key Expired event")
  assertEq(variables["API_KEY_VALID"], "0", "API_KEY_VALID becomes 0")
  assertEq(variables["ONLINE"], "0", "ONLINE becomes 0")
  assertTrue(Properties["Auth Status"]:find("API Key Expired", 1, true) ~= nil, "Auth Status shows API Key Expired")

  -- Next poll with same expired key must NOT spam duplicate API Key Expired events
  PollGarmin(false)
  assertEq(countEvent(EVENTS.API_KEY_EXPIRED), 1, "API Key Expired event is debounced (no spam)")

  -- User pastes a fresh PAT -> Connection Restored fires
  mockHttpHandler = function(method, url)
    if url:find("personal-api-key/token", 1, true) then
      return 200, "eyJBRAND_NEW_JWT"
    end
    if url:find("/hrv-service/hrv/", 1, true) then return 204, "" end
    return 200, encodeMock("EMPTY_OK_2", {})
  end
  Properties["Personal API Key (PAT)"] = "GCDC_NEW_KEY_REPLACED"
  OnPropertyChanged("Personal API Key (PAT)")
  assertEq(countEvent(EVENTS.CONNECTION_RESTORED), 1, "Connection Restored fires after key rotation")
  assertEq(variables["API_KEY_VALID"], "1", "API_KEY_VALID returns to 1")
  assertEq(variables["ONLINE"], "1", "ONLINE returns to 1")
end

-- Scenario E: Security check — Debug logs must NEVER leak PAT or Bearer token
do
  for _, line in ipairs(debugLogs) do
    assertFalse(line:find(FAKE_PAT, 1, true) ~= nil, "Debug log must not leak PAT")
    assertFalse(line:find(FAKE_JWT, 1, true) ~= nil, "Debug log must not leak Bearer JWT")
  end
end

print(string.format("Garmin Connect Driver Tests: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
