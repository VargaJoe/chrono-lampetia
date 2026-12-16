# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import unittest

if __package__:
    from .check_privacy import findings
else:
    from check_privacy import findings


class PrivacyTests(unittest.TestCase):
    def test_device_evidence(self):
        for text in ['serial ' + 'TEST0001', 'adb -s ' + 'TEST0002',
                     'firstInstallTime=' + '2025-01-01']:
            self.assertTrue(list(findings('docs/notes.md', text.encode())))

    def test_paths_in_text_json_and_binaries(self):
        paths = ['C:' + r'\Users' + r'\example\file', '/home/' + 'example/file']
        for path in paths + [paths[0].replace('\\', '\\\\')]:
            for encoding in ['utf-8', 'utf-16le']:
                self.assertIn('local path', findings('test.dat', path.encode(encoding)))

    def test_local_files(self):
        for path in ['.dart_tool/cache', 'docs/test-phone-result.md', 'build/file',
                     'docs/windows_ui_acceptance.md', 'docs/images/m2/native_windows_sample.jpg',
                     'android/key.properties', 'artifacts/private.zip']:
            self.assertIn('local-only file', findings(path, b''))

    def test_portable_paths_and_device_documentation(self):
        self.assertFalse(list(findings('docs/stories/phone-layout.md',
                                       b'Use adb devices and select a device. %USERPROFILE%')))
