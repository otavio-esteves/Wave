"""Rasterize the Gol's printed instruments and exterior markings with python3-cairo."""
import math
from pathlib import Path

import cairo

OUTPUT = Path(__file__).resolve().parents[2] / "assets/textures/hatch_1000"


def ink(ctx, color):
    ctx.set_source_rgb(*(int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)))


def box(ctx, x, y, width, height, color):
    ink(ctx, color)
    ctx.rectangle(x, y, width, height)
    ctx.fill()


def disc(ctx, x, y, radius, color):
    ink(ctx, color)
    ctx.arc(x, y, radius, 0, math.tau)
    ctx.fill()


def label(ctx, x, baseline, text, size, color="dedccb", bold=False):
    ctx.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL,
                         cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    ctx.set_font_size(size)
    bounds = ctx.text_extents(text)
    ink(ctx, color)
    ctx.move_to(x - bounds.x_bearing - bounds.width / 2, baseline)
    ctx.show_text(text)


def stroke(ctx, x, y, angle, inner, outer, width, color):
    ink(ctx, color)
    ctx.set_line_width(width)
    ctx.move_to(x + inner * math.cos(angle), y + inner * math.sin(angle))
    ctx.line_to(x + outer * math.cos(angle), y + outer * math.sin(angle))
    ctx.stroke()


def instruments():
    # The bottom strip contains the drum digits and never appears as part of the face.
    canvas = cairo.ImageSurface(cairo.FORMAT_RGB24, 1024, 464)
    c = cairo.Context(canvas)

    def recess(x, y, width, height, radius, color):
        ink(c, color)
        c.new_sub_path()
        for cx, cy, angle in ((x + width - radius, y + radius, -90),
                              (x + width - radius, y + height - radius, 0),
                              (x + radius, y + height - radius, 90),
                              (x + radius, y + radius, 180)):
            c.arc(cx, cy, radius, math.radians(angle), math.radians(angle + 90))
        c.close_path()
        c.fill()

    box(c, 0, 0, 1024, 464, "242525")
    # The large speedometer sits in a circular depression between two square meters.
    x, y, radius = 512, 213, 195
    disc(c, x, y, radius + 6, "363736")
    disc(c, x, y, radius + 3, "161817")
    disc(c, x, y, radius, "262727")
    for i in range(41):
        angle = math.radians(148 + 244 * i / 40)
        major = i % 4 == 0
        length = 18 if major else 11 if i % 2 == 0 else 6
        stroke(c, x, y, angle, radius - length, radius - 2,
               4.8 if major else 2.4, "e7e7dd")
        if major:
            dx, dy = math.cos(angle), math.sin(angle)
            c.save()
            c.translate(x + dx * 150, y + dy * 150)
            c.scale(.80, 1.0)
            label(c, 0, 9, str(i * 5), 28, "ecece3")
            c.restore()
    label(c, x, y - 91, "km/h", 17, "cccdc6")
    recess(439, 145, 146, 35, 3, "414441")
    recess(441, 147, 142, 31, 2, "101211")
    for screw in (422, 602):
        disc(c, screw, y, 4.0, "181917")
        box(c, screw - 1.8, y - .6, 3.6, 1.1, "44443e")

    for cx, fuel in ((146, True), (878, False)):
        recess(cx - 107, 88, 214, 250, 7, "121413")
        recess(cx - 103, 92, 206, 157, 5, "272826")
        recess(cx - 103, 253, 206, 81, 4, "242523")
        for first, last, tint in ((227, 313, "a9aaa2"),
                                  (227 if fuel else 301, 239 if fuel else 313, "b35e3d")):
            ink(c, tint)
            c.set_line_width(3.4)
            c.arc(cx, 217, 96, math.radians(first), math.radians(last))
            c.stroke()
        for tick in (227, 249, 270, 291, 313):
            stroke(c, cx, 217, math.radians(tick), 93, 102,
                   3.0 if tick in (227, 270, 313) else 1.8, "deddd1")
        for tx, mark in ((cx - 78, "0" if fuel else "C"), (cx + 78, "1" if fuel else "H")):
            label(c, tx, 135, mark, 16, "cccbbf")
        if fuel:
            label(c, cx, 112, "½", 16, "cccbbf")
            # Pump body, window and delivery hose.
            ink(c, "babbb1")
            c.set_line_width(3.0)
            c.rectangle(cx - 11, 276, 17, 28)
            c.stroke()
            box(c, cx - 8, 279, 11, 9, "babbb1")
            box(c, cx - 14, 304, 24, 4, "babbb1")
            c.move_to(cx + 7, 286)
            c.curve_to(cx + 21, 286, cx + 8, 305, cx + 17, 304)
            c.line_to(cx + 17, 283)
            c.line_to(cx + 12, 276)
            c.stroke()
        else:
            # Thermometer bulb above two waves of coolant.
            disc(c, cx, 295, 5.5, "babbb1")
            box(c, cx - 2, 274, 4, 21, "babbb1")
            for ty in (278, 284, 290):
                box(c, cx + 2, ty, 5, 1.6, "babbb1")
            ink(c, "babbb1")
            c.set_line_width(2.4)
            for ty in (303, 310):
                c.move_to(cx - 17, ty)
                for tx in range(-17, 13, 6):
                    c.rel_curve_to(2, -3, 4, 3, 6, 0)
                c.stroke()

    # Two tell-tales below the spindle respond to the headlight and handbrake controls.
    recess(466, 320, 92, 34, 4, "181a19")
    recess(473, 326, 32, 22, 3, "29322b")
    recess(519, 326, 32, 22, 3, "382d28")
    ink(c, "acb7a4")
    c.set_line_width(2.2)
    c.arc(489, 337, 7, -math.pi / 2, math.pi / 2)
    c.close_path()
    c.stroke()
    for ty in (333, 337, 341):
        box(c, 479, ty, 7, 1.5, "acb7a4")
    label(c, 535, 342, "!", 14, "bba69a", True)
    ink(c, "bba69a")
    c.arc(535, 337, 8, 0, math.tau)
    c.stroke()

    box(c, 0, 400, 1024, 64, "111312")
    for i in range(10):
        label(c, i * 48 + 24, 448, str(i), 40, "faf4e1", True)
    canvas.write_to_png(str(OUTPUT / "instrumentos.png"))


