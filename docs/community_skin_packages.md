# Community skin packages (M4)

Use Chrono Lampetia **1.0.0-alpha.2 or newer** to import the browser templates.
Alpha.1 cannot load the full template styles. Keep the original file and reopen
it in the editor or import it after upgrading. There is one export format.

Solar Time imports declarative `.solar-skin` packages on **Android and Windows**.
Open Settings → Community skin packages to import, preview, replace or remove
one. The app saves a validated independent copy in private persistent storage.
No APK rebuild, general storage permission or manual Android/data access is
needed. Built-in skins remain available. Web retains bundled skins and preview;
persistent import is disabled there. Other native platforms are unqualified.

Implementation and automated checks do **not** close the physical M4 release
gate. The post-install phone experiment below must pass before M5 release.
See [release readiness](release-readiness.md) for the remaining device checks.

## Which skins can I share?

You may use and modify 16 of the 17 example skins, including Copper Dunes,
for personal use. Sharing these designs, configurations or artwork separately
requires permission, even after modification and even for free. The exception
for intact official app releases and their matching source archives does not
cover standalone skins or the starter kit. See `licenses/Lampetia-artwork.txt`
and each example's `LICENSE.txt`.

For a shareable project, start with the CC0 Ivory & Brass example or create
your own design in Skin Studio. Include only materials you have the right to
redistribute and keep the required credits and licenses, including those for
fonts. Sharing through official community channels must be free of charge.

## Create a package in your browser

The separate [browser skin creator](browser-skin-creator.md) at `/create/` provides
English/Hungarian authoring without Python, Flutter, an account or a developer
checkout. Choose a template, add local images/fonts, adjust clock appearance and
metadata, and download `.solar-skin`. The downloaded package is also the resumable
project: reopen it in the creator to continue. Files stay in browser memory until
downloaded; closing/reloading loses unsaved work. There is no upload backend.

Preview/export use the native app's shared package validator and clock/widget
renderers. Import the export through the existing app flow below before sharing;
browser appearance does not close physical M4 phone/widget acceptance.

## Command-line authoring helper

The Python helper remains available for scripted authoring and package checks.
End users can use the browser creator without installing Python. The browser
creator's generated-site and native-export acceptance are part of release
readiness; the helper alone does not satisfy that gate.

Install Python 3.10+. In a development checkout, copy these helper scripts anywhere. They are separate from the public app source ZIP.

```text
skin_package.py          # from tool/skin_package.py
create_skin_example.py   # from tool/create_skin_example.py (optional)
licenses/Lampetia-artwork.txt  # required by create_skin_example.py
copper_dunes/            # complete examples/community_skin/copper_dunes folder
```

The complete example contains four original landscape PNGs, bezel, three image
hands, hub, tick, configuration, README and personal-use terms. It is external
authoring material, absent from Flutter's bundled assets. No developer checkout,
source changes, Flutter installation or helper app is required to author it.

```powershell
python skin_package.py init "My Skin" --template copper_dunes
python skin_package.py edit "My Skin"
python skin_package.py validate "My Skin"
python skin_package.py build "My Skin" "My Skin.solar-skin"
python skin_package.py validate "My Skin.solar-skin"
Get-FileHash "My Skin.solar-skin" -Algorithm SHA256
```

The guided editor asks for unique ID, title, author, semantic version,
description, supported/default presets and accent colour. It checks proposed
edits before saving. Replace images in assets/ with any image editor and keep
references correct. Preserve the existing terms and credits. Document the
source, author and license of your additions in README and LICENSE.
Build output must be outside the authoring folder;
existing output is never overwritten. The app additionally decodes all images
and loads fonts before installation; helper success alone is not installation.

Generate a Copper Dunes variation for personal use with the following commands.

```powershell
python create_skin_example.py "New Art" --id community.my_new_art --name "New Art" --author "Your name" --seed 41
python skin_package.py edit "New Art"
python skin_package.py build "New Art" new-art.solar-skin
```

The seed changes landscape pixels, colours and component images. Existing
authoring directories are never overwritten.

### Build the repository example collection

The 17 example source folders and `examples/community_skin/collection.json`
are checked in. Importable archives and starter ZIPs under `artifacts/` are
generated outputs. From a fresh checkout, Python 3.10+ builds and validates
collection 1.3.0 without Flutter or earlier local artifacts:

