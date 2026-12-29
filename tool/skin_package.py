#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Portable Chrono Lampetia skin authoring helper. Python 3.10+, standard library only.

Copy this file beside the example authoring folder; no Flutter checkout is needed.
The installed app performs the final image/font decoding before accepting a skin.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import shutil
import stat
import struct
import sys
import zipfile
from pathlib import Path, PurePosixPath

MAX_ARCHIVE = 16 * 1024 * 1024
MAX_EXPANDED = 48 * 1024 * 1024
MAX_FILE = 16 * 1024 * 1024
MAX_FILES = 128
MAX_IMAGE_PIXELS = 16 * 1024 * 1024
MAX_PACKAGE_PIXELS = 32 * 1024 * 1024
BUILTIN_FONTS = {'Roboto', 'Arial', 'Georgia', 'sans-serif', 'serif', 'monospace',
                 'Figtree', 'Fraunces', 'IBMPlexMono', 'ChronoNeon'}
FACES = ('handsOnly', 'frameAndHands', 'quarterTicks', 'allTicks',
         'framedQuarterTicks', 'framedAllTicks', 'quarterNumbers', 'allHours', 'branded')
ROOT_FILES = {'manifest.json', 'skin.json', 'README.txt', 'LICENSE.txt'}
IMAGE_FIELDS = ('backgroundImage', 'clockFaceImage')
COMPONENT_FIELDS = ('bezelImage', 'overlayImage', 'hourHandImage', 'minuteHandImage',
                    'secondHandImage', 'centerHubImage', 'tickImage')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def safe_path(name, directory=False):
    require(isinstance(name, str) and name and len(name) <= 240, 'Invalid path length')
    require('\\' not in name and ':' not in name and
            not name.startswith('/') and all(32 <= ord(c) <= 126 for c in name),
            f'Unsafe path: {name!r}')
    parts = (name[:-1] if directory else name).split('/')
    require(all(part not in ('', '.', '..') and not part.endswith(('.', ' ')) and
                not re.match(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)', part, re.I)
                for part in parts), f'Unsafe path: {name}')
    p = PurePosixPath(name)
    require(not p.is_absolute(), f'Absolute path: {name}')
    require((directory and (name == 'assets/' or name.startswith('assets/'))) or
            name in ROOT_FILES or (not directory and name.startswith('assets/') and
            p.suffix.lower() in ('.png', '.jpg', '.jpeg', '.webp', '.ttf', '.otf')),
            f'Unsupported package entry: {name}')
    return name


def png_dimensions(data):
    if data.startswith(b'\x89PNG\r\n\x1a\n') and len(data) >= 24:
        return struct.unpack('>II', data[16:24])
    return None


def object_value(value, label):
    require(isinstance(value, dict), f'{label} must be an object')
    return value


def known_keys(value, allowed, label):
    require(value.keys() <= set(allowed), f'{label} contains unsupported fields')


def text_value(value, label, maximum=200):
    require(isinstance(value, str) and value.strip() and len(value.encode('utf-16-le')) // 2 <= maximum and
            all(ord(c) >= 32 or c in '\n\r' for c in value),
            f'{label} must be nonempty text, at most {maximum} characters')
    return value


def number_value(value, label, minimum, maximum):
    require(type(value) in (int, float) and minimum <= value <= maximum and math.isfinite(value),
            f'{label} must be a finite number from {minimum} to {maximum}')


def color_value(value, label):
    require(isinstance(value, str) and re.fullmatch(r'#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?', value),
            f'Invalid colour: {label}')


