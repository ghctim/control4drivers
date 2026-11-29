#!/usr/bin/env python3
"""
Generate crisp Control4 Navigator-style screenshot PNGs showing all 3
selectable Holiday Lights Experience Button icon sets (Christmas Tree,
Holiday Wreath, Chanukah Menorah) in both Off and On states.
"""

import math
import os
import sys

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


FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "W": ["10001", "10001", "10001", "10001", "10101", "11011", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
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

    # Copy individual 512px icons for all 5 sets
    for icon_set in ["tree", "wreath", "menorah", "snowman", "house"]:
        for state in ["on", "off"]:
            src = os.path.join(ROOT, "src", "www", "icons", "device", f"{icon_set}_{state}_512.png")
            dst = os.path.join(OUT_DIR, f"{icon_set}_{state}.png")
            with open(src, "rb") as f_in, open(dst, "wb") as f_out:
                f_out.write(f_in.read())
            print(f"Copied {dst}")

    # Render composite 1100x430 showcase: 5 columns x 2 rows (Off, On)
    W, H = 1100, 430
    buf = bytearray(W * H * 4)

    sets = [
        ("tree", "TREE"),
        ("wreath", "WREATH"),
        ("menorah", "MENORAH"),
        ("snowman", "SNOWMAN"),
        ("house", "HOUSE"),
    ]

    icon_size = 116
    rendered = {}
    for s, _ in sets:
        rendered[(s, False)] = gi.render_icon(icon_size, is_on=False, icon_set=s, samples=2)
        rendered[(s, True)] = gi.render_icon(icon_size, is_on=True, icon_set=s, samples=2)

    cards = []
    col_w = 196
    gap_x = 18
    start_x = (W - (5 * col_w + 4 * gap_x)) // 2
    for ci, (s_key, s_label) in enumerate(sets):
        x0 = start_x + ci * (col_w + gap_x)
        x1 = x0 + col_w
        cards.append((x0, 22, x1, 202, s_key, False, s_label, "OFF"))
        cards.append((x0, 226, x1, 406, s_key, True, s_label, "ON"))

    for y in range(H):
        for x in range(W):
            t = y / H
            col = (0.07 + 0.02 * (1.0 - t), 0.08 + 0.02 * (1.0 - t), 0.10 + 0.03 * (1.0 - t), 1.0)
            for x0, y0, x1, y1, s_key, is_on, _, _ in cards:
                d = rounded_rect_sdf(x + 0.5, y + 0.5, x0, y0, x1, y1, 18.0)
                if is_on and 0.0 < d < 22.0:
                    ga = 0.22 * (1.0 - d / 22.0) ** 2
                    col = gi.blend(col, (0.95, 0.78, 0.30, ga))
                if d <= 0.0:
                    if not is_on:
                        card_bg = (0.11, 0.13, 0.15, 1.0)
                        border_c = (0.24, 0.27, 0.31, 1.0)
                    elif s_key in ("menorah", "snowman", "house"):
                        card_bg = (0.08, 0.12, 0.22, 1.0)
                        border_c = (0.88, 0.75, 0.34, 0.85)
                    else:
                        card_bg = (0.10, 0.15, 0.13, 1.0)
                        border_c = (0.88, 0.72, 0.28, 0.85)
                    col = gi.blend(col, border_c if d >= -1.8 else card_bg)

            off = (y * W + x) * 4
            buf[off] = int(clamp(col[0]) * 255 + 0.5)
            buf[off + 1] = int(clamp(col[1]) * 255 + 0.5)
            buf[off + 2] = int(clamp(col[2]) * 255 + 0.5)
            buf[off + 3] = 255

    for x0, y0, x1, y1, s_key, is_on, title, sub in cards:
        cx = int((x0 + x1) * 0.5)
        ix0 = cx - icon_size // 2
        iy0 = y0 + 14
        icon_buf = rendered[(s_key, is_on)]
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

        draw_text(buf, W, H, title, cx, y0 + 138, 2, (236, 240, 244))
        sub_col = (242, 199, 77) if is_on else (142, 150, 162)
        draw_text(buf, W, H, sub, cx, y0 + 158, 2, sub_col)

    out_path = os.path.join(OUT_DIR, "button_states_preview.png")
    gi.write_png(out_path, W, H, buf)
    print(f"Generated {out_path} ({W}x{H})")


if __name__ == "__main__":
    main()
