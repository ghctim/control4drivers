# Nex Playground AV Source Driver (Control4)

*A free Control4 driver by **Greenfield Solutions**.*

[![Download Latest .c4z](https://img.shields.io/badge/Download-nex__playground__av__source.c4z-2ea44f?style=for-the-badge)](../releases/nex_playground_av_source.c4z)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

A lightweight, no-control Control4 DriverWorks AV source driver for the **Nex Playground** active play system. It exposes an **HDMI Audio/Video** output for Control4 **Watch** routing and displays custom Nex Playground icons across Control4 touchscreens, mobile apps, and OSD — without requiring IR, IP, or Serial control.

<p align="center">
  <img src="screenshots/icons_preview.png" alt="Nex Playground Control4 Driver Icons" width="760" />
</p>

---

## Features

- **Clean Watch Routing:** Registers as a `Media Player` (`media_player` proxy) with an `HDMI Out` audio/video connection so users can select **Nex Playground** from the **Watch** menu in any room.
- **No-Control Design:** Intentionally ignores Control4 proxy transport commands (`ReceivedFromProxy` is a no-op) since Nex Playground is operated via its physical remote and built-in motion-tracking camera.
- **Custom Nex Playground Icons:** Includes crisp, multi-resolution Nex Playground artwork (`512×512`, `256×256`, `128×128`, and `64×64`) for Composer Pro and Control4 Navigators.
- **Broad OS Compatibility:** Supports Control4 OS **2.9.0+** (including OS 3 and OS 4).

---

## Quick Setup

1. Download [`nex_playground_av_source.c4z`](../releases/nex_playground_av_source.c4z) (or grab it from the [GitHub Releases](https://github.com/ghctim/control4drivers/releases) page) and copy it to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
2. In **Composer Pro → System Design**, search **Local Drivers** for **Nex Playground** (Manufacturer: *Nex*) and add it to the desired room.
3. In **Connections → Audio/Video**, bind the **Nex Playground → HDMI Out** connection to the HDMI input on your TV, AVR, or video matrix.
4. Select **File → Refresh Navigators** so the custom Nex Playground icon appears in **Watch**.

---

## Properties

| Property | Type | Default | Description |
| --- | --- | --- | --- |
| `Control Mode` | String (Read-Only) | `No Control (HDMI Source Only)` | Indicates the driver provides HDMI A/V routing without device control. |
| `Debug Mode` | List (`Off` / `On`) | `Off` | Enables Lua debug logging (`[Nex Playground AV] ...`) in Composer Pro. |

---

## Connections

| ID | Name | Class | Direction | Purpose |
| --- | --- | --- | --- | --- |
| `5001` | `Media Player Proxy` | `MEDIA_PLAYER` (autobind) | Proxy | Exposes the device as a Watch source in Control4. |
| `2001` | `HDMI Out` | `HDMI` (Audio & Video Source) | Output | Connects to your TV, AVR, or HDMI matrix input. |

---

## Support Greenfield Solutions

These drivers are shared freely with the Control4 community. If this driver saves you time on a project, tips are always appreciated!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
