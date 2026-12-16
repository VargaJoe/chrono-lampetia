#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Prepare six honest concept reconstructions and deterministic real packages.

This never edits bundled skins, shared rendering/schema, generated artwork, or
owner stores. Parent-authored concept PNGs and the separate font/bezel builders
must finish first. --prepare copies only explicitly approved reusable skies.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import io
import json
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / 'examples/community_skin'
OUTPUT = ROOT / 'artifacts/community-examples/1.2.5'
RASTER_JOBS = 'docs/design/community-examples-20261111/raster-jobs.json'
RASTER_PRODUCED = 'docs/design/community-examples-20261111/raster-produced.json'
FACES = ['handsOnly', 'frameAndHands', 'quarterTicks', 'allTicks',
         'framedQuarterTicks', 'framedAllTicks', 'quarterNumbers', 'allHours']
spec = importlib.util.spec_from_file_location('skin_package', ROOT / 'tool/skin_package.py')
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)

PACKAGES = {
    'helio_sunburst': ('helio', 'Helio Sunburst', 'sculpted', .65,
        'docs/design/helio/helio-symbolic-concept-01.png',
        'docs/design/helio/helio-symbolic-concept-01.prompt.txt'),
    'nature_naturalist': ('nature_retreat', 'Nature Naturalist', 'botanical', .70,
        'docs/design/nature-retreat/nature-concept-a-natural-01.png',
        'docs/design/nature-retreat/nature-concept-a-natural-01.prompt.txt'),
    'urban_precision': ('metropolis', 'Urban Precision', 'lancet', .84,
        'docs/design/metropolis/metropolis-concept-a-urban-precision-01.png',
        'docs/design/metropolis/metropolis-concept-a-urban-precision-01.prompt.txt'),
    'cyberpunk_smooth': ('cyberpunk', 'Cyberpunk Smooth', 'lancet', .83,
        'docs/design/cyberpunk/cyberpunk-concept-01.png',
        'docs/design/cyberpunk/cyberpunk-concept-01.prompt.txt'),
    'cyberware_stencil': ('cyberpunk', 'Cyberware Stencil', 'cybernetic', .46,
        'docs/design/cyberpunk/cyberpunk-concept-02-modular.png',
        'docs/design/cyberpunk/cyberpunk-concept-02-modular.prompt.txt'),
    'cyberware_heavy_neon': ('cyberpunk', 'Cyberware Heavy Neon', 'cybernetic', .46,
        'docs/design/cyberpunk/cyberpunk-concept-02-modular.png',
        'docs/design/cyberpunk/cyberpunk-concept-02-modular.prompt.txt'),
}
HAND_OVERRIDES = {'helio_sunburst', 'nature_naturalist', 'cyberware_stencil', 'cyberware_heavy_neon'}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def document(value):
    return (json.dumps(value, indent=2, ensure_ascii=False) + '\n').encode()


def palette(primary, secondary, background, surface, ink, accent):
    return dict(primary=primary, secondary=secondary, background=background,
                surface=surface, onPrimary=ink, onSecondary=ink,
                onBackground=ink, onSurface=ink, accent=accent, error='#E89488')


