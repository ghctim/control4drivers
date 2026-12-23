-- Pure Lua helper module for Pura Cloud API (AWS Cognito + Pura REST).
-- No Control4 globals are required, so this module can be unit tested directly with LuaJIT.

local M = {}

M.COGNITO_URL = "https://cognito-idp.us-east-1.amazonaws.com/"
M.COGNITO_USER_POOL_ID = "us-east-1_LaB718hYv"
M.COGNITO_CLIENT_ID = "4iekubat0jb5iljfbaalsiqf9j"
M.COGNITO_TARGET = "AWSCognitoIdentityProviderService.InitiateAuth"
M.COGNITO_CHALLENGE_TARGET = "AWSCognitoIdentityProviderService.RespondToAuthChallenge"
M.PURA_BASE_URL = "https://trypura.io/mobile/api/"
M.DEFAULT_RADIUS = 150

-- Trim leading and trailing whitespace from a string.
function M.trim(s)
  if type(s) ~= "string" then
    return ""
  end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Build Cognito USER_SRP_AUTH InitiateAuth request parts.
function M.build_srp_init_request(email, srp_a_hex)
  local body = {
    AuthFlow = "USER_SRP_AUTH",
    ClientId = M.COGNITO_CLIENT_ID,
    AuthParameters = {
      USERNAME = M.trim(email),
      SRP_A = tostring(srp_a_hex or ""):lower(),
    },
  }
  local headers = {
    ["Content-Type"] = "application/x-amz-json-1.1",
    ["X-Amz-Target"] = M.COGNITO_TARGET,
  }
  return M.COGNITO_URL, headers, body
end

-- Parse Cognito USER_SRP_AUTH InitiateAuth response.
-- Returns challenge_parameters table or nil, err.
function M.parse_srp_init_response(data, response_code)
  if type(data) ~= "table" then
    return nil, "Invalid SRP init response (HTTP " .. tostring(response_code) .. ")"
  end
  if response_code ~= 200 then
    local err_msg = data.message or data.__type or ("HTTP " .. tostring(response_code))
    return nil, err_msg
  end
  if data.ChallengeName ~= "PASSWORD_VERIFIER" then
    return nil, "Unsupported Cognito challenge: " .. tostring(data.ChallengeName)
  end
  if type(data.ChallengeParameters) ~= "table" then
    return nil, "Missing ChallengeParameters in SRP init response"
  end
  return data.ChallengeParameters, nil
end

-- Build Cognito RespondToAuthChallenge request parts for PASSWORD_VERIFIER.
function M.build_srp_challenge_request(challenge_responses)
  local body = {
    ChallengeName = "PASSWORD_VERIFIER",
    ClientId = M.COGNITO_CLIENT_ID,
    ChallengeResponses = challenge_responses,
  }
  local headers = {
    ["Content-Type"] = "application/x-amz-json-1.1",
    ["X-Amz-Target"] = M.COGNITO_CHALLENGE_TARGET,
  }
  return M.COGNITO_URL, headers, body
end

-- Build Cognito USER_PASSWORD_AUTH request parts.
function M.build_login_request(email, password)
  local body = {
    AuthFlow = "USER_PASSWORD_AUTH",
    ClientId = M.COGNITO_CLIENT_ID,
    AuthParameters = {
      USERNAME = M.trim(email),
      PASSWORD = password or "",
    },
  }
  local headers = {
    ["Content-Type"] = "application/x-amz-json-1.1",
    ["X-Amz-Target"] = M.COGNITO_TARGET,
  }
  return M.COGNITO_URL, headers, body
end

-- Build Cognito REFRESH_TOKEN_AUTH request parts.
function M.build_refresh_request(refresh_token)
  local body = {
    AuthFlow = "REFRESH_TOKEN_AUTH",
    ClientId = M.COGNITO_CLIENT_ID,
    AuthParameters = {
      REFRESH_TOKEN = refresh_token or "",
    },
  }
  local headers = {
    ["Content-Type"] = "application/x-amz-json-1.1",
    ["X-Amz-Target"] = M.COGNITO_TARGET,
  }
  return M.COGNITO_URL, headers, body
end

