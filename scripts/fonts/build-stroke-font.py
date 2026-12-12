#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 overpolish
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""Builds a TrueType font from a single-line SVG font, for Text's Pen template.

A single-line font such as EMS Allure holds each letter as open pen strokes,
which Core Text cannot lay out. This builds a TrueType font of the same name
from it, with the SVG's own advances, so the text is laid out as the strokes
were spaced, and outlines made by thickening the strokes, smoothed as Text
draws them, to `--width` font units with round ends and joins, so the face and the layers around it can draw
it too. Text draws the strokes themselves from the SVG (Look/TextStrokeFont.h).

Needs fontTools and skia-pathops:

    python3 -m venv DerivedData/fontvenv
    DerivedData/fontvenv/bin/pip install fonttools skia-pathops
    DerivedData/fontvenv/bin/python scripts/fonts/build-stroke-font.py \\
        Text/Text/Plugin/Resources/Fonts/EMSAllure.svg Text/Text/Plugin/Resources/Fonts/EMSAllure-Regular.ttf
"""

import argparse
import math
import re
import xml.etree.ElementTree as ElementTree

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.ttGlyphPen import TTGlyphPen

SVG = "{http://www.w3.org/2000/svg}"


def strokes(path):
    """The open polylines of an SVG path of moveto, lineto and closepath commands."""
    lines, line, x, y, command, pending = [], None, 0.0, 0.0, "M", None
    for token in re.findall(r"[MmLlHhVvZz]|-?[\d.]+(?:e-?\d+)?", path):
        if token.isalpha():
            command = token
            if command in "Zz" and line:
                line.append(line[0])
            continue
        number = float(token)
        relative = command.islower()
        if command in "Hh":
            x = number + (x if relative else 0)
            line.append((x, y))
        elif command in "Vv":
            y = number + (y if relative else 0)
            line.append((x, y))
        elif pending is None:
            pending = number
        else:
            x, y = (x + pending, y + number) if relative else (pending, number)
            pending = None
            if command in "Mm":
                line = [(x, y)]
                lines.append(line)
                command = "l" if relative else "L"
            else:
                line.append((x, y))
    return [points for points in lines if len(points) > 1]


CORNER_DEGREES, SAMPLE_UNITS = 90, 6


def between(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def catmull_rom(p0, p1, p2, p3, t):
    """The point at t of the centripetal Catmull-Rom curve from p1 to p2."""
    t1 = math.dist(p0, p1) ** 0.5
    t2 = t1 + math.dist(p1, p2) ** 0.5
    t3 = t2 + math.dist(p2, p3) ** 0.5
    if t1 < 1e-9 or t2 - t1 < 1e-9 or t3 - t2 < 1e-9:
        return between(p1, p2, t)
    s = t1 + (t2 - t1) * t
    a1, a2, a3 = between(p0, p1, s / t1), between(p1, p2, (s - t1) / (t2 - t1)), between(p2, p3, (s - t2) / (t3 - t2))
    b1, b2 = between(a1, a2, s / t2), between(a2, a3, (s - t1) / (t3 - t1))
    return between(b1, b2, (s - t1) / (t2 - t1))


def turns_back(a, b, c):
    u, w = (b[0] - a[0], b[1] - a[1]), (c[0] - b[0], c[1] - b[1])
    return u[0] * w[0] + u[1] * w[1] < math.cos(math.radians(CORNER_DEGREES)) * math.hypot(*u) * math.hypot(*w)


def smoothed(points):
    """The stroke drawn as smooth curves between its corners, as Text draws it
    (TextStrokeSmoothed in Look/TextStrokeFont.m)."""
    unique = []
    for point in points:
        if not unique or math.dist(point, unique[-1]) > 1e-6:
            unique.append(point)
    if len(unique) < 3:
        return unique
    smooth, start = [unique[0]], 0
    while start + 1 < len(unique):
        end = start + 1
        while end + 1 < len(unique) and not turns_back(unique[end - 1], unique[end], unique[end + 1]):
            end += 1
        for i in range(start, end):
            before = unique[i - 1] if i > start else between(unique[i + 1], unique[i], 2)
            after = unique[i + 2] if i + 1 < end else between(unique[i], unique[i + 1], 2)
            steps = int(min(32, max(1, math.ceil(math.dist(unique[i], unique[i + 1]) / SAMPLE_UNITS))))
            smooth += [catmull_rom(before, unique[i], unique[i + 1], after, step / steps) for step in range(1, steps + 1)]
        start = end
    return smooth


def outline(lines, width):
    path = pathops.Path()
    for points in map(smoothed, lines):
        path.moveTo(*points[0])
        for point in points[1:]:
            path.lineTo(*point)
    path.stroke(width, pathops.LineCap.ROUND_CAP, pathops.LineJoin.ROUND_JOIN, 4)
    # Round ends and joins come out as conics, which neither the union of the
    # overlaps nor TrueType takes, so they become quadratics first.
    path.convertConicsToQuads()
    path.simplify()
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("svg")
    parser.add_argument("ttf")
    parser.add_argument("--width", type=float, default=90, help="stroke width in font units")
    arguments = parser.parse_args()
    root = ElementTree.parse(arguments.svg).getroot()
    font = root.find(f".//{SVG}font")
    face = font.find(f"{SVG}font-face")
    family = face.get("font-family")
    units = int(float(face.get("units-per-em", "1000")))
    default_advance = int(float(font.get("horiz-adv-x", "500")))

    order, cmap, metrics, glyphs = [".notdef"], {}, {".notdef": (default_advance, 0)}, {}
    low, high = float(face.get("descent", "-200")), float(face.get("ascent", "800"))
    glyphs[".notdef"] = TTGlyphPen(None).glyph()
    for index, glyph in enumerate(font.iter(f"{SVG}glyph")):
        character = glyph.get("unicode")
        if not character or len(character) != 1:
            continue
        name = f"g{index}"
        pen = TTGlyphPen(None)
        drawn = outline(strokes(glyph.get("d", "")), arguments.width)
        drawn.draw(Cu2QuPen(pen, 1.0))
        glyphs[name] = pen.glyph()
        advance = int(round(float(glyph.get("horiz-adv-x", default_advance))))
        bounds = drawn.bounds if glyph.get("d") else (0, 0, 0, 0)
        metrics[name] = (advance, int(bounds[0]) if bounds else 0)
        cmap[ord(character)] = name
        order.append(name)
        if bounds:
            low, high = min(low, bounds[1]), max(high, bounds[3])

    # The letters reach well past the SVG's nominal ascent and descent, so the
    # line takes their real extent and the layout box encloses them.
    ascent, descent = int(math.ceil(high)), int(math.floor(low))

    builder = FontBuilder(units, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap(cmap)
    builder.setupGlyf(glyphs)
    builder.setupHorizontalMetrics(metrics)
    builder.setupHorizontalHeader(ascent=ascent, descent=descent)
    builder.setupOS2(sTypoAscender=ascent, sTypoDescender=descent, usWinAscent=ascent, usWinDescent=-descent)
    builder.setupNameTable({
        "familyName": family,
        "styleName": "Regular",
        "uniqueFontIdentifier": f"{family} Regular, outlines from strokes",
        "fullName": f"{family} Regular",
        "psName": family.replace(" ", "") + "-Regular",
        "version": "Version 1.0",
        "licenseDescription": "SIL Open Font License 1.1. Modified from the single-line SVG font by thickening its "
                              "strokes into outlines.",
        "licenseInfoURL": "https://openfontlicense.org",
    })
    builder.setupPost()
    builder.save(arguments.ttf)
    print(f"{arguments.ttf}: {len(order) - 1} glyphs of {family}")


if __name__ == "__main__":
    main()
