# Solar Time — former master mark A (superseded)

The current Chrono Lampetia mark uses a C-orbit and an L-clock. This folder is a historical source, not the active app icon. See `docs/brand_identity.md` and `assets/brand/chrono_lampetia/`.

Design: solar-disk + offset tick. Helio műszer, brass. Nem skin.

## Szín
- Brass FG: `#8A6A38`
- Adaptive / icon BG: `#121212`
- Monochrome FG: fehér sziluett (rendszer festi)

## Geometria (A)
1. Körbezel (stroke)
2. Középső tömör napkorong
3. Rövid eltolt tick ~1:30 (true-solar offset hint)

## Safe zone (Android adaptive)
- Mark a canvas **középső ~66%**-ában (`pad_frac ≈ 0.18`)
- FG: `adaptive_foreground.png` — átlátszó + brass
- BG: `adaptive_background.png` — solid `#121212`
- Preview: `adaptive_preview_512.png`
- Monochrome: `monochrome.png` (Android 13+)

Masking / legacy launcher: a squircle round a `full_1024` / `512` fájlokon van; adaptive rétegeken **nincs** maszk (az OS vág).

## Pathok (`/workspace/brand/A/`)

| Fájl | Szerep |
|------|--------|
| `full_1024.png` | Master / promo referencia |
| `512.png` | Store / nagy ikon |
| `192.png` | Web / PWA tipikus |
| `48.png` | Launcher mdpi-ish / UI |
| `16.png` | Tiny check |
| `favicon_48.png` / `_32` / `_16` | Web favicon (szögletes) |
| `favicon.ico` | Multi-size ICO (16/32/48) |
| `adaptive_foreground.png` | Android adaptive FG 1024 |
| `adaptive_background.png` | Android adaptive BG 1024 |
| `monochrome.png` | Android monochrome layer |
| `adaptive_preview_512.png` | FG+BG összerakva |

## Flutter / Android tipp Juliának
- Adaptive: `android/app/src/main/res/` — foreground + background drawable / mipmap; ne skin-színt használj BG-nek.
- Web: `favicon.ico` + PNG 32/48.
- Ne cseréld Nature/Cyber színekre — ez a **brand lock**.

## Forrás
Vektor-újragenerált master (PIL), nem AI textúra. Irány: Iris A koncepció.
