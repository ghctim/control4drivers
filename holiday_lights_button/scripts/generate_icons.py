#!/usr/bin/env python3
"""
Generate crisp, anti-aliased RGBA PNG icons for the Control4 Holiday Lights
Experience Button driver (On state, Off state, and Composer Pro tree icons).
Zero external dependencies (uses Python stdlib math, struct, zlib).
"""

import math
import os
import struct
import zlib

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "src",
    "www",
    "icons",
    "device",
)


def write_png(path: str, width: int, height: int, rgba: bytearray) -> None:
    def chunk(chunk_type: bytes, data: bytes) -> bytes:
        c = chunk_type + data
        return (
            struct.pack(">I", len(data))
            + c
            + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)
        )

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        start = y * stride
        raw.extend(rgba[start : start + stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def point_in_triangle(px, py, ax, ay, bx, by, cx, cy) -> bool:
    v0x, v0y = cx - ax, cy - ay
    v1x, v1y = bx - ax, by - ay
    v2x, v2y = px - ax, py - ay
    dot00 = v0x * v0x + v0y * v0y
    dot01 = v0x * v1x + v0y * v1y
    dot02 = v0x * v2x + v0y * v2y
    dot11 = v1x * v1x + v1y * v1y
    dot12 = v1x * v2x + v1y * v2y
    inv = 1.0 / (dot00 * dot11 - dot01 * dot01)
    u = (dot11 * dot02 - dot01 * dot12) * inv
    v = (dot00 * dot12 - dot01 * dot02) * inv
    return u >= 0.0 and v >= 0.0 and (u + v) <= 1.0


def dist_to_segment(px, py, ax, ay, bx, by) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    c1 = vx * wx + vy * wy
    if c1 <= 0:
        return math.hypot(px - ax, py - ay)
    c2 = vx * vx + vy * vy
    if c2 <= c1:
        return math.hypot(px - bx, py - by)
    t = c1 / c2
    return math.hypot(px - (ax + t * vx), py - (ay + t * vy))


def blend(dst, src):
    """Alpha-composite src (r,g,b,a in 0..1) over dst (r,g,b,a in 0..1)."""
    sa = src[3]
    da = dst[3]
    out_a = sa + da * (1.0 - sa)
    if out_a <= 1e-6:
        return (0.0, 0.0, 0.0, 0.0)
    r = (src[0] * sa + dst[0] * da * (1.0 - sa)) / out_a
    g = (src[1] * sa + dst[1] * da * (1.0 - sa)) / out_a
    b = (src[2] * sa + dst[2] * da * (1.0 - sa)) / out_a
    return (r, g, b, out_a)


# Tree tiers: (top_y, bottom_y, half_width) in normalized [0, 1] coords
TIERS = [
    (0.18, 0.41, 0.16),
    (0.32, 0.59, 0.25),
    (0.48, 0.77, 0.34),
]

# Festive light bulbs placed along garland arcs on the tree: (x, y, (r,g,b))
BULBS = [
    (0.45, 0.35, (1.00, 0.28, 0.28)),  # warm red
    (0.54, 0.37, (1.00, 0.84, 0.22)),  # gold
    (0.40, 0.49, (0.28, 0.78, 1.00)),  # ice blue
    (0.50, 0.52, (1.00, 0.32, 0.32)),  # red
    (0.60, 0.50, (1.00, 0.88, 0.30)),  # gold
    (0.34, 0.65, (1.00, 0.84, 0.24)),  # gold
    (0.44, 0.69, (0.35, 0.95, 0.55)),  # emerald
    (0.56, 0.69, (1.00, 0.30, 0.35)),  # red
    (0.66, 0.65, (0.32, 0.80, 1.00)),  # blue
]


def in_star(x: float, y: float, cx: float, cy: float, r_outer: float, r_inner: float) -> bool:
    dx, dy = x - cx, y - cy
    dist = math.hypot(dx, dy)
    if dist > r_outer:
        return False
    angle = math.atan2(dy, dx) + math.pi / 2.0
    if angle < 0:
        angle += 2.0 * math.pi
    sector = (angle % (2.0 * math.pi / 5.0)) / (2.0 * math.pi / 5.0)
    # 5-pointed star boundary interpolation
    t = abs(sector - 0.5) * 2.0  # 1 at outer tips, 0 at inner notches
    r_bound = r_inner + (r_outer - r_inner) * t
    return dist <= r_bound


def sample_pixel(nx: float, ny: float, is_on: bool):
    """Evaluate normalized coordinate (nx, ny) in [0, 1] -> (r, g, b, a)."""
    color = (0.0, 0.0, 0.0, 0.0)

    # Circular Control4 badge background
    dx, dy = nx - 0.5, ny - 0.5
    dist_c = math.hypot(dx, dy)
    if dist_c <= 0.47:
        if is_on:
            # Deep festive midnight-emerald gradient with subtle warm center glow
            glow = clamp(1.0 - dist_c / 0.47)
            bg = (
                0.08 + 0.14 * glow,
                0.20 + 0.16 * glow,
                0.16 + 0.08 * glow,
                1.0,
            )
            # Subtle golden ring border
            if dist_c >= 0.435:
                bg = (0.95, 0.78, 0.30, 1.0)
        else:
            # Sleek Control4 dark charcoal badge for Off state
            glow = clamp(1.0 - dist_c / 0.47)
            bg = (
                0.13 + 0.05 * glow,
                0.14 + 0.05 * glow,
                0.16 + 0.05 * glow,
                1.0,
            )
            if dist_c >= 0.435:
                bg = (0.34, 0.37, 0.41, 1.0)
        color = blend(color, bg)

    # Soft ambient aura behind tree when ON
    if is_on and dist_c < 0.43:
        aura_d = math.hypot((nx - 0.5) * 1.1, (ny - 0.50) * 1.0)
        if aura_d < 0.38:
            a = 0.24 * (1.0 - smoothstep(0.05, 0.38, aura_d))
            color = blend(color, (1.0, 0.85, 0.35, a))

    # Tree trunk
    if 0.45 <= nx <= 0.55 and 0.76 <= ny <= 0.86:
        trunk = (0.48, 0.30, 0.16, 1.0) if is_on else (0.28, 0.29, 0.32, 1.0)
        color = blend(color, trunk)

    # Tree foliage (3 layered triangles)
    in_tree = False
    for top_y, bot_y, hw in TIERS:
        if point_in_triangle(nx, ny, 0.5, top_y, 0.5 - hw, bot_y, 0.5 + hw, bot_y):
            in_tree = True
            break

    if in_tree:
        # Slight vertical & center shading
        shade = 1.0 - 0.22 * abs(nx - 0.5) / 0.34
        if is_on:
            tree_col = (0.10 * shade, 0.56 * shade, 0.26 * shade, 1.0)
        else:
            tree_col = (0.36 * shade, 0.40 * shade, 0.44 * shade, 1.0)
        color = blend(color, tree_col)

    # Star topper
    star_cx, star_cy = 0.5, 0.165
    if is_on:
        sd = math.hypot(nx - star_cx, ny - star_cy)
        if sd < 0.13:
            glow_a = 0.55 * (1.0 - smoothstep(0.02, 0.13, sd))
            color = blend(color, (1.0, 0.90, 0.38, glow_a))
    if in_star(nx, ny, star_cx, star_cy, 0.068, 0.030):
        star_col = (1.0, 0.92, 0.35, 1.0) if is_on else (0.50, 0.53, 0.57, 1.0)
        color = blend(color, star_col)

    # Holiday light bulbs & glow halos
    for bx, by, bcol in BULBS:
        bd = math.hypot(nx - bx, ny - by)
        if is_on:
            if bd < 0.085:
                ga = 0.55 * (1.0 - smoothstep(0.012, 0.085, bd))
                color = blend(color, (bcol[0], bcol[1], bcol[2], ga))
            if bd < 0.026:
                # Bright white-tinted bulb core
                core = (
                    0.55 + 0.45 * bcol[0],
                    0.55 + 0.45 * bcol[1],
                    0.55 + 0.45 * bcol[2],
                    1.0,
                )
                color = blend(color, core)
        else:
            if bd < 0.022:
                color = blend(color, (0.24, 0.26, 0.29, 1.0))

    return color


def render_icon(size: int, is_on: bool, samples: int = 3) -> bytearray:
    buf = bytearray(size * size * 4)
    inv_s = 1.0 / samples
    inv_n2 = 1.0 / (samples * samples)
    for y in range(size):
        for x in range(size):
            ar = ag = ab = aa = 0.0
            for sy in range(samples):
                ny = (y + (sy + 0.5) * inv_s) / size
                for sx in range(samples):
                    nx = (x + (sx + 0.5) * inv_s) / size
                    r, g, b, a = sample_pixel(nx, ny, is_on)
                    # Premultiplied accumulation for clean anti-aliasing
                    ar += r * a
                    ag += g * a
                    ab += b * a
                    aa += a
            aa *= inv_n2
            idx = (y * size + x) * 4
            if aa > 1e-6:
                buf[idx] = int(clamp(ar * inv_n2 / aa) * 255 + 0.5)
                buf[idx + 1] = int(clamp(ag * inv_n2 / aa) * 255 + 0.5)
                buf[idx + 2] = int(clamp(ab * inv_n2 / aa) * 255 + 0.5)
                buf[idx + 3] = int(clamp(aa) * 255 + 0.5)
            else:
                buf[idx : idx + 4] = b"\x00\x00\x00\x00"
    return buf


def main() -> None:
    sizes = [70, 90, 300, 512]
    for size in sizes:
        samples = 4 if size <= 90 else 2
        for state_name, is_on in [("on", True), ("off", False)]:
            rgba = render_icon(size, is_on=is_on, samples=samples)
            path = os.path.join(OUT_DIR, f"{state_name}_{size}.png")
            write_png(path, size, size, rgba)
            print(f"Generated {path} ({size}x{size})")

    # Composer Pro tree & default experience icons
    for size in [24, 32, 70]:
        rgba = render_icon(size, is_on=True, samples=4)
        path = os.path.join(OUT_DIR, f"experience_{size}.png")
        write_png(path, size, size, rgba)
        print(f"Generated {path} ({size}x{size})")


if __name__ == "__main__":
    main()
