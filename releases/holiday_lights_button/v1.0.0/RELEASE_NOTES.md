# v1.0.0 — Holiday Lights Experience Button Driver for Control4

Initial release of the **Holiday Lights Experience Button** (`holiday_lights_button.c4z`) for Control4 (`uibutton` proxy).

## Highlights

- **Multi-State Experience Button Icon**: Displays a glowing festive holiday tree when **On** and a sleek dimmed tree when **Off** across Control4 touchscreens, mobile apps, and OSDs (`70x70`, `90x90`, `300x300`, `512x512`).
- **Multi-Select Lighting Load Picker**: Built-in `DEVICE_SELECTOR` (`multiselect="true"`) supporting Control4 dimmers, switches, and smart outlet plugs (`light_v2.c4i`, `light_v2.c4z`, `light.c4i`, `outlet_light.c4i`).
- **Smart Auto-Discover Algorithm**: Automatically scans project lighting loads on startup (or on demand) and selects holiday lighting loads (`Tree`, `Christmas Tree`, `Xmas` / `X-Mas`, `Holiday Lights`, `Garland`, `Wreath`, `Icicles`, `Window Candles`, `Mantel Lights`, `String Lights`, `Twinkle`, `Santa`, `Reindeer`, `Inflatable`, `Hanukkah`/`Menorah`, `Halloween`/`Pumpkins`, `Diwali`, etc.) while preventing false positives like `Street Lamp`, `Pantry Light`, `Treehouse`, and `Master Bedroom`.
- **Custom & Exclude Keywords**: Add custom comma-separated terms or exclusions in Composer Pro Properties, with `Merge with Existing` or `Replace Existing` discovery modes.
- **Two-Way Real-Time State Feedback**: Listens to `LIGHT_STATE` and `LIGHT_LEVEL` on all selected loads with configurable `Any Light On` or `All Lights On` feedback modes.
- **Composer Pro Actions, Events, Variables & Schedules**:
  - **Actions**: `Turn On Holiday Lights`, `Turn Off Holiday Lights`, `Toggle Holiday Lights`, `Auto-Discover Holiday Lights`, `Sync State Now`, `Clear Selected Lights`.
  - **Events**: `Holiday Lights Turned On`, `Holiday Lights Turned Off`, `Holiday Lights State Changed`, `Holiday Lights Auto-Discovery Completed`.
  - **Schedule-Ready Commands**: `Turn On`, `Turn Off`, `Toggle`, `Set State`, `Set Level`, `Auto-Discover Holiday Lights` (ready for **Agents → Scheduler**).
  - **Driver Variables**: `HOLIDAY_LIGHTS_ON`, `ACTIVE_LIGHT_COUNT`, `TOTAL_LIGHT_COUNT`.

## Installation

1. Download `holiday_lights_button.c4z` from the release assets below.
2. Copy it to `Documents\Control4\Drivers\` on your Composer Pro machine.
3. Add **Holiday Lights** in Composer Pro (**System Design → Local Drivers**).
4. Review auto-discovered loads in **Selected Lights** and expose the Experience Button in Navigator.
5. *(Optional)* Add **Holiday Lights → Turn On / Turn Off** to Scheduled Events under **Agents → Scheduler → Programming**.
