#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Reproduce the retained community collection from checked-in source packages.

Python 3.10+, standard library only. Existing receipts are checked, never replaced.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parent.parent
DESCRIPTOR = ROOT / 'examples/community_skin/collection.json'
DEFAULT_OUTPUT = ROOT / 'artifacts/community-examples/1.2.5'
spec = importlib.util.spec_from_file_location('skin_package', ROOT / 'tool/skin_package.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)


def archive_bytes(files: dict[str, bytes]) -> bytes:
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name, data in sorted(files.items()):
            info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data)
    return buffer.getvalue()


def build_collection(output: Path = DEFAULT_OUTPUT, descriptor: Path = DESCRIPTOR) -> dict:
    catalog = json.loads(descriptor.read_text(encoding='utf-8'))
    pending: list[tuple[Path, bytes]] = []
    names, ids = set(), set()
    for row in catalog['packages']:
        name = row['archive']
        helper.require(Path(name).name == name and name.endswith('.solar-skin'),
                       f'Invalid collection archive name: {name}')
        helper.require(name not in names and row['id'] not in ids, 'Duplicate collection package')
        names.add(name)
        ids.add(row['id'])
        source = (ROOT / row['source']).resolve()
        helper.require(source.parent == (ROOT / 'examples/community_skin').resolve(),
                       f'Invalid collection source: {row["source"]}')
        files = helper.folder_files(source)
        manifest, skin = helper.validate_files(files)
        helper.require(all(manifest[key] == row[key] for key in ('id', 'name', 'version')),
                       f'{name}: source identity differs from the collection descriptor')
        helper.require(len(skin['availableClockFaces']) == row['faces'],
                       f'{name}: source faces differ from the collection descriptor')
        data = archive_bytes(files)
        helper.require(len(data) <= helper.MAX_ARCHIVE, f'{name}: archive exceeds 16 MiB')
        digest = hashlib.sha256(data).hexdigest()
        helper.require(digest == row['sha256'] and len(data) == row['bytes'],
                       f'{name}: source archive differs from the retained receipt; '
                       'check package contents and Git line-ending attributes, or version the collection explicitly')
        target = output / name
        if target.exists():
            helper.require(target.read_bytes() == data,
                           f'{target}: existing archive differs; refusing to overwrite it')
        else:
            pending.append((target, data))
        sidecar = output / (name + '.sha256')
        if sidecar.exists():
            helper.require(sidecar.read_text(encoding='ascii').split() == [digest, name],
                           f'{sidecar}: existing checksum differs; refusing to overwrite it')
        else:
            pending.append((sidecar, f'{digest}  {name}\n'.encode('ascii')))
    if output.exists():
        unexpected = {path.name for path in output.glob('*.solar-skin')} - names
        helper.require(not unexpected, f'Unexpected collection archives: {sorted(unexpected)}')
    target = output / 'catalog.json'
    if target.exists():
        helper.require(json.loads(target.read_text(encoding='utf-8')) == catalog,
                       f'{target}: existing catalog differs; refusing to overwrite it')
    else:
        pending.append((target, (json.dumps(catalog, ensure_ascii=False, indent=2) + '\n').encode('utf-8')))
    # Check all sources and existing receipts before creating any missing output.
    output.mkdir(parents=True, exist_ok=True)
    for target, data in pending:
        with target.open('xb') as stream:
            stream.write(data)
    return catalog


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args(argv)
    try:
        catalog = build_collection(args.output)
    except (ValueError, OSError, KeyError, TypeError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        return 1
    print(f'VERIFIED {catalog["version"]}: {len(catalog["packages"])} packages in {args.output}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
