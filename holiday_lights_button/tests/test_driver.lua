-- tests/test_driver.lua
-- Unit & integration test suite for Holiday Lights Experience Button driver

package.path = "/Users/msgreenf/.gemini/antigravity/scratch/control4drivers/holiday_lights_button/src/?.lua;" .. package.path

local Matcher = require("holiday_matcher")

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
-- 1. Smart Auto-Discover Pattern Matcher Tests
-------------------------------------------------------------------------------
local positiveCases = {
  "Living Room Tree",
  "Christmas Tree",
  "Xmas Tree Plug",
  "X-Mas Lights",
  "Front Yard Holiday Lights",
  "Porch Wreath",
  "Fireplace Mantel Garland",
  "Roofline Icicles",
  "Window Candles",
  "Hanukkah Menorah",
  "Chanukah Window Lights",
  "Outdoor Halloween Pumpkins",
  "Patio String Lights",
  "Tree_Outlet",
  "Santa's Sleigh Inflatable",
  "Reindeer Lawn Decor",
  "Front Fascia Lights",
  "Family Room Twinkle",
  "XmasLights",
  "TreePlug",
  "Diwali Diya Lamps",
}

for _, name in ipairs(positiveCases) do
  local ok, reason = Matcher.matchDeviceName(name, "", "")
  assertTrue(ok, "Should match holiday load: '" .. name .. "' (reason=" .. tostring(reason) .. ")")
end

local negativeCases = {
  "Street Lamp",
  "Pantry Light",
  "Treehouse Flood",
  "Tree House Switch",
  "Kitchen Island",
  "Master Bedroom Sconces",
  "Peachtree Hallway",
  "Garage Overhead",
  "Dining Chandelier",
  "Patio Fan",
}

for _, name in ipairs(negativeCases) do
  local ok, reason = Matcher.matchDeviceName(name, "", "")
  assertFalse(ok, "Should NOT match non-holiday load: '" .. name .. "' (reason=" .. tostring(reason) .. ")")
end

-- Custom & Exclude keywords
do
  local ok1 = Matcher.matchDeviceName("Backyard Gazebo Outlet", "Gazebo, Pergola", "")
  assertTrue(ok1, "Custom keyword 'Gazebo' matches")

  local ok2, reason2 = Matcher.matchDeviceName("Porch Christmas Tree", "", "Porch")
  assertFalse(ok2, "Exclude keyword 'Porch' overrides match")
  assertEq(reason2, "excluded:porch", "Exclude reason recorded")
end

