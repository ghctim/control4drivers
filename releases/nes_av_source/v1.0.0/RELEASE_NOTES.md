# v1.0.0 (Build 100) — Nintendo Entertainment System (NES) AV Source Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 2.9.0+ / OS 3 / OS 4).*

Add your classic **Nintendo Entertainment System (NES)** to your Control4 **Watch** menu with custom multi-resolution retro controller icons and clean HDMI, Composite Video, and Stereo Audio routing — no IR, IP, or Serial control required.

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/nes_av_source/screenshots/icons_preview.png" alt="NES Control4 Driver Icons" width="760" />
</p>

## What's New in v1.0.0 (Build 100)

- **Clean Watch Routing (Named `NES`):** Exposes a `Media Player` proxy (`5001`) with `name="NES"` so it adds to Composer Pro and Control4 Navigators cleanly as **NES**.
- **HDMI + Classic RCA Outputs:** Includes `HDMI Out` (`2001`) for upscalers/adapters/NES Classic plus `Composite Video Out` (`2002`) and `Stereo Audio Out` (`2003`) for original 1985 hardware.
- **No-Control Architecture:** Safely ignores Control4 proxy transport commands (`ReceivedFromProxy` is a no-op) while Control4 handles room power and input switching.
- **Custom Retro NES Icon Pack:** Includes crisp `512×512`, `256×256` (`nes_lg.png`), `128×128`, `64×64` (`nes_sm.png`), plus `32×32` (`device_lg.png`) and `16×16` (`device_sm.png`) Composer Pro icons with `image_source="c4z"`.

## Quick Installation

1. Download **`nes_av_source.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. In **Composer Pro → System Design**, search **Local Drivers** for **Nintendo Entertainment System** or **NES** and add it to your room.
3. Under **Connections**, connect **HDMI Out** (or **Composite Video Out** + **Stereo Audio Out**) to your TV, AVR, or video matrix input.
4. Run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
