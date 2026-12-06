# v1.0.0 (Build 100) — Garmin Connect Personal API Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 3.3+ / OS 4).*

Bring your Garmin health, sleep, recovery, and workout telemetry directly into Control4 Composer Pro — **100% headless, multi-user ready, and zero cloud relays required.**

---

## What's New in v1.0.0 (Build 100)

- **Direct Garmin Connect Personal API Integration:** Connects straight to `personal.connectapi.garmin.com` (and `.cn`) using your Garmin Personal API Key (PAT). Automatically handles `ApiKey` → Bearer JWT exchange, 6-hour token caching, and seamless 401 refresh retries.
- **API Key Expiration Monitoring:** Fires **`API Key Expired`** (debounced so it won't spam) when Garmin rejects an expired or revoked PAT (HTTP `401`/`403`), and fires **`Connection Restored`** once you paste a fresh key. Wire this to a Control4 Push Notification so you always know when it's time to rotate your token!
- **Dynamic Sleep Coach Bedtime Triggers:** Reads Garmin's native `recommendedBedtimeStartMins` and `recommendedBedtimeEndMins` from Sleep Coach (with automatic fallback to `Fallback Wake Time − Sleep Need` on older watches) and fires:
  - **`Wind-Down Time Reached`** (*N* minutes before recommended bedtime, configurable)
  - **`Recommended Bedtime Started`**
  - **`Recommended Bedtime Window Ended`**
- **Wellness, Recovery & Workout Automation:**
  - **13 Composer Programming Events:** `API Key Expired`, `Connection Restored`, `Wind-Down Time Reached`, `Recommended Bedtime Started`, `Recommended Bedtime Window Ended`, `Morning Sleep Synced`, `New Activity Synced`, `New Run Synced`, `Daily Step Goal Reached`, `Weekly Running Goal Reached`, `Body Battery Low`, `Body Battery Recovered` (+10 hysteresis), and `HRV Status Changed`.
  - **34 Control4 Driver Variables:** Bedtime & wind-down times (12h & 24h), `IS_BEDTIME_WINDOW`, Sleep Score, Sleep Duration, Sleep Need, Sleep Alignment, Body Battery (current/high/low/charged/drained), Resting HR, Stress, HRV Status/Avg, Steps & Goal, Latest Activity stats, and Weekly Running totals (Miles or Kilometers, Monday or Sunday start).
- **Multi-User Headless Architecture:** Add one driver instance per household member (*Alex's Garmin*, *Jordan's Garmin*) without cluttering Navigator touchscreens.

---

## Quick Installation & Getting Your Garmin PAT

1. **Generate your Garmin Personal API Key (PAT):**
   - Go to **[https://connect.garmin.com/app/settings/personalApiToken](https://connect.garmin.com/app/settings/personalApiToken)**
   - Create a new Personal API Key, choose your expiration window (30 days to 1 year), and copy it immediately (Garmin only displays it once).
2. **Install the driver in Composer Pro:**
   - Download **`garmin_connect.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
   - In **Composer Pro → System Design**, search **Local Drivers** for **Garmin Connect** (Manufacturer: *Greenfield Solutions*) and add it to your project.
3. **Configure & Automate:**
   - Paste your key into the masked **Personal API Key (PAT)** property and verify **Auth Status** shows `Connected`.
   - Add a Push Notification on the **`API Key Expired`** event so Control4 alerts you when your key expires.
   - Use **`Wind-Down Time Reached`**, **`Recommended Bedtime Started`**, **`New Run Synced`**, and the 34 driver variables to build lighting, HVAC, hot water, keypad LED, and morning readiness automations!

---

## Support Greenfield Solutions

These drivers are shared freely with the Control4 community. If this driver makes your home smarter, consider leaving a tip to support ongoing development!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