def configuration(suffix):
    base, name, style, radius, _, _ = PACKAGES[suffix]
    skin = copy.deepcopy(json.loads((ROOT / f'assets/skins/{base}.json').read_bytes()))
    skin.update(id=f'community.{suffix}', name=name, author='Joe & Cody', version='1.0.0',
                description=f'{name}: an independently importable reconstruction of the preserved alternative concept.',
                enabled=True, defaultClockFace='framedAllTicks' if base == 'cyberpunk' else 'framedQuarterTicks',
                availableClockFaces=FACES.copy())
    skin.pop('backgroundImage', None)
    skin.pop('clockFaceImage', None)
    skin['components'] = dict(bezelImage='assets/bezel.png', overlayImage=None,
        hourHandImage=None, minuteHandImage=None, secondHandImage=None,
        centerHubImage=None, tickImage=None, faceMask='transparent', markingsRadius=radius)
    if suffix in HAND_OVERRIDES:
        skin['components'].update(hourHandImage='assets/hand_hour.png',
            minuteHandImage='assets/hand_minute.png', secondHandImage='assets/hand_second.png',
            centerHubImage='assets/center_hub.png')
    old = skin.get('effects', {})
    skin['effects'] = dict(clockFaceTransparent=True, glassBlurSigma=18,
        glassTintLight=old.get('glassTintLight', '#48F7F1E3'),
        glassTintDark=old.get('glassTintDark', '#AA101A25'), glassRadius=24,
        handStyle=style, bezelReplacesBorder=True, glowMaxOpacity=0,
        outlinedReadouts=False, offsetBadge=suffix == 'helio_sunburst',
        neonDisplay=suffix in ('cyberware_stencil', 'cyberware_heavy_neon'),
        widgetTransparent=copy.deepcopy(old.get('widgetTransparent', {})))
    display = ('Fraunces' if base in ('helio', 'nature_retreat') else 'IBMPlexMono')
    if suffix == 'cyberware_stencil': display = 'ChronoStencil'
    if suffix == 'cyberware_heavy_neon': display = 'ChronoNeon'
    skin['typography'] = dict(fontFamily='Figtree', displayFontFamily=display,
                              headingWeight=400, bodyWeight=400)
    if suffix == 'helio_sunburst':
        skin['atmosphere'] = {stop: f'assets/{stop}.png' for stop in ('dawn', 'noon', 'dusk', 'night')}
    elif base in ('nature_retreat', 'metropolis'):
        skin['atmosphere'] = dict(dawn='assets/day.png', noon='assets/day.png',
                                  dusk='assets/night.png', night='assets/night.png')
    else:
        skin['atmosphere'] = {stop: 'assets/night.png' for stop in ('dawn', 'noon', 'dusk', 'night')}
    if suffix == 'urban_precision':
        skin['lightColors'] = palette('#335463', '#15C9DD', '#E4ECF1', '#EFF4F6', '#18303D', '#009AAD')
        skin['darkColors'] = palette('#34DEEE', '#A7BCCB', '#0A1724', '#142838', '#ECF4FA', '#34DEEE')
        skin['lightColors']['onPrimary'] = '#F3FAFF'
        skin['darkColors'].update(onPrimary='#112431', onSecondary='#112431')
    for mode, clock in skin['clockTheme'].items():
        clock.update(analogClockFace='#00FFFFFF', analogClockBorder='#00FFFFFF', analogClockBorderWidth=0)
        if suffix == 'urban_precision':
            clock.update(analogHourHand='#D5DEE7', analogMinuteHand='#E7EFF4', analogSecondHand='#28D4E7',
                analogClockNumbers='#EDF6FD', analogClockTicks='#D0DEE8', digitalForeground='#ECF3F7',
                solarTimeForeground='#ECF3F7', solarTimeAccent='#34DEEE')
        elif suffix == 'cyberpunk_smooth':
            clock.update(analogHourHand='#DCE6EE', analogMinuteHand='#37F3FF', analogSecondHand='#FF3BC8',
                digitalForeground='#E8FFFC', solarTimeForeground='#E8FFFC', solarTimeAccent='#2FF5F4')
        elif suffix == 'nature_naturalist':
            clock.update(analogHourHand='#D8BC8B' if mode == 'light' else '#DACEAE',
                analogMinuteHand='#E8D6AE', analogSecondHand='#CBD6B1', analogClockTicks='#E7E0C5',
                digitalForeground='#F6F0D8', solarTimeForeground='#F6F0D8', solarTimeAccent='#F6F0D8')
    if suffix == 'urban_precision':
        skin['effects']['widgetTransparent'] = dict(digitalFill='#E1F0F7', captionFill='#34DEEE',
            dualSilhouette=True, handOutline=True, hourHandFill='#D5DEE7',
            minuteHandFill='#E7EFF4', secondHandFill='#28D4E7')
    if suffix == 'cyberpunk_smooth':
        skin['effects']['widgetTransparent'].update(digitalFill='#E8FFFC', captionFill='#2FF5F4')
    return skin


def copied_backgrounds(suffix):
    if suffix == 'helio_sunburst':
        return {f'assets/{stop}.png': f'assets/images/helio/symbolic_{stop}.png'
                for stop in ('dawn', 'noon', 'dusk', 'night')}
    if suffix.startswith('cyber'):
        return {'assets/night.png': 'assets/images/cyberpunk/atmosphere_night.png'}
    return {}


