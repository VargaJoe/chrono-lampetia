#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Build ChronoStencil, the original TYPE A chamfered stencil display font.

PowerShell, from the project root:
  build/skin-review/font-authoring-venv/Scripts/python.exe tool/build_chrono_stencil_font.py

Use the pinned tool/chrono_neon_font_requirements.txt authoring dependencies.
Only glyph_shapes() and contours() from the project-owned ChronoNeon builder
are reused. No existing font binary, external outline or raster tracing is read.
Two diagonal stencil openings replace TYPE B's horizontal slat treatment.
The generated TrueType outlines and all font timestamps are deterministic.
Font Software: SIL Open Font License 1.1; see tool/ChronoStencil-OFL.txt.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from shapely.geometry import Polygon
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUTPUT = ROOT / 'examples/community_skin/cyberware_stencil/assets/ChronoStencil.ttf'
ADVANCE = 680
CAP_HEIGHT = 750
FONT_TIMESTAMP = 3781728000
# At 30 px, the openings are 1.26 px wide perpendicular to the diagonal.
CUT_WIDTH = 42
CUT_SLOPE = .7
CUT_INTERCEPTS = (232, 520)
MIN_ISLAND_AREA = 1200

# Load by source path so both direct CLI invocation and unittest imports work
# without modifying sys.path or depending on the caller's working directory.
_spec = importlib.util.spec_from_file_location(
    '_chrono_stencil_original_geometry', Path(__file__).with_name('build_chrono_neon_font.py'))
_source = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_source)
glyph_shapes = _source.glyph_shapes
contours = _source.contours


def stencil_slots():
    """Parallel diagonal voids, measured in source glyph coordinates."""
    # y = slope * (x - 340) + intercept; convert perpendicular width to y.
    half_height = CUT_WIDTH * (1 + CUT_SLOPE ** 2) ** .5 / 2
    left, right = -100, 800
    return unary_union([
        Polygon([(left, CUT_SLOPE * (left - 340) + y - half_height),
                 (right, CUT_SLOPE * (right - 340) + y - half_height),
                 (right, CUT_SLOPE * (right - 340) + y + half_height),
                 (left, CUT_SLOPE * (left - 340) + y + half_height)])
        for y in CUT_INTERCEPTS
    ])

def stencilled(shape):
    """Keep the original solid geometric strokes, opening only diagonal cuts."""
    cut = shape.difference(stencil_slots())
    polygons = [cut] if cut.geom_type == 'Polygon' else cut.geoms
    # Discard microscopic corner fragments, not structural strokes or counters.
    return unary_union([polygon for polygon in polygons
                        if polygon.geom_type == 'Polygon' and polygon.area >= MIN_ISLAND_AREA])


def punctuation(shape):
    """Chamfer punctuation corners without cutting away clock separators."""
    if shape.is_empty:
        return shape
    return shape.buffer(-12, join_style=2).buffer(12, join_style=3)


def build(output):
    output = Path(output).resolve()
    shapes = glyph_shapes()
    # A chamfered missing-glyph frame, independent of any external source font.
    frame = Polygon([(80, 80), (160, 0), (520, 0), (600, 80),
                     (600, 670), (520, 750), (160, 750), (80, 670)])
    frame = frame.difference(Polygon([(186, 106), (494, 106),
                                     (494, 644), (186, 644)]))
    notdef = stencilled(frame)
    glyphs = {'.notdef': contours(notdef)}
    widths = {'.notdef': (ADVANCE, round(notdef.bounds[0]))}
    cmap = {}
    for char, source in shapes.items():
        shape = stencilled(source) if char.isascii() and char.isalnum() else punctuation(source)
        name = f'uni{ord(char):04X}'
        glyphs[name] = contours(shape)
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
        'familyName': 'ChronoStencil', 'styleName': 'Regular',
        'uniqueFontIdentifier': 'ChronoLampetia:ChronoStencil:1.000',
        'fullName': 'ChronoStencil Regular', 'psName': 'ChronoStencil-Regular',
        'version': 'Version 1.000',
        'copyright': 'Copyright 2026 The Chrono Lampetia Project Authors',
        'licenseDescription': 'This Font Software is licensed under the SIL Open Font License, Version 1.1. No Reserved Font Names.',
        'licenseInfoURL': 'https://openfontlicense.org/open-font-license-official-text/',
        'description': 'Original TYPE A chamfered geometric forms with diagonal stencil cuts. Shares project-owned coordinate geometry with ChronoNeon; no source font, external outlines or horizontal slats.',
    })
    fb.setupOS2(version=4, sTypoAscender=820, sTypoDescender=-180, sTypoLineGap=0,
                usWinAscent=820, usWinDescent=180, sxHeight=750, sCapHeight=750,
                usWeightClass=400, fsSelection=0xC0)
    fb.setupPost(isFixedPitch=0)
    fb.setupMaxp()
    fb.font['head'].created = fb.font['head'].modified = FONT_TIMESTAMP
    fb.font.recalcTimestamp = False
    output.parent.mkdir(parents=True, exist_ok=True)
    fb.save(output)
    relative = output.relative_to(ROOT) if output.is_relative_to(ROOT) else output
    print(f'Built {relative}: {len(glyphs)} glyphs, {len(cmap)} codepoints, diagonal stencil outlines')
    print('SHA256 ' + hashlib.sha256(output.read_bytes()).hexdigest())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    build(parser.parse_args().output)