def validate_fixed_scene(scene):
    scene = object_value(scene, 'fixedScene')
    known_keys(scene, {'profile', 'lights'}, 'fixedScene')
    require(scene.get('profile') in ('woodland', 'city'), 'fixedScene.profile must be woodland or city')
    lights = scene.get('lights', [])
    require(isinstance(lights, list) and len(lights) <= 256,
            'fixedScene.lights must be a list of at most 256 lights')
    for index, light in enumerate(lights):
        label = f'fixedScene.lights[{index}]'
        light = object_value(light, label)
        known_keys(light, {'x', 'y', 'width', 'height', 'color'}, label)
        for key in ('x', 'y'):
            number_value(light.get(key), f'{label}.{key}', 0, 1)
        for key in ('width', 'height'):
            number_value(light.get(key), f'{label}.{key}', 0, .2)
            require(light[key] > 0, f'{label}.{key} must be greater than zero')
        require(light['x'] + light['width'] <= 1 and light['y'] + light['height'] <= 1,
                f'{label} must fit within the source image')
        require(isinstance(light.get('color'), str) and re.fullmatch(r'#[0-9A-Fa-f]{6}', light['color']),
                f'{label}.color must be #RRGGBB')


def validate_effects(effects):
    effects = object_value(effects, 'effects')
    booleans = {'clockFaceTransparent', 'bezelReplacesBorder', 'outlinedReadouts', 'offsetBadge', 'neonDisplay', 'solidBackground'}
    colors = {'glassTintLight', 'glassTintDark'}
    known_keys(effects, booleans | colors | {'glassBlurSigma', 'glassRadius', 'handStyle', 'numeralStyle',
               'minimalStyle', 'glowMaxOpacity', 'widgetTransparent', 'fixedScene'}, 'effects')
    for key in booleans:
        require(effects.get(key) is None or type(effects[key]) is bool, f'{key} must be boolean')
    for key in colors:
        if effects.get(key) is not None:
            color_value(effects[key], key)
    for key, maximum in [('glassBlurSigma', 40), ('glassRadius', 100), ('glowMaxOpacity', 1)]:
        if effects.get(key) is not None:
            number_value(effects[key], key, 0, maximum)
    require(effects.get('handStyle') is None or effects['handStyle'] in ('standard', 'instrument', 'image', 'sculpted', 'botanical', 'architectural', 'cybernetic', 'lancet', 'eyelet'),
            'Unsupported handStyle')
    require(effects.get('numeralStyle') is None or effects['numeralStyle'] in ('arabic', 'roman'),
            'Unsupported numeralStyle')
    require('minimalStyle' not in effects or effects['minimalStyle'] in ('line', 'sunArc', 'disc'),
            'Unsupported minimalStyle')
    if effects.get('fixedScene') is not None:
        validate_fixed_scene(effects['fixedScene'])
    if effects.get('widgetTransparent') is not None:
        widget = object_value(effects['widgetTransparent'], 'widgetTransparent')
        fills = {'digitalFill', 'captionFill', 'glowColor', 'hourHandFill', 'minuteHandFill',
                 'secondHandFill', 'ringFill', 'tickFill'}
        known_keys(widget, fills | {'dualSilhouette', 'handOutline', 'glowOpacity', 'glowBlurDp'}, 'widgetTransparent')
        for key in fills:
            if widget.get(key) is not None:
                color_value(widget[key], key)
        for key in ('dualSilhouette', 'handOutline'):
            require(widget.get(key) is None or type(widget[key]) is bool, f'{key} must be boolean')
        for key, maximum in [('glowOpacity', 1), ('glowBlurDp', 40)]:
            if widget.get(key) is not None:
                number_value(widget[key], key, 0, maximum)


def validate_font(data, name):
    require(len(data) >= 12 and data[:4] in (b'\x00\x01\x00\x00', b'OTTO'), f'Invalid TTF/OTF: {name}')
    count = struct.unpack_from('>H', data, 4)[0]
    require(0 < count <= 128 and 12 + count * 16 <= len(data), f'Invalid font table directory: {name}')
    tables = {}
    for index in range(count):
        tag, _, offset, length = struct.unpack_from('>4sIII', data, 12 + index * 16)
        require(tag not in tables and offset >= 12 + count * 16 and offset + length <= len(data),
                f'Invalid font table: {name}')
        tables[tag] = data[offset:offset + length]
    require({b'head', b'cmap', b'maxp', b'name'} <= tables.keys(), f'Missing font tables: {name}')
    head, cmap, maxp, names = (tables[key] for key in (b'head', b'cmap', b'maxp', b'name'))
    require(len(head) >= 54 and head[12:16] == b'\x5f\x0f\x3c\xf5' and
            len(cmap) >= 4 and cmap[:2] == b'\x00\x00' and
            0 < struct.unpack_from('>H', cmap, 2)[0] <= (len(cmap) - 4) // 8 and
            len(maxp) >= 6 and struct.unpack_from('>H', maxp, 4)[0] > 0 and
            len(names) >= 6 and 6 + 12 * struct.unpack_from('>H', names, 2)[0] <= len(names),
            f'Invalid font metadata: {name}')