def center_stack():
    # The top strip labels the airflow selector. The straight colour scale
    # sits between the two recessed slider tracks.
    canvas = cairo.ImageSurface(cairo.FORMAT_ARGB32, 1024, 256)
    c = cairo.Context(canvas)
    white = "d2d0c4"
    for x in (185, 342, 502, 658):
        box(c, x - 1, 31, 2, 4, white)
    # Three-blade blower.
    for i in range(3):
        c.save()
        c.translate(185, 17)
        c.rotate(i * math.tau / 3)
        c.move_to(2, 0)
        c.curve_to(-1, -7, 2, -13, 7, -10)
        c.curve_to(11, -6, 6, -2, 2, 0)
        ink(c, white)
        c.fill()
        c.restore()
    disc(c, 185, 17, 2.4, white)
    # Face and footwell distribution.
    for x, angle in ((342, 0), (502, math.pi / 4)):
        disc(c, x + 4, 10, 2.8, white)
        stroke(c, x + 1, 14, 2.0, 0, 7, 2.5, white)
        stroke(c, x - 2, 20, 0, 0, 7, 2, white)
        stroke(c, x + 4, 20, 1.0, 0, 6, 2, white)
        stroke(c, x - 15, 13, angle, 0, 7, 2, white)
        stroke(c, x - 15, 17, angle, 0, 7, 2, white)
    # Windscreen demister.
    c.set_line_width(1.8)
    ink(c, white)
    c.move_to(646, 13)
    c.curve_to(652, 9, 664, 9, 670, 13)
    c.line_to(667, 24)
    c.line_to(649, 24)
    c.close_path()
    c.stroke()
    for x in (653, 658, 663):
        stroke(c, x, 21, -math.pi / 2, 0, 7, 1.6, white)
    box(c, 113, 73, 270, 5, "538bb3")
    box(c, 383, 73, 87, 5, "84877d")
    box(c, 470, 73, 218, 5, "bf5844")
    canvas.write_to_png(str(OUTPUT / "console.png"))


