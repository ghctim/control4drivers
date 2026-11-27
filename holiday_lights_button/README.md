# Control4 Holiday Lights Experience Button Driver

A Control4 DriverWorks Experience Button (`uibutton` proxy) driver (`holiday_lights_button.c4z`) that groups and controls all of your holiday lighting loads with a single tap, Composer Pro Action, or Scheduled Event.

## Features

- **Multi-State Experience Button Icon**: Displays a glowing festive holiday tree icon when **On** and a sleek dimmed tree icon when **Off** across Control4 touchscreens, mobile apps, and OSDs (`70x70`, `90x90`, `300x300`, `512x512`).
- **Multi-Select Lighting Picker**: Uses Control4's `DEVICE_SELECTOR` (`multiselect="true"`) to pick any combination of dimmers, switches, and smart outlet lighting loads (`light_v2`, `light`, `outlet_light`).
- **Smart Auto-Discover Algorithm**: Automatically scans project lighting loads and selects matches for holiday variations (`Tree`, `Christmas Tree`, `Xmas`, `X-Mas`, `Holiday Lights`, `Garland`, `Wreath`, `Icicles`, `Window Candles`, `Mantel Lights`, `String Lights`, `Twinkle`, `Hanukkah`/`Menorah`, `Halloween`/`Pumpkins`, `Santa`, `Reindeer`, `Inflatable`, etc.) using word-boundary normalization and compound Lua patterns — while avoiding false positives like `Street Lamp`, `Pantry Light`, or `Treehouse`.
- **Custom & Exclude Keywords**: Add custom comma-separated keywords (e.g., `Gazebo, Pergola`) or exclude keywords (e.g., `Porch`) in Composer Pro Properties.
- **Two-Way Real-Time Feedback**: Watches `LIGHT_STATE` and `LIGHT_LEVEL` on every selected load so the Experience Button icon stays in sync when lights change externally (`Any Light On` or `All Lights On` mode).
- **Actions, Events, Variables & Schedules**:
  - **Actions**: `Turn On Holiday Lights`, `Turn Off Holiday Lights`, `Toggle Holiday Lights`, `Auto-Discover Holiday Lights`, `Sync State Now`, `Clear Selected Lights`.
  - **Events**: `Holiday Lights Turned On`, `Holiday Lights Turned Off`, `Holiday Lights State Changed`, `Holiday Lights Auto-Discovery Completed`.
  - **Schedule-Ready Commands**: `Turn On`, `Turn Off`, `Toggle`, `Set State`, `Set Level`, `Auto-Discover Holiday Lights`.
  - **Driver Variables**: `HOLIDAY_LIGHTS_ON`, `ACTIVE_LIGHT_COUNT`, `TOTAL_LIGHT_COUNT`.

## Installation in Composer Pro

1. Copy `dist/holiday_lights_button.c4z` to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
2. In **Composer Pro -> System Design**, search Local Drivers for **Holiday Lights** and add it to any room.
3. On startup, the driver automatically runs **Auto-Discover Holiday Lights** if `Selected Lights` is empty.
4. Review/adjust **Selected Lights** (or set Custom/Exclude Keywords and run the **Auto-Discover Holiday Lights** action).
5. In **Navigator** settings for your rooms, make the **Holiday Lights** Experience Button visible under Lighting or Comfort.

## Adding to a Control4 Schedule

1. Open **Agents -> Scheduler** in Composer Pro and create your scheduled events (for example, *Holiday Lights On* at **Sunset** and *Holiday Lights Off* at **11:00 PM**).
2. Switch to **Programming**, select your Scheduled Event on the left, and select **Holiday Lights** under Actions on the right.
3. Choose **Turn On**, **Turn Off**, **Toggle**, or **Set Level** and drag the command into the script pane.

## Development & Packaging

```bash
# Regenerate multi-state PNG icons
python3 scripts/generate_icons.py

# Run Lua syntax checks and unit/integration tests
luac -p src/holiday_matcher.lua src/driver.lua
lua tests/test_driver.lua

# Build dist/holiday_lights_button.c4z
bash scripts/build_c4z.sh
```
