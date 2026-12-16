# Readable, responsive clock (M2)

M2 covers the Helio, Nature Retreat, Metropolis and Cyberpunk atmosphere homes. It builds on M1 (PR #11, `08d76d6`), merged into `develop` on 2026-10-24. PR #12 now targets `develop` and remains open and unmerged; M2 has not been released or deployed.

## Mobile home contract

`ClockHomeView` is shared by the live home and isolated preview. `main.dart` supplies the committed `ClockController` location, calendar fields, running state and analog/digital notifier. The UTC-marked solar representation is formatted directly, without `toLocal()`.

- **Scenery is the default.** Skin-coloured text uses a contrasting contour. Optional **Readability panels** retain opaque information surfaces with a minimum 4.5:1 foreground contrast. The image-backed scenic mode uses contours over varying pixels, rather than claiming constant pixel contrast.
- **Settings floats in the top-right corner.** It takes no AppBar row and does not shorten the background. Clock/readout gutters keep the control clear of information, including large metadata-only layouts.
- **Pin clock defaults on.** The visible analog clock stays outside the information scroll. If analog is hidden or unavailable, the enabled digital clock is pinned instead. Turning this off allows the clock to scroll with the information.
- **Pin map defaults off.** Turning it on keeps the visible map and its location selector together at the bottom of the safe viewport. Upper content scrolls behind them with trailing clearance so every field remains reachable. With pinning off, the common block scrolls normally and bottom-aligns when content is short. Map height adapts to the available space.
- Clock and map pins are independent persisted preferences. Their missing-field defaults are on/off respectively. Large text and short landscape views get separate clock/information lanes; smaller analog sizing and a compact digital style preserve room to scroll. Text scaling is respected. A visible scrollbar identifies overflow between the pinned regions.
- **Location and refresh buttons belong to the visible map.** Hiding the map removes both buttons. Their targets remain 48×48. The selector is independent: its **Manage locations…** item opens location settings even when the map buttons are hidden. Refresh is disabled while loading.
- The location field shows one **Choose location** label and the selected value. The former location-title/source headings are gone. Its popup uses a dark skin-tinted surface, contrasting text, a selected-item mark and an explicit management action, without a white options strip.
- The backdrop fills the safe viewport. Hidden maps are not mounted; live maps retain attribution. Fixed mode freezes the clock while information scrolls.
- **Traditional ticking defaults on** (`smoothSecondHand: false`). Smooth movement is an explicit saved alternative. Existing explicit values remain loadable.

Classic/Minimal retain their legacy home layout, while their dial choices use the same functional contract. The pin controls are offered for the atmosphere home renderer. All skins and application dialogs use **English**. There is no language selector/localization feature in this milestone; user-supplied location names are preserved. The earlier Hungarian home/preview labels were hardcoded UI text, and skin descriptions also contained mixed-language text; both were corrected.

## Functional dial presets

Skin JSON declares `availableClockFaces` and `defaultClockFace`. Settings and rendering both resolve a requested choice against that list. IDs use enum `.name`; `.label` is English display text. A skin may declare a subset: unsupported choices are not offered, and saved unsupported choices fall back to the supported default or first valid choice.

Every offered preset has functioning hands and a hub:

| ID | Frame | Marks | Numbers |
|---|---|---|---|
| `handsOnly` | none | none | none |
| `frameAndHands` | yes | none | none |
| `quarterTicks` | none | four quarter marks | none |
| `allTicks` | none | sixty graduated marks | none |
| `framedQuarterTicks` | yes | four quarter marks | none |
| `framedAllTicks` | yes | sixty graduated marks | none |
| `quarterNumbers` | yes | four quarter marks | 12, 3, 6, 9 |
| `allHours` | yes | sixty graduated marks | twelve hours |

Quarter marks are longest, intervening hour marks medium, and minute marks smaller. Procedural marks and numbers have contrasting edges. Standard, instrument and image-backed painters follow the same contract without changing hand geometry/art-angle offsets. Classic additionally declares `branded`.

The skin's bezel, face and overlay are stable artwork in every framed preset, including frame-and-hands. Changing tick density never substitutes a generic circle for the original neon, metal or vine frame. Decorative lines already present in the artwork remain part of that frame; the separate functional mark layer adds zero, four or sixty graduated ticks. `components.markingsRadius` places that layer inside the art, with the numbers farther inward: Cyberpunk uses 0.59, Nature/Metropolis 0.78. Missing/invalid values retain the renderer's image/instrument defaults. The former `bezelTickCount` replacement heuristic was removed. Unframed presets suppress bezel, overlay and face artwork. Cyberpunk defaults to `framedAllTicks`; the other atmosphere skins default to `framedQuarterTicks`.

Legacy names load case/space/underscore/hyphen insensitively. Removed decorative-only IDs migrate as `empty` → `handsOnly`, `frameOnly` → `frameAndHands`, and `quarterHours` → `quarterNumbers`. The analog visibility switch is the way to hide the analog clock.

## Preview and validation

Preview receives the settings form's skin, brightness and display choices. Its local skin/light-dark/time/panel/face choices use the same renderer with a labelled fixed Budapest sample and no persistence callback. Returning does not apply preview changes. The four sample times are midnight, dawn (06:00), noon and dusk (18:30).

See [visual fixtures](images/m2/README.md) for representative layouts.

## Repeatable checks

```powershell
git switch feature/readable-responsive-clock
flutter test --no-pub --reporter expanded
flutter analyze --no-pub lib test tool
flutter build web --release --no-pub
flutter build windows --debug --no-pub
Push-Location android
.\gradlew.bat :app:assembleDebug --offline --console plain
Pop-Location
```

The analyzer's nonzero exit reflects the existing warning/info baseline. Review intentional golden changes in the same Windows/Flutter/font environment:

```powershell
flutter test --no-pub --update-goldens test/features/clock/presentation/responsive_home_test.dart test/features/clock/presentation/pinned_home_test.dart
flutter test --no-pub tool/capture_m2_evidence_test.dart
flutter test --no-pub tool/export_dial_gallery_test.dart --dart-define=EXPORT_DIAL_GALLERY=true
```

The full-home exporter writes five `after_*.png` fixtures; M1 before sources are documented in the evidence README. The dial exporter writes `build/dial-gallery/{light,dark}.png`; reviewed copies are kept in the documentation.

## Manual smoke

1. Use a separate local browser origin to avoid an older service worker. Set a manual sample location, Apply/reload and confirm live time advances.
2. With **Pin clock** on, scroll information and confirm the analog stays put. Hide analog and repeat with the digital clock. Turn pinning off and confirm the clock scrolls.
3. Turn **Pin map** on and confirm the selector stays with the map at the bottom while information scrolls behind it. Reach the last field. Turn pinning off: long content carries the common block offscreen, short content keeps it bottom-aligned. Hide the map: both map buttons disappear, but Choose location → Manage locations… remains usable. Compare off/on pins at 320×568 and 568×320 with large text. See [M4 validation](m4_validation.md) for the current suite and visual review.
4. Compare panel/scenic mode and smooth/ticking. Apply/reload each setting. With only local time or a long notice enabled, verify the top-right Settings does not cover the text.
5. Compare hands-only, framed hands, four/all ticks, their framed forms and four/all numbers, especially Cyberpunk. Every style must still show the time, with a real visual difference in marks.
6. Preview skin/time/theme/face changes and return without applying. Confirm the original clock/settings remain, and all app-owned labels/dialogs remain English in each skin.
