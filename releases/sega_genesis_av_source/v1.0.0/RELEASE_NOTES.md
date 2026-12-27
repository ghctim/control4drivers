# v1.0.0 (Build 100) — Sega Genesis AV Source Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 2.9.0+ / OS 3 / OS 4).*

Add your original **Sega Genesis** to your Control4 **Watch** menu with custom multi-resolution 3-button controller icons and clean HDMI, Composite Video, and Stereo Audio routing — no IR, IP, or Serial control required.

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/sega_genesis_av_source/screenshots/icons_preview.png" alt="Sega Genesis Control4 Driver Icons" width="760" />
</p>

## What's New in v1.0.0 (Build 100)

- **Clean Watch Routing (Named `Sega Genesis`):** Exposes a `Media Player` proxy (`5001`) with `name="Sega Genesis"` so it adds to Composer Pro and Control4 Navigators cleanly as **Sega Genesis**.
- **HDMI + Classic RCA Outputs:** Includes `HDMI Out` (`2001`) for upscalers/adapters/Genesis Mini plus `Composite Video Out` (`2002`) and `Stereo Audio Out` (`2003`) for original hardware.
- **No-Control Architecture:** Safely ignores Control4 proxy transport commands (`ReceivedFromProxy` is a no-op) while Control4 handles room power and input switching.
- **Complete Composer Pro + OS 3/4 Navigator Icon Pack:** Includes `16×16` (`device_sm.png`) and `32×32` (`device_lg.png`) with `image_source="c4z"`, plus `70×70`, `90×90`, `300×300`, and `512×512` assets wired via `<capabilities><navigator_display_option><display_icons>`.

## Quick Installation

1. Download **`sega_genesis_av_source.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. In **Composer Pro → System Design**, search **Local Drivers** for **Sega Genesis** and add it to your room.
3. Under **Connections**, connect **HDMI Out** (or **Composite Video Out** + **Stereo Audio Out**) to your TV, AVR, or video matrix input.
4. Run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
