# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Executable authoring workflow checks: python -m unittest tool/test_skin_package.py."""
import importlib.util
import json
import struct
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / 'tool/skin_package.py'
spec = importlib.util.spec_from_file_location('skin_package', SCRIPT)
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)


class AuthoringWorkflowTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.folder = self.root / 'My skin'
        shutil.copytree(ROOT / 'examples/community_skin/copper_dunes', self.folder)

    def run_helper(self, *args, stdin=None):
        return subprocess.run([sys.executable, str(SCRIPT), *map(str, args)], input=stdin,
                              capture_output=True, text=True, cwd=self.root)

    def test_sculpted_and_readout_capabilities_round_trip_and_reject_wrong_types(self):
        files = helper.folder_files(self.folder)
        skin = json.loads(files['skin.json'])
        skin['effects'].update(handStyle='sculpted', outlinedReadouts=False, offsetBadge=True)
        files['skin.json'] = json.dumps(skin).encode()
        _, validated = helper.validate_files(files)
        self.assertEqual(validated['effects']['handStyle'], 'sculpted')
        self.assertFalse(validated['effects']['outlinedReadouts'])
        self.assertTrue(validated['effects']['offsetBadge'])
        for field in ['outlinedReadouts', 'offsetBadge']:
            broken = json.loads(files['skin.json'])
            broken['effects'][field] = 'false'
            with self.assertRaises(ValueError):
                helper.validate_files({**files, 'skin.json': json.dumps(broken).encode()})

    def test_optional_minimal_style_accepts_only_exact_names(self):
        helper.validate_effects({})
        for value in ('line', 'sunArc', 'disc'):
            helper.validate_effects({'minimalStyle': value})
        for value in (None, '', 'sunarc', ' disc', False, 1, [], {}):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, 'Unsupported minimalStyle'):
                helper.validate_effects({'minimalStyle': value})
        for field in ('unknown', 'solidBackground'):
            with self.subTest(field=field), self.assertRaises(ValueError):
                helper.validate_effects({'minimalStyle': 'line', field: 'false'})

    def test_botanical_native_style_builds_without_image_hands_and_stays_strict(self):
        skin_path = self.folder / 'skin.json'
        skin = json.loads(skin_path.read_bytes())
        skin['effects'].update(handStyle='botanical', outlinedReadouts=False,
                               offsetBadge=False, glowMaxOpacity=0)
        native_images = ('hourHandImage', 'minuteHandImage', 'secondHandImage',
                         'centerHubImage', 'tickImage')
        skin['components'].update({key: None for key in native_images})
        skin['components'].update(markingsRadius=.86, faceMask='transparent')
        skin_path.write_text(json.dumps(skin), encoding='utf-8')
        target = self.root / 'Botanical.solar-skin'
        built = self.run_helper('build', self.folder, target)
        self.assertEqual(built.returncode, 0, built.stderr)
        files = helper.read_package(target)
        _, restored = helper.validate_files(files)
        self.assertEqual(restored['effects']['handStyle'], 'botanical')
        self.assertEqual(restored['components']['markingsRadius'], .86)
        self.assertTrue(all(restored['components'][key] is None for key in native_images))
        self.assertEqual(restored['availableClockFaces'], skin['availableClockFaces'])
        restored['effects']['handStyle'] = 'botanic'
        with self.assertRaisesRegex(ValueError, 'Unsupported handStyle'):
            helper.validate_files({**files, 'skin.json': json.dumps(restored).encode()})

    def test_fixed_scene_profiles_and_architectural_style_build_and_restore(self):
        skin_path = self.folder / 'skin.json'
        for profile, midday in [('woodland', 'day'), ('city', 'noon')]:
            with self.subTest(profile=profile):
                skin = json.loads(skin_path.read_bytes())
                skin['atmosphere'] = {stop: 'assets/noon.png' for stop in ('dawn', midday, 'dusk', 'night')}
                scene = {'profile': profile}
                if profile == 'city':
                    scene['lights'] = [{'x': .8, 'y': .8, 'width': .2, 'height': .2, 'color': '#fFC08A'}] * 256
                    skin['effects']['handStyle'] = 'architectural'
                skin['effects']['fixedScene'] = scene
                skin_path.write_text(json.dumps(skin), encoding='utf-8')
                target = self.root / f'{profile}.solar-skin'
                built = self.run_helper('build', self.folder, target)
                self.assertEqual(built.returncode, 0, built.stderr)
                _, restored = helper.validate_files(helper.read_package(target))
                self.assertEqual(restored['effects']['fixedScene'], scene)
                self.assertEqual(set(restored['atmosphere'].values()), {'assets/noon.png'})
                if profile == 'city':
                    self.assertEqual(restored['effects']['handStyle'], 'architectural')

        files = helper.folder_files(self.folder)
        skin['effects']['fixedScene'] = None
        skin.pop('atmosphere')
        helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})

    def test_fixed_scene_rejects_invalid_schema_and_multiple_masters(self):
        files = helper.folder_files(self.folder)
        base = json.loads(files['skin.json'])
        base['atmosphere'] = {stop: 'assets/noon.png' for stop in ('dawn', 'noon', 'dusk', 'night')}
        light = {'x': .2, 'y': .3, 'width': .05, 'height': .1, 'color': '#FFC08A'}
        base['effects']['fixedScene'] = {'profile': 'city', 'lights': [light]}
        scene_cases = [False, [], 'city', {}, {'profile': 'forest'}, {'profile': 1},
                       {'profile': 'city', 'extra': 0}, {'profile': 'city', 'lights': None},
                       {'profile': 'city', 'lights': {}}, {'profile': 'city', 'lights': [light] * 257},
                       {'profile': 'city', 'lights': [None]}, {'profile': 'city', 'lights': [[]]}]
        for scene in scene_cases:
            with self.subTest(scene=scene):
                skin = json.loads(json.dumps(base))
                skin['effects']['fixedScene'] = scene
                with self.assertRaises(ValueError):
                    helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})
        invalid_lights = [
            {**light, 'x': -.01}, {**light, 'x': 1.01}, {**light, 'x': True},
            {**light, 'y': '0.3'}, {**light, 'y': float('nan')},
            {**light, 'width': 0}, {**light, 'height': -.01},
            {**light, 'width': .201}, {**light, 'height': float('inf')},
            {**light, 'x': .99}, {**light, 'y': .95},
            {**light, 'color': '#FFFFC08A'}, {**light, 'color': '#FC0'},
            {**light, 'color': 'FFC08A'}, {**light, 'color': '#ZZC08A'},
            {**light, 'color': None}, {**light, 'extra': True},
            {key: value for key, value in light.items() if key != 'height'},
        ]
        for broken_light in invalid_lights:
            with self.subTest(light=broken_light):
                skin = json.loads(json.dumps(base))
                skin['effects']['fixedScene']['lights'] = [broken_light]
                with self.assertRaises(ValueError):
                    helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})
        missing_stop_cases = [{stop: path for stop, path in base['atmosphere'].items() if stop != missing}
                              for missing in ('dawn', 'noon', 'dusk', 'night')]
        for atmosphere in [None, {}, *missing_stop_cases,
                           {**base['atmosphere'], 'night': 'assets/night.png'},
                           {**base['atmosphere'], 'day': 'assets/dawn.png'}]:
            with self.subTest(atmosphere=atmosphere):
                skin = json.loads(json.dumps(base))
                skin['atmosphere'] = atmosphere
                with self.assertRaises(ValueError):
                    helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})

    def test_guided_edit_build_portability_and_non_overwrite(self):
        edited = self.run_helper('edit', self.folder, stdin='community.my_dunes\nMy Dunes\nJane Artist\n1.1.0\nMy original landscape\nquarterTicks,allHours\nallHours\n#3FAABB\n')
        self.assertEqual(edited.returncode, 0, edited.stderr)
        target = self.root / 'My Dunes.solar-skin'
        built = self.run_helper('build', self.folder, target)
        self.assertEqual(built.returncode, 0, built.stderr)
        before = target.read_bytes()
        shutil.rmtree(self.folder)
        valid = self.run_helper('validate', target)
        self.assertEqual(valid.returncode, 0, valid.stderr)
        self.assertIn('community.my_dunes', valid.stdout)
        manifest, skin = helper.validate_files(helper.read_package(target))
        self.assertEqual(manifest['author'], 'Jane Artist')
        self.assertEqual(skin['availableClockFaces'], ['quarterTicks', 'allHours'])
        self.assertEqual(skin['clockTheme']['dark']['analogSecondHand'], '#3FAABB')
        self.assertGreater(len(helper.read_package(target)['assets/noon.png']), 1000)
        self.assertEqual(target.read_bytes(), before)

    def test_missing_asset_and_invalid_default_leave_no_output(self):
        (self.folder / 'assets/hour.png').unlink()
        target = self.root / 'bad.solar-skin'
        result = self.run_helper('build', self.folder, target)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Missing', result.stderr)
        self.assertFalse(target.exists())
        files = helper.folder_files(ROOT / 'examples/community_skin/copper_dunes')
        skin = json.loads(files['skin.json'])
        skin['defaultClockFace'] = 'unsupported'
        files['skin.json'] = json.dumps(skin).encode()
        with self.assertRaisesRegex(ValueError, 'defaultClockFace'):
            helper.validate_files(files)

    def test_traversal_archive_rejected_before_reading_entry(self):
        target = self.root / 'traversal.solar-skin'
        with zipfile.ZipFile(target, 'w') as archive:
            archive.writestr('../outside.png', b'not an image')
        result = self.run_helper('validate', target)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root.parent / 'outside.png').exists())

    def test_init_and_build_work_outside_developer_checkout(self):
        # The helper plus downloaded authoring folder are sufficient.
        standalone = self.root / 'skin_package.py'
        shutil.copyfile(SCRIPT, standalone)
        target = self.root / 'standalone.solar-skin'
        result = subprocess.run([sys.executable, str(standalone), 'build', str(self.folder), str(target)], capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        snapshot = target.read_bytes()
        again = self.run_helper('build', self.folder, target)
        self.assertNotEqual(again.returncode, 0)
        self.assertEqual(snapshot, target.read_bytes())

    def test_runtime_schema_rejects_unknown_fields_and_invalid_nested_types(self):
        mutations = [
            lambda skin: skin.update({'unknownExtension': True}),
            lambda skin: skin['lightColors'].update({'extraColor': '#123456'}),
            lambda skin: skin['clockTheme']['dark'].update({'analogClockBorderWidth': True}),
            lambda skin: skin['typography'].update({'headingWeight': 650}),
            lambda skin: skin['typography'].update({'bodyWeight': '400'}),
            lambda skin: skin['components'].update({'markingsRadius': 0}),
            lambda skin: skin['components'].update({'hourHandRotationOffsetDegrees': 361}),
            lambda skin: skin['effects'].update({'glassBlurSigma': 41}),
            lambda skin: skin['effects'].update({'glassRadius': '20'}),
            lambda skin: skin['effects'].update({'handStyle': 'scripted'}),
            lambda skin: skin['effects'].update({'widgetTransparent': {'glowOpacity': 2}}),
            lambda skin: skin['effects'].update({'widgetTransparent': {'unknown': 1}}),
        ]
        for mutate in mutations:
            with self.subTest(mutation=mutate):
                files = helper.folder_files(self.folder)
                skin = json.loads(files['skin.json'])
                mutate(skin)
                files['skin.json'] = json.dumps(skin).encode()
                with self.assertRaises(ValueError):
                    helper.validate_files(files)

    def test_metadata_limits_id_and_all_runtime_builtin_font_choices(self):
        files = helper.folder_files(self.folder)
        manifest, skin = helper.validate_files(files)
        for identifier in ['community.' + 'a' * 90, 'community.valid-id_name.v2']:
            manifest['id'] = skin['id'] = identifier
            files['manifest.json'] = json.dumps(manifest).encode()
            files['skin.json'] = json.dumps(skin).encode()
            helper.validate_files(files)
        for identifier in ['community.' + 'a' * 91, 'community.a..b', 'community.a.', 'community._bad', 'helio']:
            manifest['id'] = skin['id'] = identifier
            files['manifest.json'] = json.dumps(manifest).encode()
            files['skin.json'] = json.dumps(skin).encode()
            with self.assertRaises(ValueError):
                helper.validate_files(files)
        manifest['id'] = skin['id'] = 'community.valid'
        files['manifest.json'] = json.dumps(manifest).encode()
        for family in helper.BUILTIN_FONTS:
            skin['typography']['fontFamily'] = family
            files['skin.json'] = json.dumps(skin).encode()
            helper.validate_files(files)

    def test_png_16_mi_pixel_limit_is_structural_and_matches_runtime_cap(self):
        files = helper.folder_files(self.folder)
        image = bytearray(files['assets/noon.png'])
        struct.pack_into('>II', image, 16, 4096, 4096)
        files['assets/noon.png'] = bytes(image)
        # The helper reads dimensions; the app performs final pixel decoding.
        helper.validate_files(files)
        struct.pack_into('>I', image, 16, 4097)
        files['assets/noon.png'] = bytes(image)
        with self.assertRaisesRegex(ValueError, 'oversized PNG'):
            helper.validate_files(files)

    def test_declared_font_structures_and_windows_unsafe_paths(self):
        files = helper.folder_files(self.folder)
        manifest, skin = helper.validate_files(files)
        files['assets/body.ttf'] = (ROOT / 'assets/fonts/Figtree-Regular.ttf').read_bytes()
        manifest['fonts'] = {'Custom Body': 'assets/body.ttf'}
        skin['typography']['fontFamily'] = 'Custom Body'
        files['manifest.json'] = json.dumps(manifest).encode()
        files['skin.json'] = json.dumps(skin).encode()
        helper.validate_files(files)
        files['assets/body.ttf'] = b'true' + bytes(32)
        with self.assertRaisesRegex(ValueError, 'TTF/OTF'):
            helper.validate_files(files)
        for name in ['assets/CON.png', 'assets/a./b.png', 'assets/a /b.png', 'assets/unicodé.png']:
            with self.assertRaises(ValueError):
                helper.safe_path(name)


if __name__ == '__main__':
    unittest.main()
