#!/usr/bin/env python3
"""
Generate a crisp side-by-side Control4 Navigator-style screenshot PNG
showing the Holiday Lights Experience Button in both Off and On states.
Zero external dependencies (stdlib math, struct, zlib).
"""

import math
import os
import struct
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import generate_icons as gi  # noqa: E402

OUT_DIR = os.path.join(ROOT, "screenshots")


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def rounded_rect_sdf(px, py, x0, y0, x1, y1, r):
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    hx = (x1 - x0) * 0.5 - r
    hy = (y1 - y0) * 0.5 - r
    dx = max(abs(px - cx) - hx, 0.0)
    dy = max(abs(py - cy) - hy, 0.0)
    return math.hypot(dx, dy) - r


# Minimal crisp 5x7 pixel bitmap font for clean tile captions
FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "/": ["00001", "00010", "00100", "00100", "01000", "10000", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
}


def draw_text(buf, w, h, text, cx, y_top, scale, rgb):
    text = text.upper()
    char_w = 6 * scale
    total_w = len(text) * char_w - scale
    x_start = int(cx - total_w * 0.5)
    for idx, ch in enumerate(text):
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        gx0 = x_start + idx * char_w
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    for dy in range(scale):
                        for dx in range(scale):
                            px = gx0 + col_i * scale + dx
                            py = y_top + row_i * scale + dy
                            if 0 <= px < w and 0 <= py < h:
                                off = (py * w + px) * 4
                                buf[off] = rgb[0]
                                buf[off + 1] = rgb[1]
                                buf[off + 2] = rgb[2]
                                buf[off + 3] = 255


def main():
    os.makedirs(OUT_DIR, exist_ok=True)

    # Copy individual 512px icons as clean screenshots
    for name in ["on", "off"]:
        src = os.path.join(ROOT, "src", "www", "icons", "device", f"{name}_512.png")
        dst = os.path.join(OUT_DIR, f"button_{name}.png")
        with open(src, "rb") as f_in, open(dst, "wb") as f_out:
            f_out.write(f_in.read())
        print(f"Copied {dst}")

    # Render composite 760x380 side-by-side Control4 Navigator showcase
    W, H = 760, 380
    buf = bytearray(W * H * 4)

    cards = [
        # (x0, y0, x1, y1, is_on, title, subtitle)
        (40, 36, 360, 344, False, "HOLIDAY LIGHTS", "OFF - 0/4 ON"),
        (400, 36, 720, 344, True, "HOLIDAY LIGHTS", "ON - 4/4 ON"),
    ]

    # Pre-render 180x180 icons for fast blitting
    icon_size = 180
    icon_off = gi.render_icon(icon_size, is_on=False, samples=2)
    icon_on = gi.render_icon(icon_size, is_on=True, samples=2)

    for y in range(H):
        for x in range(W):
            # Sleek dark Control4 OS background gradient
            t = y / H
            r = 0.07 + 0.02 * (1.0 - t)
            g = 0.08 + 0.02 * (1.0 - t)
            b = 0.10 + 0.03 * (1.0 - t)
            col = (r, g, b, 1.0)

            for x0, y0, x1, y1, is_on, _, _ in cards:
                d = rounded_rect_sdf(x + 0.5, y + 0.5, x0, y0, x1, y1, 22.0)
                if is_on and 0.0 < d < 28.0:
                    # Subtle warm golden outer glow around active On card
                    ga = 0.22 * (1.0 - d / 28.0) ** 2
                    col = gi.blend(col, (0.95, 0.78, 0.30, ga))
                if d <= 0.0:
                    card_bg = (0.11, 0.13, 0.15, 1.0) if not is_on else (0.10, 0.15, 0.13, 1.0)
                    if d >= -2.0:
                        card_bg = (0.25, 0.28, 0.32, 1.0) if not is_on else (0.85, 0.70, 0.28, 0.85)
                    col = gi.blend(col, card_bg)

            off = (y * W + x) * 4
            buf[off] = int(clamp(col[0]) * 255 + 0.5)
            buf[off + 1] = int(clamp(col[1]) * 255 + 0.5)
            buf[off + 2] = int(clamp(col[2]) * 255 + 0.5)
            buf[off + 3] = 255

    # Blit icons and draw labels
    for x0, y0, x1, y1, is_on, title, sub in cards:
        cx = int((x0 + x1) * 0.5)
        ix0 = cx - icon_size // 2
        iy0 = y0 + 28
        icon_buf = icon_on if is_on else icon_off
        for iy in range(icon_size):
            for ix in range(icon_size):
                si = (iy * icon_size + ix) * 4
                sa = icon_buf[si + 3] / 255.0
                if sa <= 0.0:
                    continue
                di = ((iy0 + iy) * W + (ix0 + ix)) * 4
                sr, sg, sb = icon_buf[si] / 255.0, icon_buf[si + 1] / 255.0, icon_buf[si + 2] / 255.0
                dr, dg, db = buf[di] / 255.0, buf[di + 1] / 255.0, buf[di + 2] / 255.0
                buf[di] = int((sr * sa + dr * (1.0 - sa)) * 255 + 0.5)
                buf[di + 1] = int((sg * sa + dg * (1.0 - sa)) * 255 + 0.5)
                buf[di + 2] = int((sb * sa + db * (1.0 - sa)) * 255 + 0.5)

        draw_text(buf, W, H, title, cx, y0 + 232, 3, (238, 241, 245))
        sub_col = (242, 199, 77) if is_on else (142, 150, 162)
        draw_text(buf, W, H, sub, cx, y0 + 266, 2, sub_col)

    out_path = os.path.join(OUT_DIR, "button_states_preview.png")
    gi.write_png(out_path, W, H, buf)
    print(f"Generated {out_path} ({W}x{H})")


if __name__ == "__main__":
    main()