def validate_files(files):
    require(len(files) <= MAX_FILES, 'More than 128 files')
    require(sum(map(len, files.values())) <= MAX_EXPANDED, 'Expanded size exceeds 48 MiB')
    seen = set()
    known_pixels = 0
    for name, data in files.items():
        safe_path(name)
        require(name.casefold() not in seen, f'Duplicate/case-colliding entry: {name}')
        seen.add(name.casefold())
        require(0 < len(data) <= MAX_FILE, f'Empty or oversized file: {name}')
        if name.lower().endswith('.png'):
            dims = png_dimensions(data)
            require(dims and min(dims) > 0 and max(dims) <= 4096 and dims[0] * dims[1] <= MAX_IMAGE_PIXELS,
                    f'Invalid/oversized PNG: {name}')
            known_pixels += dims[0] * dims[1]
            require(known_pixels <= MAX_PACKAGE_PIXELS, 'Combined images exceed 32 Mi pixels')
        elif name.lower().endswith(('.jpg', '.jpeg')):
            require(data[:3] == b'\xff\xd8\xff', f'Invalid JPEG: {name}')
        elif name.lower().endswith('.webp'):
            require(data[:4] == b'RIFF' and data[8:12] == b'WEBP', f'Invalid WebP: {name}')
        elif name.lower().endswith(('.ttf', '.otf')):
            validate_font(data, name)
    require(ROOT_FILES <= files.keys(), 'manifest.json, skin.json, README.txt and LICENSE.txt are required')
    for name in ROOT_FILES:
        require(files[name].decode('utf-8').strip(), f'{name} must be nonempty UTF-8')
        require(len(files[name]) <= (256 if name.endswith('.json') else 128) * 1024, f'{name} exceeds its size limit')
    manifest = json.loads(files['manifest.json'])
    skin = json.loads(files['skin.json'])
    require(isinstance(manifest, dict) and isinstance(skin, dict), 'JSON roots must be objects')
    known_keys(manifest, {'formatVersion', 'id', 'name', 'version', 'author', 'fonts'}, 'manifest.json')
    known_keys(skin, {'id', 'name', 'description', 'author', 'version', 'enabled', 'defaultClockFace',
               'availableClockFaces', 'lightColors', 'darkColors', 'typography', 'clockTheme',
               'backgroundImage', 'clockFaceImage', 'atmosphere', 'effects', 'components'}, 'skin.json')
    require(type(manifest.get('formatVersion')) is int and manifest['formatVersion'] == 1,
            'Only formatVersion 1 is supported')
    identifier = text_value(manifest.get('id'), 'manifest.id', 100)
    require(re.fullmatch(r'community\.[a-z0-9][a-z0-9._-]*', identifier) and
            '..' not in identifier and not identifier.endswith('.'),
            'ID must be community.<lowercase-unique-name>, at most 100 characters, without consecutive/trailing dots')
    for field in ('id', 'name', 'version', 'author'):
        text_value(manifest.get(field), f'manifest.{field}', 100 if field == 'id' else 60 if field == 'version' else 200)
        require(skin.get(field) == manifest[field], f'skin.json {field} must match manifest')
    require(re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?(\+[a-zA-Z0-9.-]+)?', manifest['version']),
            'Version must use semantic major.minor.patch format')
    text_value(skin.get('description'), 'skin.description', 2000)
    require(skin.get('enabled') is True, 'Skin enabled must be true')
    faces = skin.get('availableClockFaces')
    require(isinstance(faces, list) and faces and all(isinstance(x, str) and x in FACES for x in faces) and len(set(faces)) == len(faces),
            'availableClockFaces must be nonempty, unique canonical presets')
    require(skin.get('defaultClockFace') in faces, 'defaultClockFace must be in availableClockFaces')
    references = []
    for field in IMAGE_FIELDS:
        if skin.get(field) is not None:
            references.append(skin[field])
    atmosphere = {} if skin.get('atmosphere') is None else skin['atmosphere']
    require(isinstance(atmosphere, dict), 'atmosphere must be an object')
    require(set(atmosphere) <= {'dawn', 'noon', 'day', 'dusk', 'night'}, 'Unsupported atmosphere key')
    references.extend(atmosphere.values())
    components = {} if skin.get('components') is None else skin['components']
    require(isinstance(components, dict), 'components must be an object')
    rotations = {'handRotationOffsetDegrees', 'hourHandRotationOffsetDegrees',
                 'minuteHandRotationOffsetDegrees', 'secondHandRotationOffsetDegrees'}
    known_keys(components, set(COMPONENT_FIELDS) | {'faceMask', 'markingsRadius'} | rotations, 'components')
    references.extend(components[k] for k in COMPONENT_FIELDS if components.get(k) is not None)
    if components.get('faceMask') not in (None, 'transparent'):
        references.append(components['faceMask'])
    if components.get('markingsRadius') is not None:
        number_value(components['markingsRadius'], 'markingsRadius', .1, 1)
    for key in rotations:
        if components.get(key) is not None:
            number_value(components[key], key, -360, 360)
    if skin.get('effects') is not None:
        validate_effects(skin['effects'])
    fonts = {} if manifest.get('fonts') is None else manifest['fonts']
    require(isinstance(fonts, dict), 'fonts must map family names to TTF/OTF files')
    require(len(fonts) <= 8, 'At most eight custom font families are supported')
    for name in references:
        text_value(name, 'image path')
        safe_path(name)
        require(name.startswith('assets/') and name in files and PurePosixPath(name).suffix.lower() in ('.png', '.jpg', '.jpeg', '.webp'),
                f'Missing or unsupported image: {name}')
    if skin.get('effects') is not None and skin['effects'].get('fixedScene') is not None:
        require({'dawn', 'dusk', 'night'} <= atmosphere.keys() and ('noon' in atmosphere or 'day' in atmosphere),
                'fixedScene requires dawn, noon (or day), dusk and night')
        require(len(set(atmosphere.values())) == 1,
                'fixedScene atmosphere must reference one unique master image')
    for family, name in fonts.items():
        text_value(family, 'font family', 80)
        text_value(name, 'font path')
        safe_path(name)
        require(name in files and PurePosixPath(name).suffix.lower() in ('.ttf', '.otf'), f'Missing font: {name}')
    require(all(name in fonts.values() for name in files if name.lower().endswith(('.ttf', '.otf'))),
            'Every packaged font must be declared in manifest fonts')
    palette_fields = ('primary', 'secondary', 'background', 'surface', 'onPrimary', 'onSecondary',
                      'onBackground', 'onSurface', 'accent', 'error')
    clock_fields = ('analogClockFace', 'analogClockBorder', 'analogHourHand', 'analogMinuteHand',
                    'analogSecondHand', 'analogClockNumbers', 'analogClockTicks', 'digitalBackground',
                    'digitalForeground', 'digitalBorder', 'solarTimeBackground', 'solarTimeForeground', 'solarTimeAccent')
    for obj in (skin.get('lightColors'), skin.get('darkColors')):
        require(isinstance(obj, dict), 'lightColors/darkColors must be objects')
        known_keys(obj, palette_fields, 'lightColors/darkColors')
        for key in palette_fields:
            color_value(obj.get(key), key)
    clock = object_value(skin.get('clockTheme'), 'clockTheme')
    known_keys(clock, {'light', 'dark'}, 'clockTheme')
    for mode in ('light', 'dark'):
        obj = clock.get(mode)
        require(isinstance(obj, dict), f'clockTheme.{mode} is required')
        known_keys(obj, set(clock_fields) | {'analogClockBorderWidth'}, f'clockTheme.{mode}')
        for key in clock_fields:
            color_value(obj.get(key), key)
        number_value(obj.get('analogClockBorderWidth'), 'analogClockBorderWidth', 0, 30)
    typography = skin.get('typography')
    object_value(typography, 'typography')
    known_keys(typography, {'fontFamily', 'displayFontFamily', 'headingWeight', 'bodyWeight'}, 'typography')
    for key in ('headingWeight', 'bodyWeight'):
        require(type(typography.get(key)) is int and 100 <= typography[key] <= 900 and typography[key] % 100 == 0,
                f'{key} must be a multiple of 100 from 100 to 900')
    for key in ('fontFamily', 'displayFontFamily'):
        value = typography.get(key)
        if key == 'displayFontFamily' and value is None:
            continue
        text_value(value, f'typography.{key}', 80)
        require(value in fonts or value in BUILTIN_FONTS, f'Undeclared font: {value}')
    return manifest, skin


