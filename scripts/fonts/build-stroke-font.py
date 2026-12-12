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


CURVE_STEPS = 8


def strokes(path):
    """The open polylines of an SVG path, its curves split into CURVE_STEPS
    segments each, as Text reads it (TextStrokesFromPath in
    Look/TextStrokeFont.m)."""
    tokens = re.findall(r"[MmLlHhVvCcSsQqZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?", path)
    lines, line, x, y, start, command, index = [], None, 0.0, 0.0, (0.0, 0.0), "M", 0
    last_control, after_cubic = (0.0, 0.0), False
    counts = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4}
    while index < len(tokens):
        if tokens[index].isalpha():
            command = tokens[index]
            index += 1
        upper, relative = command.upper(), command.islower()
        if upper == "Z":
            if line:
                line.append(start)
            x, y = start
            after_cubic = False
            continue
        need = counts[upper]
        if index + need > len(tokens):
            break
        values = [float(v) for v in tokens[index:index + need]]
        index += need
        ox, oy = (x, y) if relative else (0.0, 0.0)
        if upper == "M":
            x, y = ox + values[0], oy + values[1]
            start, line = (x, y), [(x, y)]
            lines.append(line)
            command, after_cubic = ("l" if relative else "L"), False
            continue
        if line is None:
            line = [(x, y)]
            lines.append(line)
        if upper in "LHV":
            if upper == "L":
                x, y = ox + values[0], oy + values[1]
            elif upper == "H":
                x = ox + values[0]
            else:
                y = oy + values[0]
            line.append((x, y))
            after_cubic = False
            continue
        cubic = upper in "CS"
        if upper == "S":
            c1 = (2 * x - last_control[0], 2 * y - last_control[1]) if after_cubic else (x, y)
            c2, to = (ox + values[0], oy + values[1]), (ox + values[2], oy + values[3])
        elif upper == "C":
            c1, c2, to = (ox + values[0], oy + values[1]), (ox + values[2], oy + values[3]), (ox + values[4], oy + values[5])
        else:
            c1 = c2 = (ox + values[0], oy + values[1])
            to = (ox + values[2], oy + values[3])
        for step in range(1, CURVE_STEPS + 1):
            t = step / CURVE_STEPS
            u = 1 - t
            if cubic:
                point = tuple(u ** 3 * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t ** 3 * p3
                              for p0, p1, p2, p3 in zip((x, y), c1, c2, to))
            else:
                point = tuple(u * u * p0 + 2 * u * t * p1 + t * t * p2 for p0, p1, p2 in zip((x, y), c1, to))
            line.append(point)
        last_control, after_cubic = c2, cubic
        x, y = to
    return [points for points in lines if len(points) > 1]


CORNER_DEGREES, SAMPLE_UNITS = 90, 6


def b_spline(q0, q1, q2, q3, t):
    """The point at t of the uniform cubic B-spline span over q0 to q3."""
    u = 1 - t
    weights = (u * u * u, 3 * t ** 3 - 6 * t * t + 4, -3 * t ** 3 + 3 * t * t + 3 * t + 1, t ** 3)
    return tuple(sum(w * q[axis] for w, q in zip(weights, (q0, q1, q2, q3))) / 6 for axis in (0, 1))


def turns_back(a, b, c):
    u, w = (b[0] - a[0], b[1] - a[1]), (c[0] - b[0], c[1] - b[1])
    return u[0] * w[0] + u[1] * w[1] < math.cos(math.radians(CORNER_DEGREES)) * math.hypot(*u) * math.hypot(*w)


def smoothed(points):
    """The stroke drawn as B-splines between its corners, as Text draws it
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
        piece = unique[start:end + 1]
        control = [piece[0]] * 2 + piece + [piece[-1]] * 2
        for span in range(len(control) - 3):
            q0, q1, q2, q3 = control[span:span + 4]
            reach = max(math.dist(q0, q1), math.dist(q1, q2), math.dist(q2, q3))
            steps = int(min(32, max(1, math.ceil(reach / SAMPLE_UNITS))))
            smooth += [b_spline(q0, q1, q2, q3, step / steps) for step in range(1, steps + 1)]
        start = end
    return smooth


def simplified(points, tolerance=0.5):
    """The points that keep the line within `tolerance` font units of where it
    was (Ramer-Douglas-Peucker), so the outlines carry no more points than
    their curves need."""
    if len(points) < 3:
        return points
    first, last = points[0], points[-1]
    dx, dy = last[0] - first[0], last[1] - first[1]
    length = math.hypot(dx, dy)
    farthest, index = 0.0, 0
    for i, (x, y) in enumerate(points[1:-1], 1):
        off = abs(dy * (x - first[0]) - dx * (y - first[1])) / length if length else math.dist((x, y), first)
        if off > farthest:
            farthest, index = off, i
    if farthest <= tolerance:
        return [first, last]
    return simplified(points[:index + 1], tolerance)[:-1] + simplified(points[index:], tolerance)


def outline(lines, width):
    path = pathops.Path()
    for points in (simplified(smoothed(line)) for line in lines):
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