def glass_mark():
    canvas = cairo.ImageSurface(cairo.FORMAT_ARGB32, 256, 128)
    c = cairo.Context(canvas)
    # Glassmaker's pictogram. The nested trapezoids follow a raised side pane.
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_width(2.4)
    ink(c, "ffffff")
    c.move_to(105, 31)
    c.line_to(112, 12)
    c.line_to(148, 12)
    c.line_to(148, 31)
    c.close_path()
    c.stroke()
    for x in (123, 130):
        c.move_to(x, 25)
        c.line_to(x + 5, 17)
    c.stroke()
    label(c, 128, 58, "TEMPERADO", 21, "ffffff", True)
    label(c, 128, 85, "IND. BRASILEIRA", 16, "ffffff")
    for x in (116, 128, 140):
        disc(c, x, 101, 1.9, "ffffff")
    canvas.write_to_png(str(OUTPUT / "gravura-vidro.png"))


def plate():
    canvas = cairo.ImageSurface(cairo.FORMAT_RGB24, 800, 260)
    ctx = cairo.Context(canvas)
    box(ctx, 0, 0, 800, 260, "b5b8ad")
    for inset, color in ((5, "626962"), (10, "d5d7cd"), (15, "92988e"), (20, "bdc1b5")):
        box(ctx, inset, inset, 800 - inset * 2, 260 - inset * 2, color)
    box(ctx, 185, 24, 430, 44, "92988f")
    label(ctx, 400, 55, "RS  •  VILA DAS FIGUEIRAS", 27, "353a33", True)
    ctx.save()
    ctx.translate(400, 0)
    ctx.scale(0.92, 1.18)
    for x, y, color in ((1, 187, "e0e1d3"), (-2, 183, "737970"), (0, 185, "222822")):
        label(ctx, x, y, "WAV-1000", 141, color, True)
    ctx.restore()
    canvas.write_to_png(str(OUTPUT / "placa.png"))


def tire():
    canvas = cairo.ImageSurface(cairo.FORMAT_RGB24, 768, 768)
    ctx = cairo.Context(canvas)
    disc(ctx, 384, 384, 384, "353735")
    for r, color in ((354, "3d3f3d"), (346, "343635"), (330, "424442"), (327, "363836"),
                     (274, "2e302e"), (270, "393b39"), (260, "333533")):
        disc(ctx, 384, 384, r, color)
    for i in range(180):
        stroke(ctx, 384, 384, i * math.tau / 180, 332, 345, 1.6, "4d4e4b")
    for word, center in (("145 R13", -math.pi / 2), ("RADIAL", 0.0), ("SEM CÂMARA", math.pi / 2)):
        for i, glyph in enumerate(word):
            theta = center + (i - (len(word) - 1) / 2) * 0.078
            ctx.save()
            ctx.translate(384 + 302 * math.cos(theta), 384 + 302 * math.sin(theta))
            ctx.rotate(theta + math.pi / 2)
            label(ctx, 1, 1, glyph, 26, "242625", True)
            label(ctx, 0, -1, glyph, 26, "525551", True)
            ctx.restore()
    canvas.write_to_png(str(OUTPUT / "pneu.png"))


if __name__ == "__main__":
    instruments()
    center_stack()
    glass_mark()
    plate()
    tire()
