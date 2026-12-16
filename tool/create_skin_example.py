#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Create original procedural Copper Dunes artwork and a complete v1 skin.

Python standard library only. --seed changes the actual pixels, not just the ID.
In the portable kit, keep licenses/Lampetia-artwork.txt alongside this script.
"""
import argparse
import colorsys
import json
import math
import struct
import zlib
from pathlib import Path


def png(path, width, height, pixel):
    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xffffffff)
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        for x in range(width):
            rows.extend(pixel(x, y))
    path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0)) +
                     chunk(b'IDAT', zlib.compress(bytes(rows), 8)) + chunk(b'IEND', b''))


def create(folder, skin_id='community.copper_dunes', name='Copper Dunes', author='Solar Time community example', seed=7):
    if folder.exists():
        raise ValueError('Choose a new authoring folder; existing artwork is never overwritten.')
    script_dir = Path(__file__).resolve().parent
    license_path = script_dir / 'licenses/Lampetia-artwork.txt'
    if not license_path.is_file() and script_dir.name == 'tool':
        license_path = script_dir.parent / 'licenses/Lampetia-artwork.txt'
    terms = license_path.read_text(encoding='utf-8')
    assets = folder / 'assets'
    assets.mkdir(parents=True)
    hue = (0.055 + seed * 0.023) % 1
    def rgb(h, s, v):
        return tuple(round(c * 255) for c in colorsys.hsv_to_rgb(h % 1, s, v))
    for mode, value in [('dawn', .66), ('noon', .88), ('dusk', .49), ('night', .20)]:
        top = rgb(hue + .54, .62, value * .55)
        bottom = rgb(hue, .55, value)
        def scenery(x, y):
            t = y / 799
            col = tuple(round(a * (1 - t) + b * t) for a, b in zip(top, bottom))
            sun_x, sun_y = 150 + (seed * 23) % 220, 245 if mode != 'night' else 165
            if (x - sun_x) ** 2 + (y - sun_y) ** 2 < (32 if mode == 'night' else 57) ** 2:
                col = rgb(hue + .02, .22, .92)
            for level, base in enumerate((565, 640, 735)):
                boundary = base + 33 * math.sin(x / (83 + level * 24) + seed + level * 2) + x * .03
                if y > boundary:
                    col = rgb(hue + .025 * level, .58, value * (.63 - level * .13))
            return (*col, 255)
        png(assets / f'{mode}.png', 480, 800, scenery)
    copper = rgb(hue, .45, .96)
    pale = (253, 242, 218)
    def bezel(x, y):
        dx, dy = x - 255.5, y - 255.5
        r = math.hypot(dx, dy)
        if 236 <= r <= 246 or 222 <= r <= 224:
            return (*copper, 255 if r > 236 else 170)
        return (0, 0, 0, 0)
    png(assets / 'bezel.png', 512, 512, bezel)
    for label, width in [('hour', 15), ('minute', 9), ('second', 3)]:
        def hand(x, y):
            # Art points up; the renderer's pivot is bottom-centre.
            half_width = width * (0.45 + .55 * y / 159)
            inside = abs(x - 15.5) <= half_width and 8 <= y <= 157
            color = copper if label != 'minute' else pale
            return (*color, 255) if inside else (0, 0, 0, 0)
        png(assets / f'{label}.png', 32, 160, hand)
    png(assets / 'hub.png', 64, 64, lambda x, y: (*copper, 255) if math.hypot(x - 31.5, y - 31.5) < 29 else (0, 0, 0, 0))
    png(assets / 'tick.png', 12, 40, lambda x, y: (*pale, 255) if 3 <= x <= 8 and 3 <= y <= 36 else (0, 0, 0, 0))
    accent = '#' + ''.join(f'{c:02X}' for c in copper)
    manifest = dict(formatVersion=1, id=skin_id, name=name, version='1.0.0', author=author)
    colors = dict(primary=accent, secondary='#A8C8C5', background='#13252F', surface='#20333C',
                  onPrimary='#15242B', onSecondary='#15242B', onBackground='#FFF2DA', onSurface='#FFF2DA', accent=accent, error='#FFB4AB')
    clock = dict(analogClockFace='#00000000', analogClockBorder=accent, analogClockBorderWidth=2,
                 analogHourHand=accent, analogMinuteHand='#FFF2DA', analogSecondHand=accent,
                 analogClockNumbers='#FFF2DA', analogClockTicks='#FFF2DA', digitalBackground='#00000000',
                 digitalForeground='#FFF2DA', digitalBorder='#00000000', solarTimeBackground='#00000000',
                 solarTimeForeground='#FFF2DA', solarTimeAccent=accent)
    skin = dict(id=skin_id, name=name, version='1.0.0', author=author,
                description=f'Original geometric dunes, copper image hands and four skies. Artwork seed {seed}.',
                enabled=True, defaultClockFace='framedQuarterTicks',
                availableClockFaces=['quarterTicks', 'allTicks', 'framedQuarterTicks', 'quarterNumbers', 'allHours'],
                lightColors=colors, darkColors=colors, typography=dict(fontFamily='Figtree', displayFontFamily='Fraunces', headingWeight=600, bodyWeight=400),
                clockTheme=dict(light=clock, dark=clock),
                atmosphere={mode: f'assets/{mode}.png' for mode in ('dawn', 'noon', 'dusk', 'night')},
                components=dict(bezelImage='assets/bezel.png', hourHandImage='assets/hour.png', minuteHandImage='assets/minute.png',
                                secondHandImage='assets/second.png', centerHubImage='assets/hub.png', tickImage='assets/tick.png',
                                faceMask='transparent', markingsRadius=.80),
                effects=dict(clockFaceTransparent=True, handStyle='image', glassBlurSigma=8, glassRadius=20,
                             glassTintLight='#D920333C', glassTintDark='#D920333C',
                             widgetTransparent=dict(digitalFill='#FFF2DA', captionFill=accent, dualSilhouette=True)))
    for filename, obj in [('manifest.json', manifest), ('skin.json', skin)]:
        (folder / filename).write_text(json.dumps(obj, indent=2) + '\n', encoding='utf-8')
    (folder / 'README.txt').write_text(
        f'{name}\n\nEditable authoring example for Solar Time package v1.\n'
        'All artwork is original procedural raster art generated by create_skin_example.py.\n'
        f'Generator seed: {seed}. No personal data, third-party image or executable plugin is included.\n\n'
        'Edit manifest.json and matching skin.json metadata; replace images inside assets/.\n'
        'Hands point up, pivot bottom-centre. The bezel contains no numbers or ticks: presets add those.\n'
        'Keep package-relative references and the terms in LICENSE.txt.\n'
        'You may modify this skin for personal use. Sharing the original or a modified skin requires permission.\n'
        'Use: python skin_package.py edit <folder>\n'
        'Then: python skin_package.py build <folder> <output.solar-skin>\n'
        'Import through Settings > Community skin packages, inspect preview, choose and Apply.\n', encoding='utf-8')
    (folder / 'LICENSE.txt').write_text(
        terms.rstrip() + '\n\nCopper Dunes example assets and configuration\n'
        'Original procedural artwork generated for Solar Time, 2026.\n'
        'No external images or font files are included. Figtree and Fraunces refer to app-bundled fonts.\n'
        'Those fonts retain their separate SIL Open Font License notices.\n', encoding='utf-8')
    print(f'Created original artwork and configuration: {folder}')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder', type=Path)
    p.add_argument('--id', default='community.copper_dunes')
    p.add_argument('--name', default='Copper Dunes')
    p.add_argument('--author', default='Solar Time community example')
    p.add_argument('--seed', type=int, default=7)
    a = p.parse_args()
    create(a.folder, a.id, a.name, a.author, a.seed)
