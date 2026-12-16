#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Encode approved Chrono Lampetia artwork into platform icon resources.

Development-only exporter (Pillow); no image generation or redesign. Keeps the
approved master intact and only sizes, pads and masks native icon exports.
"""
from pathlib import Path
import json

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / 'assets' / 'brand' / 'chrono_lampetia'
GRAPHITE = (18, 18, 18)


def scaled(master, size, inset=0.0):
    canvas = Image.new('RGB', (size, size), GRAPHITE)
    side = round(size * (1 - 2 * inset))
    resized = master.resize((side, side), Image.Resampling.LANCZOS)
    canvas.paste(resized, ((size - side) // 2, (size - side) // 2))
    return canvas


def masked(image, rounded=False):
    alpha = Image.new('L', image.size)
    draw = ImageDraw.Draw(alpha)
    box = (0, 0, image.width - 1, image.height - 1)
    if rounded:
        draw.rounded_rectangle(box, radius=round(image.width * .22), fill=255)
    else:
        draw.ellipse(box, fill=255)
    output = image.convert('RGBA')
    output.putalpha(alpha)
    return output


def save(image, relative):
    path = ROOT / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def main():
    master = Image.open(BRAND / 'icon.png').convert('RGB')
    if master.width != master.height or master.width < 1024:
        raise ValueError('Use the approved square master, at least 1024px.')
    # Adaptive/maskable exports keep all visible artwork inside the central 66%.
    adaptive = scaled(master, 432, inset=.065)
    save(adaptive, 'android/app/src/main/res/drawable/ic_launcher_foreground.png')
    save(Image.new('RGB', (432, 432), GRAPHITE),
         'android/app/src/main/res/drawable/ic_launcher_background.png')
    # Native themed icons: remove graphite and clock-hand ink from the silhouette.
    alpha = adaptive.convert('L').point(lambda p: 255 if p >= 65 else 0)
    monochrome = Image.new('RGBA', adaptive.size, (255, 255, 255, 0))
    monochrome.putalpha(alpha)
    save(monochrome, 'android/app/src/main/res/drawable/ic_launcher_monochrome.png')
    for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96),
                          ('xxhdpi', 144), ('xxxhdpi', 192)]:
        icon = scaled(master, size)
        prefix = f'android/app/src/main/res/mipmap-{density}'
        save(icon, f'{prefix}/ic_launcher.png')
        save(masked(icon), f'{prefix}/ic_launcher_round.png')
    ico = ROOT / 'windows/runner/resources/app_icon.ico'
    scaled(master, 256).save(ico, sizes=[(n, n) for n in
                             [16, 20, 24, 32, 40, 48, 64, 128, 256]])
    save(scaled(master, 32), 'web/favicon.png')
    for size in [192, 512]:
        save(scaled(master, size), f'web/icons/Icon-{size}.png')
        save(scaled(master, size, inset=.065),
             f'web/icons/Icon-maskable-{size}.png')
    for platform in ['ios', 'macos']:
        folder = ROOT / platform / 'Runner/Assets.xcassets/AppIcon.appiconset'
        contents = json.loads((folder / 'Contents.json').read_text())
        for item in contents['images']:
            size = round(float(item['size'].split('x')[0]) *
                         float(item['scale'].rstrip('x')))
            icon = scaled(master, size)
            if platform == 'macos':
                icon = masked(icon, rounded=True)
            icon.save(folder / item['filename'])
    # Contact sheet is a review/build artifact, never bundled with the app.
    review = Image.new('RGB', (1000, 640), (238, 238, 238))
    draw = ImageDraw.Draw(review)
    font = ImageFont.load_default(size=16)
    for i, size in enumerate([16, 24, 32, 48, 64, 128]):
        x = 32 + i * 150
        review.paste(scaled(master, size), (x, 50))
        draw.text((x, 20), f'{size}px', font=font, fill=GRAPHITE)
    review.paste(scaled(master, 432, inset=.065), (32, 200))
    round_icon = masked(scaled(master, 432, inset=.065))
    review.paste(round_icon, (520, 200), round_icon.getchannel('A'))
    draw.text((32, 175), 'Adaptive foreground', font=font, fill=GRAPHITE)
    draw.text((520, 175), 'Round-mask preview', font=font, fill=GRAPHITE)
    save(review, 'build/branding/20261028/platform-icon-review.png')
    print('Exported Android, Windows, web, iOS and macOS icons from approved master.')


if __name__ == '__main__':
    main()
