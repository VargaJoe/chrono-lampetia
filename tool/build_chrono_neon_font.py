#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Build the original TYPE B geometric display face, without source fonts.

Run with the pinned tool/chrono_neon_font_requirements.txt dependencies.
Every outline starts as coordinates below, then is cut into horizontal slats.
The checked-in binary is deterministic (including timestamps and contour order).
"""
from __future__ import annotations

import argparse
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.geometry import LineString, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parent.parent
ADVANCE = 680
CAP_HEIGHT = 750
STROKE = 106
# At 30 px, each slat is 1.2 px and each gap .4 px. No hairline stripes.
SLAT = 40
PITCH = 54


def stroke(*paths, width=STROKE):
    return unary_union([LineString(points).buffer(width / 2, cap_style=2,
                                                 join_style=3) for points in paths])


def octagon(x0, y0, x1, y1, cut):
    return Polygon([(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut),
                    (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1),
                    (x0, y1 - cut), (x0, y0 + cut)])


def glyph_shapes():
    # Coordinates are original centerlines on a 680 x 1000 em module.
    l, r, b, m, t = 106, 574, 53, 375, 697
    zero = octagon(53, 0, 627, 750, 104).difference(
        octagon(159, 106, 521, 644, 44))
    upper = [(l, m), (l, t - 70), (l + 70, t), (r - 70, t),
             (r, t - 70), (r, m)]
    lower = [(l, m), (l, b + 70), (l + 70, b), (r - 70, b),
             (r, b + 70), (r, m)]
    shapes = {
        '0': zero,
        '1': stroke([(l + 50, t - 100), (340, t), (340, b)],
                    [(225, b), (490, b)]),
        '2': stroke([(l, t - 70), (l + 70, t), (r - 70, t),
                     (r, t - 70), (r, m + 70), (r - 70, m),
                     (l + 70, m), (l, m - 70), (l, b), (r, b)]),
        '3': stroke([(l, t), (r - 70, t), (r, t - 70),
                     (r, b + 70), (r - 70, b), (l, b)], [(240, m), (r, m)]),
        '4': stroke([(l, t), (l, m), (r, m)], [(r, t), (r, b)]),
        '5': stroke([(r, t), (l, t), (l, m), (r - 70, m),
                     (r, m - 70), (r, b + 70), (r - 70, b), (l, b)]),
        '6': stroke([(r, t), (l + 70, t), (l, t - 70), (l, b + 70),
                     (l + 70, b), (r - 70, b), (r, b + 70),
                     (r, m - 70), (r - 70, m), (l, m)]),
        '7': stroke([(l, t), (r, t), (r, t - 70), (280, b)]),
        '8': stroke(upper, lower, [(l, m), (r, m)]),
        '9': stroke([(l, b), (r - 70, b), (r, b + 70), (r, t - 70),
                     (r - 70, t), (l + 70, t), (l, t - 70),
                     (l, m + 70), (l + 70, m), (r, m)]),
        'A': stroke([(l, b), (l, m + 40), (340, t), (r, m + 40), (r, b)],
                    [(l, 300), (r, 300)]),
        'B': stroke([(l, b), (l, t), (r - 70, t), (r, t - 70),
                     (r, m + 70), (r - 70, m), (l, m)],
                    [(r - 70, m), (r, m - 70), (r, b + 70),
                     (r - 70, b), (l, b)]),
        'C': stroke([(r, t), (l + 70, t), (l, t - 70), (l, b + 70),
                     (l + 70, b), (r, b)]),
        'D': stroke([(l, b), (l, t), (r - 90, t), (r, t - 90),
                     (r, b + 90), (r - 90, b), (l, b)]),
        'E': stroke([(r, t), (l, t), (l, b), (r, b)], [(l, m), (r - 60, m)]),
        'F': stroke([(r, t), (l, t), (l, b)], [(l, m), (r - 60, m)]),
        'G': stroke([(r, t), (l + 70, t), (l, t - 70), (l, b + 70),
                     (l + 70, b), (r, b), (r, m), (340, m)]),
        'H': stroke([(l, b), (l, t)], [(r, b), (r, t)], [(l, m), (r, m)]),
        'I': stroke([(l, t), (r, t)], [(340, t), (340, b)], [(l, b), (r, b)]),
        'J': stroke([(l, t), (r, t), (r, b + 70), (r - 70, b),
                     (l + 70, b), (l, b + 70), (l, 200)]),
        'K': stroke([(l, b), (l, t)], [(r, t), (l, m), (r, b)]),
        'L': stroke([(l, t), (l, b), (r, b)]),
        'M': stroke([(l, b), (l, t), (340, m + 60), (r, t), (r, b)], width=98),
        'N': stroke([(l, b), (l, t), (r, b), (r, t)], width=98),
        'O': zero,
        'P': stroke([(l, b), (l, t), (r - 70, t), (r, t - 70),
                     (r, m + 70), (r - 70, m), (l, m)]),
        'Q': zero.union(stroke([(380, 220), (r + 15, b)])),
        'R': stroke([(l, b), (l, t), (r - 70, t), (r, t - 70),
                     (r, m + 70), (r - 70, m), (l, m)], [(340, m), (r, b)]),
        'S': stroke([(r, t), (l + 70, t), (l, t - 70), (l, m + 70),
                     (l + 70, m), (r - 70, m), (r, m - 70),
                     (r, b + 70), (r - 70, b), (l, b)]),
        'T': stroke([(l, t), (r, t)], [(340, t), (340, b)]),
        'U': stroke([(l, t), (l, b + 70), (l + 70, b), (r - 70, b),
                     (r, b + 70), (r, t)]),
        'V': stroke([(l, t), (l, 300), (340, b), (r, 300), (r, t)]),
        'W': stroke([(l, t), (l, b), (340, m - 60), (r, b), (r, t)], width=98),
        'X': stroke([(l, t), (r, b)], [(r, t), (l, b)]),
        'Y': stroke([(l, t), (340, m), (r, t)], [(340, m), (340, b)]),
        'Z': stroke([(l, t), (r, t), (l, b), (r, b)]),
        ':': unary_union([box(80, 166, 180, 286), box(80, 490, 180, 610)]),
        '.': box(80, 0, 180, 110),
        '-': box(106, 322, 574, 428),
        '+': stroke([(l, m), (r, m)], [(340, 140), (340, 610)]),
        '—': box(53, 322, 627, 428),
        ' ': Polygon(),
    }
    shapes['−'] = shapes['-']
    # Lowercase deliberately maps to designed uppercase forms; no fallback face.
    return shapes


def slatted(shape):
    bands = unary_union([box(-100, y, 800, min(y + SLAT, CAP_HEIGHT))
                         for y in range(0, CAP_HEIGHT, PITCH)])
    return shape.intersection(bands)


def contours(shape):
    pen = TTGlyphPen(None)
    polygons = ([shape] if shape.geom_type == 'Polygon' else
                [item for item in shape.geoms if item.geom_type == 'Polygon'])
    for polygon in sorted(polygons, key=lambda p: (p.bounds, p.area)):
        if polygon.is_empty:
            continue
        # TrueType outer contours clockwise, counters counterclockwise.
        polygon = orient(polygon, sign=-1)
        for ring in [polygon.exterior, *polygon.interiors]:
            points = [(round(x), round(y)) for x, y in list(ring.coords)[:-1]]
            if len(set(points)) < 3:
                continue
            pen.moveTo(points[0])
            for point in points[1:]:
                pen.lineTo(point)
            pen.closePath()
    return pen.glyph()


def build(output):
    shapes = glyph_shapes()
    glyphs = {'.notdef': contours(slatted(octagon(80, 0, 600, 750, 90)))}
    widths = {'.notdef': (ADVANCE, 53)}
    cmap = {}
    for char, shape in shapes.items():
        name = f'uni{ord(char):04X}'
        glyphs[name] = contours(slatted(shape))
        advance = 260 if char in ':.' else 360 if char == ' ' else ADVANCE
        widths[name] = (advance, round(shape.bounds[0]) if not shape.is_empty else 0)
        cmap[ord(char)] = name
        if char.isascii() and char.isalpha():
            cmap[ord(char.lower())] = name
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(widths)
    fb.setupHorizontalHeader(ascent=820, descent=-180, lineGap=0)
    fb.setupNameTable({
        'familyName': 'ChronoNeon', 'styleName': 'Regular',
        'uniqueFontIdentifier': 'ChronoLampetia:ChronoNeon:1.000',
        'fullName': 'ChronoNeon Regular', 'psName': 'ChronoNeon-Regular',
        'version': 'Version 1.000',
        'copyright': 'Copyright 2026 The Chrono Lampetia Project Authors',
        'licenseDescription': 'This Font Software is licensed under the SIL Open Font License, Version 1.1.',
        'licenseInfoURL': 'https://openfontlicense.org/open-font-license-official-text/',
        'description': 'Original chamfered horizontal-slat display geometry. Generated from project-owned coordinates; no source font.',
    })
    fb.setupOS2(version=4, sTypoAscender=820, sTypoDescender=-180, sTypoLineGap=0,
                usWinAscent=820, usWinDescent=180, sxHeight=750, sCapHeight=750,
                usWeightClass=400, fsSelection=0xC0)
    fb.setupPost(isFixedPitch=0)
    fb.setupMaxp()
    # Fixed Mac-epoch timestamp prevents a rebuild from changing the asset.
    fb.font['head'].created = fb.font['head'].modified = 3781728000
    fb.font.recalcTimestamp = False
    output.parent.mkdir(parents=True, exist_ok=True)
    fb.save(output)
    print(f'Built {output.relative_to(ROOT) if output.is_relative_to(ROOT) else output}: '
          f'{len(glyphs)} glyphs, {len(cmap)} codepoints, original slatted outlines')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'assets/fonts/ChronoNeon.ttf')
    build(parser.parse_args().output.resolve())
