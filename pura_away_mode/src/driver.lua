-- Pura Away Mode Control4 Driver
-- Copyright 2026 Greenfield Solutions. MIT License.
-- Based on the API documented by https://github.com/natekspencer/ha-pura & pypura.

local PuraClient = require("pura_client")
local CognitoSRP = require("cognito_srp")

local DRIVER_VERSION = "1.1.1 (20261223)"
local VAR_AWAY_ACTIVE = "AWAY_MODE_ACTIVE"
local VAR_DEVICE_COUNT = "DEVICE_COUNT"
local VAR_LAST_STATUS = "LAST_STATUS"

local EVENT_AWAY_ENABLED = 1
local EVENT_AWAY_DISABLED = 2
local EVENT_API_ERROR = 3

local g_debug = false
local g_pending = {}
local g_devices = {}
local g_away_active = false
local g_auth_in_flight = false
local g_auth_waiters = {}
local ensure_password_login

-- Simple debug printer controlled by Debug Mode property.
local function dbg(msg)
  if g_debug then
    print("[Pura Away Mode] " .. tostring(msg))
  end
end

-- Safe JSON encode/decode using Control4's built-in helpers.
local function json_encode(tbl)
  return C4:JsonEncode(tbl)
end

local function json_decode(str)
  if type(str) ~= "string" or str == "" then
    return nil
  end
  local ok, result = pcall(function()
    return C4:JsonDecode(str)
  end)
  if ok then
    return result
  end
  return nil
end

-- Read a property value safely.
local function get_prop(name)
  return Properties and Properties[name] or ""
end

-- Update read-only Status property and LAST_STATUS variable.
local function set_status(msg)
  local text = tostring(msg or "")
  dbg("Status: " .. text)
  pcall(function()
    C4:UpdateProperty("Status", text)
  end)
  pcall(function()
    C4:SetVariable(VAR_LAST_STATUS, text)
  end)
end

-- Ensure PersistData table exists and return token store.
local function get_token_store()
  PersistData = PersistData or {}
  PersistData.pura_tokens = PersistData.pura_tokens or {}
  return PersistData.pura_tokens
end

local function clear_tokens()
  local store = get_token_store()
  store.id_token = nil
  store.access_token = nil
  store.refresh_token = nil
  store.expires_at = nil
  dbg("Cleared stored tokens")
end

local function save_tokens(tokens)
  local store = get_token_store()
  if tokens.id_token then
    store.id_token = tokens.id_token
  end
  if tokens.access_token then
    store.access_token = tokens.access_token
  end
  if tokens.refresh_token then
    store.refresh_token = tokens.refresh_token
  end
  local now = os.time()
  store.expires_at = now + (tonumber(tokens.expires_in) or 3600) - 60
  dbg("Saved tokens (expires_at=" .. tostring(store.expires_at) .. ")")
end

local function has_valid_id_token()
  local store = get_token_store()
  return store.id_token ~= nil and store.id_token ~= "" and (store.expires_at or 0) > os.time()
end

-- Register driver variables safely.
local function init_variables()
  pcall(function()
    C4:AddVariable(VAR_AWAY_ACTIVE, "false", "BOOL")
  end)
  pcall(function()
    C4:AddVariable(VAR_DEVICE_COUNT, "0", "NUMBER")
  end)
  pcall(function()
    C4:AddVariable(VAR_LAST_STATUS, "Initializing", "STRING")
  end)
end

local function update_away_variables(target_devices, fire_event)
  local enabled, total, all_on = PuraClient.summarize_away_state(target_devices)
  local prev = g_away_active
  g_away_active = all_on

  pcall(function()
    C4:SetVariable(VAR_DEVICE_COUNT, tostring(total))
    C4:SetVariable(VAR_AWAY_ACTIVE, all_on and "true" or "false")
  end)

  if total == 0 then
    set_status("No matching home diffusers found")
  elseif all_on then
    set_status(string.format("Away Mode ON (%d/%d devices)", enabled, total))
  elseif enabled > 0 then
    set_status(string.format("Away Mode PARTIAL (%d/%d devices)", enabled, total))
  else
    set_status(string.format("Away Mode OFF (0/%d devices)", total))
  end

  if fire_event and prev ~= all_on then
    if all_on then
      C4:FireEventByID(EVENT_AWAY_ENABLED)
    else
      C4:FireEventByID(EVENT_AWAY_DISABLED)
    end
  end
end

local function report_error(msg)
  set_status("Error: " .. tostring(msg))
  pcall(function()
    C4:FireEventByID(EVENT_API_ERROR)
  end)
end

-- Track async HTTP calls by ticketId.
local function queue_post(url, headers, body_tbl, callback)
  local payload = type(body_tbl) == "table" and json_encode(body_tbl) or (body_tbl or "")
  dbg("POST " .. url)
  local ticket = C4:urlPost(url, payload, headers)
  if ticket then
    g_pending[ticket] = callback
  else
    callback(0, nil, "Failed to queue POST request")
  end
end