```powershell
python tool/build_community_collection.py
python tool/build_community_starter.py --output build/community-starter-1.3.0
```

`--output` also selects a separate archive directory for the collection builder.
Both builders preserve existing matching files and reject mismatched receipts.
Git attributes preserve the original package text line endings so Windows and
Linux reproduce the same archive hashes. Do not normalize these example files.
The collection Flutter test prepares its archives with this builder; override
the Python executable with `--dart-define=COMMUNITY_COLLECTION_PYTHON=/path/to/python`
and the archive directory with `--dart-define=COMMUNITY_COLLECTION_ARCHIVES=build/my-collection`
when needed. Package authoring and collection preparation require only Python's
standard library; font or artwork regeneration is a separate authoring step.

## Import, select, replace, remove

1. Copy the package to Downloads or a document provider.
2. Settings → Community skin packages → Import skin package opens the system
   picker. Android shows all document types so custom extensions remain
   selectable; choose Downloads and the .solar-skin file. On Windows, use
   All files if needed. The app validates the actual contents before saving.
3. After validation and private-storage copy, the shared preview opens. Check
   light/dark, dawn/noon/dusk/night and the declared dials in Preview settings.
4. Choose **Use this skin**, then **Apply** in Settings. Importing alone does
   not change selection. Main clock, Today and widget share the saved identity.
5. Restart the app, delete the original package and go offline: the skin stays
   available. Map tile/GPS availability is separate from local skin rendering.

The map uses neutral colours and an outlined location marker independently of
skin artwork. It needs a connection for OpenStreetMap tiles. A loading or
unavailable/incomplete message describes tile failures; tap the map for details
and use the existing Refresh (or Recalculate) action to retry, even at the same
coordinates. This does not require editing or repackaging the skin.

Reimport the same community ID to update a skin. Replacement requires explicit
confirmation; validation/save failure preserves the preceding working copy.
Revision hashes namespace image keys and custom fonts, preventing stale caches
even if filenames and IDs stay unchanged. Remove requires confirmation. If a
selected skin is missing or removed, built-in Helio works as fallback. Other
display choices, saved places and session/widget preferences are retained.
Apply Settings to persist a new selection. App uninstall/data clearing removes
private packages together with other app data.

## Version 1 format

Use an ordinary single-disk ZIP, STORE/DEFLATE, with these root entries:

```text
manifest.json
skin.json
README.txt
LICENSE.txt
assets/…           # static PNG/JPEG/WebP, optional TTF/OTF
```

```json
{
  "formatVersion": 1,
  "id": "community.my_unique_skin",
  "name": "My Skin",
  "version": "1.0.0",
  "author": "Artist name",
  "fonts": {"My Display": "assets/my-display.ttf"}
}
```

Only fonts is optional. skin.json repeats id/name/version/author exactly.
IDs start community. with a lowercase ASCII letter or digit immediately after
the prefix, then lowercase ASCII letters, digits, dot, underscore or hyphen;
at most 100 chars, no consecutive or trailing dots.
Name/author: nonempty, at most 200 chars. Semantic version: major.minor.patch,
optional minus/plus suffix, at most 60 chars. README/LICENSE are nonempty UTF-8.
Unknown fields are rejected rather than silently becoming unsupported extensions.

No code, scripts, SVG, animations, links, ZIP64, encrypted or executable entries.
Asset references are packaged assets/... paths, never URLs. Paths use printable
ASCII with forward slashes; absolute paths, traversal, backslashes, case-colliding
names, Windows device names and trailing dots/spaces are rejected. Avoid percent
escapes. The package cannot select an extraction directory; the app stores an
immutable ZIP blob in private app support storage.

### Skin configuration

Use the complete example as template. Required roots: metadata above,
nonempty description (≤2000 chars), enabled: true, availableClockFaces,
defaultClockFace, lightColors, darkColors, clockTheme, typography.
Optional: backgroundImage, clockFaceImage, atmosphere, components, effects.

