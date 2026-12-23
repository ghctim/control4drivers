# v1.0.1 (Build 101) — Nex Playground AV Source Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 2.9.0+ / OS 3 / OS 4).*

Add the **Nex Playground** active play system to your Control4 **Watch** menu with custom multi-resolution icons and clean HDMI audio/video routing — no IR, IP, or Serial control required.

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/nex_playground_av_source/screenshots/icons_preview.png" alt="Nex Playground Control4 Driver Icons" width="760" />
</p>

## What's Fixed in v1.0.1 (Build 101)

- **Default Device Name:** Added `name="Nex Playground"` to the `media_player` proxy in `driver.xml` so the driver adds to Composer Pro as **Nex Playground** instead of **Media Player**.
- **Composer Pro Icons:** Added `image_source="c4z"` with `icons/device_sm.png` (16×16) and `icons/device_lg.png` (32×32) on both `<small>`/`<large>` and the `<proxy>` element so the Nex Playground icon displays properly in Composer Pro instead of the generic Media Player icon.

## Quick Installation

1. Download **`nex_playground_av_source.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. In **Composer Pro → System Design**, search **Local Drivers** for **Nex Playground** and add it to your room.
3. Under **Connections**, connect **HDMI Out** to the target TV, AVR, or matrix HDMI input.
4. Run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
