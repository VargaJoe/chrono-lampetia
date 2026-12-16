# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Structural proof for the original display font; run in its authoring venv."""
import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('chrono_neon', ROOT / 'tool/build_chrono_neon_font.py')
author = importlib.util.module_from_spec(spec)
spec.loader.exec_module(author)


class ChronoNeonFontTest(unittest.TestCase):
    def test_binary_is_reproducible_from_original_vector_source(self):
        with tempfile.TemporaryDirectory(dir=ROOT / 'build/skin-review') as directory:
            output = Path(directory) / 'ChronoNeon.ttf'
            author.build(output)
            self.assertEqual(hashlib.sha256(output.read_bytes()).digest(),
                             hashlib.sha256((ROOT / 'assets/fonts/ChronoNeon.ttf').read_bytes()).digest())

    def test_real_glyphs_tabular_digits_aliases_and_declared_license(self):
        with TTFont(ROOT / 'assets/fonts/ChronoNeon.ttf') as font:
            cmap = font.getBestCmap()
            for char in '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz:+-. −—':
                self.assertIn(ord(char), cmap)
            for digit in '0123456789':
                self.assertEqual(font['hmtx'][cmap[ord(digit)]][0], author.ADVANCE)
                self.assertGreater(font['glyf'][cmap[ord(digit)]].numberOfContours, 10)
            for char in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ':
                self.assertEqual(cmap[ord(char)], cmap[ord(char.lower())])
            self.assertEqual(font['hhea'].lineGap, 0)
            self.assertIn('SIL Open Font License', font['name'].getDebugName(13))

    def test_horizontal_slots_are_true_missing_vector_ink(self):
        shapes = author.glyph_shapes()
        for char in '0123456789SOLARTIME':
            slatted = author.slatted(shapes[char])
            self.assertGreater(slatted.area, 10000)
            for y in range(author.SLAT, author.CAP_HEIGHT, author.PITCH):
                gap = author.box(-100, y + .1, 800, min(y + author.PITCH - author.SLAT - .1, 750))
                self.assertTrue(slatted.intersection(gap).is_empty, (char, y))


if __name__ == '__main__':
    unittest.main()