Each colour palette requires primary, secondary, background, surface,
onPrimary, onSecondary, onBackground, onSurface, accent, error.
clockTheme.light and .dark each require analogClockFace, analogClockBorder,
analogClockBorderWidth (0–30), analogHourHand, analogMinuteHand,
analogSecondHand, analogClockNumbers, analogClockTicks, digitalBackground,
digitalForeground, digitalBorder, solarTimeBackground,
solarTimeForeground, solarTimeAccent. Colours use **#RRGGBB or #AARRGGBB**,
not CSS RGBA order.

Typography requires fontFamily, headingWeight and bodyWeight (multiples of
100, 100–900). displayFontFamily is optional. Portable bundled families:
Figtree, Fraunces, IBMPlexMono, ChronoNeon. System choices Roboto, Arial, Georgia, sans-serif,
serif, monospace may differ between devices. For custom fonts, declare one
licensed TTF/OTF file per family in manifest fonts, then use its family name
in typography. Every packaged font must be declared. Family names are nonempty
and at most 80 characters. Up to eight families, namespaced by ID and content hash.
Font table structure and platform FontLoader are checked; Flutter supplies
the platform parser.

Atmosphere accepts dawn, noon (or day), dusk, night, referencing packaged images;
missing stills use the renderer's gradient fallback. Components accept
bezelImage, hourHandImage, minuteHandImage, secondHandImage, centerHubImage,
tickImage, overlayImage. Use faceMask: "transparent" for a transparent face.
A mask image is not a separate alpha-mask operation.
markingsRadius is 0.1–1 of clock radius. Hands point toward twelve, pivot at
bottom-centre. Optional shared/per-hand corrections:
handRotationOffsetDegrees, hourHandRotationOffsetDegrees,
minuteHandRotationOffsetDegrees, secondHandRotationOffsetDegrees (−360…360).

Effects support booleans clockFaceTransparent, bezelReplacesBorder,
outlinedReadouts (default true), offsetBadge (default false), neonDisplay (default false),
solidBackground (default false), numbers
glassBlurSigma (0–40), glassRadius (0–100), glowMaxOpacity (0–1), colours
glassTintLight, glassTintDark, handStyle (standard, instrument, image, sculpted,
botanical, architectural, cybernetic, lancet, eyelet), numeralStyle (arabic or roman,
default arabic), minimalStyle, fixedScene and widgetTransparent. The latter supports colours digitalFill,
captionFill, glowColor, hourHandFill, minuteHandFill, secondHandFill,
ringFill, tickFill, booleans dualSilhouette, handOutline, and numbers
glowOpacity (0–1), glowBlurDp (0–40). Historical bundled-only extra fields
are outside this strict external contract. See [renderer guide](skin_system_guide.md).

`sculpted` uses procedural beveled hands and a solar-disc hub with the same exact
center/time-angle math. `botanical` supplies native tapered wooden hands with a
leaf-shaped hour tip, a small wooden hub, and procedural leaf-shaped marks for
the selected quarter/hour preset. `architectural` supplies native faceted metal
hour/minute hands, a small hub, and stepped quarter/hour marks, using the same
shared pivot and time-angle math. Hand, hub and tick image assets are optional
for these native styles; leave those component paths null to use their procedural
forms. Bezel art remains independently removable by the selected face; keep all
functional marks out of static artwork. `outlinedReadouts:false`
uses filled, softly shadowed scene text and actual configured variable-font weight
in the app/widget; opaque readability panels still follow the selected app theme.
For atmospheric skins the unpanelled ink follows solar-scene brightness.
`neonDisplay:true` opts digital time and its title into the configured display
family (ChronoNeon when omitted), with a local cyan/ivory/accent treatment from
the clock-theme foreground, solar-time foreground and solar-time accent colors.
It preserves real dynamic text and text scaling; opaque app readability panels
retain solid contrast-checked ink, and clear launcher widgets retain their dual
silhouette. ChronoNeon is an original bundled horizontal-slat vector face; see
[font provenance and rebuild instructions](../assets/fonts/README.md).
`cybernetic` uses native modular metal/neon hands and time-aligned marks.
`lancet` supplies slim native tapered hands; `eyelet` adds an open circular eye
to the native blue steel hand forms. Both use the shared exact time-angle math.
`numeralStyle: "roman"` changes the labels on numbered presets to Roman numerals
without changing which face or marks are selected. `solidBackground:true` uses
the active light/dark skin palette's background in the app and opaque launcher
widgets. Clear launcher widgets retain their transparent background and configured
dual silhouette. Absent/null fields keep Arabic labels and existing background
behavior. These capabilities require the app version that implements them.
`offsetBadge:true` adds a fine border around the existing offset, without making
a hidden offset visible. Previous packages keep their original default behavior.

