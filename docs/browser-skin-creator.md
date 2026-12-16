# Browser skin creator

Use Chrono Lampetia **1.0.0-alpha.2 or newer** to import the browser templates.
Alpha.1 cannot load the full template styles. Keep the original file and reopen
it in the editor or import it after upgrading. There is one export format.

The creator is a separate Flutter web entry point at `/create/`. It creates and
edits ordinary version 1 `.solar-skin` packages for the Android and Windows app.
Visitors need a current browser with JavaScript and WebAssembly. They do not need
Flutter, Python, a developer checkout or an account. This authoring tool does not
replace the native clock/location application.

The English landing page links to `/create/?lang=en`; the Hungarian page links to
`/create/?lang=hu`. Authoring controls have both languages; labels drawn by the
app preview remain English.

## Authoring flow

1. Choose Clean instrument, Ivory & Brass, Botanical or Neon, or open an existing
   `.solar-skin` file. Replacing a modified project asks before discarding it.
2. Add backgrounds, dawn/noon/dusk/night scenery, dial artwork and optional clock
   parts from local PNG, JPEG or WebP files. Transparent PNG suits hands, frame
   and hub artwork. Image hands point upward and rotate around bottom centre;
   angle controls adjust their alignment.
3. Set colours, hand style, numerals, available/default faces and bundled fonts
   or licensed TTF/OTF fonts. Advanced configuration edits supported skin JSON
   and validates it before replacing the project.
4. Set the name, author, semantic version, description, credits and usage licence.
   The read-only package ID is generated from name and author, for example
   `First Test` / `Alex` becomes `community.first-test-alex`. Accents and whitespace
   are normalised; long IDs are bounded with a digest suffix. Opening an existing
   package preserves its ID until a guided name/author edit. Advanced JSON can
   still specify an explicit ID; subsequent guided name/author edits generate it
   again. Keep name/author unchanged to retain an installed skin's identity.
   Record rights and attribution for every added image/font;
   a template licence does not grant rights to material you add.
   Only share files you may redistribute. Sharing through official community
   channels must be free. The editor does not claim your original work.
   Editing protected graphics or configurations (including Copper Dunes)
   for personal use does not grant permission to share them.
5. Check analog, digital and widget appearance, light/dark, sample times and each
   enabled dial. Download `.solar-skin`; reopen that file to resume editing.

The download is both the project and importable package, containing manifest,
configuration, images, fonts, README and licence. Drafts live in browser memory
without automatic persistent saving. Download before reloading or closing the
tab. First load needs a connection; there is no service-worker installation or
offline reload guarantee.

In the app, use **Settings → Community skin packages → Import skin package**,
inspect its preview, choose **Use this skin**, then **Apply**. The browser does not
install anything into the app.

## Validation and implementation

Preview/export share the app's `SkinPackageValidator`, ZIP reader, theme and clock
renderers. Widget appearance uses the existing Flutter widget renderer. Invalid
edits leave the last valid preview available and cannot be exported. Fixed public
Budapest sample data replaces live location; the preview requests neither GPS nor
map services. Native import and physical widget placement/refresh remain separate
acceptance checks.

Archives are limited to 16 MiB, 128 files and 48 MiB expanded; images to 4096 pixels
per side and 32 million combined pixels. Image decoding, fonts, paths, metadata,
supported faces and references are checked. See [the format](community_skin_packages.md).

The entry point is `lib/skin_creator_main.dart`; code lives under
`lib/src/features/skin_creator/`. The editor uses the existing runtime format and
renderers. There is no backend, upload service, account store or public gallery.

## Build and preview

From the repository root, using the project's Flutter SDK and Python 3.10+:

```powershell
python -B website/build.py --build-creator --require-creator
python -B -m http.server 8765 --bind 127.0.0.1 --directory website/dist
```

Add `--flutter C:/path/to/flutter/bin/flutter.bat` when Flutter is not on PATH.
The first command compiles release web with `--target lib/skin_creator_main.dart
--base-href /create/ --no-web-resources-cdn --pwa-strategy=none`, packages it and
builds the landing pages plus `/create/`. Intermediate Flutter files go to
`build/skin-creator-flutter`; the reusable sanitized package goes to
`build/skin-creator-web`. All build output is ignored by Git.

To reuse a completed package, run:

```powershell
python -B website/build.py --creator-dir build/skin-creator-web --require-creator
```

For the creator alone, use `python -B tool/build_skin_creator.py`. Landing-only
builds still work without Flutter and omit creator links. `--require-creator`
fails before changing the site when no verified package is supplied. Public
release builds must also retain `--require-downloads`, release-byte verification,
approved language origins and every existing publication gate.

## Publication and privacy boundary