local function queue_get(url, headers, callback)
  dbg("GET " .. url)
  local ticket = C4:urlGet(url, headers)
  if ticket then
    g_pending[ticket] = callback
  else
    callback(0, nil, "Failed to queue GET request")
  end
end

-- Flush any callers waiting on authentication.
local function finish_auth(ok, err)
  g_auth_in_flight = false
  local waiters = g_auth_waiters
  g_auth_waiters = {}
  for _, cb in ipairs(waiters) do
    cb(ok, err)
  end
end

-- Authenticate via Cognito REFRESH_TOKEN_AUTH or USER_PASSWORD_AUTH.
local function ensure_auth(force_password, callback)
  if not force_password and has_valid_id_token() then
    callback(true, nil)
    return
  end

  table.insert(g_auth_waiters, callback)
  if g_auth_in_flight then
    return
  end
  g_auth_in_flight = true

  local store = get_token_store()
  if not force_password and store.refresh_token and store.refresh_token ~= "" then
    dbg("Refreshing Cognito token...")
    local url, headers, body = PuraClient.build_refresh_request(store.refresh_token)
    queue_post(url, headers, body, function(code, raw, err)
      if err then
        dbg("Refresh network error, falling back to password login: " .. tostring(err))
        ensure_password_login()
        return
      end
      local tokens, perr = PuraClient.parse_auth_response(json_decode(raw), code)
      if tokens then
        save_tokens(tokens)
        finish_auth(true, nil)
      else
        dbg("Refresh rejected (" .. tostring(perr) .. "), falling back to password login")
        store.refresh_token = nil
        ensure_password_login()
      end
    end)
    return
  end

  ensure_password_login()
end

ensure_password_login = function()
  local email = PuraClient.trim(get_prop("Email"))
  local password = get_prop("Password")
  if email == "" or password == "" then
    finish_auth(false, "Email and Password properties are required")
    return
  end

  dbg("Starting Cognito USER_SRP_AUTH login...")
  local ok_sess, session = pcall(
    CognitoSRP.new_session,
    email,
    password,
    PuraClient.COGNITO_USER_POOL_ID,
    PuraClient.COGNITO_CLIENT_ID
  )
  if not ok_sess then
    finish_auth(false, "SRP init failed: " .. tostring(session))
    return
  end

  local init_url, init_headers, init_body = PuraClient.build_srp_init_request(email, session.large_a_hex)
  queue_post(init_url, init_headers, init_body, function(code, raw, err)
    if err then
      finish_auth(false, "Cognito SRP init failed: " .. tostring(err))
      return
    end
    local params, perr = PuraClient.parse_srp_init_response(json_decode(raw), code)
    if not params then
      finish_auth(false, perr or "SRP challenge failed")
      return
    end

    dbg("Computing PASSWORD_VERIFIER challenge response...")
    local ok_ch, responses, cerr = pcall(CognitoSRP.process_challenge, session, params)
    if not ok_ch then
      finish_auth(false, "SRP challenge math failed: " .. tostring(responses))
      return
    end
    if not responses then
      finish_auth(false, cerr or "SRP challenge failed")
      return
    end

    local ch_url, ch_headers, ch_body = PuraClient.build_srp_challenge_request(responses)
    queue_post(ch_url, ch_headers, ch_body, function(ccode, craw, ch_err)
      if ch_err then
        finish_auth(false, "Cognito SRP verify failed: " .. tostring(ch_err))
        return
      end
      local tokens, terr = PuraClient.parse_auth_response(json_decode(craw), ccode)
      if tokens then
        save_tokens(tokens)
        finish_auth(true, nil)
      else
        finish_auth(false, terr or "Login failed")
      end
    end)
  end)
end

-- Helper to run an authenticated API call with one automatic 401 retry.
local function api_request(method, url, body_tbl, callback, retried)
  ensure_auth(false, function(ok, err)
    if not ok then
      callback(0, nil, err)
      return
    end
    local headers = PuraClient.build_api_headers(get_token_store().id_token)
    local function handle_response(code, raw, net_err)
      local is_401 = (code == 401) or (type(net_err) == "string" and net_err:match("returned error:%s*401") ~= nil)
      if is_401 and not retried then
        dbg("Got 401 from Pura API; clearing ID token and retrying once...")
        get_token_store().expires_at = 0
        api_request(method, url, body_tbl, callback, true)
        return
      end
      if net_err then
        callback(code, nil, net_err)
        return
      end
      callback(code, raw, nil)
    end
    if method == "GET" then
      queue_get(url, headers, handle_response)
    else
      queue_post(url, headers, body_tbl, handle_response)
    end
  end)
end

-- Refresh list of home diffusers from Pura Cloud.
local function refresh_devices(on_done)
  local url = PuraClient.build_devices_url()
  api_request("GET", url, nil, function(code, raw, err)
    if err then
      report_error(err)
      if on_done then on_done(false, err) end
      return
    end
    if code ~= 200 then
      local msg = "Device refresh failed (HTTP " .. tostring(code) .. ")"
      report_error(msg)
      if on_done then on_done(false, msg) end
      return
    end
    local devices, perr = PuraClient.parse_devices_response(json_decode(raw))
    if not devices then
      report_error(perr)
      if on_done then on_done(false, perr) end
      return
    end
    g_devices = devices
    local targets = PuraClient.filter_devices(g_devices, get_prop("Target Devices"))
    update_away_variables(targets, false)
    if on_done then on_done(true, nil) end
  end)
