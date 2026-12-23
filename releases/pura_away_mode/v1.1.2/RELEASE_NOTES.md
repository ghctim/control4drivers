# Release Notes

## v1.1.2 — Pura P Composer Device Icon (2026-12-23)

### Highlights
- Added custom Pura-styled **P** Composer Pro device icons (`www/icons/device_sm.png` 16×16 and `www/icons/device_lg.png` 32×32) referenced via `image_source="c4z"` in `driver.xml`.

### Dealer / Upgrade Notes
- **Driver Package:** `pura_away_mode.c4z`
- **Version:** `20261223` (`v1.1.2`)

---

## v1.1.1 — Fix Authorization Bearer Header & 401 Retry (2026-12-23)

### Fixes
- Added required `Bearer ` prefix to the `Authorization` header sent to `trypura.io/mobile/api/` (fixes HTTP 401 on device discovery and Away Mode calls after successful Cognito login).
- Updated 401 retry detection in `driver.lua` to recognize Control4 libcurl's `Error 22: ... returned error: 401` string.

### Dealer / Upgrade Notes
- **Driver Package:** `pura_away_mode.c4z`
- **Version:** `20261223` (`v1.1.1`)

---

## v1.1.0 — Pure-Lua AWS Cognito SRP Auth (2026-12-23)

### Highlights
- Switched login from `USER_PASSWORD_AUTH` to pure-Lua AWS Cognito **`USER_SRP_AUTH`** (`cognito_srp.lua`) — zero C extensions or external dependencies, matching `pypura` / `pycognito` bit-for-bit.
- Includes pure-Lua SHA-256, HMAC-SHA256, HKDF-SHA256 (`Caldera Derived Key`), Base64, and base-`2^24` BigInt math with Knuth-style modular reduction.
- Keeps `REFRESH_TOKEN_AUTH` token persistence and automatic 401 refresh/retry so subsequent requests skip SRP completely.

### Dealer / Upgrade Notes
- **Minimum Control4 OS:** 3.0.0
- **Driver Package:** `pura_away_mode.c4z`
- **Version:** `20261223` (`v1.1.0`)
- No property changes required — click **Actions → Test Login** after upgrading.

---

## v1.0.0 — Initial Release (2026-12-23)

### Highlights
- Simple, no-UX Control4 driver to enable and disable **Pura Away Mode** from Control4 **Vacation Mode** programming.
- Pure-Lua AWS Cognito `USER_PASSWORD_AUTH` login with automatic `REFRESH_TOKEN_AUTH` renewal and token persistence across controller reboots.
- Automatic discovery of home Pura diffusers (`wall`, `plus`, `mini`, `luxe`), excluding `car` diffusers.
- Supports targeting all home diffusers or a comma-separated list of names/device IDs.
- Includes fallback Latitude, Longitude, and Radius (m) properties for devices without a stored `deviceLocation`.
- Exposes `Enable Away Mode`, `Disable Away Mode`, `Toggle Away Mode`, and `Refresh Devices` commands, plus `AWAY_MODE_ACTIVE`, `DEVICE_COUNT`, and `LAST_STATUS` variables and events.

### Dealer / Upgrade Notes
- **Minimum Control4 OS:** 3.0.0
- **Driver Package:** `pura_away_mode.c4z`
- **Version:** `20261223` (`v1.0.0`)
- **License:** MIT (Open Source)
- **Caveat:** Sending `awayMode: false` to Pura's cloud API deletes any saved geofence on the device.
