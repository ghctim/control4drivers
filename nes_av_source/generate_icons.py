#!/usr/bin/env python3
"""Generate crisp, anti-aliased retro NES controller PNG icons for Control4 .c4z drivers."""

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


def composite_sdf(col: tuple[int, int, int, int], d: float, fg: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    if d >= 1.0:
        return col
    a = max(0.0, min(1.0, 0.5 - d))
    return blend(col, (fg[0], fg[1], fg[2], int(fg[3] * a)))


def render_nes_icon(size: int) -> bytes:
    """Render an iconic classic NES controller centered on a dark slate badge."""
    buf = bytearray(size * size * 4)

    # Classic NES palette
    bg_top = (42, 46, 56, 255)
    bg_bot = (24, 27, 34, 255)
    shell = (214, 212, 206, 255)       # Light NES warm gray
    shell_edge = (176, 173, 166, 255)  # Subtle outer bevel
    face = (46, 48, 52, 255)           # Charcoal inner face
    stripe = (158, 160, 164, 255)      # Middle gray horizontal bars
    dpad_dark = (22, 24, 28, 255)      # Black D-pad
    dpad_hi = (52, 55, 62, 255)        # D-pad center dimple
    btn_well = (205, 203, 198, 255)    # Light square wells behind B/A
    nes_red = (220, 38, 38, 255)       # Classic Nintendo red
    nes_red_hi = (248, 113, 113, 140)  # Button sheen
    pill_dark = (24, 26, 30, 255)      # Select / Start buttons
    select_well = (205, 203, 198, 255) # Select/Start bezel
    shadow = (0, 0, 0, 95)

    cx = size / 2.0
    cy = size / 2.0
    pad = size * 0.05
    bg_half = (size - 2 * pad) / 2.0
    bg_r = size * 0.22

    # Controller outer shell (wide rectangle, ~2.2:1 aspect ratio)
    cw = size * 0.41  # half-width
    ch = size * 0.195 # half-height
    cr = size * 0.035

    # Inner dark faceplate
    fw = cw * 0.90
    fh = ch * 0.72
    fcy = cy + ch * 0.14
    fr = size * 0.018

    # D-pad on left
    dpx = cx - cw * 0.62
    dpy = fcy + ch * 0.03
    dp_arm = cw * 0.24
    dp_thick = cw * 0.088
    dp_r = size * 0.008

    # Middle center bar area (Select/Start + gray stripes)
    mid_cx = cx - cw * 0.06
    mid_w = cw * 0.27
    stripe_h = fh * 0.16

    # Red A/B buttons on right
    btn_y = fcy + ch * 0.20
    bx = cx + cw * 0.43
    ax = cx + cw * 0.70
    btn_r = ch * 0.255
    well_hw = btn_r * 1.18

    # Small crispness tweak: omit tiny stripes below 32px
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

            # Rounded-square background badge
            d_bg = rounded_rect_sdf(px, py, cx, cy, bg_half, bg_half, bg_r)
            if d_bg > 1.0:
                col = (0, 0, 0, 0)
            else:
                alpha = max(0.0, min(1.0, 0.5 - d_bg))
                col = (grad[0], grad[1], grad[2], int(alpha * 255))

                # Subtle top highlight band
                if py < cy:
                    col = blend(col, (255, 255, 255, 14))

                # Drop shadow under controller
                d_sh = rounded_rect_sdf(px, py, cx, cy + size * 0.028, cw, ch, cr)
                col = composite_sdf(col, d_sh, shadow)

                # Controller outer gray shell
                d_shell = rounded_rect_sdf(px, py, cx, cy, cw, ch, cr)
                col = composite_sdf(col, d_shell, shell_edge)
                d_shell_in = rounded_rect_sdf(px, py, cx, cy - size * 0.004, cw * 0.96, ch * 0.93, cr)
                col = composite_sdf(col, d_shell_in, shell)

                # Dark charcoal inner face
                d_face = rounded_rect_sdf(px, py, cx, fcy, fw, fh, fr)
                col = composite_sdf(col, d_face, face)

                # Middle horizontal stripes (iconic NES look)
                if detailed:
                    for offset in (-0.70, -0.35, 0.65):
                        sy = fcy + fh * offset
                        d_st = rounded_rect_sdf(px, py, mid_cx, sy, mid_w, stripe_h * 0.55, size * 0.01)
                        col = composite_sdf(col, d_st, stripe)

                # Select / Start recessed pill well & buttons
                sw_y = fcy + fh * 0.16
                d_sw = rounded_rect_sdf(px, py, mid_cx, sw_y, mid_w, fh * 0.28, size * 0.016)
                col = composite_sdf(col, d_sw, select_well)
                for ox in (-mid_w * 0.44, mid_w * 0.44):
                    d_pill = rounded_rect_sdf(px, py, mid_cx + ox, sw_y, mid_w * 0.28, fh * 0.11, fh * 0.10)
                    col = composite_sdf(col, d_pill, pill_dark)

                # D-pad (plus shape)
                d_dp_h = rounded_rect_sdf(px, py, dpx, dpy, dp_arm, dp_thick, dp_r)
                d_dp_v = rounded_rect_sdf(px, py, dpx, dpy, dp_thick, dp_arm, dp_r)
                d_dp = min(d_dp_h, d_dp_v)
                col = composite_sdf(col, d_dp, dpad_dark)
                if detailed:
                    d_dimple = math.hypot(px - dpx, py - dpy) - dp_thick * 0.58
                    col = composite_sdf(col, d_dimple, dpad_hi)

                # B and A light gray square button wells + classic red circles
                for bx_pos in (bx, ax):
                    d_well = rounded_rect_sdf(px, py, bx_pos, btn_y, well_hw, well_hw, size * 0.018)
                    col = composite_sdf(col, d_well, btn_well)
                    d_btn = math.hypot(px - bx_pos, py - btn_y) - btn_r
                    col = composite_sdf(col, d_btn, nes_red)
                    if detailed:
                        d_hi = math.hypot(px - (bx_pos - btn_r * 0.28), py - (btn_y - btn_r * 0.28)) - btn_r * 0.34
                        col = composite_sdf(col, d_hi, nes_red_hi)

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
    """Create a clean horizontal preview strip showing 256, 128, 64, 32, 16 icons."""
    w, h = 760, 320
    buf = bytearray(w * h * 4)
    # Dark canvas
    for i in range(0, len(buf), 4):
        buf[i : i + 4] = bytes((18, 22, 29, 255))

    # Draw subtle rounded border card
    for y in range(h):
        for x in range(w):
            d = rounded_rect_sdf(x + 0.5, y + 0.5, w / 2, h / 2, w / 2 - 16, h / 2 - 16, 18)
            idx = (y * w + x) * 4
            if abs(d) < 1.0:
                buf[idx : idx + 4] = bytes((62, 68, 82, 255))
            elif d < 0:
                buf[idx : idx + 4] = bytes((26, 30, 38, 255))

    # Place 256, 128, 64, 32, 16 centered horizontally with generous spacing
    sizes = [256, 128, 64, 32, 16]
    gap = 40
    total_w = sum(sizes) + gap * (len(sizes) - 1)
    cur_x = (w - total_w) // 2
    for sz in sizes:
        oy = (h - sz) // 2
        blit_rgba(buf, w, h, icons[sz], sz, sz, cur_x, oy)
        cur_x += sz + gap

    write_png(out_path, w, h, bytes(buf))


def main() -> None:
    base = "/Users/msgreenf/.gemini/antigravity/scratch/control4drivers/nes_av_source"
    icons_dir = os.path.join(base, "src", "www", "icons")
    rendered: dict[int, bytes] = {}
    for sz in (16, 32, 64, 128, 256, 512):
        rendered[sz] = render_nes_icon(sz)

    for sz in (64, 128, 256, 512):
        write_png(os.path.join(icons_dir, f"default_{sz}.png"), sz, sz, rendered[sz])

    # Standard Composer Pro small (16x16) and large (32x32) icons
    write_png(os.path.join(icons_dir, "device_sm.png"), 16, 16, rendered[16])
    write_png(os.path.join(icons_dir, "device_lg.png"), 32, 32, rendered[32])

    # Legacy device subfolder aliases
    write_png(os.path.join(icons_dir, "devices_sm", "nes_sm.png"), 64, 64, rendered[64])
    write_png(os.path.join(icons_dir, "devices_lg", "nes_lg.png"), 256, 256, rendered[256])

    # Preview banner for README and release notes
    render_preview(os.path.join(base, "screenshots", "icons_preview.png"), rendered)
    print("NES icons and preview generated successfully.")


if __name__ == "__main__":
    main()