end

-- Set awayMode on all target home diffusers.
local function set_away_mode(enable)
  local function apply()
    local targets = PuraClient.filter_devices(g_devices, get_prop("Target Devices"))
    if #targets == 0 then
      report_error("No matching home diffusers found")
      return
    end

    local fb_lat = get_prop("Fallback Latitude")
    local fb_lon = get_prop("Fallback Longitude")
    local fb_rad = get_prop("Fallback Radius (m)")

    local remaining = #targets
    local successes = 0
    local first_err = nil

    for _, dev in ipairs(targets) do
      local url, payload, berr = PuraClient.build_away_mode_request(dev, enable, fb_lat, fb_lon, fb_rad)
      if not url then
        first_err = first_err or berr
        remaining = remaining - 1
        if remaining == 0 then
          report_error(first_err)
        end
      else
        api_request("POST", url, payload, function(code, raw, err)
          remaining = remaining - 1
          if err then
            first_err = first_err or err
          elseif code < 200 or code >= 300 then
            first_err = first_err or ("HTTP " .. tostring(code) .. " on " .. dev.name)
          else
            local parsed = json_decode(raw)
            if type(parsed) == "table" and parsed.success == false then
              first_err = first_err or ("API returned success=false for " .. dev.name)
            else
              dev.away_enabled = enable
              successes = successes + 1
            end
          end

          if remaining == 0 then
            update_away_variables(targets, successes > 0)
            if first_err then
              report_error(first_err)
            else
              dbg(string.format("Set awayMode=%s succeeded on %d/%d devices", tostring(enable), successes, #targets))
            end
          end
        end)
      end
    end
  end

  if #g_devices == 0 then
    dbg("No cached devices; refreshing before setting away mode...")
    refresh_devices(function(ok)
      if ok then
        apply()
      end
    end)
  else
    apply()
  end
end

-- Control4 Lifecycle Hooks
function OnDriverInit()
  init_variables()
  g_debug = (get_prop("Debug Mode") == "Print")
  pcall(function()
    C4:UpdateProperty("Driver Version", DRIVER_VERSION)
  end)
  set_status("Initialized")
end

function OnDriverLateInit()
  local email = PuraClient.trim(get_prop("Email"))
  local password = get_prop("Password")
  if email ~= "" and password ~= "" then
    refresh_devices()
  else
    set_status("Enter Email and Password in Properties")
  end
end

function OnPropertyChanged(strProperty)
  local value = get_prop(strProperty)
  if strProperty == "Debug Mode" then
    g_debug = (value == "Print")
  elseif strProperty == "Email" or strProperty == "Password" then
    clear_tokens()
    g_devices = {}
    if PuraClient.trim(get_prop("Email")) ~= "" and get_prop("Password") ~= "" then
      set_status("Credentials updated — click Test Login or Refresh Devices")
    else
      set_status("Not Configured")
    end
  elseif strProperty == "Target Devices" then
    local targets = PuraClient.filter_devices(g_devices, value)
    update_away_variables(targets, false)
  end
end

function ReceivedAsync(ticketId, strData, responseCode, tHeaders, strError)
  local cb = g_pending[ticketId]
  if not cb then
    return
  end
  g_pending[ticketId] = nil
  if strError and strError ~= "" then
    dbg("Async error (ticket " .. tostring(ticketId) .. "): " .. tostring(strError))
    cb(tonumber(responseCode) or 0, strData, strError)
    return
  end
  dbg("Async response (ticket " .. tostring(ticketId) .. ", HTTP " .. tostring(responseCode) .. ")")
  cb(tonumber(responseCode) or 0, strData, nil)
end

function ExecuteCommand(strCommand, tParams)
  dbg("ExecuteCommand: " .. tostring(strCommand))
  if strCommand == "ENABLE_AWAY_MODE" or strCommand == "Enable Away Mode" then
    set_away_mode(true)
  elseif strCommand == "DISABLE_AWAY_MODE" or strCommand == "Disable Away Mode" then
    set_away_mode(false)
  elseif strCommand == "Toggle Away Mode" then
    set_away_mode(not g_away_active)
  elseif strCommand == "REFRESH_DEVICES" or strCommand == "Refresh Devices" then
    refresh_devices()
  elseif strCommand == "TEST_LOGIN" then
    ensure_auth(true, function(ok, err)
      if ok then
        set_status("Login successful")
        refresh_devices()
      else
        report_error(err or "Login failed")
      end
    end)
  elseif strCommand == "CLEAR_TOKENS" then
    clear_tokens()
    set_status("Stored tokens cleared")
  elseif strCommand == "LUA_ACTION" and type(tParams) == "table" and tParams.ACTION then
    ExecuteCommand(tParams.ACTION, tParams)
  end
end
