-- driver.lua
-- Holiday Lights Experience Button (Control4 DriverWorks uibutton proxy)
-- Features:
--   * Multi-state Experience Button icon (on / off)
--   * Multi-select lighting load picker (DEVICE_SELECTOR)
--   * Smart pattern-matching Auto-Discovery of holiday lighting loads
--   * Single-action On / Off / Toggle / Set Level control across all selected loads
--   * Two-way real-time state feedback via variable listeners
--   * Composer Pro Actions, Events, Driver Variables, and Schedule-ready Commands

-- Inlined holiday_matcher module (self-contained for Control4 Director)
local Matcher = (function()
-- holiday_matcher.lua
-- Smart pattern-matching engine for auto-discovering holiday lighting loads
-- in Control4 projects. Uses normalized word-boundary Lua patterns and
-- compound regex-like expressions with built-in false-positive protection.

local M = {}

-- Normalize a device name into lowercase space-padded tokens so that
-- "%s<term>%s" behaves like regex \b<term>\b without false substring hits
-- (e.g., "tree" matches "Christmas-Tree_Plug", NOT "Street Light" or "Pantry").
function M.normalize(name)
  if type(name) ~= "string" then
    return ""
  end
  local s = name:lower()
  -- Treat apostrophes as empty (e.g., "santa's" -> "santas", "new year's" -> "new years")
  s = s:gsub("['\226\128\153]", "")
  -- Replace all non-alphanumeric separators with spaces
  s = s:gsub("[^%w]+", " ")
  -- Collapse whitespace and pad with single leading/trailing space
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  if s == "" then
    return ""
  end
  return " " .. s .. " "
end

-- Exact whole-word or whole-phrase matches (checked against padded normalized text)
M.DEFAULT_PHRASES = {
  -- Christmas & Winter Holiday
  "christmas",
  "xmas",
  "x mas",
  "holiday",
  "holidays",
  "festive",
  "yuletide",
  "noel",
  "tree",
  "trees",
  "evergreen",
  "santa",
  "santas",
  "reindeer",
  "sleigh",
  "nativity",
  "manger",
  "nutcracker",
  "nutcrackers",
  "grinch",
  "north pole",
  "advent",
  "snowman",
  "snowmen",
  "frosty",
  "snow globe",
  "gingerbread",
  "candy cane",
  "candy canes",
  "poinsettia",
  "mistletoe",
  "holly",
  "stocking",
  "stockings",

  -- Seasonal / Decorative Lighting
  "garland",
  "garlands",
  "wreath",
  "wreaths",
  "icicle",
  "icicles",
  "twinkle",
  "fairy light",
  "fairy lights",
  "string light",
  "string lights",
  "roofline",
  "roof line",
  "gutter light",
  "gutter lights",
  "eave light",
  "eave lights",
  "eaves light",
  "eaves lights",
  "fascia light",
  "fascia lights",
  "window candle",
  "window candles",
  "mantel light",
  "mantel lights",
  "mantle light",
  "mantle lights",
  "mantel decor",
  "mantle decor",
  "tree topper",
  "star topper",
  "inflatable",
  "inflatables",
  "blowup",
  "blow up",
  "seasonal",
  "winter light",
  "winter lights",
  "decor",
  "decoration",
  "decorations",
  "ornament",
  "ornaments",

  -- Multi-Holiday Inclusive
  "hanukkah",
  "chanukah",
  "hanukah",
  "menorah",
  "dreidel",
  "kwanzaa",
  "kinara",
  "diwali",
  "diya",
  "halloween",
  "spooky",
  "pumpkin",
  "pumpkins",
  "jack o lantern",
  "haunted",
  "patriotic",
  "4th of july",
  "fourth of july",
  "july 4",
  "july 4th",
  "new year",
  "new years",
}

-- Compound Lua patterns (regex-like multi-token patterns) for variations
-- such as "X-Mas", "XMasLights", "TreePlug", "HolidayOutlet", "XmasTree"
M.COMPOUND_PATTERNS = {
  { label = "xmas*",      pattern = "%sxmas%w*%s" },
  { label = "christmas*", pattern = "%schristmas%w*%s" },
  { label = "holiday*",   pattern = "%sholiday%w*%s" },
  { label = "tree+load",  pattern = "%stree%s*light" },
  { label = "tree+plug",  pattern = "%stree%s*plug" },
  { label = "tree+outlet",pattern = "%stree%s*outlet" },
  { label = "tree+sw",    pattern = "%stree%s*switch" },
  { label = "tree+dim",   pattern = "%stree%s*dimmer" },
  { label = "xmas+tree",  pattern = "x%s*mas%s*tree" },
  { label = "c+tree",     pattern = "%schristmas%s+.*tree%s" },
  { label = "wreath*",    pattern = "%swreath%w*%s" },
  { label = "garland*",   pattern = "%sgarland%w*%s" },
  { label = "icicle*",    pattern = "%sicicle%w*%s" },
  { label = "menorah*",   pattern = "%smenorah%w*%s" },
  { label = "hanukkah*",  pattern = "%sc?hann?ukk?ah%w*%s" },
  { label = "halloween*", pattern = "%shalloween%w*%s" },
}

-- Built-in false-positive exclusions when ONLY a generic word like "tree" would match
-- (e.g., "Treehouse", "Tree House", "Oak Tree Yard" is excluded only if user excludes it,
--  whereas "Treehouse" / "Street" / "Pantry" are always avoided).
M.DEFAULT_EXCLUDES = {
  "treehouse",
  "tree house",
  "peachtree",
  "peach tree",
  "oaktree",
  "pinetree lane",
  "street",
  "pantry",
}

-- Parse a comma-separated string of keywords into a clean array of normalized phrases.
function M.parseKeywordList(csv)
  local list = {}
  if type(csv) ~= "string" or csv == "" then
    return list
  end
  for token in csv:gmatch("[^,]+") do
    local norm = M.normalize(token)
    if norm ~= "" then
      -- strip outer padding spaces for storage
      table.insert(list, norm:sub(2, -2))
    end
  end
  return list
end

-- Escape Lua magic characters for literal phrase matching
local function escapeLuaPattern(s)
  return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

-- Test whether a device name matches holiday lighting criteria.
-- Returns: matched (boolean), reason (string or nil)
function M.matchDeviceName(name, customKeywordsCsv, excludeKeywordsCsv)
  local norm = M.normalize(name)
  if norm == "" then
    return false, nil
  end

  -- 1. Check user-specified exclude keywords first (highest precedence)
  local userExcludes = M.parseKeywordList(excludeKeywordsCsv)
  for _, ex in ipairs(userExcludes) do
    local pat = " " .. escapeLuaPattern(ex) .. " "
    if norm:find(pat) then
      return false, "excluded:" .. ex
    end
  end

  -- 2. Check built-in false-positive excludes
  for _, ex in ipairs(M.DEFAULT_EXCLUDES) do
    local pat = " " .. escapeLuaPattern(ex) .. " "
    if norm:find(pat) then
      return false, "default-excluded:" .. ex
    end
  end

  -- 3. Check user-specified custom keywords
  local customKeywords = M.parseKeywordList(customKeywordsCsv)
  for _, kw in ipairs(customKeywords) do
    local pat = " " .. escapeLuaPattern(kw) .. " "
    if norm:find(pat) then
      return true, "custom:" .. kw
    end
  end

  -- 4. Check built-in exact phrases (word-boundary safe)
  for _, phrase in ipairs(M.DEFAULT_PHRASES) do
    local pat = " " .. escapeLuaPattern(phrase) .. " "
    if norm:find(pat) then
      return true, "keyword:" .. phrase
    end
  end

  -- 5. Check compound regex-like Lua patterns
  for _, entry in ipairs(M.COMPOUND_PATTERNS) do
    if norm:find(entry.pattern) then
      return true, "pattern:" .. entry.label
    end
  end

  return false, nil
end

-- Utility: parse a Control4 DEVICE_SELECTOR comma-separated ID list into
-- an ordered array of numeric IDs + a lookup set.
function M.parseDeviceIdList(idCsv)
  local ids = {}
  local seen = {}
  if type(idCsv) ~= "string" or idCsv == "" then
    return ids, seen
  end
  for token in idCsv:gmatch("[^,%s]+") do
    local num = tonumber(token)
    if num and not seen[num] then
      seen[num] = true
      table.insert(ids, num)
    end
  end
  return ids, seen
end

-- Utility: serialize an array of device IDs into Control4 DEVICE_SELECTOR CSV format.
function M.formatDeviceIdList(ids)
  local parts = {}
  local seen = {}
  for _, id in ipairs(ids or {}) do
    local num = tonumber(id)
    if num and not seen[num] then
      seen[num] = true
      table.insert(parts, tostring(num))
    end
  end
  return table.concat(parts, ",")
end

return M

end)()
HolidayMatcher = Matcher

