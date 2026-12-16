# M2 visual evidence

The `before_*.png` and matching `after_*.png` pairs use the same full home-page fixture:

- Flutter widget renderer on Windows, device pixel ratio 1; 390×844 portrait or 640×360 landscape.
- Light mode; fixed Budapest civil time 2026-10-23 00:00:00, coordinates 47.4979 / 19.0402. Calculated solar time is 23:32:07.
- Real bundled Fraunces, Figtree, IBM Plex Mono, Material Icons, atmosphere and analog component assets.
- Map hidden to avoid external tiles and keep the captures deterministic. M1 also hides its selector with the map; M2 keeps the independent selector and hides both map actions.
- Debug banner hidden. Images capture the visible viewport without scrolling.

Before sources were snapshotted from M1 commit `08d76d65ef418275c505c4c3533f61f871642832` before implementation began. The ignored capture source lives under `.dart_tool/m2_baseline_capture_test.dart`; it imports the isolated `.dart_tool/m2_baseline/lib/` snapshot rather than modified sources. After captures import the corrected live application, use its default scenic contour mode, and retain the exact same fixture.

Regression baselines live in `test/goldens/m2/`. Their eighteen representative cases cover pinned-map layouts plus scenic mode (`atmosphere_*.png`) and optional opaque panels. Each of the two panel modes has eight representative cases that use `ClockHomeView` directly with static sample values: one light and one dark case per skin, collectively covering midnight, dawn, noon and dusk. These are deliberately separate from the like-for-like before/after evidence. `test/helpers/m2_test_harness.dart` waits until every declared bezel/hand/face image reaches the actual painter before pixels are accepted. Pixel comparisons are exact; regenerate with the same Flutter SDK on Windows and visually review changes.

## Before / after

| Fixture | M1 before | M2 after |
|---|---|---|
| Helio, 390×844 | [Before](before_helio_light_night_390x844.png) | [After](after_helio_light_night_390x844.png) |
| Nature, 390×844 | [Before](before_nature_retreat_light_night_390x844.png) | [After](after_nature_retreat_light_night_390x844.png) |
| Metropolis, 390×844 | [Before](before_metropolis_light_night_390x844.png) | [After](after_metropolis_light_night_390x844.png) |
| Cyberpunk, 390×844 | [Before](before_cyberpunk_light_night_390x844.png) | [After](after_cyberpunk_light_night_390x844.png) |
| Helio, 640×360 | [Before](before_helio_light_night_640x360.png) | [After](after_helio_light_night_640x360.png) |

The tracked opt-in exporter is `tool/capture_m2_evidence_test.dart`. It reproduces the after fixture; see [commands and M1 reproduction](../../readable_responsive_clock.md#repeatable-checks). The test host used Flutter 3.32.1 / Dart 3.8.1 with Europe/Budapest local time.

## Original panel-mode release-build browser captures (a2dc0c4)

- [Cyberpunk dark/night, 1280×800](live_cyberpunk_dark_night_1280x800.png)
- [Nature light/dawn, 568×320](live_nature_light_dawn_568x320.png)
- [Metropolis light/dusk, 320×568](live_metropolis_light_dusk_320x568.png)

These original three captures use the actual local release build and live map tiles, through the preview's shared renderer. They are runtime evidence, separate from deterministic golden comparisons.

## Scenic release-build capture

- [Metropolis light/dusk, all twelve numbers, 390×844](corrected_metropolis_light_dusk_all_hours_390x844.jpg)

The corrected release app uses contours over uninterrupted scenery. The analog hour numbers also have a fine contour. These use the labelled Budapest preview, without personal device data.

## Mobile review correction

The current full-home `after_*.png` fixtures and 18 goldens reflect the English-only, floating-Settings, pinned-clock layout. The new `pinned_*.png` goldens cover a bottom-pinned map with analog portrait and 200%-text digital landscape. The selector has one full-sized caption; map actions are absent when the map is hidden.

- [All eight dial presets, light](dials_light.png)
- [All eight dial presets, dark](dials_dark.png)

The galleries use the real decoded production artwork and common painter, with four skin rows and eight functional style columns. They are exported opt-in by `tool/export_dial_gallery_test.dart`. Every framed column retains the same skin artwork. `markingsRadius` places the independent functional ticks and numbers inside that frame.

Current release-browser captures, from a fresh loopback origin with a public Budapest sample and live map tiles:

- [Cyberpunk analog, both pins on, after information scroll, 320×568](mobile_cyberpunk_pinned_320x568.jpg)
- [Cyberpunk digital fallback, both pins on, after information scroll, 568×320](mobile_cyberpunk_digital_pinned_568x320.jpg)

The browser smoke also verified hidden-map actions, the selector's management route, dark popup options, pin persistence after reload, and the scrollable alternative. These are browser viewport checks, not physical Android or launcher/widget validation.

## Skin identity correction (2026-10-25)

Mobile review caught a visual regression: sparse Cyberpunk presets replaced the original HUD bezel with a plain circle. The corrected common renderer keeps the original artwork for every framed preset and changes only the interior functional marks/numbers. The updated galleries/goldens use this rule; the two mobile pin captures above remain evidence of the earlier `cb61ab6` application tree.

Fresh release-browser captures use the same fixed Budapest night preview, brightness, size and skin, changing only the framed tick preset:

- [Cyberpunk, quarter ticks, 390×844](skin_identity_cyberpunk_quarter_390x844.jpg)
- [Cyberpunk, all sixty ticks, 390×844](skin_identity_cyberpunk_all_390x844.jpg)

Raster regressions separately verify bit-identical visible bezel pixels for all five framed choices in light/dark Nature, Metropolis and Cyberpunk. The comparison includes opaque production artwork and a bezel-removal check; tick deltas are confined to the inner mark layer.

Run:

```powershell
flutter test --no-pub test/features/clock/presentation/responsive_home_test.dart test/features/clock/presentation/pinned_home_test.dart test/features/settings/skin_preview_test.dart
flutter test --no-pub tool/export_dial_gallery_test.dart --dart-define=EXPORT_DIAL_GALLERY=true
```

Goldens check both panel modes and the pin/visibility combinations with bundled fonts and decoded artwork. Offline map fixtures make their pixels deterministic; live tile connectivity and interaction require the separate browser smoke.
