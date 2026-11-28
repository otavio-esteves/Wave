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

    box(c, 0, 0, 1024, 464, "202221")
    for x, tach in ((249, False), (775, True)):
        y = 201
        recess(x - 216, 11, 432, 380, 15, "51524d")
        recess(x - 214, 12, 428, 376, 15, "121516")
        recess(x - 211, 15, 422, 370, 13, "292c2b")
        wash = cairo.LinearGradient(0, 20, 0, 380)
        wash.add_color_stop_rgb(0, .082, .089, .094)
        wash.add_color_stop_rgb(.68, .151, .158, .159)
        wash.add_color_stop_rgb(1, .113, .121, .124)
        c.set_source(wash)
        c.rectangle(x - 206, 27, 412, 343)
        c.fill()
        # Transfer-printed scales follow a rounded rectangle. The thin outer
        # track and the tapered teeth have separate weights at driving distance.
        def scale_radius(angle):
            return ((abs(math.cos(angle)) / 184) ** 4
                    + (abs(math.sin(angle)) / 152) ** 4) ** -.25

        divisions = 7 if tach else 11
        steps = 5 if tach else 4
        last_red = 5.6 / 7
        tracks = [(0, 1, "888e85", 1.6, 1.5)]
        if tach:
            tracks.append((last_red, 1, "b44d37", 9, 5))
        for low, high, color, weight, offset in tracks:
            for n in range(161):
                angle = math.radians(139 + 262 * (low + (high - low) * n / 160))
                r = scale_radius(angle) + offset
                point = x + r * math.cos(angle), y + r * math.sin(angle)
                if n == 0:
                    c.move_to(*point)
                else:
                    c.line_to(*point)
            ink(c, color)
            c.set_line_width(weight)
            c.stroke()
        for i in range(divisions * steps + 1):
            ratio = i / (divisions * steps)
            angle = math.radians(139 + 262 * ratio)
            dx, dy = math.cos(angle), math.sin(angle)
            r = scale_radius(angle)
            major = i % steps == 0
            half = not tach and i % steps == steps // 2
            length = 23 if major else 14 if half else 8
            width = 6 if major else 3.6 if half else 2.5
            color = "ed8058" if tach and ratio >= last_red else "eeeddf"
            c.save()
            c.translate(x, y)
            c.rotate(angle)
            c.move_to(r, -width * .55)
            c.line_to(r, width * .55)
            c.line_to(r - length, width * .35)
            c.line_to(r - length, -width * .35)
            c.close_path()
            ink(c, color)
            c.fill()
            c.restore()
            if major:
                number = str(i // steps * (1 if tach else 20))
                inset = r - length - 8 - abs(dx) * len(number) * 6 - abs(dy) * 10
                c.save()
                c.translate(x + dx * (r + 4 if dy < -.72 else inset), y + inset * dy)
                # Condensed numerals leave clear air between 100, 120 and 140.
                c.scale(.74, 1)
                label(c, 0, 10, number, 30, color, True)
                c.restore()
        label(c, x, y + 99, "1/min × 1000" if tach else "km/h", 20, "ddded0")
        label(c, x, y + 144, "VDO", 13, "aaa99e", True)
        if not tach:
            label(c, x, y - 71, "km", 16, "c8c9b9")
            recess(x - 74, y - 62, 148, 36, 4, "5b5b54")
            recess(x - 73, y - 61, 146, 33, 3, "0b0d0e")
        for side in (-1, 1):
            disc(c, x + side * 200, 372, 4.5, "66665c")
            box(c, x + side * 200 - 2.4, 372, 4.8, 1.2, "2f302b")

    recess(472, 38, 80, 316, 5, "121412")
    for row in range(3):
        for col in range(2):
            x, y = 481 + col * 35, 111 + row * 37
            recess(x - 2, y - 2, 31, 28, 4, "484940")
            recess(x, y, 27, 24, 4, "292d27" if col == 0 else "302723")
    # The lights are shaded in the instrument shader to follow the player's controls.
    ink(c, "b6b9aa")
    c.set_line_width(2.4)
    c.arc(491, 123, 6, -math.pi / 2, math.pi / 2)
    c.line_to(489, 129)
    c.line_to(489, 117)
    c.close_path()
    c.stroke()
    for y in (118, 122, 126):
        box(c, 483, y + 1, 5, 1.6, "b6b9aa")
    label(c, 530, 130, "!", 17, "c5b5a0", True)
    c.arc(530, 123, 8.5, 0, math.tau)
    c.stroke()
    # Inactive tell-tales still show their stencilled legends in daylight.
    ink(c, "85877a")
    c.set_line_width(1.8)
    c.rectangle(486, 155, 16, 9)
    c.stroke()
    for x in (489, 497):
        box(c, x, 152, 3, 3, "85877a")
    box(c, 488, 159, 4, 1, "85877a")
    box(c, 496, 159, 4, 1, "85877a")
    box(c, 497.5, 157.5, 1, 4, "85877a")
    c.move_to(519, 156)
    for x, y in [(529, 156), (532, 159), (539, 154), (540, 156), (532, 165), (521, 165)]:
        c.line_to(x, y)
    c.close_path()
    c.stroke()
    box(c, 522, 152, 8, 2, "85877a")
    box(c, 525, 153, 2, 3, "85877a")
    for direction in (-1, 1):
        x = 493 + direction * 5.0
        c.move_to(x + direction * 4, 197)
        c.line_to(x - direction * 1, 192)
        c.line_to(x - direction * 1, 202)
        c.close_path()
        c.fill()
    box(c, 488, 196, 10, 2, "85877a")
    disc(c, 528, 198, 3, "85877a")
    box(c, 526.5, 189, 3, 9, "85877a")
    for x in (522, 529):
        box(c, x, 203, 6, 1, "85877a")
    for i in range(10):
        label(c, i * 48 + 24, 448, str(i), 40, "faf4e1", True)
    canvas.write_to_png(str(OUTPUT / "instrumentos.png"))


def center_stack():
    # Markings only. The heater tracks, switches, radio keys and tape mechanism
    # are separate solids. Transparent areas reveal their actual materials.
    canvas = cairo.ImageSurface(cairo.FORMAT_ARGB32, 1024, 256)
    c = cairo.Context(canvas)
    white = "d9d5bf"
    for i in range(4):
        x = 115 + i * 188
        label(c, x, 30, str(i), 24, white, True)
        box(c, x - 1, 34, 2, 6, white)
    for i in range(13):
        x = 113 + i * 47
        box(c, x, 72, 35, 5 + i * 0.32, "5695ba" if i < 5 else "a8a894" if i < 8 else "c26b4e")
    # Four lobes wrap around the motor spindle in the fan-speed icon.
    for i in range(4):
        c.save()
        c.translate(43, 28)
        c.rotate(i * math.pi / 2)
        c.move_to(2, 0)
        c.curve_to(0, -10, 3, -18, 10, -13)
        c.curve_to(15, -8, 8, -3, 2, 0)
        ink(c, white)
        c.fill()
        c.restore()
    disc(c, 43, 28, 3, white)
    # Heater core with ascending arrows beside the temperature scale.
    for x in (29, 40, 51):
        c.set_line_width(3)
        ink(c, white)
        c.move_to(x, 94)
        c.curve_to(x - 5, 89, x + 4, 84, x, 77)
        c.stroke()
    stroke(c, 26, 98, 0, 0, 29, 3, white)
    # Film in the recessed LCD. The baselines follow the original segmented readout.
    box(c, 0, 140, 248, 96, "485248")
    lcd = cairo.LinearGradient(0, 143, 24, 232)
    lcd.add_color_stop_rgb(0, .38, .43, .34)
    lcd.add_color_stop_rgb(.25, .59, .64, .52)
    lcd.add_color_stop_rgb(1, .53, .59, .47)
    c.set_source(lcd)
    c.rectangle(4, 144, 240, 88)
    c.fill()
    label(c, 35, 178, "FM", 18, "29392f", True)
    label(c, 36, 215, "ST", 18, "29392f", True)
    segments = ((7, 3, 36, 3), (39, 7, 37, 30), (36, 38, 34, 60),
                (3, 65, 31, 65), (1, 39, 3, 60), (4, 7, 6, 29), (7, 34, 34, 34))
    for x, active in ((64, "012356"), (117, "01346"), (181, "012345")):
        for i, (x1, y1, x2, y2) in enumerate(segments):
            length = math.hypot(x2 - x1, y2 - y1)
            c.save()
            c.translate(x + x1, 153 + y1)
            c.rotate(math.atan2(y2 - y1, x2 - x1))
            # Chamfered electrodes leave a narrow gutter. Their slight shadow
            # falls on the reflective backing foil behind the polarizer.
            for offset, color in ((1.4, "74836e"), (0, "28372c" if str(i) in active else "89967d")):
                c.move_to(0, offset)
                for dx, dy in ((3, -3.5), (length - 3, -3.5), (length, 0),
                               (length - 3, 3.5), (3, 3.5)):
                    c.line_to(dx, dy + offset)
                c.close_path()
                ink(c, color)
                c.fill()
            c.restore()
    box(c, 163, 213, 6, 6, "28372c")
    for i in range(6):
        label(c, 320 + i * 60, 200, str(i + 1), 47, white, True)
    label(c, 795, 189, "STEREO", 24, "cac8b9", True)
    label(c, 793, 211, "CASSETTE", 14, "aaa99d")
    # Cover of the service booklet in the open parcel tray. Leave a gutter
    # around every atlas tile for minification inside the car.
    c.save()
    c.translate(779, 3)
    box(c, 0, 0, 239, 128, "d4c9aa")
    box(c, 0, 0, 239, 27, "394e65")
    label(c, 70, 19, "MANUAL DE SERVIÇO", 11, "efe4c7", True)
    box(c, 8, 34, 223, 1, "938a73")
    label(c, 41, 57, "Gol", 22, "3a4650", True)
    label(c, 88, 56, "1000", 12, "56636a")
    label(c, 211, 49, "1993", 10, "535e66", True)
    # An original side elevation printed in a single blue-grey ink.
    c.move_to(35, 96)
    for x, y in ((40, 87), (77, 82), (98, 66), (151, 66), (178, 77),
                 (192, 78), (198, 92), (194, 96), (35, 96)):
        c.line_to(x, y)
    ink(c, "617081")
    c.set_line_width(2)
    c.stroke()
    for x in (71, 165):
        disc(c, x, 95, 7, "525f6c")
        disc(c, x, 95, 3.2, "c4bda7")
    box(c, 0, 113, 239, 15, "394e65")
    box(c, 0, 109, 239, 3, "87969a")
    c.restore()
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