-------------------------------------------------------------------------------
-- Constants & State
-------------------------------------------------------------------------------
local PROXY_BINDING_ID = 5001

local EVENT_IDS = {
  TURNED_ON       = 1,
  TURNED_OFF      = 2,
  STATE_CHANGED   = 3,
  DISCOVERY_DONE  = 4,
}

local STATE_OFF = "off"
local STATE_ON  = "on"

local ICON_SET_PREFIX = {
  ["Christmas Tree"]    = "tree",
  ["Holiday Wreath"]    = "wreath",
  ["Chanukah Menorah"]  = "menorah",
  ["Snowman"]           = "snowman",
  ["House with Lights"] = "house",
}

local function getIconStateId(logicalState)
  local iconSet = Properties and Properties["Icon Set"] or "Christmas Tree"
  local prefix = ICON_SET_PREFIX[iconSet] or "tree"
  local suffix = (logicalState == STATE_ON) and STATE_ON or STATE_OFF
  return prefix .. "_" .. suffix
end

-- Runtime state
gState = STATE_OFF           -- Current visual/logical button state ("on" or "off")
gSelectedLightIds = {}       -- Ordered list of numeric device IDs
gLightStates = {}            -- Map: deviceId -> boolean (isOn)
gWatchedDevices = {}         -- Map: deviceId -> true (registered listeners)
gInitialized = false