def provenance(suffix):
    base, _, _, _, board, prompt = PACKAGES[suffix]
    result = {path: dict(source=source, role='byte-exact approved reusable background')
              for path, source in copied_backgrounds(suffix).items()}
    if suffix in ('urban_precision', 'cyberpunk_smooth'):
        result['assets/bezel.png'] = dict(source='tool/build_community_concept_art_test.dart',
            role='original Flutter Canvas geometric bezel; no functional indices or hands')
    else:
        result['assets/bezel.png'] = dict(source=board, prompt=prompt,
            role='new image_gen concept reconstruction; independent RGBA bezel, not a board crop')
    if base in ('nature_retreat', 'metropolis'):
        for stop in ('day', 'night'):
            result[f'assets/{stop}.png'] = dict(source=board, prompt=prompt,
                role=f'new independent {stop} image_gen concept reconstruction; no geometry-lock claim')
    if suffix == 'cyberware_stencil':
        result['assets/ChronoStencil.ttf'] = dict(source='tool/build_chrono_stencil_font.py',
            role='original TYPE A vector geometry, diagonal stencil cuts, OFL-1.1')
    if suffix in HAND_OVERRIDES:
        for image in ('hand_hour', 'hand_minute', 'hand_second', 'center_hub'):
            result[f'assets/{image}.png'] = dict(source='tool/build_community_concept_hands_test.dart',
                role='original Canvas hand/hub art; bottom-center pivot and fit padding, no baked dial marks')
    produced_path = ROOT / RASTER_PRODUCED
    if produced_path.exists():
        produced = json.loads(produced_path.read_bytes())
        for path, entry in result.items():
            target = f'examples/community_skin/{suffix}/{path}'
            if suffix == 'cyberware_heavy_neon' and path == 'assets/bezel.png':
                target = 'examples/community_skin/cyberware_stencil/assets/bezel.png'
            record = next((item for item in reversed(produced)
                           if item['target'] == target and not item.get('discarded')), None)
            if record is not None:
                entry.update(generation_job=record['id'], generation_log=RASTER_PRODUCED,
                             exact_prompt_log=RASTER_JOBS, generated_filename=record['generated_filename'])
    return result


def prepare(suffix):
    base, name, style, radius, board, prompt = PACKAGES[suffix]
    folder = SOURCES / suffix
    folder.mkdir(parents=True, exist_ok=True)
    for target, source in copied_backgrounds(suffix).items():
        destination = folder / target
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes((ROOT / source).read_bytes())
    skin = configuration(suffix)
    manifest = {'formatVersion': 1, **{key: skin[key] for key in ('id', 'name', 'version', 'author')}}
    if suffix == 'cyberware_stencil':
        manifest['fonts'] = {'ChronoStencil': 'assets/ChronoStencil.ttf'}
    license_text = (ROOT / 'licenses' / 'Lampetia-artwork.txt').read_text(encoding='utf-8').rstrip() + '\n\n'
    license_text += ('New raster reconstructions were generated for this collection.\n'
                     'Previously generated project backgrounds retain their source attribution; see README.txt.\n'
                     'No CC0 declaration or external/game/system font redistribution is introduced.\n'
                     'App-bundled font aliases remain covered by the application\'s separate OFL notices.\n')
    if suffix == 'cyberware_stencil':
        license_text += '\nCHRONOSTENCIL FONT LICENSE\n\n'
        license_text += (ROOT / 'tool/ChronoStencil-OFL.txt').read_text(encoding='utf-8')
    two_paintings = base in ('nature_retreat', 'metropolis')
    sky_note = ('Two independent day/night paintings. Dawn/noon reuse day.png; dusk/night reuse night.png.\n'
                'The standard atmosphere renderer can cross-fade them. No fixedScene, relighting script,\n'
                'or matching geography across the two paintings is claimed.' if two_paintings else
                'Four existing symbolic Helio paintings are reused byte-for-byte; no fixedScene or geometry-lock claim.'
                if base == 'helio' else
                'The same original Cyberpunk night background is reused byte-for-byte at all four solar stops.\n'
                'This is an intentionally nocturnal skin; no day photograph or relighting is invented.')
    font_note = ('TYPE A is the actual original ChronoStencil TTF in assets/, registered through manifest fonts.\n'
                 'Its two diagonal cuts are distinct from TYPE B slats; full OFL and provenance are in LICENSE.txt.'
                 if suffix == 'cyberware_stencil' else
                 'TYPE B uses the existing app-bundled ChronoNeon vector font; no font binary is included.'
                 if suffix == 'cyberware_heavy_neon' else
                 f'Fonts use app-bundled aliases: Figtree body and {skin["typography"]["displayFontFamily"]} display, weight400.')
    asset_lines = '\n'.join(f'  {path}\n    {item["role"]}\n    source: {item["source"]}'
                            for path, item in provenance(suffix).items())
    attribution = (
        "Old reused Cyberpunk raster attribution: Iris.\n"
        "docs/release-license-audit.md records the project artwork provenance. The original skins\n"
        "and backgrounds were generated for the project with no external source reported.\n"
        "That is owner-attested provenance, not an independently reconstructed generation log."
        if base == 'cyberpunk' else
        'The four symbolic Helio skies are approved project-owned image_gen artwork, credited to Joe & Cody.\n'
        'They are reused as supplied; this package does not claim they came from concept01.'
        if base == 'helio' else
        'The bezel/day/night rasters are new project-owned image_gen reconstructions of the preserved A direction.\n'
        'They are independent assets rather than crops or exact copies of the concept board.')
    source_json = ROOT / f'assets/skins/{base}.json'
    hand_note = (
        'Original Canvas hand/hub PNGs override the native fixed-length vectors so the hands fit the measured\n'
        'clear bezel opening at every angle. Transparent top padding retains the exact bottom-center pivot.\n'
        'The native family still supplies marker/construction policy; the PNG material colors are authored\n'
        'rather than recolored by the theme. Helio/Nature maximum visible reach is .65R; Heavy is .45R.'
        if suffix in HAND_OVERRIDES else
        'The existing native hand vectors are used directly; no hand/hub PNGs are included.')
    readme = f'''{name} 1.0.0 — {skin['id']}

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: {board}
Original concept prompt: {prompt}
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/{base}.json
Template SHA256 at preparation: {digest(source_json.read_bytes())}

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: {style}; centered component bezel; functional markingsRadius={radius}.
{hand_note}
Default: {skin['defaultClockFace']}; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
{sky_note}
{font_note}

Asset source and attribution
{asset_lines}
{attribution}
New reconstruction PNGs were generated for these alternatives, not copied from the
external owner reference images shown while discussing the concepts.
Exact new-raster jobs/prompts: {RASTER_JOBS}
Accepted generated-file mapping (discarded Helio attempt excluded): {RASTER_PRODUCED}
Native geometric bezels are reproducible from tool/build_community_concept_art_test.dart.
Source and archive hashes are recorded in artifacts/community-examples/1.2.5/concept-examples.manifest.json.

Rebuild and verify (repository root)
  flutter test --no-pub tool/build_community_concept_art_test.dart
  flutter test --no-pub tool/build_community_concept_hands_test.dart
  build/skin-review/font-authoring-venv/Scripts/python.exe tool/build_chrono_stencil_font.py
  python tool/create_concept_community_examples.py --prepare
  python tool/create_concept_community_examples.py --build
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/{suffix}-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
'''
    for filename, data in {'manifest.json': document(manifest), 'skin.json': document(skin),
                           'README.txt': readme.encode(), 'LICENSE.txt': license_text.encode()}.items():
        (folder / filename).write_bytes(data)


