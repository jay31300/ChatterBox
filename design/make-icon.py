#!/usr/bin/env python3
"""Makes the app icon and the plain bird from logo.png, the artwork Jay chose.

Needs Pillow, NumPy and potracer. Run from anywhere: python3 design/make-icon.py
It writes AppIcon.icns, and the outline inside Sources/MockingJayMac/BirdMark.swift.
"""
import io, re, struct
from pathlib import Path

import numpy
import potrace
from PIL import Image, ImageDraw, ImageFilter

here = Path(__file__).resolve().parent
art = Image.open(here / "logo.png").convert("RGBA")
NIGHT, LIGHT = (5, 11, 31), (16, 74, 190)

# The bird's edge is a crisp white line. Small breaks in it are closed first, and then everything dark
# that can be reached from a corner is sky.
edge = Image.alpha_composite(Image.new("RGBA", art.size, NIGHT + (255,)), art).getchannel("R")
edge = edge.point(lambda v: 255 if v > 110 else 0).filter(ImageFilter.MaxFilter(15))
ImageDraw.floodfill(edge, (0, 0), 128)
bird = edge.point(lambda v: 0 if v == 128 else 255).filter(ImageFilter.MinFilter(13))
box = bird.getbbox()

def squared(image, side, empty):
    """The bird in the middle of a square with this side, in the artwork's own pixels."""
    left, top = (box[0] + box[2] - side) // 2, (box[1] + box[3] - side) // 2
    out = Image.new(image.mode, (side, side), empty)
    out.paste(image, (-left, -top))
    return out

span = max(box[2] - box[0], box[3] - box[1])

# A little heavier than the artwork, so that the tail and wing tips survive at 18 points.
plain = squared(bird, int(span * 1.05), 0).resize((800, 800), Image.LANCZOS).filter(ImageFilter.GaussianBlur(3))
plain = plain.point(lambda v: 255 if v > 50 else 0)

def outline():
    number = lambda v: ("%.1f" % (v / 8)).rstrip("0").rstrip(".")
    point = lambda p: number(p.x) + " " + number(p.y)
    lines = []
    for curve in potrace.Bitmap(numpy.array(plain) == 0).trace(turdsize=200, opttolerance=1.2):
        line, last = "M " + point(curve.start_point), curve.start_point
        for part in curve.segments:
            # A corner is two straight lines, written as curves so that the app reads only one kind.
            steps = [(last, part.c, part.c), (part.c, part.end_point, part.end_point)] if part.is_corner \
                else [(part.c1, part.c2, part.end_point)]
            for step in steps: line += " C " + " ".join(map(point, step))
            last = part.end_point
        lines.append(line + " Z")
    return lines

def night(side):
    """A dark tile with a little blue light rising from below, like a key with its light on."""
    y, x = numpy.mgrid[0:side, 0:side] / side
    light = numpy.clip(1 - numpy.hypot((x - 0.5) / 0.85, (y - 1.08) / 0.6), 0, 1)[..., None] ** 1.5 * 0.75
    return Image.fromarray((numpy.array(NIGHT) * (1 - light) + numpy.array(LIGHT) * light).astype("uint8"))

def icon(size):
    """macOS leaves a margin around the tile, which is 824 of 1024 points across."""
    scale = 1024 if size > 64 else size * 8
    tile = round(scale * 824 / 1024)
    face = night(tile)
    if size > 64:
        # Blending, not pasting, keeps the edge of the glow soft.
        large = squared(art, int(span * 1.24), (0, 0, 0, 0)).resize((tile, tile), Image.LANCZOS)
        face = Image.alpha_composite(face.convert("RGBA"), large).convert("RGB")
    else:
        # Fine feathers blur here, so the smallest sizes show the plain bird in its light.
        shape = Image.new("L", (tile, tile)); inner = round(tile * 0.86)
        shape.paste(plain.resize((inner, inner), Image.LANCZOS), ((tile - inner) // 2,) * 2)
        face.paste((20, 120, 255), mask=shape.filter(ImageFilter.GaussianBlur(tile / 22)))
        face.paste((214, 238, 255), mask=shape)
    mask = Image.new("L", (tile * 2, tile * 2))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, tile * 2 - 1, tile * 2 - 1), round(tile * 2 * 186 / 824), fill=255)
    out = Image.new("RGBA", (scale, scale), NIGHT + (0,))
    out.paste(face, ((scale - tile) // 2,) * 2, mask.resize((tile, tile), Image.LANCZOS))
    return out.resize((size, size), Image.LANCZOS)

# Apple's name for each size.
sizes = dict(icp4=16, icp5=32, ic11=32, ic12=64, ic07=128, ic13=256, ic08=256, ic14=512, ic09=512, ic10=1024)
body = b""
for name, size in sizes.items():
    png = io.BytesIO(); icon(size).save(png, "PNG", optimize=True)
    body += name.encode() + struct.pack(">I", png.tell() + 8) + png.getvalue()
(here / "AppIcon.icns").write_bytes(b"icns" + struct.pack(">I", len(body) + 8) + body)

swift = here.parent / "Sources/MockingJayMac/BirdMark.swift"
text = "\n".join(re.sub(r"(.{1,112})(?: |$)", r"        \1\n", line).rstrip("\n") for line in outline())
swift.write_text(re.sub(r'(outline = """\n).*?(\n        """)', lambda m: m[1] + text + m[2], swift.read_text(), flags=re.S))
