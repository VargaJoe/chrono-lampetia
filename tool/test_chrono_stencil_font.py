# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""ChronoStencil binary, geometry and reproducibility checks in the authoring venv.

build/skin-review/font-authoring-venv/Scripts/python.exe -m unittest tool/test_chrono_stencil_font.py
"""
import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.ttLib.sfnt import calcChecksum
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / 'examples/community_skin/cyberware_stencil/assets/ChronoStencil.ttf'
spec = importlib.util.spec_from_file_location('chrono_stencil', ROOT / 'tool/build_chrono_stencil_font.py')
author = importlib.util.module_from_spec(spec)
spec.loader.exec_module(author)


def decoded_ink(font, char):
    """Decode actual TrueType line contours, rather than trusting source shapes."""
    glyph = font['glyf'][font.getBestCmap()[ord(char)]]
    coordinates, endpoints, flags = glyph.getCoordinates(font['glyf'])
    if any(not flag & 1 for flag in flags):
        raise AssertionError('The designed geometric face must use straight contours')
    start = 0
    polygons = []
    for endpoint in endpoints:
        polygon = Polygon(coordinates[start:endpoint + 1])
        if polygon.is_empty or not polygon.is_valid or polygon.area <= 0:
            raise AssertionError(f'Invalid encoded contour for {char}')
        polygons.append(polygon)
        start = endpoint + 1
    return unary_union(polygons)


class ChronoStencilFontTest(unittest.TestCase):
    def test_checked_in_binary_rebuilds_identically_twice(self):
        with tempfile.TemporaryDirectory(dir=ROOT / 'build/skin-review') as directory:
            first = Path(directory) / 'first.ttf'
            second = Path(directory) / 'second.ttf'
            author.build(first)
            author.build(second)
            expected = hashlib.sha256(FONT.read_bytes()).digest()
            self.assertEqual(hashlib.sha256(first.read_bytes()).digest(), expected)
            self.assertEqual(hashlib.sha256(second.read_bytes()).digest(), expected)

    def test_real_font_coverage_metrics_names_and_license(self):
        self.assertEqual(calcChecksum(FONT.read_bytes()), 0xB1B0AFBA)
        with TTFont(FONT) as font:
            self.assertEqual(font['name'].getDebugName(1), 'ChronoStencil')
            self.assertEqual(font['name'].getDebugName(6), 'ChronoStencil-Regular')
            self.assertIn('SIL Open Font License', font['name'].getDebugName(13))
            self.assertIn('No Reserved Font Names', font['name'].getDebugName(13))
            self.assertIn('project-owned coordinate geometry', font['name'].getDebugName(10))
            self.assertEqual(font['head'].created, author.FONT_TIMESTAMP)
            self.assertEqual(font['head'].modified, author.FONT_TIMESTAMP)
            self.assertEqual(font['head'].unitsPerEm, 1000)
            self.assertEqual(font['hhea'].lineGap, 0)
            self.assertIn('glyf', font)
            self.assertNotIn('CFF ', font)
            cmap = font.getBestCmap()
            for char in '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz:+-. −—':
                self.assertIn(ord(char), cmap)
                glyph = font['glyf'][cmap[ord(char)]]
                if char != ' ':
                    self.assertGreater(glyph.numberOfContours, 0, char)
                    self.assertFalse(glyph.isComposite(), char)
            for digit in '0123456789':
                self.assertEqual(font['hmtx'][cmap[ord(digit)]][0], 680)
            for char in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ':
                self.assertEqual(cmap[ord(char)], cmap[ord(char.lower())])
            self.assertEqual(font['hmtx'][cmap[ord(':')]][0], 260)
            self.assertEqual(font['hmtx'][cmap[ord(' ')]][0], 360)

    def test_encoded_diagonal_openings_are_real_missing_ink(self):
        shapes = author.glyph_shapes()
        with TTFont(FONT) as font:
            for char in '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ':
                with self.subTest(char=char):
                    ink = decoded_ink(font, char)
                    # Integer TrueType coordinates may move an edge by <=1 unit.
                    self.assertLess(ink.intersection(author.stencil_slots().buffer(-2)).area, .01)
                    retained = ink.area / shapes[char].area
                    self.assertGreater(retained, .75)
                    self.assertLess(retained, .97)
                    polygons = [ink] if ink.geom_type == 'Polygon' else ink.geoms
                    self.assertTrue(all(polygon.area >= 1200 for polygon in polygons))
            # Verify angled cut edges actually survived TrueType quantization.
            glyph = font['glyf'][font.getBestCmap()[ord('0')]]
            coordinates, endpoints, _ = glyph.getCoordinates(font['glyf'])
            diagonals = 0
            start = 0
            for endpoint in endpoints:
                ring = list(coordinates[start:endpoint + 1])
                for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
                    if abs(x1 - x0) > 30 and abs((y1 - y0) / (x1 - x0) - .7) < .03:
                        diagonals += 1
                start = endpoint + 1
            self.assertGreaterEqual(diagonals, 4)

    def test_closed_counters_open_and_horizontal_slats_are_absent(self):
        with TTFont(FONT) as font:
            for char in '0689ABDOQPR':
                ink = decoded_ink(font, char)
                polygons = [ink] if ink.geom_type == 'Polygon' else ink.geoms
                self.assertTrue(all(not polygon.interiors for polygon in polygons), char)
            zero = decoded_ink(font, '0')
            # A stencil ring keeps vertical ink at every height. TYPE B's
            # repeated empty horizontal rows would fail this independent probe.
            for y in range(5, 750, 10):
                self.assertGreater(zero.intersection(box(-100, y, 800, y + 1)).area, 0, y)

    def test_license_includes_truthful_source_provenance_and_full_ofl(self):
        license_text = (ROOT / 'tool/ChronoStencil-OFL.txt').read_text(encoding='utf-8')
        self.assertIn('No Reserved Font Names.', license_text)
        self.assertIn('glyph_shapes() and contours()', license_text)
        self.assertIn('No existing font binary', license_text)
        self.assertIn('SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007', license_text)
        self.assertIn('5) The Font Software, modified or unmodified', license_text)
        self.assertIn('OTHER DEALINGS IN THE FONT SOFTWARE.', license_text)


if __name__ == '__main__':
    unittest.main()
