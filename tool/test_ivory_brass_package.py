# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Real source/build and strict capability proof for the Ivory & Brass package."""
import contextlib
import importlib.util
import io
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'examples/community_skin/ivory_brass'
spec = importlib.util.spec_from_file_location('skin_package', ROOT / 'tool/skin_package.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)
FACES = ['handsOnly', 'frameAndHands', 'quarterTicks', 'allTicks',
         'framedQuarterTicks', 'framedAllTicks', 'quarterNumbers', 'allHours']


class IvoryBrassPackageTest(unittest.TestCase):
    def files(self, field=None, value=None):
        files = helper.folder_files(SOURCE)
        if field is not None:
            skin = json.loads(files['skin.json'])
            skin['effects'][field] = value
            files['skin.json'] = json.dumps(skin).encode()
        return files

    def test_real_native_source_has_exact_identity_presets_and_no_asset_payload(self):
        files = self.files()
        manifest, skin = helper.validate_files(files)
        self.assertEqual(set(files), {'manifest.json', 'skin.json', 'README.txt', 'LICENSE.txt'})
        self.assertEqual(manifest['id'], 'community.ivory_brass')
        self.assertEqual(manifest['name'], 'Ivory & Brass')
        self.assertEqual(manifest['version'], '1.0.0')
        self.assertEqual(skin['availableClockFaces'], FACES)
        self.assertEqual(skin['defaultClockFace'], 'allHours')
        self.assertEqual(skin['effects']['handStyle'], 'eyelet')
        self.assertEqual(skin['effects']['numeralStyle'], 'roman')
        self.assertTrue(skin['effects']['solidBackground'])
        self.assertFalse(skin['effects']['outlinedReadouts'])
        self.assertTrue(skin['effects']['offsetBadge'])
        self.assertEqual(skin['effects']['glowMaxOpacity'], 0)
        self.assertNotIn('fixedScene', skin['effects'])
        self.assertNotIn('atmosphere', skin)
        self.assertEqual(skin['components'], {'markingsRadius': .91})
        self.assertEqual(skin['lightColors']['background'], '#F3F0E7')
        self.assertEqual(skin['darkColors']['background'], '#101C2B')

    def test_native_hand_and_number_enums_are_strict(self):
        for hand in ['lancet', 'eyelet']:
            for numeral in ['arabic', 'roman']:
                with self.subTest(hand=hand, numeral=numeral):
                    files = self.files('handStyle', hand)
                    skin = json.loads(files['skin.json'])
                    skin['effects']['numeralStyle'] = numeral
                    helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})
        for field, values in {
            'solidBackground': ['true', 'false', 0, 1, [], {}],
            'numeralStyle': ['Roman', 'latin', '', True, 1, [], {}],
            'handStyle': ['lancet-like', 'eyelets', '', True, 1, [], {}],
        }.items():
            for value in values:
                with self.subTest(field=field, value=value):
                    with self.assertRaises(ValueError):
                        helper.validate_files(self.files(field, value))

    def test_absent_and_null_new_capabilities_remain_valid(self):
        for use_null in [False, True]:
            files = self.files()
            skin = json.loads(files['skin.json'])
            for field in ['solidBackground', 'numeralStyle']:
                if use_null:
                    skin['effects'][field] = None
                else:
                    del skin['effects'][field]
            helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})

    def test_portable_weight_400_is_valid_and_420_stays_outside_existing_contract(self):
        files = self.files()
        skin = json.loads(files['skin.json'])
        self.assertEqual(skin['typography']['headingWeight'], 400)
        skin['typography']['headingWeight'] = 420
        with self.assertRaisesRegex(ValueError, 'multiple of 100'):
            helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})

    def test_actual_archive_build_is_deterministic_and_roundtrips(self):
        work = ROOT / 'build/skin-review'
        work.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=work) as directory:
            targets = [Path(directory) / f'ivory-{i}.solar-skin' for i in [1, 2]]
            for target in targets:
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(helper.main(['build', str(SOURCE), str(target)]), 0)
                manifest, skin = helper.validate_files(helper.read_package(target))
                self.assertEqual(manifest['id'], 'community.ivory_brass')
                self.assertEqual(skin['effects']['numeralStyle'], 'roman')
            self.assertEqual(targets[0].read_bytes(), targets[1].read_bytes())
            with zipfile.ZipFile(targets[0]) as archive:
                self.assertEqual(archive.namelist(), sorted(archive.namelist()))
                self.assertEqual({info.date_time for info in archive.infolist()}, {(2026, 1, 1, 0, 0, 0)})


if __name__ == '__main__':
    unittest.main()
