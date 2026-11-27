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