def folder_files(folder):
    require(folder.is_dir(), f'Authoring folder does not exist: {folder}')
    files = {}
    expanded = 0
    for path in sorted(folder.rglob('*')):
        require(not path.is_symlink(), f'Symlinks are not supported: {path.name}')
        if path.is_file():
            name = path.relative_to(folder).as_posix()
            safe_path(name)
            size = path.stat().st_size
            expanded += size
            require(size <= MAX_FILE, f'Oversized file: {name}')
            require(len(files) < MAX_FILES and expanded <= MAX_EXPANDED, 'Authoring folder exceeds entry/expanded size limit')
            files[name] = path.read_bytes()
    return files


def read_package(path):
    require(path.stat().st_size <= MAX_ARCHIVE, 'Archive exceeds 16 MiB')
    with zipfile.ZipFile(path) as archive:
        entries = archive.infolist()
        require(len(entries) <= MAX_FILES, 'Too many archive entries')
        require(sum(i.file_size for i in entries) <= MAX_EXPANDED, 'Expanded size exceeds 48 MiB')
        seen = set()
        # Check every central entry before decompressing even the first file.
        for info in entries:
            safe_path(info.filename, directory=info.is_dir())
            mode = info.external_attr >> 16
            require(not info.flag_bits & ~0x080e and not info.flag_bits & 1 and
                    not stat.S_ISLNK(mode) and stat.S_IFMT(mode) in (0, stat.S_IFREG, stat.S_IFDIR) and
                    (stat.S_ISDIR(mode) or not mode & 0o111), 'Encrypted, executable or symbolic-link entry')
            require(info.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED), 'Only STORE/DEFLATE are supported')
            require(info.file_size <= MAX_FILE and info.compress_size <= MAX_ARCHIVE and
                    info.filename.casefold() not in seen, 'Oversized or duplicate entry')
            require(not info.is_dir() or info.file_size == 0, 'Directory contains file data')
            seen.add(info.filename.casefold())
            extra = info.extra
            while extra:
                require(len(extra) >= 4, 'Invalid ZIP extra field')
                tag, length = struct.unpack_from('<HH', extra)
                require(tag in (0x5455, 0x7875) and length <= len(extra) - 4, 'Unsupported ZIP metadata (including ZIP64)')
                extra = extra[4 + length:]
        files = {}
        for info in entries:
            if not info.is_dir():
                with archive.open(info) as stream:
                    data = stream.read(info.file_size + 1)
                require(len(data) == info.file_size, 'Expanded ZIP entry size mismatch')
                files[info.filename] = data
        return files


