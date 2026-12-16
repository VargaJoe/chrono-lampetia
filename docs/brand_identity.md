# Chrono Lampetia

The identity uses two complementary marks.

- The **simple emblem** is the app icon: C as an orbital ring, a planet in its opening, and two clock hands forming L inside the solar disk.
- The **illustrated wordmark** is for larger surfaces, including the in-app introduction. The clock emblem is the actual initial C of CHRONO; LAMPETIA sits below.
- Graphite `#121212`, brass, champagne and warm ivory define the identity. Community skins retain their own styles; maps and status messages retain readable neutral colors.
- `assets/brand/A/` is historical. Its previous lock is superseded by this decision.

## Sources and platform exports

Approved artwork masters are `assets/brand/chrono_lampetia/icon.png` and `wordmark.png`. The built-in image generator extracted the two treatments from the approved concept pair. Transparent attempts had visible edge artifacts and were discarded; the accepted exports use an opaque graphite field. The final production prompts are in `docs/branding/`. No third-party reference picture is bundled with the app.

The simple master is used for Android legacy/round/adaptive/themed icons, Windows ICO, web favicon/PWA icons, and the iOS/macOS icon catalogs. Adaptive and maskable exports include extra safe-area padding. The themed Android silhouette keeps the negative L-hand shape. The illustrated wordmark is bundled only for the introduction.

Regenerate resource encodings with development tooling:

```powershell
python -m pip install Pillow
python tool/export_brand_icons.py
```

This script only resizes, pads and applies platform masks to the approved master. It is not the user-facing skin creator; the published creator still requires a standalone platform executable without a separate Python installation. A size/mask contact sheet is written to ignored `build/branding/20261028/platform-icon-review.png`.

The internal Dart package, application IDs, native widget classes, preferences, installed-skin IDs, current `.solar-skin` format and Windows executable basename remain compatible with the existing app. Public labels, window titles and product metadata use Chrono Lampetia. Android update installs retain the existing identity; this is not a second app.

## Introduction copy

**Lampetia’s watch**

*A solar timepiece, shaped by the Sun.*

> Beyond the realm of borrowed hours, a golden orbit keeps watch. Follow the Sun across the sky, mark the turning of the day, and give your timepiece a face of your own.

This short fictional introduction leads into the real solar clock, Today events and community skins. It is flavor text, not a claim that this timepiece appears in ancient mythology. The existing seven sections about solar time, longitude, the equation of time, time zones/DST, sunrise/noon/sunset, polar regions and approximation limits remain scrollable below it.

## Manual smoke

1. Update the existing app; confirm the launcher name **Chrono Lampetia** and C-orbit/L-clock icon.
2. Check that the selected community skin, saved locations and widget selections survive.
3. Open Settings → **About Chrono Lampetia**, then the Today link; inspect the illustrated wordmark and introduction.
4. Try a narrow portrait screen, landscape and 200% text. Scroll through every educational section.
5. On Android, inspect a round launcher mask and themed icons; the planet and L should remain visible.

Windows, web and Android are built on the development host. Apple/Linux sources and icon catalogs are updated, but their native builds/device appearance require those platforms; do not infer acceptance from generated assets alone.
