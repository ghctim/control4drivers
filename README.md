# Free Control4 Drivers — Greenfield Solutions

[![Free Drivers](https://img.shields.io/badge/License-Free%20to%20Use-2ea44f?style=for-the-badge)](https://github.com/ghctim/control4drivers)
[![Latest Release](https://img.shields.io/github/v/release/ghctim/control4drivers?style=for-the-badge&label=Latest%20Release)](https://github.com/ghctim/control4drivers/releases)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

Welcome to the official repository of **free Control4 drivers from Greenfield Solutions**.  
All drivers in this repository are provided free of charge for Control4 homeowners, dealers, and integrators.

> **Find these drivers helpful?** Consider leaving a tip to support ongoing development and maintenance:  
> [![Donate via PayPal](https://img.shields.io/badge/Send%20a%20Tip%20via-PayPal.me-0070BA?style=flat-square&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

---

## Available Free Drivers

| Driver | Proxy | Latest Version | Direct Download | Source & Docs |
| --- | --- | --- | --- | --- |
| **Holiday Lights Experience Button** | `uibutton` | `v1.2.2` (Build 106) | [holiday_lights_button.c4z](releases/holiday_lights_button.c4z) | [holiday_lights_button/](holiday_lights_button/) |
| **Garmin Connect Personal API** | Headless (`garmin_connect`) | `v1.0.0` (Build 100) | [garmin_connect.c4z](releases/garmin_connect.c4z) | [garmin_connect/](garmin_connect/) |
| **Nex Playground AV Source** | `media_player` | `v1.0.2` (Build 102) | [nex_playground_av_source.c4z](releases/nex_playground_av_source.c4z) | [nex_playground_av_source/](nex_playground_av_source/) |
| **Nintendo Entertainment System (NES) AV Source** | `media_player` | `v1.0.1` (Build 101) | [nes_av_source.c4z](releases/nes_av_source.c4z) | [nes_av_source/](nes_av_source/) |
| **Sega Genesis AV Source** | `media_player` | `v1.0.0` (Build 100) | [sega_genesis_av_source.c4z](releases/sega_genesis_av_source.c4z) | [sega_genesis_av_source/](sega_genesis_av_source/) |
| **Pura Away Mode** | Headless (`pura_away_mode`) | `v1.1.2` (20261223) | [pura_away_mode.c4z](releases/pura_away_mode.c4z) | [pura_away_mode/](pura_away_mode/) |

---

## Featured: Holiday Lights Experience Button

A multi-state Control4 Experience Button that groups all of your holiday lighting loads into a single tap, Composer Pro Action, or Scheduled Event — complete with a smart Auto-Discover algorithm and two-way real-time state feedback.

<p align="center">
  <img src="holiday_lights_button/screenshots/button_states_preview.png" alt="Holiday Lights Experience Button Off and On States" width="640" />
</p>

- **Selectable Icon Sets:** Switch between **Christmas Tree**, **Holiday Wreath**, **Chanukah Menorah**, **Snowman**, and **House with Lights** right from Composer Pro Properties (or via the `Set Icon Set` schedule command).
- **Smart Auto-Discover:** Automatically finds lighting loads named *Tree*, *Christmas Tree*, *Xmas*, *Holiday Lights*, *Garland*, *Wreath*, *Icicles*, *Window Candles*, *Menorah*, *Halloween*, and more — while ignoring false positives like *Street Lamp*, *Pantry*, or *Treehouse*.
- **Multi-Select Lighting Picker:** Easily add or remove any Control4 dimmer, switch, or smart outlet plug (`DEVICE_SELECTOR`).
- **Two-Way Feedback:** Stays in sync when lights change externally (`Any Light On` or `All Lights On` mode).
- **Schedules, Events & Actions:** Built-in commands (`Turn On`, `Turn Off`, `Toggle`, `Set State`, `Set Level`), Composer Pro Actions, Events, and Variables.

See full setup instructions in [holiday_lights_button/README.md](holiday_lights_button/README.md).

---

## Featured: Garmin Connect Personal API Driver

A headless Control4 driver that connects directly to the official Garmin Connect Personal API (`personal.connectapi.garmin.com`) with no cloud relay required. Add one instance per household member to automate your home around Garmin Sleep Coach bedtime recommendations, Body Battery, sleep score, HRV, step goals, and workouts.

- **Dynamic Bedtime & Wind-Down Triggers:** Reads Garmin's native Sleep Coach bedtime window (`recommendedBedtimeStartMins` / `recommendedBedtimeEndMins`) and fires `Wind-Down Time Reached`, `Recommended Bedtime Started`, and `Recommended Bedtime Window Ended`.
- **API Key Expiration Monitoring:** Fires `API Key Expired` when your Garmin Personal API Key expires (HTTP 401/403) so Control4 can push-notify you to rotate it, plus `Connection Restored` once updated.
- **Workouts, Goals & Readiness:** 13 programming events (`New Activity Synced`, `New Run Synced`, `Morning Sleep Synced`, `Daily Step Goal Reached`, `Weekly Running Goal Reached`, `Body Battery Low/Recovered`, `HRV Status Changed`) and 34 driver variables for Composer conditionals and keypad LEDs.

See full setup instructions in [garmin_connect/README.md](garmin_connect/README.md).

---

## Featured: Nex Playground AV Source Driver

A lightweight, no-control Control4 AV source driver for the **Nex Playground** active play system. Exposes an `HDMI Out` connection for **Watch** routing and includes custom multi-resolution Nex Playground icons (`512×512`, `256×256`, `128×128`, `64×64`).

<p align="center">
  <img src="nex_playground_av_source/screenshots/icons_preview.png" alt="Nex Playground Control4 Driver Icons" width="640" />
</p>

- **Clean Watch Routing:** Registers as a `Media Player` (`media_player`) source with `HDMI Out` audio/video output.
- **No-Control Design:** Control4 handles room power and HDMI input switching while Nex Playground is controlled via its physical remote and motion camera.
- **Custom Icon Pack:** Displays crisp Nex Playground artwork across Control4 touchscreens, mobile apps, and Composer Pro.

See full setup instructions in [nex_playground_av_source/README.md](nex_playground_av_source/README.md).

---

## Featured: Nintendo Entertainment System (NES) AV Source Driver

A lightweight, no-control Control4 AV source driver for the classic **Nintendo Entertainment System (NES)**. Adds cleanly to Composer Pro named **NES** with custom retro controller icons and exposes **HDMI**, **Composite Video**, and **Stereo Audio (RCA)** outputs for **Watch** routing.

<p align="center">
  <img src="nes_av_source/screenshots/icons_preview.png" alt="NES Control4 Driver Icons" width="640" />
</p>

See full setup instructions in [nes_av_source/README.md](nes_av_source/README.md).

---

## Featured: Sega Genesis AV Source Driver

A lightweight, no-control Control4 AV source driver for the original **Sega Genesis**. Adds cleanly to Composer Pro named **Sega Genesis** with custom retro 3-button controller icons and exposes **HDMI**, **Composite Video**, and **Stereo Audio (RCA)** outputs for **Watch** routing.

<p align="center">
  <img src="sega_genesis_av_source/screenshots/icons_preview.png" alt="Sega Genesis Control4 Driver Icons" width="640" />
</p>

See full setup instructions in [sega_genesis_av_source/README.md](sega_genesis_av_source/README.md).

---

## Featured: Pura Away Mode Driver

A lightweight, no-UX Control4 driver that puts your home **Pura** smart fragrance diffusers in and out of **Away Mode** so you can tie them directly into Control4 **Vacation Mode** (or Away / Security) programming.

- **Direct AWS Cognito SRP Auth:** Pure-Lua `USER_SRP_AUTH` (zero C libraries required) with automatic `REFRESH_TOKEN_AUTH` renewal and token persistence across controller reboots.
- **Home Diffuser Discovery:** Automatically finds home diffusers (`wall`, `plus`, `mini`, `luxe`) and excludes `car` diffusers.
- **Flexible Targeting:** Control all home diffusers at once or specify comma-separated names/device IDs.
- **Geofence Fallback:** Uses each device's stored `deviceLocation` when enabling Away Mode, with optional fallback coordinates/radius.

See full setup instructions in [pura_away_mode/README.md](pura_away_mode/README.md).

---

## Quick Installation

1. Download the `.c4z` driver file from the [`releases/`](releases/) folder or from the [GitHub Releases](https://github.com/ghctim/control4drivers/releases) page.
2. Copy the `.c4z` file to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
3. In **Composer Pro → System Design**, search **Local Drivers** and add the driver to your project.

---

## Repository Structure

```text
control4drivers/
├── .github/FUNDING.yml              # GitHub Sponsor / Tip link
├── releases/                        # Ready-to-install .c4z driver releases & release notes
│   ├── garmin_connect.c4z           # Latest Garmin Connect driver
│   ├── holiday_lights_button.c4z    # Latest Holiday Lights driver
│   ├── nex_playground_av_source.c4z # Latest Nex Playground AV Source driver
│   ├── pura_away_mode.c4z           # Latest Pura Away Mode driver
│   └── holiday_lights_button/v1.0.0/
├── garmin_connect/                  # Garmin Connect driver source, icons, tests & build scripts
├── holiday_lights_button/           # Holiday Lights driver source, icons, screenshots, tests & build scripts
├── nex_playground_av_source/        # Nex Playground AV Source driver source, icons & screenshots
└── pura_away_mode/                  # Pura Away Mode driver source, tests & build scripts
```

---

## Support Greenfield Solutions

These drivers are shared freely with the Control4 community. If they save you time on a project or make your home smarter, tips are always appreciated!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
