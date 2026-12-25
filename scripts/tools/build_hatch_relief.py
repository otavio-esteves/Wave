"""Bake tangent normals and roughness (alpha) for the Gol's interior materials."""
from pathlib import Path
from math import cos, pi, sin
from random import Random

import gi
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf, GLib


ROOT = Path(__file__).resolve().parents[2] / "assets/textures/hatch_1000"


def bake_seat_weave():
    """A nine-centimetre repeat of the flecked grey seat cloth."""
    size, pitch = 512, 4
    yarns = size // pitch
    rng = Random(1993)
    warp_tone = [rng.uniform(-10, 9) for _ in range(yarns)]
    weft_tone = [rng.uniform(-8, 8) for _ in range(yarns)]
    # Variations follow a continuous yarn across the cut, including at the tile edges.
    warp_wave = [rng.random() * 2 * pi for _ in range(yarns)]
    weft_wave = [rng.random() * 2 * pi for _ in range(yarns)]
    accent_rows = (0, 3, 9, 12)
    dyes = ((78, 86, 92), (118, 92, 86), (144, 124, 90), (100, 100, 95))
    colors = bytearray(size * size * 3)
    height = [0.0] * (size * size)
    for y in range(size):
        row = y // pitch
        for x in range(size):
            col = x // pitch
            # Loose two-over-two twill: the fine ridges follow the yarn, not its dye.
            warp = (col - row) % 4 < 2
            along, across = (y, x) if warp else (x, y)
            phase = warp_wave[col] if warp else weft_wave[row]
            angle = (along + 0.5) * 2 * pi / size
            width = ((across + 0.5) % pitch) / pitch
            center = 0.50 + 0.06 * sin(3 * angle + phase)
            crown = max(0.0, cos((width - center) * pi))
            twist = cos((along / pitch + width) * pi + phase)
            # Short coloured picks lie in broken courses staggered across the grey ground.
            track = row % 16
            pick = (col + 3 * (row // 16) + (5 if track in (9, 12) else 0)) % 16
            is_fleck = not warp and track in accent_rows and pick in (1, 2, 4, 5, 6, 10)
            if is_fleck:
                tone = dyes[((col + 3 * (row // 16)) // 16 + track // 3) % len(dyes)]
            else:
                tone = (150, 148, 142) if warp else (161, 156, 147)
            lustre = (warp_tone[col] if warp else weft_tone[row]) + 4.0 * sin(2 * angle + phase)
            light = lustre + 22.0 * (crown - 0.62) + 2.0 * twist + rng.uniform(-4, 4)
            index = y * size + x
            height[index] = 0.60 * crown + 0.10 * twist + 0.10 * sin(3 * angle + phase)
            for channel, base in enumerate(tone):
                colors[index * 3 + channel] = round(base + light)
    image = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(bytes(colors)), GdkPixbuf.Colorspace.RGB,
                                            False, 8, size, size, size * 3)
    image.savev(str(ROOT / "mescla-1993.jpg"), "jpeg", ["quality"], ["95"])
    pack_relief("mescla-1993", size, size, height, 0.80, .90, .09)


def bake_ribbed_cloth():
    """A 159 mm tile with 32 longitudinal graphite cords for the seat inserts."""
    size, ribs = 512, 32
    rng = Random(1000)
    yarn_dye = [rng.uniform(-4, 4) for _ in range(ribs)]
    phases = [rng.uniform(0, 2 * pi) for _ in range(ribs)]
    colors = bytearray(size * size * 3)
    relief = [0.0] * (size * size)
    for y in range(size):
        v = (y + 0.5) / size
        for x in range(size):
            u = (x + 0.5) * ribs / size
            cord = int(u)
            phase = phases[cord]
            # The wool face rises over a chain of loops. Across each valley the
            # closer weft shows through in short stitches.
            crown = (0.5 - 0.5 * cos(2 * pi * u + 0.08 * sin(4 * pi * v + phase))) ** 0.45
            loop = sin(2 * pi * (64 * v + u) + phase)
            pick = cos(2 * pi * (96 * v + u / 2))
            index = y * size + x
            value = round(34 + 35 * crown + yarn_dye[cord] * crown
                          + 5 * loop * crown + 4 * pick * (1 - crown) + rng.uniform(-4, 4))
            colors[index * 3:index * 3 + 3] = bytes((value, value, value + 1))
            relief[index] = 0.61 * crown + 0.05 * loop * crown + 0.04 * pick
    image = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(bytes(colors)), GdkPixbuf.Colorspace.RGB,
                                            False, 8, size, size, size * 3)
    image.savev(str(ROOT / "tecido-canelado.jpg"), "jpeg", ["quality"], ["95"])
    pack_relief("tecido-canelado", size, size, relief, 1.30, .90, .09)


def bake_wheel_grain():
    """Remove the swatch lighting and wrap its own grain across both cut edges."""
    photo = GdkPixbuf.Pixbuf.new_from_file(str(ROOT / "poliuretano.jpg"))
    width, height = photo.get_width(), photo.get_height()
    # The relief is much finer than a lighting sample. Retain the mean
    # reflectance of the photograph when subtracting the low-frequency field.
    diffuse = photo.scale_simple(12, 12, GdkPixbuf.InterpType.HYPER)
    diffuse = diffuse.scale_simple(width, height, GdkPixbuf.InterpType.BILINEAR)
    src, illumination = photo.get_pixels(), diffuse.get_pixels()
    mean = [sum(src[channel::3]) / (width * height) for channel in range(3)]
    grain = [a - b for a, b in zip(src, illumination)]

    def edge_weight(i, size):
        t = min(1.0, min(i, size - 1 - i) / 32.0)
        return t * t * (3.0 - 2.0 * t)

    pixels = bytearray(width * height * 3)
    for y in range(height):
        wy = edge_weight(y, height)
        other_y = (y + height // 2) % height
        for x in range(width):
            wx = edge_weight(x, width)
            other_x = (x + width // 2) % width
            i, j = (y * width + x) * 3, (y * width + other_x) * 3
            k, l = (other_y * width + x) * 3, (other_y * width + other_x) * 3
            for ch in range(3):
                row = grain[i + ch] * wx + grain[j + ch] * (1 - wx)
                across = grain[k + ch] * wx + grain[l + ch] * (1 - wx)
                value = mean[ch] + row * wy + across * (1 - wy)
                pixels[i + ch] = max(0, min(255, round(value)))
    tile = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(bytes(pixels)), GdkPixbuf.Colorspace.RGB,
                                           False, 8, width, height, width * 3)
    tile.savev(str(ROOT / "poliuretano-moldado.jpg"), "jpeg", ["quality"], ["95"])
    bake("poliuretano-moldado", 1.95, .46, .82)


def bake(name, strength, roughness, variation):
    image = GdkPixbuf.Pixbuf.new_from_file(str(ROOT / (name + ".jpg")))
    width, height = image.get_width(), image.get_height()
    src = image.get_pixels()
    channels, stride = image.get_n_channels(), image.get_rowstride()
    lum = [sum(src[i:i + 3]) / 765 for y in range(height)
           for i in range(y * stride, y * stride + width * channels, channels)]
    pack_relief(name, width, height, lum, strength, roughness, variation)


def bake_cabin_surfaces():
    for recipe in [("painel-grafite", 2.1, .65, .38), ("jacquard-serra", 1.35, .91, .14),
                   ("carpete-agulhado", 1.75, .94, .12), ("courvin-grafite", 2.25, .53, .58),
                   ("tapete-canelado", 3.1, .67, .84)]:
        bake(*recipe)


def pack_relief(name, width, height, lum, strength, roughness, variation):
    mean = sum(lum) / len(lum)
    packed = bytearray(width * height * 4)
    for y in range(height):
        row = y * width
        top = ((y - 1) % height) * width
        bottom = ((y + 1) % height) * width
        for x in range(width):
            left = (x - 1) % width
            right = (x + 1) % width
            nx = (lum[row + left] - lum[row + right]) * strength
            ny = (lum[bottom + x] - lum[top + x]) * strength
            scale = (1 + nx * nx + ny * ny) ** -0.5
            gloss = min(.96, max(.28, roughness - (lum[row + x] - mean) * variation))
            i = (row + x) * 4
            packed[i:i + 4] = bytes((round(127.5 * (1 + nx * scale)), round(127.5 * (1 + ny * scale)),
                                     round(127.5 * (1 + scale)), round(255 * gloss)))
    result = GdkPixbuf.Pixbuf.new_from_bytes(GLib.Bytes.new(bytes(packed)), GdkPixbuf.Colorspace.RGB,
                                            True, 8, width, height, width * 4)
    result.savev(str(ROOT / (name + "-relevo.png")), "png", ["compression"], ["8"])


if __name__ == "__main__":
    bake_cabin_surfaces()
    bake_seat_weave()
    bake_ribbed_cloth()
    bake_wheel_grain()
    bake("aro-moldado", 3.2, .55, 1.05)
    bake("vinil-painel", 1.60, .71, .39)
    bake("poliuretano", 1.95, .46, .82)
    bake("tecido-cinza", 1.35, .92, .15)
    bake("forro-perfurado", 1.28, .86, .15)
