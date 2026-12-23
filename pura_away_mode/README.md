# Pura Away Mode Driver (Control4)

*A free, open-source Control4 driver by **Greenfield Solutions**.*

[![Download Latest .c4z](https://img.shields.io/badge/Download-pura__away__mode.c4z-2ea44f?style=for-the-badge)](../releases/pura_away_mode.c4z)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

> **Find this driver helpful?** Consider leaving a tip to support ongoing development and maintenance:  
> [![Donate via PayPal](https://img.shields.io/badge/Send%20a%20Tip%20via-PayPal.me-0070BA?style=flat-square&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

A simple, **no-UX** Control4 driver that puts your home **Pura** smart fragrance diffusers in and out of **Away Mode** so you can tie them directly into Control4 **Vacation Mode** (or Away / Security) programming.

Based on the unofficial Pura Cloud API documented in [natekspencer/ha-pura](https://github.com/natekspencer/ha-pura) and [natekspencer/pypura](https://github.com/natekspencer/pypura).

---

## Features

- **No UX / No Proxy** — pure utility driver with Composer Properties, Actions, Commands, Variables, and Events.
- **Direct AWS Cognito SRP Login** — pure-Lua `USER_SRP_AUTH` (zero C libraries or external helpers needed; matches `pypura`/`pycognito`) with automatic `REFRESH_TOKEN_AUTH` renewal and token persistence.
- **Automatic Home Device Discovery** — fetches all home diffusers (`wall`, `plus`, `mini`, `luxe`) and excludes `car` diffusers.
- **Target All or Specific Diffusers** — leave `Target Devices` blank for all home diffusers, or specify comma-separated names/device IDs.
- **Geofence Fallback** — uses each diffuser's stored `deviceLocation` when enabling Away Mode, with optional fallback Latitude, Longitude, and Radius properties.

## Important API Notes

- Pura's cloud API has **Away Mode** (`POST devices/{deviceId}/awayMode`), not a separate "vacation" endpoint.
- Enabling Away Mode (`awayMode: true`) **requires** `latitude`, `longitude`, and `radius` (meters).
- Disabling Away Mode (`awayMode: false`) **deletes any saved geofence** on the device in Pura's cloud (documented behavior in `pypura`).

## Quick Setup (Composer Pro)

1. Download [`pura_away_mode.c4z`](../releases/pura_away_mode.c4z) and copy it to your Composer Pro Drivers folder (`Documents\Control4\Drivers\`).
2. Add **Pura Away Mode** (Manufacturer: *Pura*, Creator: *Greenfield Solutions*) to any room in Composer Pro.
3. Enter your Pura **Email** and **Password** in driver **Properties**.
4. *(Optional)* Configure **Target Devices** and **Fallback Latitude / Longitude / Radius (m)**.
5. On the **Actions** tab, click **Test Login** to confirm authentication and discover diffusers.
6. In **Programming**, tie Control4 Vacation Mode (or Away/Security) events to:
   - **Enable Away Mode**
   - **Disable Away Mode**

## Commands, Actions, Variables & Events

- **Commands:** `Enable Away Mode`, `Disable Away Mode`, `Toggle Away Mode`, `Refresh Devices`
- **Actions:** `Enable Away Mode`, `Disable Away Mode`, `Refresh Devices`, `Test Login`, `Clear Stored Tokens`
- **Variables:** `AWAY_MODE_ACTIVE` (BOOL), `DEVICE_COUNT` (NUMBER), `LAST_STATUS` (STRING)
- **Events:** `Away Mode Enabled`, `Away Mode Disabled`, `API Error`

## Development & Testing

```bash
# Check Lua syntax
luajit -bl src/pura_client.lua > /dev/null
luajit -bl src/driver.lua > /dev/null

# Run unit tests
luajit tests/test_pura_client.lua

# Build dist/pura_away_mode.c4z
bash scripts/build_c4z.sh
```

## License

MIT License — see [LICENSE](LICENSE).
