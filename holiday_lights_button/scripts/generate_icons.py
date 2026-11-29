#!/usr/bin/env python3
"""
Generate crisp, anti-aliased RGBA PNG icons for the Control4 Holiday Lights
Experience Button driver (Greenfield Solutions).

Icon sets generated (each with On and Off states in 70, 90, 300, 512 px):
  1. tree    - Christmas Tree (evergreen tree, star topper, multicolor lights)
  2. wreath  - Holiday Wreath (evergreen wreath, crimson bow, warm glowing bulbs)
  3. menorah - Chanukah Menorah (9-branch Hanukkiah, candles, glowing flames)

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
        raw.append(0)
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
    sa = src[3]
    da = dst[3]
    out_a = sa + da * (1.0 - sa)
    if out_a <= 1e-6:
        return (0.0, 0.0, 0.0, 0.0)
    r = (src[0] * sa + dst[0] * da * (1.0 - sa)) / out_a
    g = (src[1] * sa + dst[1] * da * (1.0 - sa)) / out_a
    b = (src[2] * sa + dst[2] * da * (1.0 - sa)) / out_a
    return (r, g, b, out_a)


def badge_bg(nx: float, ny: float, is_on: bool, theme: str):
    dx, dy = nx - 0.5, ny - 0.5
    dist_c = math.hypot(dx, dy)
    if dist_c > 0.47:
        return (0.0, 0.0, 0.0, 0.0)

    glow = clamp(1.0 - dist_c / 0.47)
    if not is_on:
        if dist_c >= 0.435:
            return (0.34, 0.37, 0.41, 1.0)
        return (0.13 + 0.05 * glow, 0.14 + 0.05 * glow, 0.16 + 0.05 * glow, 1.0)

    if theme == "menorah":
        # Royal midnight blue & silver-gold Chanukah badge
        if dist_c >= 0.435:
            return (0.94, 0.80, 0.38, 1.0)
        return (0.06 + 0.09 * glow, 0.13 + 0.16 * glow, 0.30 + 0.22 * glow, 1.0)
    elif theme == "wreath":
        # Deep warm holiday burgundy-emerald badge
        if dist_c >= 0.435:
            return (0.95, 0.78, 0.30, 1.0)
        return (0.12 + 0.12 * glow, 0.18 + 0.12 * glow, 0.15 + 0.07 * glow, 1.0)
    elif theme == "snowman":
        # Frosty winter sky blue badge with warm gold ring
        if dist_c >= 0.435:
            return (0.95, 0.82, 0.36, 1.0)
        return (0.08 + 0.12 * glow, 0.22 + 0.22 * glow, 0.38 + 0.24 * glow, 1.0)
    elif theme == "house":
        # Starry winter midnight-indigo badge with warm gold ring
        if dist_c >= 0.435:
            return (0.95, 0.80, 0.34, 1.0)
        return (0.06 + 0.08 * glow, 0.10 + 0.12 * glow, 0.24 + 0.18 * glow, 1.0)
    else:
        # Deep festive midnight-emerald badge
        if dist_c >= 0.435:
            return (0.95, 0.78, 0.30, 1.0)
        return (0.08 + 0.14 * glow, 0.20 + 0.16 * glow, 0.16 + 0.08 * glow, 1.0)


# =============================================================================
# 1. CHRISTMAS TREE ICON
# =============================================================================
TIERS = [
    (0.18, 0.41, 0.16),
    (0.32, 0.59, 0.25),
    (0.48, 0.77, 0.34),
]

TREE_BULBS = [
    (0.45, 0.35, (1.00, 0.28, 0.28)),
    (0.54, 0.37, (1.00, 0.84, 0.22)),
    (0.40, 0.49, (0.28, 0.78, 1.00)),
    (0.50, 0.52, (1.00, 0.32, 0.32)),
    (0.60, 0.50, (1.00, 0.88, 0.30)),
    (0.34, 0.65, (1.00, 0.84, 0.24)),
    (0.44, 0.69, (0.35, 0.95, 0.55)),
    (0.56, 0.69, (1.00, 0.30, 0.35)),
    (0.66, 0.65, (0.32, 0.80, 1.00)),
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
    t = abs(sector - 0.5) * 2.0
    r_bound = r_inner + (r_outer - r_inner) * t
    return dist <= r_bound


def sample_tree(nx: float, ny: float, is_on: bool):
    color = badge_bg(nx, ny, is_on, "tree")
    if color[3] == 0.0:
        return color

    if is_on:
        aura_d = math.hypot((nx - 0.5) * 1.1, (ny - 0.50) * 1.0)
        if aura_d < 0.38:
            a = 0.24 * (1.0 - smoothstep(0.05, 0.38, aura_d))
            color = blend(color, (1.0, 0.85, 0.35, a))

    # Trunk
    if 0.45 <= nx <= 0.55 and 0.76 <= ny <= 0.86:
        trunk = (0.48, 0.30, 0.16, 1.0) if is_on else (0.28, 0.29, 0.32, 1.0)
        color = blend(color, trunk)

    # Foliage
    in_tree = False
    for top_y, bot_y, hw in TIERS:
        if point_in_triangle(nx, ny, 0.5, top_y, 0.5 - hw, bot_y, 0.5 + hw, bot_y):
            in_tree = True
            break

    if in_tree:
        shade = 1.0 - 0.22 * abs(nx - 0.5) / 0.34
        tree_col = (0.10 * shade, 0.56 * shade, 0.26 * shade, 1.0) if is_on else (0.36 * shade, 0.40 * shade, 0.44 * shade, 1.0)
        color = blend(color, tree_col)

    # Star
    star_cx, star_cy = 0.5, 0.165
    if is_on:
        sd = math.hypot(nx - star_cx, ny - star_cy)
        if sd < 0.13:
            glow_a = 0.55 * (1.0 - smoothstep(0.02, 0.13, sd))
            color = blend(color, (1.0, 0.90, 0.38, glow_a))
    if in_star(nx, ny, star_cx, star_cy, 0.068, 0.030):
        star_col = (1.0, 0.92, 0.35, 1.0) if is_on else (0.50, 0.53, 0.57, 1.0)
        color = blend(color, star_col)

    # Bulbs
    for bx, by, bcol in TREE_BULBS:
        bd = math.hypot(nx - bx, ny - by)
        if is_on:
            if bd < 0.085:
                ga = 0.55 * (1.0 - smoothstep(0.012, 0.085, bd))
                color = blend(color, (bcol[0], bcol[1], bcol[2], ga))
            if bd < 0.026:
                core = (0.55 + 0.45 * bcol[0], 0.55 + 0.45 * bcol[1], 0.55 + 0.45 * bcol[2], 1.0)
                color = blend(color, core)
        else:
            if bd < 0.022:
                color = blend(color, (0.24, 0.26, 0.29, 1.0))

    return color


# =============================================================================
# 2. HOLIDAY WREATH ICON
# =============================================================================
WREATH_BULBS = []
for _i in range(10):
    _ang = (_i / 10.0) * 2.0 * math.pi - math.pi / 2.0
    # Skip bottom-center where the bow sits
    if abs(_ang - math.pi / 2.0) < 0.35:
        continue
    _r = 0.245 + (0.018 if _i % 2 == 0 else -0.018)
    _col = (1.00, 0.88, 0.30) if _i % 2 == 0 else (1.00, 0.32, 0.32)
    WREATH_BULBS.append((0.5 + _r * math.cos(_ang), 0.48 + _r * math.sin(_ang), _col))


def sample_wreath(nx: float, ny: float, is_on: bool):
    color = badge_bg(nx, ny, is_on, "wreath")
    if color[3] == 0.0:
        return color

    cx, cy = 0.5, 0.48
    dx, dy = nx - cx, ny - cy
    r = math.hypot(dx, dy)
    ang = math.atan2(dy, dx)

    # Warm ambient halo behind wreath when ON
    if is_on and abs(r - 0.245) < 0.16:
        ga = 0.22 * (1.0 - smoothstep(0.04, 0.16, abs(r - 0.245)))
        color = blend(color, (1.0, 0.86, 0.36, ga))

    # Scalloped evergreen foliage ring (12 pine bough lobes)
    scallop = 0.022 * math.sin(ang * 12.0)
    r_inner = 0.155 + 0.010 * math.cos(ang * 12.0)
    r_outer = 0.330 + scallop
    if r_inner <= r <= r_outer:
        # Depth shading across ring thickness
        ring_t = (r - r_inner) / (r_outer - r_inner)
        depth = 0.72 + 0.32 * math.sin(ring_t * math.pi)
        bough_tex = 0.90 + 0.10 * math.cos(ang * 24.0 + ring_t * 3.0)
        shade = depth * bough_tex
        if is_on:
            wreath_col = (0.09 * shade, 0.58 * shade, 0.25 * shade, 1.0)
        else:
            wreath_col = (0.35 * shade, 0.39 * shade, 0.43 * shade, 1.0)
        color = blend(color, wreath_col)

    # Golden/garland ribbon twist around wreath
    garland_r = 0.245 + 0.045 * math.sin(ang * 6.0)
    if r_inner + 0.01 <= r <= r_outer - 0.01 and abs(r - garland_r) < 0.013:
        gcol = (0.95, 0.78, 0.28, 0.85) if is_on else (0.48, 0.51, 0.55, 0.70)
        color = blend(color, gcol)

    # Crimson ribbon bow at the bottom of the wreath
    bx, by = 0.5, 0.735
    # Ribbon tails
    tail_l = dist_to_segment(nx, ny, bx - 0.02, by + 0.01, bx - 0.095, by + 0.125) < 0.026
    tail_r = dist_to_segment(nx, ny, bx + 0.02, by + 0.01, bx + 0.095, by + 0.125) < 0.026
    if tail_l or tail_r:
        tcol = (0.76, 0.11, 0.16, 1.0) if is_on else (0.32, 0.34, 0.38, 1.0)
        color = blend(color, tcol)

    # Bow loops (left & right rounded triangles/ellipses)
    loop_l = point_in_triangle(nx, ny, bx, by, bx - 0.13, by - 0.065, bx - 0.12, by + 0.055)
    loop_r = point_in_triangle(nx, ny, bx, by, bx + 0.13, by - 0.065, bx + 0.12, by + 0.055)
    if loop_l or loop_r:
        bcol = (0.90, 0.16, 0.20, 1.0) if is_on else (0.44, 0.47, 0.51, 1.0)
        color = blend(color, bcol)

    # Bow center knot
    if math.hypot(nx - bx, ny - by) < 0.036:
        kcol = (0.98, 0.24, 0.26, 1.0) if is_on else (0.50, 0.53, 0.57, 1.0)
        color = blend(color, kcol)

    # Glowing bulbs around the wreath
    for lx, ly, lcol in WREATH_BULBS:
        bd = math.hypot(nx - lx, ny - ly)
        if is_on:
            if bd < 0.082:
                ga = 0.56 * (1.0 - smoothstep(0.012, 0.082, bd))
                color = blend(color, (lcol[0], lcol[1], lcol[2], ga))
            if bd < 0.024:
                core = (0.55 + 0.45 * lcol[0], 0.55 + 0.45 * lcol[1], 0.55 + 0.45 * lcol[2], 1.0)
                color = blend(color, core)
        else:
            if bd < 0.020:
                color = blend(color, (0.24, 0.26, 0.29, 1.0))

    return color


# =============================================================================
# 3. CHANUKAH MENORAH (9-BRANCH HANUKKIAH) ICON
# =============================================================================
# 9 candle x-positions: 4 left, 1 center shamash (taller), 4 right
MENORAH_BRANCH_OFFSETS = [-0.30, -0.225, -0.15, -0.075, 0.0, 0.075, 0.15, 0.225, 0.30]


def sample_menorah(nx: float, ny: float, is_on: bool):
    color = badge_bg(nx, ny, is_on, "menorah")
    if color[3] == 0.0:
        return color

    # Soft golden candlelight aura across the top when ON
    if is_on:
        aura_d = math.hypot((nx - 0.5) * 0.9, (ny - 0.34) * 1.45)
        if aura_d < 0.38:
            a = 0.26 * (1.0 - smoothstep(0.04, 0.38, aura_d))
            color = blend(color, (1.0, 0.86, 0.38, a))

    gold_hi = (0.98, 0.84, 0.36, 1.0) if is_on else (0.52, 0.55, 0.59, 1.0)
    gold_lo = (0.80, 0.62, 0.20, 1.0) if is_on else (0.38, 0.41, 0.45, 1.0)

    def metal_col(x_ref):
        t = clamp(abs(nx - x_ref) / 0.022)
        return (
            gold_hi[0] * (1.0 - 0.22 * t) + gold_lo[0] * (0.22 * t),
            gold_hi[1] * (1.0 - 0.22 * t) + gold_lo[1] * (0.22 * t),
            gold_hi[2] * (1.0 - 0.22 * t) + gold_lo[2] * (0.22 * t),
            1.0,
        )

    # 1. Curved semicircular branches (4 pairs centered at (0.5, 0.44))
    cy_arc = 0.44
    dx = nx - 0.5
    dy = ny - cy_arc
    r_arc = math.hypot(dx, dy)
    for br_r in [0.075, 0.15, 0.225, 0.30]:
        if dy >= 0.0 and abs(r_arc - br_r) < 0.015:
            color = blend(color, gold_hi if (r_arc < br_r) else gold_lo)

    # 2. Central vertical stem (shamash pillar)
    if abs(nx - 0.5) <= 0.019 and 0.37 <= ny <= 0.78:
        color = blend(color, metal_col(0.5))

    # 3. Stepped base pedestal
    if (0.76 <= ny <= 0.805 and 0.40 <= nx <= 0.60) or (0.80 <= ny <= 0.845 and 0.33 <= nx <= 0.67):
        color = blend(color, gold_hi if ny < 0.805 else gold_lo)

    # 4. Candle cups, candles, and flames
    for offset in MENORAH_BRANCH_OFFSETS:
        cx = 0.5 + offset
        is_shamash = (offset == 0.0)
        cup_y = 0.38 if is_shamash else 0.44
        candle_top = 0.27 if is_shamash else 0.34

        # Candle cup
        if abs(nx - cx) <= 0.025 and cup_y - 0.012 <= ny <= cup_y + 0.014:
            color = blend(color, gold_hi)

        # Candle body (crisp white/ice-blue wax when On, muted grey when Off)
        if abs(nx - cx) <= 0.015 and candle_top <= ny <= cup_y - 0.010:
            candle_col = (0.94, 0.96, 1.00, 1.0) if is_on else (0.44, 0.47, 0.51, 1.0)
            color = blend(color, candle_col)

        # Flame (teardrop shape + warm glow halo when On)
        flame_cy = candle_top - 0.036
        if is_on:
            fd = math.hypot(nx - cx, ny - flame_cy)
            if fd < 0.075:
                ga = 0.52 * (1.0 - smoothstep(0.010, 0.075, fd))
                color = blend(color, (1.0, 0.76, 0.22, ga))

            # Teardrop flame check: narrow at top, rounded at bottom
            fy = (ny - flame_cy) / 0.036  # -1 at tip, +1 at base
            if -1.05 <= fy <= 0.85:
                # Width profile peaks near bottom (fy ~ 0.3) and tapers to tip (fy = -1)
                w_prof = 0.017 * math.sqrt(clamp((fy + 1.05) / 1.90)) * clamp((0.95 - fy) / 0.75)
                if abs(nx - cx) <= w_prof:
                    # Bright white-yellow inner core, golden-orange outer edge
                    core_t = clamp(abs(nx - cx) / max(w_prof, 1e-4))
                    fcol = (
                        1.0,
                        0.96 - 0.26 * core_t,
                        0.72 - 0.52 * core_t,
                        1.0,
                    )
                    color = blend(color, fcol)
        else:
            # Tiny unlit wick
            if abs(nx - cx) <= 0.005 and candle_top - 0.018 <= ny <= candle_top:
                color = blend(color, (0.25, 0.27, 0.30, 1.0))

    return color


# =============================================================================
# 4. SNOWMAN ICON
# =============================================================================
SNOWMAN_LIGHTS = [
    (0.30, 0.43, (1.00, 0.32, 0.32)),
    (0.24, 0.38, (1.00, 0.86, 0.28)),
    (0.70, 0.43, (0.34, 0.84, 1.00)),
    (0.76, 0.38, (1.00, 0.86, 0.28)),
    (0.41, 0.67, (1.00, 0.88, 0.32)),
    (0.59, 0.67, (0.38, 0.94, 0.56)),
]

SNOWFLAKES = [
    (0.22, 0.26), (0.78, 0.25), (0.18, 0.58), (0.82, 0.58), (0.28, 0.78), (0.74, 0.78),
]


def sample_snowman(nx: float, ny: float, is_on: bool):
    color = badge_bg(nx, ny, is_on, "snowman")
    if color[3] == 0.0:
        return color

    # Soft frosty glow behind snowman when ON
    if is_on:
        aura_d = math.hypot((nx - 0.5) * 1.0, (ny - 0.56) * 1.0)
        if aura_d < 0.38:
            a = 0.26 * (1.0 - smoothstep(0.05, 0.38, aura_d))
            color = blend(color, (0.78, 0.92, 1.0, a))

    # Gentle snowfall dots in background when ON
    if is_on:
        for sx, sy in SNOWFLAKES:
            if math.hypot(nx - sx, ny - sy) < 0.015:
                color = blend(color, (0.92, 0.96, 1.0, 0.75))

    # Stick arms
    arm_l = dist_to_segment(nx, ny, 0.37, 0.52, 0.22, 0.41) < 0.014 or dist_to_segment(nx, ny, 0.26, 0.44, 0.24, 0.37) < 0.010
    arm_r = dist_to_segment(nx, ny, 0.63, 0.52, 0.78, 0.41) < 0.014 or dist_to_segment(nx, ny, 0.74, 0.44, 0.76, 0.37) < 0.010
    if arm_l or arm_r:
        acol = (0.48, 0.30, 0.16, 1.0) if is_on else (0.34, 0.37, 0.41, 1.0)
        color = blend(color, acol)

    # Three snowballs: bottom, middle, head
    balls = [
        (0.50, 0.71, 0.165),
        (0.50, 0.51, 0.125),
        (0.50, 0.34, 0.095),
    ]
    for cx, cy, r in balls:
        d = math.hypot(nx - cx, ny - cy)
        if d <= r:
            # Subtle 3D spherical shading
            light_d = math.hypot((nx - (cx - r * 0.28)) / r, (ny - (cy - r * 0.28)) / r)
            shade = clamp(1.0 - 0.24 * light_d, 0.72, 1.0)
            if is_on:
                scol = (0.94 * shade, 0.97 * shade, 1.00 * shade, 1.0)
            else:
                scol = (0.48 * shade, 0.52 * shade, 0.56 * shade, 1.0)
            color = blend(color, scol)

    # Crimson scarf around neck + hanging tail
    scarf_neck = (0.39 <= nx <= 0.61 and 0.405 <= ny <= 0.455)
    scarf_tail = (0.53 <= nx <= 0.60 and 0.44 <= ny <= 0.56)
    if scarf_neck or scarf_tail:
        sc_col = (0.88, 0.16, 0.20, 1.0) if is_on else (0.36, 0.39, 0.43, 1.0)
        # Gold stripe accent on scarf
        if is_on and (0.422 <= ny <= 0.435 or (scarf_tail and 0.52 <= ny <= 0.535)):
            sc_col = (0.98, 0.82, 0.28, 1.0)
        color = blend(color, sc_col)

    # Top hat (brim + crown + red ribbon band)
    if (0.37 <= nx <= 0.63 and 0.245 <= ny <= 0.275) or (0.415 <= nx <= 0.585 and 0.145 <= ny <= 0.25):
        hcol = (0.14, 0.16, 0.20, 1.0) if is_on else (0.28, 0.30, 0.34, 1.0)
        if is_on and 0.22 <= ny <= 0.245 and 0.415 <= nx <= 0.585:
            hcol = (0.88, 0.16, 0.20, 1.0)
        color = blend(color, hcol)

    # Eyes & buttons
    for ex, ey, er in [(0.465, 0.32, 0.015), (0.535, 0.32, 0.015), (0.50, 0.51, 0.016), (0.50, 0.57, 0.016), (0.50, 0.66, 0.017)]:
        if math.hypot(nx - ex, ny - ey) < er:
            color = blend(color, (0.12, 0.14, 0.18, 1.0) if is_on else (0.24, 0.26, 0.30, 1.0))

    # Carrot nose
    if point_in_triangle(nx, ny, 0.50, 0.34, 0.50, 0.368, 0.585, 0.354):
        color = blend(color, (0.98, 0.52, 0.12, 1.0) if is_on else (0.42, 0.45, 0.49, 1.0))

    # Festive glowing lights on arms & snow
    for lx, ly, lcol in SNOWMAN_LIGHTS:
        bd = math.hypot(nx - lx, ny - ly)
        if is_on:
            if bd < 0.075:
                ga = 0.56 * (1.0 - smoothstep(0.010, 0.075, bd))
                color = blend(color, (lcol[0], lcol[1], lcol[2], ga))
            if bd < 0.022:
                core = (0.55 + 0.45 * lcol[0], 0.55 + 0.45 * lcol[1], 0.55 + 0.45 * lcol[2], 1.0)
                color = blend(color, core)
        else:
            if bd < 0.016:
                color = blend(color, (0.24, 0.26, 0.30, 1.0))

    return color


# =============================================================================
# 5. HOUSE WITH HOLIDAY LIGHTS ICON
# =============================================================================
HOUSE_LIGHTS = [
    # Left roof slope
    (0.22, 0.48, (1.00, 0.30, 0.30)),
    (0.29, 0.41, (1.00, 0.86, 0.26)),
    (0.36, 0.34, (0.30, 0.82, 1.00)),
    (0.43, 0.27, (0.36, 0.94, 0.54)),
    # Roof peak
    (0.50, 0.20, (1.00, 0.88, 0.30)),
    # Right roof slope
    (0.57, 0.27, (1.00, 0.30, 0.30)),
    (0.64, 0.34, (1.00, 0.86, 0.26)),
    (0.71, 0.41, (0.30, 0.82, 1.00)),
    (0.78, 0.48, (0.36, 0.94, 0.54)),
    # Horizontal eave line
    (0.30, 0.51, (0.36, 0.94, 0.54)),
    (0.40, 0.51, (1.00, 0.30, 0.30)),
    (0.50, 0.51, (1.00, 0.88, 0.30)),
    (0.60, 0.51, (0.30, 0.82, 1.00)),
    (0.70, 0.51, (1.00, 0.30, 0.30)),
]


def sample_house(nx: float, ny: float, is_on: bool):
    color = badge_bg(nx, ny, is_on, "house")
    if color[3] == 0.0:
        return color

    # Soft warm ambient glow around house when ON
    if is_on:
        aura_d = math.hypot((nx - 0.5) * 0.95, (ny - 0.54) * 1.1)
        if aura_d < 0.40:
            a = 0.24 * (1.0 - smoothstep(0.06, 0.40, aura_d))
            color = blend(color, (1.0, 0.84, 0.38, a))

    # Ground snow bank inside lower circle (clipped inside golden ring)
    if ny >= 0.77 and math.hypot(nx - 0.5, ny - 0.5) < 0.435:
        gcol = (0.86, 0.92, 0.98, 1.0) if is_on else (0.30, 0.33, 0.37, 1.0)
        color = blend(color, gcol)

    # Chimney (right side of roof)
    if 0.62 <= nx <= 0.70 and 0.25 <= ny <= 0.42:
        ch_col = (0.56, 0.24, 0.22, 1.0) if is_on else (0.36, 0.39, 0.43, 1.0)
        color = blend(color, ch_col)

    # House main body
    if 0.24 <= nx <= 0.76 and 0.49 <= ny <= 0.79:
        wall_col = (0.24, 0.32, 0.46, 1.0) if is_on else (0.34, 0.37, 0.41, 1.0)
        color = blend(color, wall_col)

    # Roof triangle (gable)
    if point_in_triangle(nx, ny, 0.50, 0.19, 0.16, 0.52, 0.84, 0.52):
        roof_col = (0.18, 0.24, 0.36, 1.0) if is_on else (0.42, 0.45, 0.50, 1.0)
        # Snow trim along top edge of roof
        d_left = dist_to_segment(nx, ny, 0.50, 0.19, 0.16, 0.52)
        d_right = dist_to_segment(nx, ny, 0.50, 0.19, 0.84, 0.52)
        if min(d_left, d_right) < 0.022:
            roof_col = (0.92, 0.96, 1.0, 1.0) if is_on else (0.52, 0.56, 0.60, 1.0)
        color = blend(color, roof_col)

    # Front door (center)
    if 0.45 <= nx <= 0.55 and 0.62 <= ny <= 0.79:
        dcol = (0.58, 0.20, 0.18, 1.0) if is_on else (0.26, 0.28, 0.32, 1.0)
        color = blend(color, dcol)
        # Mini wreath on the front door!
        wd = math.hypot(nx - 0.50, ny - 0.68)
        if 0.012 <= wd <= 0.028:
            color = blend(color, (0.14, 0.64, 0.28, 1.0) if is_on else (0.38, 0.41, 0.45, 1.0))

    # Left & Right glowing windows with windowpanes
    windows = [
        (0.29, 0.57, 0.40, 0.68),
        (0.60, 0.57, 0.71, 0.68),
    ]
    for wx0, wy0, wx1, wy1 in windows:
        if is_on:
            wcx, wcy = (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5
            wd = math.hypot(nx - wcx, ny - wcy)
            if wd < 0.12:
                ga = 0.28 * (1.0 - smoothstep(0.04, 0.12, wd))
                color = blend(color, (1.0, 0.86, 0.36, ga))
        if wx0 <= nx <= wx1 and wy0 <= ny <= wy1:
            wcol = (1.0, 0.88, 0.42, 1.0) if is_on else (0.24, 0.26, 0.30, 1.0)
            # Window muntin crossbars
            wcx, wcy = (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5
            if abs(nx - wcx) < 0.008 or abs(ny - wcy) < 0.008:
                wcol = (0.22, 0.28, 0.38, 1.0) if is_on else (0.32, 0.35, 0.39, 1.0)
            color = blend(color, wcol)

    # Festive roofline & eave bulbs
    for lx, ly, lcol in HOUSE_LIGHTS:
        bd = math.hypot(nx - lx, ny - ly)
        if is_on:
            if bd < 0.068:
                ga = 0.56 * (1.0 - smoothstep(0.010, 0.068, bd))
                color = blend(color, (lcol[0], lcol[1], lcol[2], ga))
            if bd < 0.020:
                core = (0.55 + 0.45 * lcol[0], 0.55 + 0.45 * lcol[1], 0.55 + 0.45 * lcol[2], 1.0)
                color = blend(color, core)
        else:
            if bd < 0.015:
                color = blend(color, (0.26, 0.28, 0.32, 1.0))

    return color


SAMPLERS = {
    "tree": sample_tree,
    "wreath": sample_wreath,
    "menorah": sample_menorah,
    "snowman": sample_snowman,
    "house": sample_house,
}


def render_icon(size: int, is_on: bool, icon_set: str = "tree", samples: int = 3) -> bytearray:
    sampler = SAMPLERS[icon_set]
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
                    r, g, b, a = sampler(nx, ny, is_on)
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
    for icon_set in ["tree", "wreath", "menorah", "snowman", "house"]:
        for size in sizes:
            samples = 4 if size <= 90 else 2
            for state_name, is_on in [("on", True), ("off", False)]:
                rgba = render_icon(size, is_on=is_on, icon_set=icon_set, samples=samples)
                path = os.path.join(OUT_DIR, f"{icon_set}_{state_name}_{size}.png")
                write_png(path, size, size, rgba)
                print(f"Generated {path} ({size}x{size})")

    # Composer Pro tree & default experience icons
    for size in [24, 32, 70]:
        rgba = render_icon(size, is_on=True, icon_set="tree", samples=4)
        path = os.path.join(OUT_DIR, f"experience_{size}.png")
        write_png(path, size, size, rgba)
        print(f"Generated {path} ({size}x{size})")


if __name__ == "__main__":
    main()
