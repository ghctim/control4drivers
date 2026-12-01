# v1.2.2 (Build 106) — Bug Fix: Self-Contained `driver.lua` + Comfort Category

*Free Control4 Driver by **Greenfield Solutions**.*

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/holiday_lights_button/screenshots/button_states_preview.png" alt="Holiday Lights Experience Button — All 5 Selectable Icon Sets" width="760" />
</p>

## Bug Fixes in v1.2.2 (Build 106)

- **Eliminated `require("holiday_matcher")` Startup Crash:** Inlined the smart holiday lighting pattern-matching engine directly into `driver.lua` so the `.c4z` is 100% self-contained with zero external `require()` calls (Control4 Director's Lua runtime can fail to resolve un-squished external `.lua` modules).
- **Combined Fixed `<display_icons>` + Comfort Categories:** Restored `<composer_categories><category>Comfort</category></composer_categories>` and `<navigator_categories><category>Comfort</category></navigator_categories>` alongside the corrected `<display_icons><state><Icon>` structure and official binding `5001` (`UIBUTTON`).
- **Added `<default />` on `Selected Lights` (`DEVICE_SELECTOR`):** Matches Control4's `DEVICE_SELECTOR` property schema.

## Updating in Composer Pro

1. Download **`holiday_lights_button.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. Delete the old instance of **Holiday Lights** from your project and add the new **v1.2.2 (Build 106)** driver to a room.
3. Select the room → **Properties → Navigator → Comfort → Modify…** → move **Holiday Lights** to **Visible**, then run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
