# Garmin Connect Personal API Driver (Control4)

*A free, headless Control4 driver by **Greenfield Solutions**.*

[![Download Latest .c4z](https://img.shields.io/badge/Download-garmin__connect.c4z-2ea44f?style=for-the-badge)](../releases/garmin_connect.c4z)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

A headless Control4 DriverWorks driver that connects directly to the official **Garmin Connect Personal API** (`personal.connectapi.garmin.com`) — no cloud relay, no OAuth browser redirect, and no third-party middleware required.

Drop one instance per household member in Composer Pro (e.g., *Alex's Garmin*, *Jordan's Garmin*) to drive smart home automations from Garmin Sleep Coach bedtime recommendations, Body Battery, sleep score, HRV, daily step goals, and workouts.

---

## Features

- **Direct Garmin Connect Personal API Integration:** Exchanges your Personal API Key (PAT) for a short-lived Bearer JWT automatically, caches it for 6 hours, and retries seamlessly on token expiration.
- **API Key Expiration Event:** Automatically fires **`API Key Expired`** on HTTP `401`/`403` (debounced to prevent spam) and **`Connection Restored`** once rotated — ideal for triggering a Control4 Push Notification reminder when your PAT expires.
- **Dynamic Sleep Coach Bedtime Triggers:** Uses Garmin's native `recommendedBedtimeStartMins` and `recommendedBedtimeEndMins` (with automatic fallback to `Fallback Wake Time − Sleep Need` on older watches) to fire:
  - **`Wind-Down Time Reached`** (*N* minutes before recommended bedtime)
  - **`Recommended Bedtime Started`**
  - **`Recommended Bedtime Window Ended`**
- **Wellness & Readiness Events:** `Morning Sleep Synced`, `Body Battery Low`, `Body Battery Recovered` (+10 hysteresis), and `HRV Status Changed`.
- **Workout & Goal Triggers:** `New Activity Synced`, `New Run Synced`, `Daily Step Goal Reached`, and `Weekly Running Goal Reached` (supports Miles or Kilometers, Monday or Sunday week start).
- **Rich Driver Variables:** 34 Control4 variables ready for Composer Conditionals, Push Notifications, Voice Announcements, and Keypad LED feedback.
- **Multi-User Ready & Headless:** Add separate driver instances for each Garmin user in the home without cluttering Navigator touchscreens.

---

## Quick Setup

### 1. Generate Your Garmin Personal API Key (PAT)
1. Open the Garmin Connect Personal API Token settings page:
   👉 **[https://connect.garmin.com/app/settings/personalApiToken](https://connect.garmin.com/app/settings/personalApiToken)**
2. Generate a new Personal API Key, choose your expiration window (30 days to 1 year), and copy the key immediately (Garmin only shows it once).

### 2. Install in Composer Pro
1. Download [`garmin_connect.c4z`](../releases/garmin_connect.c4z) (or grab it from the [GitHub Releases](https://github.com/ghctim/control4drivers/releases) page) and copy it to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
2. In **Composer Pro → System Design**, search **Local Drivers** for **Garmin Connect** (Manufacturer: *Greenfield Solutions*) and add it to your project (rename it per person if you have multiple Garmin users).
3. Paste your key into the masked **Personal API Key (PAT)** property.
4. Confirm **Auth Status** changes to `Connected` and the live summary properties populate.

### 3. Recommended First Automations
- **PAT Expiration Reminder:** `When Garmin Connect → API Key Expired` → Send Push Notification *"Garmin Personal API Key expired — generate a new key at https://connect.garmin.com/app/settings/personalApiToken"*
- **Dynamic Wind-Down Scene:** `When Garmin Connect → Wind-Down Time Reached` → Dim living room lights to warm amber and set bedroom keypad LED.
- **Post-Run Routine:** `When Garmin Connect → New Run Synced` → Start hot water recirculation / turn on gym fan / send run summary notification.
- **Recovery-Aware Morning:** In your morning wakeup schedule, check `If Garmin Connect → SLEEP_SCORE < 70` or `BODY_BATTERY < 50` → run a gentler lighting scene.

---

## Properties

| Property | Type | Default | Description |
| --- | --- | --- | --- |
| `Personal API Key (PAT)` | Password | *(empty)* | Your Garmin Connect Personal API key ([get yours here](https://connect.garmin.com/app/settings/personalApiToken)). Masked in Composer and never written to debug logs. |
| `Garmin Region` | List | `Global (garmin.com)` | Choose `Global (garmin.com)` or `China (garmin.cn)`. |
| `Poll Interval (Minutes)` | Integer (5–120) | `10` | How often the driver polls Garmin Connect. |
| `Bedtime Triggers Enabled` | List | `Enabled` | Enable or disable Wind-Down and Bedtime window events. |
| `Wind-Down Lead Time (Minutes)` | Integer (0–180) | `30` | Minutes prior to `recommendedBedtimeStartMins` to fire `Wind-Down Time Reached`. |
| `Fallback Wake Time (HH:MM)` | String | `06:30` | 24-hour wake time used only if your watch omits native `recommendedBedtimeStartMins`. |
| `Body Battery Low Threshold` | Integer (0–100) | `25` | Fires `Body Battery Low` at or below this value (`0` disables). Recovers at `Threshold + 10`. |
| `Distance Units` | List | `Miles` | `Miles` or `Kilometers`. |
| `Week Starts On` | List | `Monday` | `Monday` or `Sunday` for weekly running totals. |
| `Weekly Running Goal` | String | `25` | Weekly running target in selected units (`0` disables goal event). |
| `Debug Mode` | List | `Off` | `Off`, `Print`, `Log`, or `Print and Log`. |

---

## Events

| ID | Event Name | Trigger Condition |
| --- | --- | --- |
| 1 | `API Key Expired` | Garmin returns HTTP `401`/`403` on token exchange or after retry (debounced once per failure). |
| 2 | `Connection Restored` | Polling succeeds again after an error or expired key state. |
| 3 | `Wind-Down Time Reached` | Local time reaches `Recommended Bedtime Start − Wind-Down Lead Time` (once/day). |
| 4 | `Recommended Bedtime Started` | Local time reaches Garmin's `recommendedBedtimeStartMins` (once/day). |
| 5 | `Recommended Bedtime Window Ended` | Local time reaches Garmin's `recommendedBedtimeEndMins` (once/day). |
| 6 | `Morning Sleep Synced` | Today's confirmed sleep finishes syncing to Garmin Connect (once/day). |
| 7 | `New Activity Synced` | A new Garmin activity ID appears. |
| 8 | `New Run Synced` | A new running activity (`running`, `trail_running`, `treadmill_running`, etc.) appears. |
| 9 | `Daily Step Goal Reached` | `STEPS_TODAY >= DAILY_STEP_GOAL` (once/day). |
| 10 | `Weekly Running Goal Reached` | `WEEKLY_RUN_DISTANCE >= Weekly Running Goal` (once/week). |
| 11 | `Body Battery Low` | `BODY_BATTERY <= Body Battery Low Threshold`. |
| 12 | `Body Battery Recovered` | `BODY_BATTERY >= Body Battery Low Threshold + 10` after a Low state. |
| 13 | `HRV Status Changed` | `HRV_STATUS` transitions (e.g., `BALANCED` → `UNBALANCED`). |

---

## Driver Variables

- **Auth & Health:** `API_KEY_VALID`, `ONLINE`, `AUTH_STATUS`
- **Bedtime & Sleep:** `BEDTIME_START`, `BEDTIME_START_12H`, `BEDTIME_END`, `BEDTIME_END_12H`, `WIND_DOWN_TIME`, `WIND_DOWN_TIME_12H`, `IS_BEDTIME_WINDOW`, `SLEEP_NEED_MINUTES`, `SLEEP_SCORE`, `SLEEP_QUALIFIER`, `SLEEP_DURATION_MINUTES`, `SLEEP_ALIGNMENT_STATUS`
- **Readiness & Wellness:** `BODY_BATTERY`, `BODY_BATTERY_HIGH`, `BODY_BATTERY_LOW`, `BODY_BATTERY_CHARGED`, `BODY_BATTERY_DRAINED`, `RESTING_HEART_RATE`, `AVERAGE_STRESS`, `HRV_STATUS`, `HRV_LAST_NIGHT_AVG`, `HRV_WEEKLY_AVG`
- **Steps & Activities:** `STEPS_TODAY`, `DAILY_STEP_GOAL`, `STEP_GOAL_MET`, `LAST_ACTIVITY_ID`, `LAST_ACTIVITY_NAME`, `LAST_ACTIVITY_TYPE`, `LAST_ACTIVITY_DISTANCE`, `LAST_ACTIVITY_DURATION_MINS`, `LAST_ACTIVITY_AVG_HR`, `LAST_ACTIVITY_CALORIES`, `WEEKLY_RUN_DISTANCE`, `WEEKLY_RUN_COUNT`, `WEEKLY_RUN_GOAL_MET`

---

## Development & Packaging

```bash
# Run unit & integration tests (Lua & LuaJIT)
lua garmin_connect/tests/test_driver.lua
luajit garmin_connect/tests/test_driver.lua

# Build garmin_connect/dist/garmin_connect.c4z
./garmin_connect/scripts/build_c4z.sh
```

---

## Support Greenfield Solutions

This driver is completely free for the Control4 community. If it makes your smart home smarter or saves you time, tips are always appreciated!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
