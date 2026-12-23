-- Unit tests for pura_client.lua (run with: luajit tests/test_pura_client.lua)

package.path = "./src/?.lua;" .. package.path
local PuraClient = require("pura_client")

local passed = 0
local failed = 0

local function assert_eq(actual, expected, msg)
  if actual ~= expected then
    failed = failed + 1
    print("FAIL: " .. msg .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
  else
    passed = passed + 1
  end
end

local function assert_true(cond, msg)
  if not cond then
    failed = failed + 1
    print("FAIL: " .. msg)
  else
    passed = passed + 1
  end
end

-- 1. Login request builder
do
  local url, headers, body = PuraClient.build_login_request("  user@example.com  ", "secret")
  assert_eq(url, PuraClient.COGNITO_URL, "login URL")
  assert_eq(headers["X-Amz-Target"], "AWSCognitoIdentityProviderService.InitiateAuth", "login target header")
  assert_eq(body.AuthFlow, "USER_PASSWORD_AUTH", "login auth flow")
  assert_eq(body.AuthParameters.USERNAME, "user@example.com", "login email trimmed")
  assert_eq(body.AuthParameters.PASSWORD, "secret", "login password")
end

-- 2. Refresh request builder
do
  local _, _, body = PuraClient.build_refresh_request("rt-123")
  assert_eq(body.AuthFlow, "REFRESH_TOKEN_AUTH", "refresh auth flow")
  assert_eq(body.AuthParameters.REFRESH_TOKEN, "rt-123", "refresh token")
end

-- 3. Auth response parsing (success & error)
do
  local tokens, err = PuraClient.parse_auth_response({
    AuthenticationResult = {
      IdToken = "id-abc",
      AccessToken = "acc-abc",
      RefreshToken = "ref-abc",
      ExpiresIn = 3600,
    },
  }, 200)
  assert_eq(err, nil, "valid auth has no error")
  assert_eq(tokens.id_token, "id-abc", "parsed id_token")
  assert_eq(tokens.refresh_token, "ref-abc", "parsed refresh_token")
  assert_eq(tokens.expires_in, 3600, "parsed expires_in")

  local bad_tokens, bad_err = PuraClient.parse_auth_response({
    __type = "NotAuthorizedException",
    message = "Incorrect username or password.",
  }, 400)
  assert_eq(bad_tokens, nil, "failed auth returns nil tokens")
  assert_eq(bad_err, "Incorrect username or password.", "failed auth returns message")
end

-- 4. Devices parsing excludes car devices
do
  local devices, err = PuraClient.parse_devices_response({
    wall = {
      {
        deviceId = "AA11BB22CC33",
        displayName = "Living Room",
        awayMode = { enabled = true },
        deviceLocation = { latitude = 40.7, longitude = -74.0, radius = 200 },
      },
    },
    mini = {
      {
        deviceId = "DD44EE55FF66",
        name = "Guest Bath",
        awayMode = { enabled = false },
      },
    },
    car = {
      {
        deviceId = "112233445566",
        displayName = "My Car",
      },
    },
  })
  assert_eq(err, nil, "devices parse no error")
  assert_eq(#devices, 2, "car device excluded")
  assert_eq(devices[1].name, "Guest Bath", "sorted by name (1)")
  assert_eq(devices[2].name, "Living Room", "sorted by name (2)")
  assert_eq(devices[2].away_enabled, true, "Living Room away_enabled=true")
  assert_eq(devices[1].away_enabled, false, "Guest Bath away_enabled=false")
end

-- 5. Target device filtering
do
  local devices = {
    { device_id = "id1", name = "Living Room" },
    { device_id = "id2", name = "Kitchen" },
    { device_id = "id3", name = "Bedroom" },
  }
  assert_eq(#PuraClient.filter_devices(devices, ""), 3, "blank filter returns all")
  local by_name = PuraClient.filter_devices(devices, " kitchen , bedroom ")
  assert_eq(#by_name, 2, "filter by names")
  local by_id = PuraClient.filter_devices(devices, "ID1")
  assert_eq(#by_id, 1, "filter by device_id case-insensitive")
  assert_eq(by_id[1].name, "Living Room", "matched Living Room by ID")
end

-- 6. Away mode payload builder (enable with device loc, fallback, missing loc, disable)
do
  local dev_with_loc = {
    device_id = "AA11",
    name = "Living Room",
    location = { latitude = 38.2, longitude = -85.7, radius = 250 },
  }
  local url, payload, err = PuraClient.build_away_mode_request(dev_with_loc, true, "40.0", "-74.0", "150")
  assert_eq(err, nil, "enable with device location ok")
  assert_eq(url, PuraClient.PURA_BASE_URL .. "devices/AA11/awayMode", "awayMode URL")
  assert_eq(payload.awayMode, true, "awayMode true")
  assert_eq(payload.latitude, 38.2, "prefers device latitude")
  assert_eq(payload.radius, 250, "prefers device radius")

  local dev_no_loc = { device_id = "BB22", name = "Office" }
  local _, fb_payload, fb_err = PuraClient.build_away_mode_request(dev_no_loc, true, "40.5", "-73.9", "175")
  assert_eq(fb_err, nil, "enable with fallback location ok")
  assert_eq(fb_payload.latitude, 40.5, "uses fallback latitude")
  assert_eq(fb_payload.longitude, -73.9, "uses fallback longitude")
  assert_eq(fb_payload.radius, 175, "uses fallback radius")

  local _, missing_payload, missing_err = PuraClient.build_away_mode_request(dev_no_loc, true, "", "", "150")
  assert_eq(missing_payload, nil, "missing lat/lon returns error")
  assert_true(missing_err ~= nil, "missing lat/lon error message present")

  local _, off_payload, off_err = PuraClient.build_away_mode_request(dev_no_loc, false)
  assert_eq(off_err, nil, "disable ok without lat/lon")
  assert_eq(off_payload.awayMode, false, "disable payload awayMode=false")
end

-- 7. State summary
do
  local e, t, all = PuraClient.summarize_away_state({
    { away_enabled = true },
    { away_enabled = true },
  })
  assert_eq(e, 2, "all enabled count")
  assert_eq(t, 2, "all total count")
  assert_eq(all, true, "all_enabled true")

  local e2, t2, all2 = PuraClient.summarize_away_state({
    { away_enabled = true },
    { away_enabled = false },
  })
  assert_eq(e2, 1, "partial enabled count")
  assert_eq(t2, 2, "partial total count")
  assert_eq(all2, false, "all_enabled false for partial")
end

print(string.format("Tests finished: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
