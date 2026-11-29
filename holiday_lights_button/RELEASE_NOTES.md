# v1.1.2 (Build 103) — Bug Fix: Experience Button Visibility Under Comfort

*Free Control4 Driver by **Greenfield Solutions**.*

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/holiday_lights_button/screenshots/button_states_preview.png" alt="Holiday Lights Experience Button — Christmas Tree, Holiday Wreath, and Chanukah Menorah Icon Sets" width="720" />
</p>

## Bug Fixes in v1.1.2 (Build 103)

- **Comfort Category Visibility Fix:** Added `<navigator_categories><category>Comfort</category></navigator_categories>`, `<composer_categories><category>Comfort</category></composer_categories>`, and `<OnlineCategory>comfort</OnlineCategory>` to `driver.xml` so the Experience Button properly appears under **Comfort** in Composer Pro and Control4 Navigators.
- **Bundled `.c4z` Icon Source Fix:** Added `image_source="c4z"` to `<proxy>`, `<small>`, and `<large>` (and normalized `primary="True"`) so Control4 Director reliably loads the bundled multi-state icons from the `.c4z` package.
- **Build Number Incremented:** Driver `<version>` bumped to `103` (`v1.1.2`).

## Updating in Composer Pro

1. Download **`holiday_lights_button.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. Update or re-add the **Holiday Lights** driver in Composer Pro.
3. Open **Room → Navigator → Comfort**, confirm **Holiday Lights** is shown (move from Hidden to Visible if needed), and click **File → Refresh Navigators**.

---

[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