-- Parse a Cognito InitiateAuth JSON table response.
-- Returns tokens table or nil, err.
function M.parse_auth_response(data, response_code)
  if type(data) ~= "table" then
    return nil, "Invalid auth response (HTTP " .. tostring(response_code) .. ")"
  end
  if response_code ~= 200 then
    local err_msg = data.message or data.__type or ("HTTP " .. tostring(response_code))
    return nil, err_msg
  end
  local result = data.AuthenticationResult
  if type(result) ~= "table" or not result.IdToken then
    if data.ChallengeName then
      return nil, "Unsupported Cognito challenge: " .. tostring(data.ChallengeName)
    end
    return nil, "Missing AuthenticationResult.IdToken in Cognito response"
  end
  return {
    id_token = result.IdToken,
    access_token = result.AccessToken,
    refresh_token = result.RefreshToken, -- nil on refresh if Cognito didn't rotate it
    expires_in = tonumber(result.ExpiresIn) or 3600,
  }, nil
end

-- Build standard Pura API headers using the Cognito ID token.
function M.build_api_headers(id_token)
  return {
    ["Authorization"] = "Bearer " .. (id_token or ""),
    ["Content-Type"] = "application/json",
    ["Accept"] = "application/json",
  }
end

-- Build URL for listing account devices.
function M.build_devices_url()
  return M.PURA_BASE_URL .. "v3/accounts/v2/devices"
end

-- Build URL and payload table for setting awayMode on a device.
-- Returns url, payload_table or nil, err.
function M.build_away_mode_request(device, enable, fallback_lat, fallback_lon, fallback_radius)
  if type(device) ~= "table" or not device.device_id or device.device_id == "" then
    return nil, nil, "Invalid device"
  end
  local url = M.PURA_BASE_URL .. "devices/" .. device.device_id .. "/awayMode"
  if not enable then
    return url, { awayMode = false }, nil
  end

  local loc = type(device.location) == "table" and device.location or {}
  local lat = tonumber(loc.latitude) or tonumber(fallback_lat)
  local lon = tonumber(loc.longitude) or tonumber(fallback_lon)
  local radius = tonumber(loc.radius) or tonumber(fallback_radius) or M.DEFAULT_RADIUS

  if not lat or not lon then
    return nil, nil, "Missing latitude/longitude for device '" .. tostring(device.name or device.device_id) ..
      "'. Set Fallback Latitude and Fallback Longitude in driver properties."
  end

  return url, {
    awayMode = true,
    latitude = lat,
    longitude = lon,
    radius = math.floor(radius + 0.5),
  }, nil
end

-- Parse v3/accounts/v2/devices response into a flat array of home diffusers.
-- Excludes car diffusers (modelType == "car").
function M.parse_devices_response(data)
  if type(data) ~= "table" then
    return nil, "Invalid devices response"
  end

  local devices = {}
  for model_type, list in pairs(data) do
    if model_type ~= "car" and type(list) == "table" then
      for _, dev in ipairs(list) do
        if type(dev) == "table" and type(dev.deviceId) == "string" and dev.deviceId ~= "" then
          local away_enabled = false
          if type(dev.awayMode) == "table" and dev.awayMode.enabled == true then
            away_enabled = true
          end
          local loc = nil
          if type(dev.deviceLocation) == "table" then
            loc = {
              latitude = tonumber(dev.deviceLocation.latitude),
              longitude = tonumber(dev.deviceLocation.longitude),
              radius = tonumber(dev.deviceLocation.radius),
            }
          end
          local name = dev.displayName or dev.name or dev.roomName or dev.deviceId
          table.insert(devices, {
            device_id = dev.deviceId,
            name = tostring(name),
            model_type = tostring(model_type),
            away_enabled = away_enabled,
            location = loc,
          })
        end
      end
    end
  end

  table.sort(devices, function(a, b)
    return a.name:lower() < b.name:lower()
  end)

  return devices, nil
end

-- Filter parsed devices by comma-separated Target Devices property (name or device_id).
-- When target_filter is blank, all home diffusers are returned.
function M.filter_devices(devices, target_filter)
  if type(devices) ~= "table" then
    return {}
  end
  local trimmed = M.trim(target_filter)
  if trimmed == "" then
    return devices
  end

  local wanted = {}
  for token in trimmed:gmatch("[^,]+") do
    local key = M.trim(token):lower()
    if key ~= "" then
      wanted[key] = true
    end
  end

  local matched = {}
  for _, dev in ipairs(devices) do
    local id_key = tostring(dev.device_id or ""):lower()
    local name_key = tostring(dev.name or ""):lower()
    if wanted[id_key] or wanted[name_key] then
      table.insert(matched, dev)
    end
  end
  return matched
end

-- Summarize away mode state across a list of target devices.
-- Returns enabled_count, total_count, all_enabled.
function M.summarize_away_state(devices)
  local total = #devices
  local enabled = 0
  for _, dev in ipairs(devices) do
    if dev.away_enabled then
      enabled = enabled + 1
    end
  end
  return enabled, total, (total > 0 and enabled == total)
end

return M
