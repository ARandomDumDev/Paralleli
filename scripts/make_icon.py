#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Draws the Paralleli app icon: three parallel glass bars on a deep-water gradient.

    pip install pillow numpy
    python3 scripts/make_icon.py ios/Sources/Assets.xcassets/AppIcon.appiconset/icon.png
"""
import math
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 1024
SS = 2  # supersampling
N = SIZE * SS


def lerp(a, b, t):
    return a + (b - a) * t


def background():
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    t = np.clip((x * 0.45 + y * 0.9) / 1.35, 0, 1)[..., None]
    top, bottom = np.array([9, 24, 58], np.float32), np.array([8, 112, 140], np.float32)
    img = top + (bottom - top) * t
    glow = np.exp(-(((x - 0.28) ** 2 + (y - 0.18) ** 2) / 0.09))[..., None]  # soft light from the top left
    img = img + glow * np.array([40, 90, 120], np.float32) * 0.55
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def capsule_mask(cx, cy, length, width, angle_deg):
    mask = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(mask)
    a = math.radians(angle_deg)
    dx, dy = math.cos(a) * length / 2, -math.sin(a) * length / 2
    p0, p1 = (cx - dx, cy - dy), (cx + dx, cy + dy)
    d.line([p0, p1], fill=255, width=int(width))
    r = width / 2
    for px, py in (p0, p1):
        d.ellipse([px - r, py - r, px + r, py + r], fill=255)
    return mask


def vertical_gradient(top_rgb, bottom_rgb, y0, y1):
    y = np.clip((np.arange(N, dtype=np.float32) - y0) / max(y1 - y0, 1), 0, 1)[:, None, None]
    top, bottom = np.array(top_rgb, np.float32), np.array(bottom_rgb, np.float32)
    row = top + (bottom - top) * y
    return Image.fromarray(np.broadcast_to(row, (N, N, 3)).astype(np.uint8), "RGB").convert("RGBA")


def main(out):
    img = background()
    angle, width, gap = 62, 150 * SS, 215 * SS
    cx, cy = N / 2, N / 2
    bars = [(-gap, 560 * SS), (0, 720 * SS), (gap, 560 * SS)]
    colors = [((150, 240, 250), (40, 150, 215)), ((190, 252, 255), (50, 190, 225)), ((150, 240, 250), (40, 150, 215))]
    for (offset, length), (light, dark) in zip(bars, colors):
        bx = cx + offset  # parallel bars side by side, each centred on the icon's middle line
        mask = capsule_mask(bx, cy, length, width, angle)

        shadow = Image.new("RGBA", (N, N), (0, 10, 30, 0))
        shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(26 * SS)).point(lambda v: int(v * 0.55)))
        img.alpha_composite(ImageChops.offset(shadow, 0, 26 * SS))

        fill = vertical_gradient(light, dark, cy - length / 2, cy + length / 2)
        fill.putalpha(mask)
        img.alpha_composite(fill)

        # Glass: a bright rim along the upper edge and a soft sheen inside.
        inner = mask.filter(ImageFilter.MinFilter(2 * 6 * SS + 1))
        rim = ImageChops.subtract(mask, ImageChops.offset(inner, -4 * SS, 10 * SS))
        rim_img = Image.new("RGBA", (N, N), (255, 255, 255, 0))
        rim_img.putalpha(rim.filter(ImageFilter.GaussianBlur(2 * SS)).point(lambda v: int(v * 0.8)))
        img.alpha_composite(rim_img)
        sheen = capsule_mask(bx - 26 * SS, cy - length * 0.12, length * 0.55, width * 0.2, angle)
        sheen_img = Image.new("RGBA", (N, N), (255, 255, 255, 0))
        sheen_img.putalpha(ImageChops.multiply(sheen.filter(ImageFilter.GaussianBlur(10 * SS)), mask).point(lambda v: int(v * 0.45)))
        img.alpha_composite(sheen_img)

    img.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(out)
    print(f"wrote {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "icon.png")
