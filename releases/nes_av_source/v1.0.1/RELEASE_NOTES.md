# v1.0.1 (Build 101) — Nintendo Entertainment System (NES) AV Source Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 2.9.0+ / OS 3 / OS 4).*

Add your classic **Nintendo Entertainment System (NES)** to your Control4 **Watch** menu with custom multi-resolution retro controller icons and clean HDMI, Composite Video, and Stereo Audio routing — no IR, IP, or Serial control required.

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/nes_av_source/screenshots/icons_preview.png" alt="NES Control4 Driver Icons" width="760" />
</p>

## What's Fixed in v1.0.1 (Build 101)

- **Watch / Navigator Icons:** Added `<capabilities><navigator_display_option proxybindingid="5001"><display_icons>` with `controller://driver/nes_av_source/icons/` URLs and crisp `70×70`, `90×90`, `300×300`, and `512×512` PNGs so the retro NES controller icon loads in Control4 Watch menus and Navigators (OS 3 / OS 4).
- **Schema Consistency:** Standardized `<min_os_version>` to `<minimum_os_version>`.

## Quick Installation

1. Download **`nes_av_source.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. In **Composer Pro → System Design**, search **Local Drivers** for **Nintendo Entertainment System** or **NES** and add it to your room.
3. Under **Connections**, connect **HDMI Out** (or **Composite Video Out** + **Stereo Audio Out**) to your TV, AVR, or video matrix input.
4. Run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
