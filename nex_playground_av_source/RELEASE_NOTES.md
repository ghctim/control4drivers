# v1.0.0 (Build 100) — Nex Playground AV Source Driver for Control4

*Free Control4 Driver by **Greenfield Solutions** (Control4 OS 2.9.0+ / OS 3 / OS 4).*

Add the **Nex Playground** active play system to your Control4 **Watch** menu with custom multi-resolution icons and clean HDMI audio/video routing — no IR, IP, or Serial control required.

<p align="center">
  <img src="https://raw.githubusercontent.com/ghctim/control4drivers/main/nex_playground_av_source/screenshots/icons_preview.png" alt="Nex Playground Control4 Driver Icons" width="760" />
</p>

## What's New in v1.0.0 (Build 100)

- **HDMI AV Source for Watch Routing:** Exposes a `Media Player` proxy (`5001`) and an `HDMI Out` audio/video source connection (`2001`) so homeowners can switch TVs, AVRs, and video matrices straight to Nex Playground from Control4 **Watch**.
- **No-Control Architecture:** Designed specifically for Nex Playground's physical remote and motion-tracking camera workflow — Control4 handles room power and HDMI input switching cleanly while proxy transport commands are safely ignored.
- **Custom Nex Playground Icon Pack:** Includes `512×512`, `256×256` (`nex_playground_lg.png`), `128×128`, and `64×64` (`nex_playground_sm.png`) icons for Composer Pro and Control4 Navigators.
- **Lightweight & Self-Contained:** Zero external dependencies, with a read-only `Control Mode` property and optional `Debug Mode` (`Off` / `On`).

## Quick Installation

1. Download **`nex_playground_av_source.c4z`** from the Assets section below and copy it to `Documents\Control4\Drivers\`.
2. In **Composer Pro → System Design**, search **Local Drivers** for **Nex Playground** and add it to your room.
3. Under **Connections**, connect **HDMI Out** to the target TV, AVR, or matrix HDMI input.
4. Run **File → Refresh Navigators**.

---

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