def prompt(label, default):
    answer = input(f'{label} [{default}]: ').strip()
    return answer or default


def guided(folder):
    """Edit metadata, supported presets and accent; images remain editable files."""
    files = folder_files(folder)
    manifest, skin = validate_files(files)
    print('Chrono Lampetia skin authoring — edit the images in assets/ at any time.')
    for key, label in (('id', 'Unique community ID'), ('name', 'Skin name'), ('author', 'Author / artist'), ('version', 'Version')):
        value = prompt(label, manifest[key])
        manifest[key] = skin[key] = value
    skin['description'] = prompt('Short description', skin['description'])
    print('Presets: ' + ', '.join(FACES))
    faces = [x.strip() for x in prompt('Supported presets (comma separated)', ','.join(skin['availableClockFaces'])).split(',')]
    skin['availableClockFaces'] = faces
    skin['defaultClockFace'] = prompt('Default preset', skin['defaultClockFace'])
    accent = prompt('Accent colour (#RRGGBB)', skin['darkColors']['accent'])
    for mode in ('light', 'dark'):
        skin[mode + 'Colors']['accent'] = accent
        skin['clockTheme'][mode]['analogSecondHand'] = accent
        skin['clockTheme'][mode]['solarTimeAccent'] = accent
    prospective = dict(files)
    for filename, obj in (('manifest.json', manifest), ('skin.json', skin)):
        prospective[filename] = (json.dumps(obj, indent=2, ensure_ascii=False) + '\n').encode()
    validate_files(prospective)
    for filename in ('manifest.json', 'skin.json'):
        (folder / filename).write_bytes(prospective[filename])
    print('Authoring folder updated and validated. Edit README.txt / LICENSE.txt for your artwork rights.')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    init = commands.add_parser('init', help='copy the complete example to an editable folder')
    init.add_argument('folder', type=Path)
    init.add_argument('--template', type=Path, default=Path(__file__).resolve().parent.parent / 'examples/community_skin/copper_dunes')
    edit = commands.add_parser('edit', help='guided metadata, colour and preset editor')
    edit.add_argument('folder', type=Path)
    build = commands.add_parser('build', help='validate and create a portable package')
    build.add_argument('folder', type=Path)
    build.add_argument('output', type=Path)
    check = commands.add_parser('validate', help='validate authoring folder or .solar-skin package')
    check.add_argument('path', type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == 'init':
            require(not args.folder.exists(), 'Destination already exists; choose a new folder')
            validate_files(folder_files(args.template))
            shutil.copytree(args.template, args.folder)
            print(f'Created {args.folder}. Next: python {Path(__file__).name} edit "{args.folder}"')
        elif args.command == 'edit':
            guided(args.folder)
        elif args.command == 'validate':
            files = folder_files(args.path) if args.path.is_dir() else read_package(args.path)
            manifest, skin = validate_files(files)
            print(f'VALID v1: {manifest["id"]}, {len(files)} files, {len(skin["availableClockFaces"])} presets')
            print('The app will also decode every image and register the declared fonts before installation.')
        else:
            files = folder_files(args.folder)
            manifest, _ = validate_files(files)
            require(args.output.suffix == '.solar-skin', 'Output must use the .solar-skin extension')
            require(not args.output.exists(), 'Output exists; choose another path or remove it explicitly')
            require(not args.output.resolve().is_relative_to(args.folder.resolve()), 'Output must be outside the authoring folder')
            args.output.parent.mkdir(parents=True, exist_ok=True)
            # Build in memory, so a size/error rejection leaves no broken package.
            import io
            buffer = io.BytesIO()
            with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
                for name, data in sorted(files.items()):
                    info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
                    info.compress_type = zipfile.ZIP_DEFLATED
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, data)
            require(len(buffer.getvalue()) <= MAX_ARCHIVE, 'Packed archive exceeds 16 MiB')
            args.output.write_bytes(buffer.getvalue())
            print(f'Built {manifest["id"]}: {args.output}')
            print('SHA256 ' + hashlib.sha256(buffer.getvalue()).hexdigest())
    except (ValueError, OSError, zipfile.BadZipFile, KeyError, TypeError) as error:
        print(f'ERROR: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