-- CSV ID list parsing & formatting
do
  local ids = Matcher.parseDeviceIdList("101, 202, 101, 303")
  assertEq(#ids, 3, "Deduplicated ID count")
  assertEq(Matcher.formatDeviceIdList(ids), "101,202,303", "Formatted CSV ID list")
end

-------------------------------------------------------------------------------
-- 2. Driver Integration Tests with Mocked Control4 C4 Runtime
-------------------------------------------------------------------------------
local mockDevices = {
  [101] = { deviceName = "Living Room Christmas Tree", state = "0", level = "0" },
  [102] = { deviceName = "Front Porch Holiday Lights", state = "0", level = "0" },
  [103] = { deviceName = "Kitchen Pantry Light",       state = "0", level = "0" },
  [104] = { deviceName = "Mantel Garland Plug",        state = "0", level = "0" },
  [105] = { deviceName = "Street Lamp",                state = "0", level = "0" },
}

local sentToDevice = {}
local sentToProxy  = {}
local firedEvents  = {}
local variables    = {}
local listeners    = {}

Properties = {
  ["Icon Set"] = "Christmas Tree",
  ["Selected Lights"] = "",
  ["Auto-Discover on Startup"] = "Enabled",
  ["Auto-Discover Mode"] = "Merge with Existing",
  ["Custom Keywords (Comma Separated)"] = "",
  ["Exclude Keywords (Comma Separated)"] = "",
  ["Control Command Mode"] = "Auto (Ramp Dimmers / Switch Relays)",
  ["Turn On Level (%)"] = "100",
  ["Ramp Rate (ms)"] = "1000",
  ["Feedback Mode"] = "Any Light On",
  ["Current State"] = "Off (0/0 lights on)",
  ["Matched Lights Summary"] = "None selected",
  ["Debug Mode"] = "Off",
}

C4 = {
  GetDeviceID = function() return 999 end,
  GetDevices = function(_, filter)
    local out = {}
    if type(filter) == "table" and filter.DriverFileName == "light_v2.c4i" then
      for id, d in pairs(mockDevices) do
        out[id] = { deviceName = d.deviceName }
      end
    end
    return out
  end,
  DeviceGetName = function(_, id)
    return mockDevices[id] and mockDevices[id].deviceName or ""
  end,
  GetDeviceVariable = function(_, id, varId)
    local d = mockDevices[id]
    if not d then return nil end
    return (varId == 1000) and d.state or d.level
  end,
  RegisterVariableListener = function(_, id, varId)
    listeners[id .. ":" .. varId] = true
  end,
  UnregisterVariableListener = function(_, id, varId)
    listeners[id .. ":" .. varId] = nil
  end,
  UpdateProperty = function(_, name, val)
    Properties[name] = tostring(val)
  end,
  AddVariable = function(_, name, val)
    variables[name] = tostring(val)
  end,
  SetVariable = function(_, name, val)
    variables[name] = tostring(val)
  end,
  SendToProxy = function(_, bindingId, cmd, params)
    table.insert(sentToProxy, { bindingId = bindingId, cmd = cmd, params = params })
  end,
  SendToDevice = function(_, devId, cmd, params)
    table.insert(sentToDevice, { devId = devId, cmd = cmd, params = params })
  end,
  FireEventByID = function(_, eventId)
    table.insert(firedEvents, eventId)
  end,
}

-- Load driver.lua
dofile("/Users/msgreenf/.gemini/antigravity/scratch/control4drivers/holiday_lights_button/src/driver.lua")

-- Startup lifecycle triggers Auto-Discover (should select 101, 102, 104 — NOT 103, 105)
OnDriverInit()
OnDriverLateInit()

assertEq(Properties["Selected Lights"], "101,102,104", "Auto-Discover populated Selected Lights")
assertEq(variables["TOTAL_LIGHT_COUNT"], "3", "TOTAL_LIGHT_COUNT variable set to 3")
assertEq(variables["HOLIDAY_LIGHTS_ON"], "0", "HOLIDAY_LIGHTS_ON starts off")
assertEq(firedEvents[#firedEvents], 4, "Fired Auto-Discovery Completed event (ID 4)")
assertTrue(listeners["101:1000"] and listeners["102:1000"] and listeners["104:1000"], "Registered listeners for all 3 lights")

-- Tap Experience Button on Navigator -> Turns all 3 lights ON
sentToDevice = {}
sentToProxy  = {}
firedEvents  = {}
ReceivedFromProxy(5001, "SELECT", {})

assertEq(#sentToDevice, 3, "Sent command to all 3 holiday lights")
assertEq(sentToDevice[1].cmd, "RAMP_TO_LEVEL", "Auto mode sends RAMP_TO_LEVEL when ramp > 0")
assertEq(sentToDevice[1].params.LEVEL, 100, "Ramp level is 100")
assertEq(sentToProxy[#sentToProxy].cmd, "ICON_CHANGED", "Updated UI button icon")
assertEq(sentToProxy[#sentToProxy].params.icon, "tree_on", "Icon state set to 'tree_on'")
assertEq(firedEvents[1], 1, "Fired Holiday Lights Turned On (ID 1)")
assertEq(firedEvents[2], 3, "Fired Holiday Lights State Changed (ID 3)")
assertEq(variables["HOLIDAY_LIGHTS_ON"], "1", "HOLIDAY_LIGHTS_ON is 1")
assertEq(variables["ACTIVE_LIGHT_COUNT"], "3", "ACTIVE_LIGHT_COUNT is 3")

-- Tap Experience Button again -> Turns all 3 lights OFF
sentToDevice = {}
firedEvents  = {}
ReceivedFromProxy(5001, "SELECT", {})

assertEq(#sentToDevice, 3, "Sent off command to all 3 lights")
assertEq(sentToDevice[1].params.LEVEL, 0, "Ramp level is 0 for off")
assertEq(sentToProxy[#sentToProxy].params.icon, "tree_off", "Icon state set to 'tree_off'")
assertEq(firedEvents[1], 2, "Fired Holiday Lights Turned Off (ID 2)")
assertEq(firedEvents[2], 3, "Fired Holiday Lights State Changed (ID 3)")

-- Scheduled Event Command: Turn On via Simple On/Off mode
Properties["Control Command Mode"] = "Simple On/Off"
sentToDevice = {}
firedEvents  = {}
ExecuteCommand("Turn On", {})
assertEq(sentToDevice[1].cmd, "ON", "Simple On/Off mode sends ON")
assertEq(gState, "on", "State is on after Schedule Turn On")

-- Scheduled Event Command: Set Level 50%
Properties["Control Command Mode"] = "Auto (Ramp Dimmers / Switch Relays)"
sentToDevice = {}
ExecuteCommand("Set Level", { Level = 50, ["Ramp Rate (ms)"] = 2500 })
assertEq(sentToDevice[1].cmd, "RAMP_TO_LEVEL", "Set Level sends RAMP_TO_LEVEL")
assertEq(sentToDevice[1].params.LEVEL, 50, "Set Level targets 50%")
assertEq(sentToDevice[1].params.TIME, 2500, "Set Level uses 2500ms ramp")

-- Scheduled Event Command: Set State Off
sentToDevice = {}
ExecuteCommand("Set State", { State = "Off" })
assertEq(gState, "off", "Set State Off updates state to off")

-- Two-way feedback: external turn-on of light 101 in 'Any Light On' mode
firedEvents = {}
OnWatchedVariableChanged(101, 1000, "1")
assertEq(gState, "on", "Any Light On: single light on switches button to 'on'")
assertEq(firedEvents[1], 1, "External light on fires Turned On event")

-- Switch Feedback Mode to 'All Lights On' -> since only 1/3 lights are on, button becomes 'off'
Properties["Feedback Mode"] = "All Lights On"
firedEvents = {}
OnPropertyChanged("Feedback Mode")
assertEq(gState, "off", "All Lights On: 1/3 lights on switches button to 'off'")

-- Turn on remaining 2 lights externally -> now 3/3 are on -> button becomes 'on'
OnWatchedVariableChanged(102, 1000, "1")
assertEq(gState, "off", "All Lights On: 2/3 lights on still 'off'")
OnWatchedVariableChanged(104, 1000, "1")
assertEq(gState, "on", "All Lights On: 3/3 lights on switches button to 'on'")

-- Icon Set property switching: Holiday Wreath & Chanukah Menorah (currently gState == "on")
Properties["Icon Set"] = "Holiday Wreath"
OnPropertyChanged("Icon Set")
assertEq(sentToProxy[#sentToProxy].params.icon, "wreath_on", "Wreath icon set updates live to 'wreath_on'")

ExecuteCommand("Turn Off", {})
assertEq(sentToProxy[#sentToProxy].params.icon, "wreath_off", "Wreath icon set updates to 'wreath_off'")

ExecuteCommand("Set Icon Set", { ["Icon Set"] = "Chanukah Menorah" })
assertEq(Properties["Icon Set"], "Chanukah Menorah", "Set Icon Set command updates property")
assertEq(sentToProxy[#sentToProxy].params.icon, "menorah_off", "Menorah icon set updates live to 'menorah_off'")

ExecuteCommand("Turn On", {})
assertEq(sentToProxy[#sentToProxy].params.icon, "menorah_on", "Menorah icon set updates to 'menorah_on'")

ExecuteCommand("Set Icon Set", { ["Icon Set"] = "Snowman" })
assertEq(sentToProxy[#sentToProxy].params.icon, "snowman_on", "Snowman icon set updates live to 'snowman_on'")

ExecuteCommand("Turn Off", {})
assertEq(sentToProxy[#sentToProxy].params.icon, "snowman_off", "Snowman icon set updates to 'snowman_off'")

Properties["Icon Set"] = "House with Lights"
OnPropertyChanged("Icon Set")
assertEq(sentToProxy[#sentToProxy].params.icon, "house_off", "House with Lights icon set updates live to 'house_off'")

ExecuteCommand("Turn On", {})
assertEq(sentToProxy[#sentToProxy].params.icon, "house_on", "House with Lights icon set updates to 'house_on'")

-- Action: CLEAR_LIGHTS
ExecuteCommand("LUA_ACTION", { ACTION = "CLEAR_LIGHTS" })
assertEq(Properties["Selected Lights"], "", "CLEAR_LIGHTS empties Selected Lights")
assertEq(gState, "off", "CLEAR_LIGHTS sets state to off")

print(string.format("Test summary: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
