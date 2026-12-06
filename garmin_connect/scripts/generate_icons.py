#!/usr/bin/env python3
"""
Generate crisp Composer Pro PNG icons (device_sm.png 16x16, device_lg.png 32x32)
for the Garmin Connect Control4 driver using pure Python (zlib + struct).
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "src", "www", "icons")


def encode_png(width, height, rgba_pixels):
    """Encode an RGBA byte array (width * height * 4) into PNG bytes."""
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # Filter type 0 (None)
        raw.extend(rgba_pixels[y * stride : (y + 1) * stride])

    def chunk(tag, data):
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def point_in_triangle(px, py, ax, ay, bx, by, cx, cy):
    v0x, v0y = cx - ax, cy - ay
    v1x, v1y = bx - ax, by - ay
    v2x, v2y = px - ax, py - ay
    dot00 = v0x * v0x + v0y * v0y
    dot01 = v0x * v1x + v0y * v1y
    dot02 = v0x * v2x + v0y * v2y
    dot11 = v1x * v1x + v1y * v1y
    dot12 = v1x * v2x + v1y * v2y
    denom = dot00 * dot11 - dot01 * dot01
    if denom == 0:
        return False
    inv = 1.0 / denom
    u = (dot11 * dot02 - dot01 * dot12) * inv
    v = (dot00 * dot12 - dot01 * dot02) * inv
    return u >= 0 and v >= 0 and (u + v) <= 1


def render_icon(size):
    """Render a rounded dark badge with a crisp Garmin-blue delta triangle."""
    pixels = bytearray(size * size * 4)
    radius = size * 0.22
    samples = 4  # 4x4 supersampling for clean anti-aliased edges

    # Triangle vertices in normalized [0, 1] space
    ax, ay = 0.50, 0.20
    bx, by = 0.20, 0.76
    cx, cy = 0.80, 0.76

    for y in range(size):
        for x in range(size):
            r_acc = g_acc = b_acc = a_acc = 0.0
            for sy in range(samples):
                for sx in range(samples):
                    px = x + (sx + 0.5) / samples
                    py = y + (sy + 0.5) / samples

                    # Signed distance to rounded rectangle
                    dx = max(radius - px, px - (size - radius), 0.0)
                    dy = max(radius - py, py - (size - radius), 0.0)
                    dist = math.hypot(dx, dy)
                    if dist > radius:
                        continue

                    nx = px / size
                    ny = py / size

                    if point_in_triangle(nx, ny, ax, ay, bx, by, cx, cy):
                        # Garmin signature cyan-blue gradient
                        t = (ny - ay) / (by - ay)
                        cr = 0 + t * 14
                        cg = 168 - t * 38
                        cb = 232 - t * 10
                        r_acc += cr
                        g_acc += cg
                        b_acc += cb
                        a_acc += 255.0
                    else:
                        # Deep slate background with subtle top-to-bottom sheen
                        cr = 15 + ny * 12
                        cg = 23 + ny * 14
                        cb = 42 + ny * 16
                        r_acc += cr
                        g_acc += cg
                        b_acc += cb
                        a_acc += 255.0

            n = float(samples * samples)
            idx = (y * size + x) * 4
            if a_acc > 0:
                pixels[idx + 0] = int(round(r_acc / (a_acc / 255.0)))
                pixels[idx + 1] = int(round(g_acc / (a_acc / 255.0)))
                pixels[idx + 2] = int(round(b_acc / (a_acc / 255.0)))
                pixels[idx + 3] = int(round(a_acc / n))
            else:
                pixels[idx : idx + 4] = b"\x00\x00\x00\x00"

    return encode_png(size, size, pixels)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, size in (("device_sm.png", 16), ("device_lg.png", 32)):
        path = os.path.join(OUT_DIR, name)
        with open(path, "wb") as f:
            f.write(render_icon(size))
        print(f"Generated {path} ({size}x{size})")


if __name__ == "__main__":
    main()
