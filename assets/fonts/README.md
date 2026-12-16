# ChronoNeon

ChronoNeon Regular is an original project-owned TYPE B display face for Chrono
Lampetia. Its glyphs are built from the native geometric centerlines and polygons
in [the builder](../../tool/build_chrono_neon_font.py). No existing font outlines,
external game font, traced raster glyphs, or proprietary font data are used.
The approved Cyberpunk concept supplies the visual direction: chamfered forms
separated by horizontal slat gaps. The actual font is a vector TTF.

Digits have a constant 680-unit advance in a 1000-unit em. Capitals use the same
module, lowercase maps to the designed capitals, and narrow punctuation uses its
own advance. The font covers digits, A–Z/a–z, colon, plus, hyphen, Unicode minus,
dot, space and the loading em dash. Slats are 40 units thick with 14-unit gaps;
at 30 px the bands are 1.2 px thick. The renderer supplies palette-based color
and a small local glow; the font itself contains monochrome outlines only.

Use Figtree for metadata and `displayFontFamily: ChronoNeon` with
`effects.neonDisplay: true` for clock digits and the SOLAR TIME title. At small
launcher sizes the same source font is loaded inside the widget render isolate.
Opaque app readability panels keep contrast-checked solid ink.

Rebuild and verify from the project root (PowerShell):

```powershell
python -m venv build/skin-review/font-authoring-venv
build/skin-review/font-authoring-venv/Scripts/python.exe -m pip --isolated install --keyring-provider disabled -r tool/chrono_neon_font_requirements.txt
build/skin-review/font-authoring-venv/Scripts/python.exe tool/build_chrono_neon_font.py
build/skin-review/font-authoring-venv/Scripts/python.exe -m unittest tool/test_chrono_neon_font.py
flutter test test/features/clock/presentation/neon_display_test.dart test/platform/home_widget/neon_display_render_test.dart
```

The pinned tooling is for authoring only and is not a runtime dependency.
The binary is deterministic, including timestamps. ChronoNeon is distributed
under the [SIL Open Font License 1.1](licenses/ChronoNeon-OFL.txt), with no
Reserved Font Names. License, embedded metadata, and binary hash are recorded in
[the bundled font manifest](licenses/manifest.json).