The original [Ivory & Brass source package](../examples/community_skin/ivory_brass/README.txt)
demonstrates `eyelet`, Roman numerals and a solid light/dark palette using only
native geometry and app-bundled fonts. Build it as a real `.solar-skin` archive:

```powershell
python tool/skin_package.py build examples/community_skin/ivory_brass artifacts/skin-review/ivory-brass-1.0.0.solar-skin
python tool/skin_package.py validate artifacts/skin-review/ivory-brass-1.0.0.solar-skin
```

### Minimal clock designs

The optional `effects.minimalStyle` field selects a native dial and readout
layout. Use exactly `"line"`, `"sunArc"` or `"disc"`. Omit the field for the
standard layout. The package validators reject explicit `null`, other types
and unrecognized names. Earlier app versions reject this field, so import
these packages with a build that supports minimal designs.

| Value | Design | Example folder in the starter kit |
| --- | --- | --- |
| `line` | Fine lines and a contrasting seconds readout | Built-in Minimal design |
| `sunArc` | A solar arc over a layered horizon, with Figtree digits | `examples/sun_arc` (Napív) |
| `disc` | A contrasting disc with a moving seconds dot and IBM Plex Mono digits | `examples/disc` (Korong) |

Napív and Korong use `solidBackground: true` and `outlinedReadouts: false`.
Both start with `framedQuarterTicks`, offer all eight standard face presets
and use app-bundled fonts. Their archives require no image or font files.

### Personal photograph example

`examples/community_skin/cody_walk` is the owner-approved **Cody — egy közös séta**
example in community collection 1.1.0. It uses one static `backgroundImage`, a
transparent native dial, Figtree and the existing eyelet hands. All eight dials
and the normal analog/digital settings remain available; digital-only is an
optional recommendation. No layout/schema extension or forced preference is
required. Standard cover cropping applies to each screen and widget.

The portable starter kit includes this template. Replace `assets/photo.png`,
choose a unique package id/name/author, adjust its colors and document your image
rights and provenance. The clock remains live; do not paint time or hands into
the photo. See the [collection guide](design/community-examples-20261118/english-patch.md) for standalone commands.

### Fixed scene atmosphere

The separate `examples/community_skin/cody_workshop` identity example is the
functional native reconstruction of the retained **Gondolatműhely** board. It
uses a transparent C/nameplate bezel, independent fountain-pen hands and two
paper/bookcloth backgrounds through existing fields. No schema or layout extension is required.

> Rejected visual experiment, currently inactive in all bundled skins. The
> contract below records the local prototype; separate atmosphere artwork is
> the owner's selected approach. Review/remove this unused experiment before
> preparing the final release change.

Set `effects.fixedScene` to keep one source image's geometry across solar-time
lighting changes. `profile` is required and accepts `woodland` or `city`.
The `atmosphere` object must contain dawn, noon (or day), dusk and night, all
referencing the **same packaged master image path**. If both noon and day are
present, both must reference that master too. Separate files with identical
pixels still count as different paths and are rejected. Missing stops do not
use gradient fallback while fixedScene is enabled. Omit fixedScene or set it
to null to retain ordinary atmosphere behavior.

```json
{
  "atmosphere": {
    "dawn": "assets/master.png",
    "noon": "assets/master.png",
    "dusk": "assets/master.png",
    "night": "assets/master.png"
  },
  "effects": {
    "fixedScene": {
      "profile": "city",
      "lights": [
        {"x": 0.25, "y": 0.4, "width": 0.02, "height": 0.03, "color": "#FFC08A"}
      ]
    }
  }
}
```

