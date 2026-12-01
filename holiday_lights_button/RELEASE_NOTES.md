# v1.2.1 (Build 105) — Bug Fix: Official Snap One `uibutton` Experience Button Schema

*Free Control4 Driver by **Greenfield Solutions**.*

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/holiday_lights_button/screenshots/button_states_preview.png" alt="Holiday Lights Experience Button — All 5 Selectable Icon Sets" width="760" />
</p>

## Bug Fixes in v1.2.1 (Build 105)

Aligned `driver.xml` and `driver.lua` directly to Snap One's official `uibutton` Experience Button specification (`snap-one/docs-driverworks-proxyprotocol-uibutton`):

- **Fixed `<display_icons>` `<state>` Structure:** Moved `<state id="...">` tags directly inside `<display_icons>` (removing the invalid `<states>` wrapper and nested `<display_icons>` tags that prevented Director from registering the Experience Button icons/states).
- **Fixed `uibutton` Binding `5001` & Proxy Registration:** Updated `<connection>` 5001 (`<connectionname>UIBUTTON</connectionname>`, `<audiosource>True</audiosource>`, `<videosource>True</videosource>`, `<linelevel>True</linelevel>`), added `large_image="icons/device_lg.png"` and `small_image="icons/device_sm.png"` on `<proxy>`, and removed incompatible top-level `<combo>` / `<OnlineCategory>` / `<navigator_categories>` tags so the button natively registers in Composer Pro's **Room → Navigator → Comfort** (and Watch/Listen/Security) menus.
- **Added `icon_description` to `ICON_CHANGED`:** Sends `{ icon = ..., icon_description = "On" | "Off" }` to binding `5001` for List Navigator compatibility.

## Updating in Composer Pro

1. Download **`holiday_lights_button.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. Delete the previous driver instance (or update driver) and add **Holiday Lights** to a room in Composer Pro.
3. Select the room → **Properties → Navigator → Comfort** → click **Modify…** → move **Holiday Lights** to **Visible**, then run **File → Refresh Navigators**.

---

[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
