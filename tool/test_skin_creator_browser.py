# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Real-browser acceptance of the generated local-only creator.

Requires Python playwright and its Chromium browser. Serve the generated site,
then run: python -B tool/test_skin_creator_browser.py --url http://127.0.0.1:8876
Evidence and downloaded packages remain in ignored build/.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import struct
from urllib.parse import urlparse
import zipfile
import zlib

def png() -> bytes:
    def chunk(tag, data):
        return struct.pack('!I', len(data)) + tag + data + struct.pack('!I', zlib.crc32(tag + data))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('!2I5B', 32, 32, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress((b'\0' + bytes([60, 140, 90, 255]) * 32) * 32))
            + chunk(b'IEND', b''))


def enable_semantics(page, language='en'):
    page.locator('flt-semantics-placeholder, flt-semantics').first.wait_for(state='attached', timeout=60000)
    page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
    page.get_by_role('button', name='1. Alap' if language == 'hu' else '1. Base', exact=True).wait_for(timeout=30000)


def check_source_link(page, base, language):
    label = 'Forráskód' if language == 'hu' else 'Source code'
    with page.context.expect_page(timeout=10000) as opened:
        page.get_by_role('button', name=re.compile(label)).click()
    source = opened.value
    source.wait_for_url(base + '/' + language + '/#source')
    source.locator('#source').wait_for()
    assert source.evaluate('window.opener === null')
    source.close()


def wait_text(page, text):
    # Poll from the driver: evaluating a string predicate inside the document
    # would require unsafe-eval, which the production CSP correctly disallows.
    for _ in range(150):
        if text in page.locator('body').inner_text():
            return
        page.wait_for_timeout(100)
    raise AssertionError(f'Expected creator status: {text}')


def fill_field(page, name, value):
    # Flutter attaches its editing element after the focus frame. Explicitly
    # focus before replacing text, then let that frame reach the Dart form.
    field = page.get_by_role('textbox', name=name, exact=True)
    field.click()
    page.wait_for_timeout(100)
    field.fill(value)
    page.wait_for_timeout(100)
    field.press('Tab')
    page.wait_for_timeout(100)


