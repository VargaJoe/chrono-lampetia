# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Validate the five original community skins from their source folders."""
import contextlib
import io
import tempfile
import unittest
from pathlib import Path

if __package__:
    from . import skin_package
else:
    import skin_package

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / 'examples/community_skin'
FACES = ['handsOnly', 'frameAndHands', 'quarterTicks', 'allTicks',
         'framedQuarterTicks', 'framedAllTicks', 'quarterNumbers', 'allHours']
# Original author, default clock face, hand style and number of unique images.
PACKAGES = {
    'classic_blue_legacy': ('VargaJoe', 'framedQuarterTicks', 'standard', 0),
    'cyberpunk_legacy': ('Iris', 'framedAllTicks', 'image', 6),
    'helio_legacy': ('Iris', 'framedQuarterTicks', 'instrument', 4),
    'metropolis_legacy': ('Iris', 'framedQuarterTicks', 'image', 7),
    'nature_legacy': ('Iris', 'framedQuarterTicks', 'image', 7),
}


class LegacySkinPackagesTest(unittest.TestCase):
    def test_original_faces_hands_and_artwork(self):
        for folder, (author, default, hands, count) in PACKAGES.items():
            with self.subTest(package=folder):
                files = skin_package.folder_files(SOURCES / folder)
                manifest, skin = skin_package.validate_files(files)
                self.assertEqual(manifest['id'], 'community.' + folder)
                self.assertEqual(manifest['author'], author)
                self.assertFalse(manifest.get('fonts'))
                self.assertEqual(skin['availableClockFaces'], FACES)
                self.assertEqual(skin['defaultClockFace'], default)
                self.assertEqual(skin['effects']['handStyle'], hands)
                self.assertNotIn('fixedScene', skin['effects'])
                images = set(skin.get('atmosphere', {}).values())
                components = skin.get('components', {})
                images.update(components[key] for key in skin_package.COMPONENT_FIELDS
                              if components.get(key) is not None)
                self.assertEqual(len(images), count)
                self.assertEqual(set(files), skin_package.ROOT_FILES | images)

    def test_classic_blue_preserves_palettes_frame_and_portable_font(self):
        files = skin_package.folder_files(SOURCES / 'classic_blue_legacy')
        _, skin = skin_package.validate_files(files)
        for mode, border, face in [('light', '#1976D2', '#FFFFFF'), ('dark', '#90CAF9', '#1E1E1E')]:
            theme = skin['clockTheme'][mode]
            self.assertEqual(theme['analogClockBorder'], border)
            self.assertEqual(theme['analogClockFace'], face)
            self.assertEqual(theme['analogClockBorderWidth'], 4)
        self.assertEqual(skin['typography']['fontFamily'], 'Fraunces')
        self.assertEqual(skin['typography']['displayFontFamily'], 'Fraunces')
        readme = files['README.txt'].decode('utf-8')
        for detail in ['Georgia', 'Fraunces', 'card layout', 'time-of-day gradients']:
            self.assertIn(detail, readme)

    def test_original_license_and_credits(self):
        license_text = (ROOT / 'licenses/Lampetia-artwork.txt').read_bytes()
        for folder, (author, _, _, count) in PACKAGES.items():
            with self.subTest(package=folder):
                source = SOURCES / folder
                self.assertEqual((source / 'LICENSE.txt').read_bytes(), license_text)
                readme = (source / 'README.txt').read_text(encoding='utf-8')
                self.assertIn(author, readme)
                self.assertIn('See LICENSE.txt for the artwork and skin terms.', readme)
                if count:
                    self.assertIn('AI-generated', readme)

    def test_builder_round_trips_every_package_file(self):
        work = ROOT / 'build/community-examples'
        work.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=work) as directory:
            for folder in PACKAGES:
                with self.subTest(package=folder):
                    source = SOURCES / folder
                    target = Path(directory) / (folder + '.solar-skin')
                    with contextlib.redirect_stdout(io.StringIO()):
                        self.assertEqual(skin_package.main(['build', str(source), str(target)]), 0)
                    restored = skin_package.read_package(target)
                    skin_package.validate_files(restored)
                    self.assertEqual(restored, skin_package.folder_files(source))


if __name__ == '__main__':
    unittest.main()
