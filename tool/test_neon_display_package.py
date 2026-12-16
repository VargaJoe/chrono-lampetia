# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Strict external authoring contract for the opt-in typography capability."""
import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('skin_package', ROOT / 'tool/skin_package.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)


class NeonDisplayPackageTest(unittest.TestCase):
    def test_type_b_and_native_hands_are_portable_bundled_capabilities(self):
        files = helper.folder_files(ROOT / 'examples/community_skin/copper_dunes')
        skin = json.loads(files['skin.json'])
        skin['effects'].update(neonDisplay=True, handStyle='cybernetic')
        skin['typography']['displayFontFamily'] = 'ChronoNeon'
        _, valid = helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})
        self.assertTrue(valid['effects']['neonDisplay'])
        self.assertEqual(valid['effects']['handStyle'], 'cybernetic')
        for value in ['true', 1, [], {}]:
            with self.subTest(value=value):
                skin['effects']['neonDisplay'] = value
                with self.assertRaisesRegex(ValueError, 'neonDisplay must be boolean'):
                    helper.validate_files({**files, 'skin.json': json.dumps(skin).encode()})


if __name__ == '__main__':
    unittest.main()
