# Release Notes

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