`lights` is optional and defaults to an empty list; a supplied value must be a
list of at most 256 rectangles. Each rectangle requires exactly x, y, width,
height and color. Coordinates describe the rectangle's **top-left corner in
the source image**, normalized to 0–1 before the renderer crops the image.
Width and height must be finite, greater than zero and at most 0.2; x + width
and y + height must each be at most 1. Colors here use exactly `#RRGGBB` with
six hexadecimal digits. Null lights, unknown keys and other profile names
are rejected.

For `city`, use a sunny daytime master with artificial lights switched off and
unlit glass reflecting cool daylight. The renderer derives a light alpha mask
from those source glass details and applies the configured warm lamp colour.
Anchor regions to actual panes, preserving neutral frames. Lamp power is zero
throughout solar hours 06:00–18:00, fades on through 19:30, and fades off during
05:00–06:00. This switching is independent of ambient-colour interpolation.

### Supported analog presets

Declare a unique nonempty subset and a default inside it:

| ID | Appearance |
| --- | --- |
| handsOnly | Hands |
| frameAndHands | Frame and hands |
| quarterTicks | Four marks and hands |
| allTicks | Sixty marks and hands |
| framedQuarterTicks | Frame, four marks and hands |
| framedAllTicks | Frame, sixty marks and hands |
| quarterNumbers | Frame, four numbers/marks and hands |
| allHours | Frame, twelve numbers, sixty marks and hands |
| branded | Full numbered dial and app name |

Presets control functional marks, never substitute another skin's artwork.
Avoid baking ticks/numbers into the bezel. Missing hand/mark components use
procedural shapes. All presets show time. Community analog widgets share the
app's ClockPainter; periodically refreshed widgets omit a frozen seconds hand.
Digital widgets retain declared frame/marks and typography. Transparency is
still an independent widget setting.

## Limits and recovery

| Resource | Limit |
| --- | --- |
| Input ZIP | 16 MiB |
| Expanded content / each file | 48 MiB / 16 MiB |
| Entries including directories | 128 |
| Each JSON / each README or LICENSE | 256 KiB / 128 KiB |
| Image dimension / pixels per image | 4096 per side / 16 Mi pixels |
| Combined image pixels per package | 32 Mi pixels |
| Installed packages | 24 |
| Installed archives / referenced image asset bytes | 128 MiB / 64 MiB |

ZIP metadata is preflighted, actual DEFLATE output bounded, and CRCs verified.
Schema/reference checks and static image decoding precede storage commit.
Immutable content-addressed blobs plus flush/rename of checksummed index
generations preserve the old working copy after interruption. Missing/damaged
packages are isolated and fall back without deleting preferences. Background
widget startup independently reloads the same store/fonts. Unchanged verified
hashes reuse validated objects in the current isolate; revisions change asset
and custom font identities.

## Required physical release gate

1. Hash and install the importer APK with adb install -r, retaining data.
   Compare **three concrete files** immediately before/after:
   FlutterSharedPreferences.xml, HomeWidgetPreferences.xml,
   InternalHomeWidgetPreferences.xml in app shared_prefs.
2. **After APK installation**, create a package with a fresh ID and new seed/art
   using the helper. Record ordering, commands, timestamps, APK/package hashes
   and artwork/config provenance. The skin must not be inside the APK.
3. Copy to Downloads. Import with the installed app's system-picker UI, inspect
   preview, choose and Apply. ADB preference injection does not count.
4. Check preview, main clock, Today, every declared dial and an already placed
   widget after refresh. Compare art, identity, fonts and supported choices.
5. Delete the original package, go offline, force-stop/reopen, restart the phone,
   and verify both app and background widget still use the imported copy.
6. Try bad ZIP, missing/corrupt image, same-ID replacement with changed art,
   then removal of the active skin: useful error or Helio fallback, retained
   locations/settings, and selectable bundled skins.

Keep personal coordinates, phone pictures and raw logs private under ignored
build/m4/device/. Publish only concise results/hashes. If the phone is absent,
this gate is **not performed**, while independent work continues.

## Recover an unavailable package

If an installed archive cannot be loaded, its entry remains listed under
**Unavailable packages**. A failed read can be temporary, so the app does not
silently erase its reference. Reimport the same community ID to restore it, or
choose **Remove** and confirm to release its installation slot. Other settings
and saved places are retained. These confirmations remain scrollable with large
text on small screens.