The helper accepts only named compiled outputs, CanvasKit JavaScript/WebAssembly,
Flutter manifests/notices, existing public skin assets and bundled fonts. It
generates a local shell/bootstrap, ships the custom-font OFL notices, strips loader
source-map references and emits a SHA-256 receipt. The site builder checks the
receipt, shell and runtime asset references before copying the exact `create/`
subtree. Unknown assets, application source, source maps, native binaries,
credential files, symbolic links and junctions fail closed. Neither the repository
nor an arbitrary Flutter output directory is recursively published.
The publication copy also declares a pinned local Roboto regular font as
CanvasKit's required default fallback, with its Apache 2.0 notice. This suppresses
the engine's automatic remote/default Roboto request without changing app/native
font defaults. The engine's exact Noto Sans Symbols WOFF2 fallback is also
published locally with its official copyright/OFL notice and pinned hash, so
symbol fallback needs no external fetch. Source and hash evidence lives in
`website/creator/README.md`.

The creator's separate CSP allows local compiled scripts/WebAssembly, Flutter's
inline styles and local/blob/data images/fonts. Connections allow same-origin
resources and local `blob:` object URLs, which the browser file picker/XFile uses
to read selected files. Scripts and connections cannot use external HTTP(S)
origins. CanvasKit and font fallback paths stay same origin. The creator
includes neither landing analytics nor the shared consent script, even when
landing analytics is enabled. Files, filenames, settings and exports remain local;
ordinary hosting logs can record page/static-resource requests. Root-language
rewrites must preserve `/create/` and its assets on both language hosts.

## Verification

```powershell
python -B tool/test_build_skin_creator.py
python -B website/test_build.py
node --test website/test_analytics.mjs
flutter test test/features/skin_creator/creator_project_test.dart
flutter test test/features/skin_creator/creator_app_test.dart
```

The real-browser gate uses Python Playwright with matching Chromium, Firefox and
WebKit engines. With the generated site served on localhost, run:

```powershell
python -B tool/test_skin_creator_browser.py --url http://127.0.0.1:8765
flutter test --no-pub test/features/skin_creator/browser_export_import_test.dart --dart-define=SKIN_CREATOR_PACKAGE=build/browser-creator-session/browser/community.browser-acceptance-clock-alex.solar-skin
```

The browser gate checks a local PNG, an EXIF-rotated JPEG and a custom font,
inspects the actual downloaded ZIP, reopens a DEFLATE version and compares every
file after re-export. It also checks narrow Chromium/WebKit and desktop Firefox
upload/download/reopen flows, waits for all three actual widget images, rejects
invalid exports and records same-origin GET-only requests. Output stays under
ignored `build/browser-creator-session/browser/`. The native bridge test is
opt-in during an ordinary full test run because it consumes this real download.

If the installed Playwright package has no matching engines, put its downloads
inside this checkout instead of changing another project's browser cache:

```powershell
$env:PLAYWRIGHT_BROWSERS_PATH = Join-Path (Get-Location) 'build/playwright-browsers'
python -m playwright install chromium firefox webkit
```

Python checks cover publication allowlists, hashes, unsafe/source/native/map files,
symlinks, runtime/font references, local CSP, language routing, analytics isolation
and rebuilds. Flutter checks cover package round trips, rejected input and editor
flow. A generated-site browser smoke must check real WebAssembly startup and file
picker/download APIs.

### Verified implementation — 2026-11-28

- Full Flutter suite: 464 passed; the optional real-download native bridge is
  skipped in that ordinary run and passed separately with the browser artifact.
- Changed creator/import/image code and tests: analyzer reports no issues.
- Publication/website/analytics gates: 11 Python packager, 34 website and 5 Node
  analytics tests passed. Release Flutter web and the assembled static site built.
- Actual Chromium 151 desktop/320 px, WebKit 26.5 at 390 px and Firefox 153
  desktop completed local upload, download, reopen and three rendered widget
  previews. The desktop run also checked a custom font and rotated JPEG.
- Re-export after DEFLATE reopen preserved every package file byte-for-byte.
  The actual download passed the native app service and independent Python
  helper. Invalid edits produced no immediate or delayed download.
- The recorded 144 browser requests were same-origin/local blob GETs only;
  there were no page or console errors. Viewport testing is browser emulation,
  not physical phone/launcher acceptance. No deployment or app release occurred.

Review captures use original tiny generated images and fixed public sample data:
[desktop editor](images/skin-creator/desktop.png),
[narrow browser preview](images/skin-creator/mobile.png).

Manual smoke:

1. Open `/en/` and `/hu/`; creator links select the corresponding language while
   retaining the current host.
2. At desktop and narrow widths, edit a template's identity/colours, add an image
   and inspect light/dark, sample times and widget appearance.
3. Download/reopen the package and confirm metadata, artwork and settings.
4. Try invalid packages, damaged/oversized images and invalid settings; keep the
   working project and prevent invalid exports.
5. Inspect requests while opening/editing/exporting: same-origin static resources
   and local `blob:` file reads, with no HTTP uploads, analytics or remote fonts.
6. Import the export in Android/Windows and verify preview/selection. Physical
   phone/widget acceptance remains a release gate.
