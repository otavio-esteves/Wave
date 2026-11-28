"""Bake the repeating bark texture and normal map for the ipê trees."""

import math
from pathlib import Path
import random
import struct
import zlib


OUTPUT = Path(__file__).resolve().parents[2] / "assets/textures/rally"
SIZE = 512


def write_rgba(name, pixels):
    def chunk(kind, data):
        checksum = zlib.crc32(kind + data)
        return struct.pack("!I", len(data)) + kind + data + struct.pack("!I", checksum)

    stride = SIZE * 4
    scanlines = b"".join(b"\x00" + pixels[i:i + stride] for i in range(0, len(pixels), stride))
    header = struct.pack("!2I5B", SIZE, SIZE, 8, 6, 0, 0, 0)
    (OUTPUT / name).write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(scanlines, 9)) + chunk(b"IEND", b"")
    )


def build():
    rng = random.Random(4811)
    bark = bytearray(SIZE * SIZE * 4)
    heights = [0.0] * (SIZE * SIZE)
    for y in range(SIZE):
        v = y * math.tau / SIZE
        for x in range(SIZE):
            u = x * math.tau / SIZE
            phase = u * 19 + 0.25 * math.sin(v * 3) + 0.10 * math.sin(v * 11)
            ridge = abs(math.sin(phase)) ** 0.4
            grain = rng.uniform(-8, 8)
            tone = 64 + ridge * 47 + grain + 6 * math.sin(v * 23) * math.sin(u * 7)
            index = y * SIZE + x
            bark[index * 4:index * 4 + 4] = bytes((int(tone), int(tone * 0.85), int(tone * 0.70), 255))
            heights[index] = ridge * 0.35 + grain * 0.002

    # Wrap the height samples on both axes so the seams also match in relief.
    normals = bytearray(len(bark))
    for y in range(SIZE):
        for x in range(SIZE):
            index = y * SIZE + x
            dx = (heights[y * SIZE + (x + 1) % SIZE] - heights[y * SIZE + (x - 1) % SIZE]) * 3
            dy = (heights[((y + 1) % SIZE) * SIZE + x] - heights[((y - 1) % SIZE) * SIZE + x]) * 3
            length = math.sqrt(1 + dx * dx + dy * dy)
            normals[index * 4:index * 4 + 4] = bytes((
                int(127.5 - 127.5 * dx / length), int(127.5 - 127.5 * dy / length),
                int(127.5 + 127.5 / length), 255,
            ))

    OUTPUT.mkdir(parents=True, exist_ok=True)
    write_rgba("bark.png", bark)
    write_rgba("bark_normal.png", normals)


if __name__ == "__main__":
    build()
