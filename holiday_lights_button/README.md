# Holiday Lights Experience Button Driver (Control4)

*A free Control4 driver by **Greenfield Solutions**.*

[![Download Latest .c4z](https://img.shields.io/badge/Download-holiday__lights__button.c4z-2ea44f?style=for-the-badge)](../releases/holiday_lights_button.c4z)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

A Control4 DriverWorks Experience Button (`uibutton` proxy) driver that groups and controls all of your holiday lighting loads with a single tap, Composer Pro Action, or Scheduled Event.

## Button Screenshots

<p align="center">
  <img src="screenshots/button_states_preview.png" alt="Holiday Lights Experience Button Off and On Preview" width="640" />
</p>

| Icon Set | Off State | On State |
| :--- | :---: | :---: |
| **Christmas Tree** | <img src="screenshots/tree_off.png" alt="Christmas Tree Off" width="96" /> | <img src="screenshots/tree_on.png" alt="Christmas Tree On" width="96" /> |
| **Holiday Wreath** | <img src="screenshots/wreath_off.png" alt="Holiday Wreath Off" width="96" /> | <img src="screenshots/wreath_on.png" alt="Holiday Wreath On" width="96" /> |
| **Chanukah Menorah** | <img src="screenshots/menorah_off.png" alt="Chanukah Menorah Off" width="96" /> | <img src="screenshots/menorah_on.png" alt="Chanukah Menorah On" width="96" /> |
| **Snowman** | <img src="screenshots/snowman_off.png" alt="Snowman Off" width="96" /> | <img src="screenshots/snowman_on.png" alt="Snowman On" width="96" /> |
| **House with Lights** | <img src="screenshots/house_off.png" alt="House with Lights Off" width="96" /> | <img src="screenshots/house_on.png" alt="House with Lights On" width="96" /> |

## Features

- **Multi-State Experience Button Icon**: Displays a glowing festive holiday tree icon when **On** and a sleek dimmed tree icon when **Off** across Control4 touchscreens, mobile apps, and OSDs (`70x70`, `90x90`, `300x300`, `512x512`).
- **Multi-Select Lighting Picker**: Uses Control4's `DEVICE_SELECTOR` (`multiselect="true"`) to pick any combination of dimmers, switches, and smart outlet lighting loads (`light_v2`, `light`, `outlet_light`).
- **Smart Auto-Discover Algorithm**: Automatically scans project lighting loads and selects matches for holiday variations (`Tree`, `Christmas Tree`, `Xmas`, `X-Mas`, `Holiday Lights`, `Garland`, `Wreath`, `Icicles`, `Window Candles`, `Mantel Lights`, `String Lights`, `Twinkle`, `Hanukkah`/`Menorah`, `Halloween`/`Pumpkins`, `Santa`, `Reindeer`, `Inflatable`, etc.) using word-boundary normalization and compound Lua patterns — while avoiding false positives like `Street Lamp`, `Pantry Light`, `Treehouse`, or `Master Bedroom`.
- **Custom & Exclude Keywords**: Add custom comma-separated keywords (e.g., `Gazebo, Pergola`) or exclude keywords (e.g., `Porch`) in Composer Pro Properties.
- **Two-Way Real-Time Feedback**: Watches `LIGHT_STATE` and `LIGHT_LEVEL` on every selected load so the Experience Button icon stays in sync when lights change externally (`Any Light On` or `All Lights On` mode).
- **Actions, Events, Variables & Schedules**:
  - **Actions**: `Turn On Holiday Lights`, `Turn Off Holiday Lights`, `Toggle Holiday Lights`, `Auto-Discover Holiday Lights`, `Sync State Now`, `Clear Selected Lights`.
  - **Events**: `Holiday Lights Turned On`, `Holiday Lights Turned Off`, `Holiday Lights State Changed`, `Holiday Lights Auto-Discovery Completed`.
  - **Schedule-Ready Commands**: `Turn On`, `Turn Off`, `Toggle`, `Set State`, `Set Level`, `Auto-Discover Holiday Lights`.
  - **Driver Variables**: `HOLIDAY_LIGHTS_ON`, `ACTIVE_LIGHT_COUNT`, `TOTAL_LIGHT_COUNT`.

## Installation in Composer Pro

1. Download [`holiday_lights_button.c4z`](../releases/holiday_lights_button.c4z) (or grab it from the [Releases](https://github.com/ghctim/control4drivers/releases) page).
2. Copy `holiday_lights_button.c4z` to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
3. In **Composer Pro → System Design**, search **Local Drivers** for **Holiday Lights** (Manufacturer: *Greenfield Solutions*) and add it to any room.
4. On startup, the driver automatically runs **Auto-Discover Holiday Lights** if `Selected Lights` is empty.
5. Review/adjust **Selected Lights** (or configure Custom/Exclude Keywords and run **Auto-Discover Holiday Lights** under Actions).
6. In **Navigator** settings for your rooms, make the **Holiday Lights** Experience Button visible under Lighting or Comfort.

## Adding to a Control4 Schedule

1. Open **Agents → Scheduler** in Composer Pro and create your scheduled events (for example, *Holiday Lights On* at **Sunset** and *Holiday Lights Off* at **11:00 PM**).
2. Switch to **Programming**, select your Scheduled Event on the left, and select **Holiday Lights** under Actions on the right.
3. Choose **Turn On**, **Turn Off**, **Toggle**, or **Set Level** and drag the command into the script pane.

## Development & Packaging

```bash
# Regenerate multi-state PNG icons & screenshots
python3 scripts/generate_icons.py
python3 scripts/generate_screenshots.py

# Run Lua syntax checks and unit/integration tests
luac -p src/holiday_matcher.lua src/driver.lua
lua tests/test_driver.lua

# Build dist/holiday_lights_button.c4z
bash scripts/build_c4z.sh
```