-------------------------------------------------------------------------------
-- Logging & Debug Helpers
-------------------------------------------------------------------------------
local function dbg(msg)
  local mode = Properties and Properties["Debug Mode"] or "Off"
  local line = "[HolidayLights] " .. tostring(msg)
  if mode == "Print" or mode == "Print and Log" then
    print(line)
  end
  if mode == "Log" or mode == "Print and Log" then
    if C4 and C4.DebugLog then
      C4:DebugLog(line)
    end
  end
end

local function safeUpdateProperty(name, value)
  if C4 and C4.UpdateProperty then
    C4:UpdateProperty(name, tostring(value))
  end
  if Properties then
    Properties[name] = tostring(value)
  end
end

local function safeSetVariable(name, value)
  if C4 and C4.SetVariable then
    C4:SetVariable(name, tostring(value))
  end
end

-------------------------------------------------------------------------------
-- Lighting Discovery & Enumeration
-------------------------------------------------------------------------------
local LIGHT_DRIVER_FILTERS = {
  "light_v2.c4i",
  "light_v2.c4z",
  "light.c4i",
  "outlet_light.c4i",
}

-- Query Director for all lighting loads in the project.
-- Returns a table: deviceId (number) -> { id = number, name = string, driver = string }
function GetProjectLightingLoads()
  local found = {}
  local selfId = C4 and C4.GetDeviceID and C4:GetDeviceID() or -1

  if not C4 or not C4.GetDevices then
    return found
  end

  -- 1. Try querying by known lighting proxy/driver filenames
  for _, filterName in ipairs(LIGHT_DRIVER_FILTERS) do
    local ok, devices = pcall(function()
      return C4:GetDevices({ DriverFileName = filterName })
    end)
    if not ok or type(devices) ~= "table" then
      ok, devices = pcall(function()
        return C4:GetDevices(filterName)
      end)
    end
    if ok and type(devices) == "table" then
      for devId, devInfo in pairs(devices) do
        local numId = tonumber(devId)
        if numId and numId ~= selfId and not found[numId] then
          local devName = ""
          if type(devInfo) == "table" then
            devName = devInfo.deviceName or devInfo.name or ""
          elseif type(devInfo) == "string" then
            devName = devInfo
          end
          if devName == "" and C4.DeviceGetName then
            devName = C4:DeviceGetName(numId) or ""
          end
          found[numId] = {
            id = numId,
            name = devName,
            driver = filterName,
          }
        end
      end
    end
  end

  -- 2. Fallback: query by interface "light_v2" if supported by OS version
  local okIface, ifaceDevices = pcall(function()
    return C4:GetDevices({ Interface = "light_v2" })
  end)
  if okIface and type(ifaceDevices) == "table" then
    for devId, devInfo in pairs(ifaceDevices) do
      local numId = tonumber(devId)
      if numId and numId ~= selfId and not found[numId] then
        local devName = ""
        if type(devInfo) == "table" then
          devName = devInfo.deviceName or devInfo.name or ""
        elseif type(devInfo) == "string" then
          devName = devInfo
        end
        if devName == "" and C4.DeviceGetName then
          devName = C4:DeviceGetName(numId) or ""
        end
        found[numId] = {
          id = numId,
          name = devName,
          driver = "light_v2",
        }
      end
    end
  end

  return found
