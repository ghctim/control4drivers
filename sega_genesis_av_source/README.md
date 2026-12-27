# Sega Genesis AV Source Driver (Control4)

*A free Control4 driver by **Greenfield Solutions**.*

[![Download Latest .c4z](https://img.shields.io/badge/Download-sega__genesis__av__source.c4z-2ea44f?style=for-the-badge)](../releases/sega_genesis_av_source.c4z)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Tip%20%2F%20Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)

A lightweight, no-control Control4 DriverWorks AV source driver for the original **Sega Genesis**. It exposes **HDMI**, **Composite Video**, and **Stereo Audio (RCA)** outputs for Control4 **Watch** routing and displays crisp retro Sega Genesis 3-button controller icons across Composer Pro and Control4 Navigators — without requiring IR, IP, or Serial control.

<p align="center">
  <img src="screenshots/icons_preview.png" alt="Sega Genesis Control4 Driver Icons" width="760" />
</p>

---

## Features

- **Clean Watch Routing:** Registers as a `Media Player` (`media_player` proxy) named **Sega Genesis** when added to a room, ready to select from the **Watch** menu.
- **Original RCA & Modern HDMI Outputs:** Exposes `HDMI Out` (for RetroTINK, AV-to-HDMI converters, Analogue Mega Sg, or Sega Genesis Mini) **plus** classic `Composite Video Out` and `Stereo Audio Out` RCA connections for original Model 1 / Model 2 hardware.
- **No-Control Design:** Intentionally ignores Control4 proxy transport commands (`ReceivedFromProxy` is a no-op) since the Genesis is operated via its wired controllers and physical Power/Reset switches.
- **Full OS 3 / OS 4 & Composer Pro Icon Pack:** Includes crisp, anti-aliased Sega Genesis controller artwork at `512×512`, `300×300`, `256×256`, `128×128`, `90×90`, `70×70`, `64×64`, `32×32`, and `16×16` with both `image_source="c4z"` and `<capabilities><navigator_display_option><display_icons>`.
- **Broad OS Compatibility:** Supports Control4 OS **2.9.0+** (including OS 3 and OS 4).

---

## Quick Setup

1. Download [`sega_genesis_av_source.c4z`](../releases/sega_genesis_av_source.c4z) (or grab it from the [GitHub Releases](https://github.com/ghctim/control4drivers/releases) page) and copy it to your Composer Pro Drivers folder:
   - Windows: `Documents\Control4\Drivers\`
2. In **Composer Pro → System Design**, search **Local Drivers** for **Sega Genesis** (Manufacturer: *Sega*) and add it to the desired room. It will automatically be named **Sega Genesis** with the custom controller icon.
3. In **Connections → Audio/Video**, bind either:
   - **Sega Genesis → HDMI Out** (if using an HDMI upscaler / adapter / Genesis Mini), **or**
   - **Sega Genesis → Composite Video Out** and **Stereo Audio Out** (if using classic RCA cables).
4. Select **File → Refresh Navigators** so the custom Sega Genesis icon appears in **Watch**.

---

## Properties

| Property | Type | Default | Description |
| --- | --- | --- | --- |
| `Control Mode` | String (Read-Only) | `No Control (AV Source Only)` | Indicates the driver provides A/V routing without device control. |
| `Debug Mode` | List (`Off` / `On`) | `Off` | Enables Lua debug logging (`[Sega Genesis AV] ...`) in Composer Pro. |

---

## Connections

| ID | Name | Class | Direction | Purpose |
| --- | --- | --- | --- | --- |
| `5001` | `Media Player Proxy` | `MEDIA_PLAYER` (autobind) | Proxy | Exposes the device as a Watch source named **Sega Genesis** in Control4. |
| `2001` | `HDMI Out` | `HDMI` (Audio & Video Source) | Output | Connects to a TV, AVR, or HDMI matrix input (upscaler/adapter setups). |
| `2002` | `Composite Video Out` | `COMPOSITE` (Video Source) | Output | Connects to a composite yellow RCA video input. |
| `2003` | `Stereo Audio Out` | `STEREO` (Audio Source) | Output | Connects to a red/white RCA audio input. |

---

## Support Greenfield Solutions

These drivers are shared freely with the Control4 community. If this driver saves you time on a project, tips are always appreciated!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/greenfieldsolutions)
[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://paypal.me/ghctim)