def archive_bytes(files):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name, data in sorted(files.items()):
            entry = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data)
    return buffer.getvalue()


def build():
    entries = []
    prospective = []
    for suffix in PACKAGES:
        files = helper.folder_files(SOURCES / suffix)
        manifest, skin = helper.validate_files(files)
        archive = archive_bytes(files)
        helper.require(len(archive) <= helper.MAX_ARCHIVE, f'{suffix} archive exceeds16MiB')
        target = OUTPUT / f'{suffix}-1.0.0.solar-skin'
        if target.exists() and target.read_bytes() != archive:
            raise ValueError(f'{target.name} already exists with different content; review/version it explicitly')
        prospective.append((target, archive))
        entries.append({'id': manifest['id'], 'name': manifest['name'], 'version': manifest['version'],
            'archive': target.name, 'sha256': digest(archive), 'bytes': len(archive),
            'kind': 'concept-reconstruction', 'concept': PACKAGES[suffix][4],
            'defaultClockFace': skin['defaultClockFace'], 'fonts': manifest.get('fonts', {}),
            'assets': {path: {**entry, 'sha256': digest(files[path]), 'bytes': len(files[path])}
                       for path, entry in provenance(suffix).items()},
            'files': [{'path': name, 'sha256': digest(data), 'bytes': len(data)} for name, data in sorted(files.items())]})
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for target, archive in prospective:
        target.write_bytes(archive)
        target.with_suffix(target.suffix + '.sha256').write_text(f'{digest(archive)}  {target.name}\n', encoding='ascii')
        print(f'{target.name}: {len(archive)} bytes {digest(archive)}')
    (OUTPUT / 'concept-examples.manifest.json').write_bytes(document(
        {'formatVersion': 1, 'collection': 'six-alternative-concept-reconstructions',
         'version': '1.0.0', 'packages': entries}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepare', action='store_true')
    parser.add_argument('--build', action='store_true')
    args = parser.parse_args()
    if args.prepare or not args.build:
        for suffix in PACKAGES: prepare(suffix)
    if args.build: build()


if __name__ == '__main__':
    main()