end

local function getDeviceDisplayName(deviceId)
  if C4 and C4.DeviceGetName then
    local name = C4:DeviceGetName(deviceId)
    if name and name ~= "" then
      return name
    end
  end
  return "Device " .. tostring(deviceId)
end

-------------------------------------------------------------------------------
-- Smart Auto-Discovery Algorithm
-------------------------------------------------------------------------------
function RunAutoDiscover(forceReplace)
  local customCsv  = Properties and Properties["Custom Keywords (Comma Separated)"] or ""
  local excludeCsv = Properties and Properties["Exclude Keywords (Comma Separated)"] or ""
  local mode       = Properties and Properties["Auto-Discover Mode"] or "Merge with Existing"
  local replace    = forceReplace or (mode == "Replace Existing")

  local allLights = GetProjectLightingLoads()
  local matched = {}
  local matchedIds = {}

  -- Sort candidate IDs for deterministic ordering
  local candidateIds = {}
  for id in pairs(allLights) do
    table.insert(candidateIds, id)
  end
  table.sort(candidateIds)

  for _, id in ipairs(candidateIds) do
    local info = allLights[id]
    local isMatch, reason = Matcher.matchDeviceName(info.name, customCsv, excludeCsv)
    if isMatch then
      dbg("Auto-Discover MATCH: [" .. id .. "] '" .. info.name .. "' (" .. tostring(reason) .. ")")
      table.insert(matchedIds, id)
      table.insert(matched, { id = id, name = info.name, reason = reason })
    else
      dbg("Auto-Discover skip:  [" .. id .. "] '" .. info.name .. "'" .. (reason and (" (" .. reason .. ")") or ""))
    end
  end

  local finalIds = {}
  local seen = {}

  if not replace then
    for _, existingId in ipairs(gSelectedLightIds) do
      if not seen[existingId] then
        seen[existingId] = true
        table.insert(finalIds, existingId)
      end
    end
  end

  for _, newId in ipairs(matchedIds) do
    if not seen[newId] then
      seen[newId] = true
      table.insert(finalIds, newId)
    end
  end

  local csv = Matcher.formatDeviceIdList(finalIds)
  safeUpdateProperty("Selected Lights", csv)
  ApplySelectedLights(csv)

  dbg("Auto-Discover completed: matched " .. #matchedIds .. " load(s); total selected = " .. #gSelectedLightIds)

  if C4 and C4.FireEventByID then
    C4:FireEventByID(EVENT_IDS.DISCOVERY_DONE)
  elseif C4 and C4.FireEvent then
    C4:FireEvent("Holiday Lights Auto-Discovery Completed")
  end

  return matched, finalIds
end

-------------------------------------------------------------------------------
-- Variable Listeners & Two-Way State Feedback
-------------------------------------------------------------------------------
local function unregisterAllListeners()
  if C4 and C4.UnregisterVariableListener then
    for devId in pairs(gWatchedDevices) do
      pcall(function() C4:UnregisterVariableListener(devId, 1000) end) -- LIGHT_STATE
      pcall(function() C4:UnregisterVariableListener(devId, 1001) end) -- LIGHT_LEVEL
    end
  end
  gWatchedDevices = {}
end

local function readLightIsOn(deviceId)
  if C4 and C4.GetDeviceVariable then
    local stateVal = C4:GetDeviceVariable(deviceId, 1000) -- LIGHT_STATE
    if stateVal ~= nil and stateVal ~= "" then
      return (tostring(stateVal) == "1" or tostring(stateVal):lower() == "true")
    end
    local levelVal = C4:GetDeviceVariable(deviceId, 1001) -- LIGHT_LEVEL
    if levelVal ~= nil and levelVal ~= "" then
      return (tonumber(levelVal) or 0) > 0
    end
  end
  return gLightStates[deviceId] == true
end

local function registerListenersForSelectedLights()
  unregisterAllListeners()
  gLightStates = {}

  for _, devId in ipairs(gSelectedLightIds) do
    gLightStates[devId] = readLightIsOn(devId)
    if C4 and C4.RegisterVariableListener then
      pcall(function() C4:RegisterVariableListener(devId, 1000) end) -- LIGHT_STATE
      pcall(function() C4:RegisterVariableListener(devId, 1001) end) -- LIGHT_LEVEL
    end
    gWatchedDevices[devId] = true
  end
end

local function updateSummaryProperty()
  if #gSelectedLightIds == 0 then
    safeUpdateProperty("Matched Lights Summary", "None selected")
    return
  end
  local names = {}
  for _, devId in ipairs(gSelectedLightIds) do
    table.insert(names, getDeviceDisplayName(devId) .. " (" .. tostring(devId) .. ")")
  end
  safeUpdateProperty("Matched Lights Summary", table.concat(names, ", "))
end

local function pushIconState(newState, fireEvents)
  local prevState = gState
  gState = (newState == STATE_ON) and STATE_ON or STATE_OFF

  if C4 and C4.SendToProxy then
    C4:SendToProxy(PROXY_BINDING_ID, "ICON_CHANGED", {
      icon = getIconStateId(gState),
      icon_description = (gState == STATE_ON) and "On" or "Off",
    })
  end

  local activeCount = 0
  for _, devId in ipairs(gSelectedLightIds) do
    if gLightStates[devId] then
      activeCount = activeCount + 1
    end
  end
  local totalCount = #gSelectedLightIds

  local label = (gState == STATE_ON) and "On" or "Off"
  safeUpdateProperty("Current State", string.format("%s (%d/%d lights on)", label, activeCount, totalCount))
  safeSetVariable("HOLIDAY_LIGHTS_ON", gState == STATE_ON and "1" or "0")
  safeSetVariable("ACTIVE_LIGHT_COUNT", activeCount)
  safeSetVariable("TOTAL_LIGHT_COUNT", totalCount)

  if fireEvents and prevState ~= gState then
    dbg("State transitioned: " .. prevState .. " -> " .. gState)
    if C4 and C4.FireEventByID then
      if gState == STATE_ON then
        C4:FireEventByID(EVENT_IDS.TURNED_ON)
      else
        C4:FireEventByID(EVENT_IDS.TURNED_OFF)
      end
      C4:FireEventByID(EVENT_IDS.STATE_CHANGED)
    elseif C4 and C4.FireEvent then
      if gState == STATE_ON then
        C4:FireEvent("Holiday Lights Turned On")
      else
        C4:FireEvent("Holiday Lights Turned Off")
      end
      C4:FireEvent("Holiday Lights State Changed")
    end
  end
end

function EvaluateAggregateState(fireEvents)
  local total = #gSelectedLightIds
  if total == 0 then
    pushIconState(gState, fireEvents)
    return gState
  end

  local onCount = 0
  for _, devId in ipairs(gSelectedLightIds) do
    if gLightStates[devId] then
      onCount = onCount + 1
    end
  end

  local feedbackMode = Properties and Properties["Feedback Mode"] or "Any Light On"
  local isOn
  if feedbackMode == "All Lights On" then
    isOn = (onCount == total)
  else
    isOn = (onCount > 0)
  end

  pushIconState(isOn and STATE_ON or STATE_OFF, fireEvents)
  return gState
end

function ApplySelectedLights(idCsv)
  local ids = Matcher.parseDeviceIdList(idCsv)
  gSelectedLightIds = ids
  registerListenersForSelectedLights()
  updateSummaryProperty()
  EvaluateAggregateState(false)
end

-------------------------------------------------------------------------------
-- Multi-Light Control Actions
-------------------------------------------------------------------------------
local function sendLightCommand(deviceId, targetOn, levelOverride, rampOverride)
  if not C4 or not C4.SendToDevice then
    return
  end

  local cmdMode = Properties and Properties["Control Command Mode"] or "Auto (Ramp Dimmers / Switch Relays)"
  local targetLevel = levelOverride
  if targetLevel == nil then
    targetLevel = targetOn and (tonumber(Properties and Properties["Turn On Level (%)"]) or 100) or 0
  end
  targetLevel = math.max(0, math.min(100, math.floor(targetLevel)))

  local rampMs = rampOverride
  if rampMs == nil then
    rampMs = tonumber(Properties and Properties["Ramp Rate (ms)"]) or 1000
  end
  rampMs = math.max(0, math.min(10000, math.floor(rampMs)))

  if cmdMode == "Simple On/Off" or (levelOverride == nil and rampMs == 0 and (targetLevel == 100 or targetLevel == 0)) then
    if targetLevel > 0 then
      dbg("SendToDevice(" .. deviceId .. ", ON)")
      C4:SendToDevice(deviceId, "ON", {})
    else
      dbg("SendToDevice(" .. deviceId .. ", OFF)")
      C4:SendToDevice(deviceId, "OFF", {})
    end
  else
    dbg("SendToDevice(" .. deviceId .. ", RAMP_TO_LEVEL, LEVEL=" .. targetLevel .. ", TIME=" .. rampMs .. ")")
    C4:SendToDevice(deviceId, "RAMP_TO_LEVEL", {
      LEVEL = targetLevel,
      TIME  = rampMs,
    })
  end
end

function TurnOnHolidayLights(levelOverride, rampOverride)
  dbg("TurnOnHolidayLights (" .. #gSelectedLightIds .. " selected load(s))")
  local targetLevel = levelOverride or (tonumber(Properties and Properties["Turn On Level (%)"]) or 100)
  local isOn = targetLevel > 0

  for _, devId in ipairs(gSelectedLightIds) do
    sendLightCommand(devId, isOn, levelOverride, rampOverride)
    gLightStates[devId] = isOn
  end

  pushIconState(isOn and STATE_ON or STATE_OFF, true)
end

function TurnOffHolidayLights(rampOverride)
  dbg("TurnOffHolidayLights (" .. #gSelectedLightIds .. " selected load(s))")
  for _, devId in ipairs(gSelectedLightIds) do
    sendLightCommand(devId, false, 0, rampOverride)
    gLightStates[devId] = false
  end

  pushIconState(STATE_OFF, true)
end

function ToggleHolidayLights()
  if gState == STATE_ON then
    TurnOffHolidayLights()
  else
    TurnOnHolidayLights()
  end
end

function SyncAllLightStates()
  dbg("Syncing state from " .. #gSelectedLightIds .. " selected lighting load(s)")
  for _, devId in ipairs(gSelectedLightIds) do
    gLightStates[devId] = readLightIsOn(devId)
  end
  EvaluateAggregateState(true)
end

-------------------------------------------------------------------------------
-- Control4 DriverWorks Lifecycle & Callbacks
-------------------------------------------------------------------------------
function OnDriverInit()
  if C4 and C4.AddVariable then
    C4:AddVariable("HOLIDAY_LIGHTS_ON", "0", "BOOL", true, false)
    C4:AddVariable("ACTIVE_LIGHT_COUNT", "0", "NUMBER", true, false)
    C4:AddVariable("TOTAL_LIGHT_COUNT", "0", "NUMBER", true, false)
  end
end

function OnDriverLateInit()
  gInitialized = true
  local existingCsv = Properties and Properties["Selected Lights"] or ""
  ApplySelectedLights(existingCsv)

  local autoDiscover = Properties and Properties["Auto-Discover on Startup"] or "Enabled"
  if autoDiscover == "Enabled" and #gSelectedLightIds == 0 then
    dbg("No lights selected on startup; running initial smart Auto-Discover...")
    RunAutoDiscover(false)
  else
    pushIconState(gState, false)
  end
end

function OnDriverDestroyed()
  unregisterAllListeners()
end

function OnPropertyChanged(strProperty)
  local val = Properties and Properties[strProperty] or ""
  dbg("OnPropertyChanged: " .. tostring(strProperty) .. " = " .. tostring(val))

  if strProperty == "Selected Lights" then
    ApplySelectedLights(val)
  elseif strProperty == "Feedback Mode" then
    EvaluateAggregateState(true)
  elseif strProperty == "Icon Set" then
    pushIconState(gState, false)
  end
end

function OnWatchedVariableChanged(idDevice, idVariable, strValue)
  local devId = tonumber(idDevice)
  if not devId or not gWatchedDevices[devId] then
    return
  end

  local isOn
  if tonumber(idVariable) == 1000 then
    isOn = (tostring(strValue) == "1" or tostring(strValue):lower() == "true")
  elseif tonumber(idVariable) == 1001 then
    isOn = (tonumber(strValue) or 0) > 0
  else
    return
  end

  if gLightStates[devId] ~= isOn then
    dbg("Watched light [" .. devId .. "] changed -> " .. tostring(isOn))
    gLightStates[devId] = isOn
    EvaluateAggregateState(true)
  end
end

-- Experience Button (uibutton) proxy callback when tapped on Navigator / Touchscreen / App
function ReceivedFromProxy(idBinding, strCommand, tParams)
  dbg("ReceivedFromProxy: binding=" .. tostring(idBinding) .. " cmd=" .. tostring(strCommand))
  if idBinding == PROXY_BINDING_ID then
    if strCommand == "SELECT" then
      ToggleHolidayLights()
    elseif strCommand == "ON" then
      TurnOnHolidayLights()
    elseif strCommand == "OFF" then
      TurnOffHolidayLights()
    end
  end
end

-- Composer Pro Programming Commands (used by Schedules, Macros, Custom Buttons) & Actions
function ExecuteCommand(strCommand, tParams)
  tParams = tParams or {}
  dbg("ExecuteCommand: " .. tostring(strCommand))

  if strCommand == "LUA_ACTION" then
    local action = tParams["ACTION"]
    if action == "TURN_ON" then
      TurnOnHolidayLights()
    elseif action == "TURN_OFF" then
      TurnOffHolidayLights()
    elseif action == "TOGGLE" then
      ToggleHolidayLights()
    elseif action == "AUTO_DISCOVER" then
      RunAutoDiscover(false)
    elseif action == "SYNC_STATE" then
      SyncAllLightStates()
    elseif action == "CLEAR_LIGHTS" then
      safeUpdateProperty("Selected Lights", "")
      ApplySelectedLights("")
      pushIconState(STATE_OFF, true)
    end
    return
  end

  -- Scheduled Events & Composer Pro Programming Commands
  if strCommand == "Turn On" then
    TurnOnHolidayLights()
  elseif strCommand == "Turn Off" then
    TurnOffHolidayLights()
  elseif strCommand == "Toggle" then
    ToggleHolidayLights()
  elseif strCommand == "Set State" then
    local stateParam = tostring(tParams["State"] or "On"):lower()
    if stateParam == "on" then
      TurnOnHolidayLights()
    else
      TurnOffHolidayLights()
    end
  elseif strCommand == "Set Level" then
    local level = tonumber(tParams["Level"]) or 100
    local ramp  = tonumber(tParams["Ramp Rate (ms)"]) or 1000
    if level > 0 then
      TurnOnHolidayLights(level, ramp)
    else
      TurnOffHolidayLights(ramp)
    end
  elseif strCommand == "Set Icon Set" then
    local iconSet = tostring(tParams["Icon Set"] or "Christmas Tree")
    if ICON_SET_PREFIX[iconSet] then
      safeUpdateProperty("Icon Set", iconSet)
      pushIconState(gState, false)
    end
  elseif strCommand == "Auto-Discover Holiday Lights" then
    RunAutoDiscover(false)
  end
end
