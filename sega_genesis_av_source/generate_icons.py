#!/usr/bin/env python3
"""Generate crisp, anti-aliased original Sega Genesis 3-button controller PNG icons for Control4 .c4z drivers."""

import math
import os
import struct
import zlib


def write_png(path: str, width: int, height: int, rgba_bytes: bytes) -> None:
    """Write an RGBA buffer to a PNG file using stdlib zlib/struct."""
    os.makedirs(os.path.dirname(path), exist_ok=True)

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)
        raw_rows.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw_rows), 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)


def blend(bg: tuple[int, int, int, int], fg: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    fa = fg[3] / 255.0
    ba = bg[3] / 255.0
    out_a = fa + ba * (1.0 - fa)
    if out_a <= 0:
        return (0, 0, 0, 0)
    r = int((fg[0] * fa + bg[0] * ba * (1.0 - fa)) / out_a)
    g = int((fg[1] * fa + bg[1] * ba * (1.0 - fa)) / out_a)
    b = int((fg[2] * fa + bg[2] * ba * (1.0 - fa)) / out_a)
    return (r, g, b, int(out_a * 255))


def rounded_rect_sdf(px: float, py: float, cx: float, cy: float, hw: float, hh: float, r: float) -> float:
    dx = max(abs(px - cx) - (hw - r), 0.0)
    dy = max(abs(py - cy) - (hh - r), 0.0)
    return math.hypot(dx, dy) - r


def smooth_min(a: float, b: float, k: float) -> float:
    h = max(k - abs(a - b), 0.0) / k
    return min(a, b) - h * h * k * 0.25


def composite_sdf(col: tuple[int, int, int, int], d: float, fg: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    if d >= 1.0:
        return col
    a = max(0.0, min(1.0, 0.5 - d))
    return blend(col, (fg[0], fg[1], fg[2], int(fg[3] * a)))


def genesis_body_sdf(px: float, py: float, cx: float, cy: float, s: float) -> float:
    """Iconic curved boomerang silhouette of the original Sega Genesis 3-button controller."""
    # Two rounded side lobes joined smoothly by a thicker arched center bridge
    dx = abs(px - cx)
    # Left/right grip lobes
    d_lobe = math.hypot(dx - s * 0.245, (py - (cy + s * 0.015)) * 1.08) - s * 0.175
    # Center upper arch bridge
    d_bridge = rounded_rect_sdf(px, py, cx, cy - s * 0.025, s * 0.255, s * 0.145, s * 0.11)
    # Slight lower cutout between the two grips for the unmistakable Genesis boomerang look
    d_body = smooth_min(d_lobe, d_bridge, s * 0.075)
    d_cut = math.hypot(dx * 0.62, py - (cy + s * 0.30)) - s * 0.185
    return max(d_body, -d_cut)


def render_genesis_icon(size: int) -> bytes:
    """Render an iconic original Sega Genesis 3-button controller on a classic Sega blue-to-navy badge."""
    buf = bytearray(size * size * 4)

    # Classic Sega Genesis palette
    bg_top = (0, 108, 198, 255)        # Classic Sega royal blue
    bg_bot = (10, 32, 72, 255)         # Deep midnight navy
    body_edge = (18, 20, 26, 255)      # Outer dark rim
    body_fill = (34, 37, 44, 255)      # Matte charcoal-black shell
    body_hi = (68, 73, 84, 150)        # Subtle inner contour highlight
    accent_red = (224, 48, 48, 255)    # Classic Model 1 Genesis red stripe accent
    accent_silver = (196, 204, 214, 255)
    dpad_well = (16, 18, 22, 255)      # Circular D-pad recess
    dpad_fill = (52, 56, 66, 255)      # Raised D-pad disk
    dpad_cross = (24, 26, 32, 255)     # Cross indentation
    start_btn = (222, 228, 236, 255)   # Iconic curved light START button
    start_edge = (120, 130, 146, 255)
    btn_well = (20, 22, 28, 255)       # Slanted recess behind A/B/C
    btn_face = (70, 75, 88, 255)       # Glossy dark gray A/B/C buttons
    btn_ring = (148, 156, 170, 255)    # Crisp ring so A/B/C pop cleanly
    btn_hi = (230, 236, 246, 135)      # Top-left specular sheen
    shadow = (0, 0, 0, 110)

    cx = size / 2.0
    cy = size / 2.0
    pad = size * 0.05
    bg_half = (size - 2 * pad) / 2.0
    bg_r = size * 0.22

    # Controller layout anchor
    ccy = cy + size * 0.02

    # D-pad (left lobe)
    dpx = cx - size * 0.225
    dpy = ccy + size * 0.015
    dp_well_r = size * 0.115
    dp_r = size * 0.095

    # Curved START button (center upper-ish)
    stx = cx
    sty = ccy - size * 0.02
    st_hw = size * 0.068
    st_hh = size * 0.026

    # Iconic slanted A / B / C buttons on right lobe
    btns = [
        (cx + size * 0.138, ccy + size * 0.072),  # A
        (cx + size * 0.225, ccy + size * 0.016),  # B
        (cx + size * 0.308, ccy - size * 0.042),  # C
    ]
    btn_r = size * 0.040
    detailed = size >= 32

    for y in range(size):
        t_y = y / max(size - 1, 1)
        grad = (
            int(bg_top[0] * (1 - t_y) + bg_bot[0] * t_y),
            int(bg_top[1] * (1 - t_y) + bg_bot[1] * t_y),
            int(bg_top[2] * (1 - t_y) + bg_bot[2] * t_y),
            255,
        )
        for x in range(size):
            px = x + 0.5
            py = y + 0.5

            # Outer rounded-square badge
            d_bg = rounded_rect_sdf(px, py, cx, cy, bg_half, bg_half, bg_r)
            if d_bg > 1.0:
                col = (0, 0, 0, 0)
            else:
                alpha = max(0.0, min(1.0, 0.5 - d_bg))
                col = (grad[0], grad[1], grad[2], int(alpha * 255))

                # Subtle glossy top highlight
                if py < cy:
                    col = blend(col, (255, 255, 255, 22))

                # Drop shadow under controller
                d_sh = genesis_body_sdf(px, py, cx, ccy + size * 0.032, size)
                col = composite_sdf(col, d_sh, shadow)

                # Controller outer rim + matte shell
                d_body = genesis_body_sdf(px, py, cx, ccy, size)
                col = composite_sdf(col, d_body, body_edge)
                d_inner = genesis_body_sdf(px, py, cx, ccy - size * 0.004, size * 0.945)
                col = composite_sdf(col, d_inner, body_fill)

                # Top subtle bevel sheen
                if detailed and py < ccy - size * 0.06:
                    d_hi = max(d_inner, -(d_inner + size * 0.018))
                    col = composite_sdf(col, d_hi, body_hi)

                # Iconic red/silver Genesis accent bar along top-center ridge
                d_red = rounded_rect_sdf(px, py, cx, ccy - size * 0.118, size * 0.125, size * 0.012, size * 0.008)
                col = composite_sdf(col, d_red, accent_red)
                if detailed:
                    d_sil = rounded_rect_sdf(px, py, cx, ccy - size * 0.092, size * 0.088, size * 0.008, size * 0.006)
                    col = composite_sdf(col, d_sil, accent_silver)

                # Circular 8-way D-pad recess & raised disk
                d_dpw = math.hypot(px - dpx, py - dpy) - dp_well_r
                col = composite_sdf(col, d_dpw, dpad_well)
                d_dp = math.hypot(px - dpx, py - dpy) - dp_r
                col = composite_sdf(col, d_dp, dpad_fill)
                # Subtle cross on D-pad
                dp_arm = dp_r * 0.78
                dp_th = dp_r * 0.25
                d_ch = rounded_rect_sdf(px, py, dpx, dpy, dp_arm, dp_th, size * 0.006)
                d_cv = rounded_rect_sdf(px, py, dpx, dpy, dp_th, dp_arm, size * 0.006)
                col = composite_sdf(col, min(d_ch, d_cv), dpad_cross)

                # Center curved white/light-gray START button
                d_st_out = rounded_rect_sdf(px, py, stx, sty, st_hw + size * 0.006, st_hh + size * 0.006, st_hh)
                col = composite_sdf(col, d_st_out, start_edge)
                d_st = rounded_rect_sdf(px, py, stx, sty, st_hw, st_hh, st_hh * 0.9)
                col = composite_sdf(col, d_st, start_btn)

                # Slanted capsule recess behind A/B/C buttons
                # Rotate coordinates by -33 deg around B button
                ang = math.radians(33)
                rx = (px - btns[1][0]) * math.cos(ang) - (py - btns[1][1]) * math.sin(ang)
                ry = (px - btns[1][0]) * math.sin(ang) + (py - btns[1][1]) * math.cos(ang)
                d_slot = rounded_rect_sdf(rx, ry, 0.0, 0.0, size * 0.132, size * 0.058, size * 0.056)
                col = composite_sdf(col, d_slot, btn_well)

                # Three iconic buttons: A, B, C
                for bx, by in btns:
                    d_br = math.hypot(px - bx, py - by) - (btn_r + size * 0.006)
                    col = composite_sdf(col, d_br, btn_ring)
                    d_bf = math.hypot(px - bx, py - by) - btn_r
                    col = composite_sdf(col, d_bf, btn_face)
                    if detailed:
                        d_bhi = math.hypot(px - (bx - btn_r * 0.28), py - (by - btn_r * 0.28)) - btn_r * 0.36
                        col = composite_sdf(col, d_bhi, btn_hi)

            idx = (y * size + x) * 4
            buf[idx : idx + 4] = bytes(col)

    return bytes(buf)


def blit_rgba(dst: bytearray, dst_w: int, dst_h: int, src: bytes, src_w: int, src_h: int, ox: int, oy: int) -> None:
    for y in range(src_h):
        dy = oy + y
        if dy < 0 or dy >= dst_h:
            continue
        for x in range(src_w):
            dx = ox + x
            if dx < 0 or dx >= dst_w:
                continue
            si = (y * src_w + x) * 4
            di = (dy * dst_w + dx) * 4
            fg = (src[si], src[si + 1], src[si + 2], src[si + 3])
            if fg[3] == 0:
                continue
            bg = (dst[di], dst[di + 1], dst[di + 2], dst[di + 3])
            out = blend(bg, fg)
            dst[di : di + 4] = bytes(out)


def render_preview(out_path: str, icons: dict[int, bytes]) -> None:
    """Create a clean horizontal preview strip showing 256, 128, 70, 32, 16 icons."""
    w, h = 760, 320
    buf = bytearray(w * h * 4)
    for i in range(0, len(buf), 4):
        buf[i : i + 4] = bytes((14, 18, 26, 255))

    for y in range(h):
        for x in range(w):
            d = rounded_rect_sdf(x + 0.5, y + 0.5, w / 2, h / 2, w / 2 - 16, h / 2 - 16, 18)
            idx = (y * w + x) * 4
            if abs(d) < 1.0:
                buf[idx : idx + 4] = bytes((52, 72, 104, 255))
            elif d < 0:
                buf[idx : idx + 4] = bytes((20, 26, 38, 255))

    sizes = [256, 128, 70, 32, 16]
    gap = 38
    total_w = sum(sizes) + gap * (len(sizes) - 1)
    cur_x = (w - total_w) // 2
    for sz in sizes:
        oy = (h - sz) // 2
        blit_rgba(buf, w, h, icons[sz], sz, sz, cur_x, oy)
        cur_x += sz + gap

    write_png(out_path, w, h, bytes(buf))


def main() -> None:
    base = "/Users/msgreenf/.gemini/antigravity/scratch/control4drivers/sega_genesis_av_source"
    icons_dir = os.path.join(base, "src", "www", "icons")
    rendered: dict[int, bytes] = {}
    for sz in (16, 32, 64, 70, 90, 128, 256, 300, 512):
        rendered[sz] = render_genesis_icon(sz)

    for sz in (64, 70, 90, 128, 256, 300, 512):
        write_png(os.path.join(icons_dir, f"default_{sz}.png"), sz, sz, rendered[sz])

    # Standard Composer Pro small (16x16) and large (32x32) icons
    write_png(os.path.join(icons_dir, "device_sm.png"), 16, 16, rendered[16])
    write_png(os.path.join(icons_dir, "device_lg.png"), 32, 32, rendered[32])

    # Legacy device subfolder aliases
    write_png(os.path.join(icons_dir, "devices_sm", "sega_genesis_sm.png"), 64, 64, rendered[64])
    write_png(os.path.join(icons_dir, "devices_lg", "sega_genesis_lg.png"), 256, 256, rendered[256])

    # Preview banner for README and release notes
    render_preview(os.path.join(base, "screenshots", "icons_preview.png"), rendered)
    print("Sega Genesis icons and preview generated successfully.")


if __name__ == "__main__":
    main()
