#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Build the portable, source-only community example kit from an explicit catalog."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import zipfile

from build_community_collection import build_collection

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'artifacts/community-examples/1.2.5'
GUIDE = ROOT / 'docs/design/community-examples-20261118/english-patch.md'


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=OUT)
    args = parser.parse_args()
    catalog = build_collection(args.output)
    entries: dict[str, bytes] = {
        'README.md': GUIDE.read_bytes(),
        'LICENSE': (ROOT / 'LICENSE').read_bytes(),
        'licenses/Lampetia-artwork.txt': (ROOT / 'licenses/Lampetia-artwork.txt').read_bytes(),
        'AUTHORING.md': (ROOT / 'docs/community_skin_packages.md').read_bytes(),
        'skin_package.py': (ROOT / 'tool/skin_package.py').read_bytes(),
        'create_skin_example.py': (ROOT / 'tool/create_skin_example.py').read_bytes(),
    }
    exported = json.loads(json.dumps(catalog))
    for source, public in zip(catalog['packages'], exported['packages'], strict=True):
        archive = args.output / source['archive']
        assert hashlib.sha256(archive.read_bytes()).hexdigest() == source['sha256']
        folder = ROOT / source['source']
        assert folder.resolve().parent == (ROOT / 'examples/community_skin').resolve()
        subprocess.run([sys.executable, str(ROOT / 'tool/skin_package.py'),
                        'validate', str(folder)], check=True, capture_output=True)
        public['source'] = 'examples/' + folder.name
        for path in sorted(folder.rglob('*')):
            assert not path.is_symlink(), path
            if path.is_file():
                relative = path.relative_to(folder)
                assert relative.parts[0] == 'assets' or relative.as_posix() in {
                    'manifest.json', 'skin.json', 'README.txt', 'LICENSE.txt'
                }, path
                name = public['source'] + '/' + relative.as_posix()
                entries[name] = path.read_bytes()
    entries['catalog.json'] = (json.dumps(exported, ensure_ascii=False, indent=2) + '\n').encode()
    output = args.output / f"ChronoLampetia-community-starter-{catalog['version']}.zip"
    archive_date = tuple(map(int, catalog['date'].split('-'))) + (0, 0, 0)
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, content in sorted(entries.items()):
            info = zipfile.ZipInfo(name, date_time=archive_date)
            info.external_attr = 0o100644 << 16
            z.writestr(info, content, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    data = buffer.getvalue()
    if output.exists() and output.read_bytes() != data:
        raise ValueError(f'{output}: existing source kit differs; choose a new output directory')
    checksum = hashlib.sha256(data).hexdigest()
    sidecar = output.with_suffix('.zip.sha256')
    if sidecar.exists() and sidecar.read_text(encoding='ascii').split() != [checksum, output.name]:
        raise ValueError(f'{sidecar}: existing checksum differs; refusing to overwrite it')
    if not output.exists():
        output.write_bytes(data)
    if not sidecar.exists():
        sidecar.write_text(checksum + '  ' + output.name + '\n', encoding='ascii')
    print(json.dumps({'source_kit': str(output), 'files': len(entries),
                      'packages': len(catalog['packages']), 'bytes': output.stat().st_size,
                      'sha256': checksum}))


if __name__ == '__main__':
    main()
