# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Real alternative packages: strict authoring, provenance and reproducibility."""
import contextlib
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('concept_examples', ROOT / 'tool/create_concept_community_examples.py')
concepts = importlib.util.module_from_spec(spec)
spec.loader.exec_module(concepts)


class ConceptCommunityExamplesTest(unittest.TestCase):
    def test_six_real_packages_use_distinct_ids_native_hands_and_eight_selectable_faces(self):
        ids = set()
        for suffix, (_, _, style, _, _, _) in concepts.PACKAGES.items():
            with self.subTest(package=suffix):
                files = concepts.helper.folder_files(concepts.SOURCES / suffix)
                manifest, skin = concepts.helper.validate_files(files)
                ids.add(manifest['id'])
                self.assertEqual(manifest['id'], 'community.' + suffix)
                self.assertEqual(skin['effects']['handStyle'], style)
                self.assertEqual(skin['availableClockFaces'], concepts.FACES)
                self.assertNotIn('fixedScene', skin['effects'])
                self.assertEqual(skin['defaultClockFace'],
                    'framedAllTicks' if suffix.startswith('cyber') else 'framedQuarterTicks')
                for field in ('hourHandImage', 'minuteHandImage', 'secondHandImage', 'tickImage', 'centerHubImage'):
                    if suffix in concepts.HAND_OVERRIDES and field != 'tickImage':
                        self.assertIn(skin['components'][field], files)
                    else:
                        self.assertIsNone(skin['components'][field])
        self.assertEqual(len(ids), 6)

    def test_two_painting_concepts_and_approved_background_reuse_are_honest(self):
        for suffix in concepts.PACKAGES:
            folder = concepts.SOURCES / suffix
            skin = json.loads((folder / 'skin.json').read_bytes())
            if suffix in ('nature_naturalist', 'urban_precision'):
                self.assertEqual(skin['atmosphere'], {
                    'dawn': 'assets/day.png', 'noon': 'assets/day.png',
                    'dusk': 'assets/night.png', 'night': 'assets/night.png'})
                self.assertIn('Two independent day/night paintings', (folder / 'README.txt').read_text())
            for target, source in concepts.copied_backgrounds(suffix).items():
                self.assertEqual((folder / target).read_bytes(), (ROOT / source).read_bytes())
            readme = (folder / 'README.txt').read_text(encoding='utf-8')
            self.assertIn('NOT an original production snapshot', readme)
            self.assertIn(concepts.PACKAGES[suffix][4], readme)
            self.assertIn(concepts.PACKAGES[suffix][5], readme)

    def test_type_a_is_a_real_packaged_ofl_font_and_type_b_stays_bundled(self):
        folder = concepts.SOURCES / 'cyberware_stencil'
        files = concepts.helper.folder_files(folder)
        manifest, skin = concepts.helper.validate_files(files)
        self.assertEqual(manifest['fonts'], {'ChronoStencil': 'assets/ChronoStencil.ttf'})
        self.assertNotIn('ChronoStencil', concepts.helper.BUILTIN_FONTS)
        self.assertEqual(skin['typography']['displayFontFamily'], 'ChronoStencil')
        self.assertGreater(len(files['assets/ChronoStencil.ttf']), 1024)
        full_ofl = (ROOT / 'tool/ChronoStencil-OFL.txt').read_text(encoding='utf-8')
        self.assertIn(full_ofl, files['LICENSE.txt'].decode('utf-8'))
        for suffix in concepts.PACKAGES:
            if suffix == 'cyberware_stencil': continue
            other = concepts.helper.folder_files(concepts.SOURCES / suffix)
            self.assertFalse(any(path.lower().endswith(('.ttf', '.otf')) for path in other))
        heavy = json.loads((concepts.SOURCES / 'cyberware_heavy_neon/skin.json').read_bytes())
        self.assertEqual(heavy['typography']['displayFontFamily'], 'ChronoNeon')
        self.assertTrue(heavy['effects']['neonDisplay'])
        self.assertEqual((concepts.SOURCES / 'cyberware_stencil/assets/bezel.png').read_bytes(),
                         (concepts.SOURCES / 'cyberware_heavy_neon/assets/bezel.png').read_bytes())
        for name in ('hand_hour', 'hand_minute', 'hand_second', 'center_hub'):
            self.assertEqual((concepts.SOURCES / f'cyberware_stencil/assets/{name}.png').read_bytes(),
                             (concepts.SOURCES / f'cyberware_heavy_neon/assets/{name}.png').read_bytes())

    def test_official_builder_reproduces_archives_and_manifest_fingerprints(self):
        recorded = json.loads((concepts.SOURCES / 'collection.json').read_bytes())
        entries = {item['id']: item for item in recorded['packages']
                   if item['id'].removeprefix('community.') in concepts.PACKAGES}
        self.assertEqual(len(entries), 6)
        work = ROOT / 'build/community-examples'
        work.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=work) as temporary:
            for suffix in concepts.PACKAGES:
                with self.subTest(package=suffix):
                    folder = concepts.SOURCES / suffix
                    target = Path(temporary) / (suffix + '.solar-skin')
                    with contextlib.redirect_stdout(io.StringIO()):
                        result = concepts.helper.main(['build', str(folder), str(target)])
                    self.assertEqual(result, 0)
                    files = concepts.helper.folder_files(folder)
                    self.assertEqual(target.read_bytes(), concepts.archive_bytes(files))
                    retained = concepts.OUTPUT / (suffix + '-1.0.0.solar-skin')
                    if retained.exists():
                        self.assertEqual(target.read_bytes(), retained.read_bytes())
                    row = entries['community.' + suffix]
                    self.assertEqual(row['sha256'], concepts.digest(target.read_bytes()))
                    self.assertEqual(row['bytes'], target.stat().st_size)
                    self.assertNotIn(b'MIT License', files['LICENSE.txt'])
                    self.assertIn((ROOT / 'licenses' / 'Lampetia-artwork.txt').read_text(encoding='utf-8').strip(),
                                  files['LICENSE.txt'].decode('utf-8'))
                    concepts.helper.validate_files(concepts.helper.read_package(target))


if __name__ == '__main__':
    unittest.main()