def main():
    from playwright.sync_api import sync_playwright

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--url', default='http://127.0.0.1:8876')
    parser.add_argument('--output', type=Path, default=Path('build/browser-creator-session/browser'))
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    picture = args.output / 'local-picture.png'
    picture.write_bytes(png())
    report = {}
    with sync_playwright() as p:
        browser = p.chromium.launch()
        report['browser_versions'] = {'chromium': browser.version}
        page = browser.new_page(viewport={'width': 1280, 'height': 900})
        errors, requests, console = [], [], []
        downloads = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.on('request', lambda r: requests.append({'url': r.url, 'method': r.method}))
        page.on('console', lambda m: console.append(m.text) if m.type == 'error' else None)
        page.on('download', lambda d: downloads.append(d))
        page.goto(args.url + '/create/?lang=en')
        enable_semantics(page)
        page.wait_for_timeout(800)
        page.screenshot(path=str(args.output / 'desktop-base.png'))
        report['startup'] = True
        print('PASS Chromium startup', flush=True)
        page.get_by_role('button', name='2. Images', exact=True).click()
        with page.expect_file_chooser() as chooser:
            page.get_by_role('button', name='Choose image', exact=True).first.click()
        chooser.value.set_files(str(picture.resolve()))
        page.wait_for_timeout(1000)
        page.screenshot(path=str(args.output / 'desktop-image.png'))
        page.get_by_role('button', name='Remove', exact=True).first.wait_for()
        check_source_link(page, args.url, 'en')
        page.get_by_role('button', name='Remove', exact=True).first.wait_for()
        report['source_link_preserves_project'] = True
        with page.expect_file_chooser() as chooser:
            page.get_by_role('button', name='Choose image', exact=True).nth(1).click()
        chooser.value.set_files(str(Path('test/fixtures/skin_creator/jpeg-orientation-6.jpg').resolve()))
        page.get_by_role('button', name='Remove', exact=True).nth(1).wait_for(state='attached')
        print('PASS local PNG and oriented JPEG', flush=True)
        page.get_by_role('button', name='4. Details', exact=True).click()
        fill_field(page, 'Skin name', 'Browser acceptance clock')
        assert page.get_by_role('textbox', name='Package ID', exact=True).count() == 0
        fill_field(page, 'Author', 'Alex')
        fill_field(page, 'Version', '1.2.3')
        page.wait_for_timeout(800)
        page.get_by_role('button', name='3. Style', exact=True).click()
        page.get_by_role('button', name='Add licensed TTF / OTF', exact=True).click()
        page.get_by_role('textbox', name='Font family name', exact=True).fill('Local Plex')
        with page.expect_file_chooser() as chooser:
            page.get_by_role('button', name='Choose TTF / OTF', exact=True).click()
        chooser.value.set_files(str(Path('assets/fonts/IBMPlexMono-Regular.ttf').resolve()))
        page.get_by_role('button', name='5. Save', exact=True).click()
        with page.expect_download() as downloading:
            page.get_by_role('button', name='Download .solar-skin', exact=True).click()
        download = downloading.value
        exported = args.output / download.suggested_filename
        download.save_as(str(exported))
        with zipfile.ZipFile(exported) as package:
            skin = json.loads(package.read('skin.json'))
            manifest = json.loads(package.read('manifest.json'))
            assert skin['name'] == 'Browser acceptance clock'
            assert skin['version'] == '1.2.3'
            assert skin['id'] == manifest['id'] == 'community.browser-acceptance-clock-alex'
            assert package.read(skin['backgroundImage']) == png()
            assert skin['effects']['solidBackground'] is False
            assert package.read(manifest['fonts']['Local Plex']) == Path('assets/fonts/IBMPlexMono-Regular.ttf').read_bytes()
        report['image_font_edit_export'] = True
        print('PASS local font and edited package download', flush=True)
        page.screenshot(path=str(args.output / 'desktop-export.png'))
        deflated = args.output / 'deflated.solar-skin'
        with zipfile.ZipFile(exported) as original, zipfile.ZipFile(deflated, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as compressed:
            for name in original.namelist():
                compressed.writestr(name, original.read(name))
        with page.expect_file_chooser() as chooser:
            page.get_by_role('button', name='Open project', exact=True).click()
        chooser.value.set_files(str(deflated.resolve()))
        wait_text(page, 'Project opened. All files remain on this device.')
        report['reopen'] = True
        report['browser_deflate_import'] = True
        print('PASS DEFLATE reopen', flush=True)
        with page.expect_download() as downloading:
            page.get_by_role('button', name='Download .solar-skin', exact=True).click()
        reopened = args.output / 'reopened.solar-skin'
        downloading.value.save_as(str(reopened))
        with zipfile.ZipFile(exported) as original, zipfile.ZipFile(reopened) as roundtrip:
            assert set(original.namelist()) == set(roundtrip.namelist())
            assert all(original.read(name) == roundtrip.read(name) for name in original.namelist())
        report['reopen_reexport_identity'] = True
        page.get_by_role('button', name='4. Details', exact=True).click()
        fill_field(page, 'Version', 'invalid-version')
        page.wait_for_timeout(700)
        page.get_by_role('button', name='5. Save', exact=True).click()
        before_invalid = len(downloads)
        page.get_by_role('button', name='Download .solar-skin', exact=True).click()
        wait_text(page, 'Please check your project:')
        page.wait_for_timeout(500)
        assert len(downloads) == before_invalid, 'Invalid project produced a download'
        report['invalid_export_blocked'] = True
        for (engine, width, height) in [('chromium', 320, 568), ('webkit', 390, 844), ('firefox', 1280, 900)]:
            other_browser = getattr(p, engine).launch()
            report['browser_versions'][engine] = other_browser.version
            other = other_browser.new_page(viewport={'width': width, 'height': height})
            other.on('pageerror', lambda e: errors.append(str(e)))
            other.on('request', lambda r: requests.append({'url': r.url, 'method': r.method}))
            other.on('console', lambda m: console.append(m.text) if m.type == 'error' else None)
            other.goto(args.url + '/create/?lang=hu')
            enable_semantics(other, 'hu')
            other.wait_for_timeout(500)
            if engine == 'chromium':
                check_source_link(other, args.url, 'hu')
            other.get_by_role('button', name='Tovább', exact=True).click()
            with other.expect_file_chooser() as chooser:
                other.get_by_role('button', name='Kép kiválasztása', exact=True).first.click()
            chooser.value.set_files(str(picture.resolve()))
            other.get_by_role('button', name='Eltávolítás', exact=True).first.wait_for()
            for _ in range(3):
                other.get_by_role('button', name='Tovább', exact=True).click()
            for _ in range(8):
                if other.get_by_role('button', name='.solar-skin letöltése', exact=True).count():
                    break
                other.mouse.move(width // 2, height // 2)
                other.mouse.wheel(0, 250)
                other.wait_for_timeout(100)
            with other.expect_download() as downloading:
                other.get_by_role('button', name='.solar-skin letöltése', exact=True).click()
            downloaded = args.output / f'{engine}-{width}.solar-skin'
            downloading.value.save_as(str(downloaded))
            with zipfile.ZipFile(downloaded) as package:
                config = json.loads(package.read('skin.json'))
                assert package.read(config['backgroundImage']) == png()
            with other.expect_file_chooser() as chooser:
                other.get_by_role('button', name='Projekt megnyitása', exact=True).click()
            chooser.value.set_files(str(downloaded.resolve()))
            wait_text(other, 'Projekt megnyitva. Minden fájl ezen az eszközön marad.')
            if width < 1050:
                other.get_by_role('radio', name='Előnézet', exact=True).click()
            other.get_by_role('button', name='Widget', exact=True).wait_for()
            other.wait_for_timeout(250)  # allow the WebGL compositor to present
            other.screenshot(path=str(args.output / f'{engine}-{width}-preview.png'))
            other.get_by_role('button', name='Widget', exact=True).click()
            other.get_by_role('img', name='Wide widget preview', exact=True).wait_for(timeout=30000)
            other.screenshot(path=str(args.output / f'{engine}-{width}-widgets.png'))
            assert other.get_by_role('img').count() == 3, 'Widget renderer did not finish'
            assert other.get_by_role('progressbar').count() == 0, 'Widget renderer is still loading'
            assert 'Widget preview:' not in other.locator('body').inner_text()
            report[f'{engine}_{width}'] = True
            print(f'PASS {engine} {width}px upload/download/reopen/widgets', flush=True)
            other_browser.close()
        origin = urlparse(args.url).netloc
        assert not [r for r in requests if r['method'] != 'GET'], 'Unexpected upload/request method'
        assert not [r for r in requests if urlparse(r['url'].removeprefix('blob:')).netloc != origin], 'External network request'
        assert not [r for r in requests if 'local-picture.png' in r['url']], 'Original file name leaked into a resource request'
        assert len(downloads) == before_invalid, 'Invalid project produced a delayed download'
        assert not errors, errors
        assert not console, console
        report['errors'] = errors
        report['console_errors'] = console
        report['requests'] = requests
        (args.output / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf8')
        browser.close()
    print(json.dumps({k: v for k, v in report.items() if k != 'requests'}))


if __name__ == '__main__':
    main()
