# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Clean-output collection reproduction and receipt protection, without Flutter."""
import contextlib
import importlib.util
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('community_collection', ROOT / 'tool/build_community_collection.py')
collection = importlib.util.module_from_spec(spec)
spec.loader.exec_module(collection)


class CommunityCollectionTest(unittest.TestCase):
    def setUp(self):
        work = ROOT / 'build/community-examples'
        work.mkdir(parents=True, exist_ok=True)
        self.temporary = tempfile.TemporaryDirectory(dir=work)
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def small_descriptor(self):
        catalog = json.loads(collection.DESCRIPTOR.read_bytes())
        catalog['packages'] = catalog['packages'][:1]
        descriptor = self.root / 'collection.json'
        descriptor.write_text(json.dumps(catalog), encoding='utf-8')
        return descriptor, catalog['packages'][0]

    def test_clean_source_kit_builds_every_package_and_preserves_matching_receipts(self):
        output = self.root / 'clean'
        result = subprocess.run(
            [sys.executable, str(ROOT / 'tool/build_community_starter.py'), '--output', str(output)],
            capture_output=True, text=True,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        catalog = json.loads((output / 'catalog.json').read_bytes())
        self.assertEqual(catalog, json.loads(collection.DESCRIPTOR.read_bytes()))
        count = len(catalog['packages'])
        self.assertEqual(count, 17)
        self.assertEqual(collection.DEFAULT_OUTPUT.name, catalog['version'])
        self.assertEqual(len(list(output.glob('*.solar-skin'))), count)
        self.assertEqual(len(list(output.glob('*.solar-skin.sha256'))), count)
        for row in catalog['packages']:
            archive = output / row['archive']
            manifest, _ = collection.helper.validate_files(collection.helper.read_package(archive))
            self.assertEqual(manifest['id'], row['id'])
        starter = output / f"ChronoLampetia-community-starter-{catalog['version']}.zip"
        with collection.zipfile.ZipFile(starter) as archive:
            public = json.loads(archive.read('catalog.json'))
            self.assertIn(starter.name, archive.read('README.md').decode('utf-8'))
            self.assertEqual(archive.read('LICENSE'), (ROOT / 'LICENSE').read_bytes())
            terms = archive.read('licenses/Lampetia-artwork.txt')
            self.assertEqual(terms, (ROOT / 'licenses/Lampetia-artwork.txt').read_bytes())
            self.assertIn(b'personal use', terms)
            self.assertIn(b'permission from the rights holder', terms)
            self.assertIn(b'complete, unmodified official Chrono Lampetia', terms)
            self.assertIn(b'distributing standalone skin packages', terms)
            for row in public['packages']:
                with self.subTest(package=row['id']):
                    notice = archive.read(row['source'] + '/LICENSE.txt')
                    with collection.zipfile.ZipFile(output / row['archive']) as package:
                        self.assertEqual(package.read('LICENSE.txt'), notice)
                    text = notice.replace(b'\r\n', b'\n')
                    self.assertNotIn(b'MIT License', text)
                    if row['source'] == 'examples/ivory_brass':
                        self.assertNotIn(terms, text)
                        self.assertIn(b'Dedicated to the public domain under CC0', text)
                    else:
                        self.assertTrue(text.startswith(terms))
                        self.assertNotIn(b'Dedicated to the public domain', text)
                        self.assertNotIn(b'creativecommons.org/publicdomain', text)
            self.assertEqual(len(public['packages']), count)
            self.assertTrue(all(row['source'].startswith('examples/') for row in public['packages']))
            self.assertIn('examples/cyberware_stencil/assets/ChronoStencil.ttf', archive.namelist())
            self.assertFalse(any(name.endswith('.solar-skin') for name in archive.namelist()))
            portable = self.root / 'portable'
            archive.extract('create_skin_example.py', portable)
            archive.extract('licenses/Lampetia-artwork.txt', portable)
        for directory in (ROOT / 'tool', portable):
            with self.subTest(generator=directory):
                generated = self.root / ('generated-' + directory.name)
                subprocess.run([sys.executable, str(directory / 'create_skin_example.py'), str(generated)],
                               cwd=self.root, check=True, capture_output=True)
                for name in ('LICENSE.txt', 'README.txt'):
                    source = ROOT / 'examples/community_skin/copper_dunes' / name
                    self.assertEqual((generated / name).read_text(encoding='utf-8'), source.read_text(encoding='utf-8'))
        before = {path.name: (path.stat().st_mtime_ns, path.read_bytes()) for path in output.iterdir()}
        collection.build_collection(output)
        self.assertEqual(before, {path.name: (path.stat().st_mtime_ns, path.read_bytes())
                                  for path in output.iterdir()})

    def test_existing_archive_and_checksum_tampering_are_rejected_without_overwrite(self):
        descriptor, row = self.small_descriptor()
        output = self.root / 'protected'
        collection.build_collection(output, descriptor)
        archive = output / row['archive']
        original = archive.read_bytes()
        # The collection recipe must remain identical to the standalone helper.
        official = self.root / 'official.solar-skin'
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(collection.helper.main(['build', str(ROOT / row['source']), str(official)]), 0)
        self.assertEqual(official.read_bytes(), original)
        archive.write_bytes(b'tampered archive')
        with self.assertRaisesRegex(ValueError, 'existing archive differs'):
            collection.build_collection(output, descriptor)
        self.assertEqual(archive.read_bytes(), b'tampered archive')
        archive.write_bytes(original)
        sidecar = output / (row['archive'] + '.sha256')
        sidecar.write_text('0' * 64 + '  ' + row['archive'] + '\n', encoding='ascii')
        with self.assertRaisesRegex(ValueError, 'existing checksum differs'):
            collection.build_collection(output, descriptor)
        self.assertTrue(sidecar.read_text(encoding='ascii').startswith('0' * 64))
        self.assertEqual(archive.read_bytes(), original)

    def test_source_receipt_mismatch_fails_before_creating_any_output(self):
        descriptor, _ = self.small_descriptor()
        catalog = json.loads(descriptor.read_bytes())
        catalog['packages'][0]['sha256'] = '0' * 64
        descriptor.write_text(json.dumps(catalog), encoding='utf-8')
        output = self.root / 'not-created'
        with self.assertRaisesRegex(ValueError, 'source archive differs from the retained receipt'):
            collection.build_collection(output, descriptor)
        self.assertFalse(output.exists())


if __name__ == '__main__':
    unittest.main()
