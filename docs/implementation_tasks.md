# Implementation Tasks

## M4 community skins and Chrono Lampetia — code review

Runtime community packages, the shared clock/preview/Today/widget identity, companion responsive/map UI and approved Chrono Lampetia branding are implemented in PR14. See [release readiness](release-readiness.md) for platform acceptance criteria. The older task history below is not the current defect list.

## M2 readable atmosphere home (2026-10)

The [readable responsive clock milestone](readable_responsive_clock.md) implements the four atmosphere skins' readable metadata, responsive home layout, independent map/selector controls and shared skin preview. Its 34 new tests include text scaling, contrast and eight golden comparisons; the full suite has 140 tests. App-wide adaptive navigation, broader settings redesign and Android Doze scheduling remain separate. The older phase/backlog below records historical plans; it is not the current defect list.

## M1 reliability follow-up (2026-10)

The [reliable daily clock milestone](reliable_daily_clock.md) adds one committed
active location for the clock/map/widget; preserves manual and GPS state across
restart; rejects stale GPS responses; fixes DST clock representation and frozen
test time; unifies awaited Apply/Save behavior; and enables web-safe manual/map
entry and city search. The older phase/backlog entries below are historical;
app-wide responsive layouts and Android Doze scheduling remain
follow-up work.

This document outlines the detailed tasks for the Solar-Time application.

## Phase 1: Core Functionality (Completed)

### Task 1.1: Location Service ✓
- [x] Implement geolocation service to get user's current latitude and longitude.
- [x] Handle permissions for location access.
- [x] Error handling for location service unavailability.

### Task 1.2: Solar Time Calculation ✓
- [x] Research and implement algorithm for solar time calculation based on latitude, longitude, and date.
- [x] Calculate offset between solar time and local standard time.
- [x] Validate calculation accuracy for both solar time and offset.

### Task 1.3: User Interface - Display Solar Time ✓
- [x] Design a simple UI to display the calculated solar time and its offset from local time.
- [x] Ensure UI updates solar time automatically at appropriate intervals.
- [x] Implement a manual refresh mechanism for location and time.
- [x] Implement a "Simulation Mode" allowing users to input fixed date, time, and coordinates for solar time calculation.
    - [x] Basic toggle for Simulation Mode.
    - [x] UI for inputting simulation parameters (date, time, lat, lon).

## Phase 2: Additional Features (Completed)

### Task 2.1: Manual Location Input & Basic Saved Locations ✓
- [x] Define a `SavedLocation` data model (name, latitude, longitude) (with `toJson`/`fromJson`).
- [x] Add state in `_MyHomePageState` to hold a `List<SavedLocation>`.
- [x] Implement persistence for saved locations using `shared_preferences`.
- [x] Design and implement UI for:
    - [x] Inputting a city name (for geocoding).
    - [x] Inputting latitude and longitude directly.
    - [x] Displaying the list of saved locations (e.g., in a dropdown or scrollable list within the input UI).
    - [x] Selecting a location from the saved list to use for solar time calculation (populates fields in dialog).
    - [x] Saving a newly entered/geocoded location to the list.
- [x] Implement geocoding to convert city name to coordinates (platform-specific: Nominatim for Windows, `geocoding` package for Android/iOS/macOS).
    - [x] Adhere to Nominatim usage policy (User-Agent, rate limiting - 1 req/sec, caching, conditional use based on email config).
    - [x] Display OpenStreetMap attribution.
- [x] Integrate this new location input/selection flow into the main page, enhancing the "Simulation Mode" dialog.

### Task 2.2: Refactor App Modes for Clarity and Flexibility
- [x] **Redefine Core Modes:**
    - [x] Introduce "Location Source" concept: `Automatic (GPS)` vs. `Manual/Saved`.
    - [x] Introduce "Time Source" concept: `Real-time (Ticking)` vs. `Fixed Date/Time`.
- [x] **Update State Management:**
    - [x] Add state variable `_activeLocationSourceType` (e.g., enum: `gps`, `manual`).
    - [x] Add state variable `_manualLocationDetails` (nullable `SavedLocation` object for active manual/saved location).
    - [x] Rename `_isSimulationMode` to `_isFixedTimeMode` (boolean).
    - [x] Clarify usage of `_simulationLatitude`, `_simulationLongitude` (for manual location) and `_simulationDateTime` (for fixed time).
- [x] **Modify Main UI:**
    - [x] Replace "Simulation Mode" toggle with:
        - [x] A `DropdownButton` for location source: "Current Location (GPS)", saved locations, "Set Manual/Saved...".
        - [x] A `SwitchListTile` for "Use Fixed Date/Time".
    - [x] Display the currently active location name.
- [x] **Revamp Settings Dialog (previously `_showSimulationInputDialog`):**
    - [x] Rename to `_showManualSettingsDialog` or similar.
    - [x] Dialog allows setting a manual/saved location (updates `_manualLocationDetails`, sets source to `manual`).
    - [x] Dialog allows setting a fixed date/time (updates `_simulationDateTime`, sets `_isFixedTimeMode = true`).
    - [x] "Use these settings" button applies choices.
- [x] **Adapt Solar Time Calculation and Display:**
    - [x] Calculations use coordinates based on `_activeLocationSourceType` and `_manualLocationDetails` or `_currentLatitude`/`_currentLongitude`.
    - [x] Time display uses `_simulationDateTime` if `_isFixedTimeMode` is true, otherwise `_utcTime`.
    - [x] Time ticks if `_isFixedTimeMode` is false.
- [x] **Add Location Map:**    - [x] Display a static map showing the current location with a marker.
    - [x] Update map when location changes.
    - [x] Use OpenStreetMap with proper attribution.
    - [x] Disable user interaction for simplicity.
    - [x] Add interactive map to location settings dialog for browsing and selecting locations.
    - [x] Implement two-way binding between map position and lat/lon text fields.
- [x] **Update Documentation:** Reflect new modes in `testing_guide.md` and other relevant docs.

### Task 2.3: Enhanced Saved Locations Management ✓
- [x] UI for managing the list of favorite locations (e.g., editing names, deleting entries). This might be on a settings page or a dedicated management screen.

## Phase 3: Cross-Platform & Basic UI Polish (Partially Complete)

### Task 3.1: Platform-Specific Builds
- [x] Configure builds for target platforms (iOS, Android, Web, Desktop).
- [ ] Test on each platform.
    - [x] Windows
    - [x] Android
    - [ ] Web
    - [ ] iOS
    - [ ] macOS
    - [ ] Linux

### Task 3.2: UI/UX Enhancements ✓
- [x] Refine UI based on user feedback.
- [x] Implement themes (e.g., light/dark mode).
- [x] Implement a "ticking" solar clock display (visual updates per second).
- [x] Implement analog clock display for intuitive time visualization.

### Task 3.3: Settings ✓
- [x] Add a settings screen for preferences (e.g., time format, notification settings, solar time label display).
- [x] Convert settings modal dialog into separate dedicated settings pages:
  - [x] Location Settings Page - for managing location source, coordinates, and saved locations
  - [x] General Settings Page - for time settings, display preferences, and other general app settings

## Phase 4: Responsive UI Implementation (New Phase)

### Task 4.1: Create Responsive Layout System
- [ ] Implement `LayoutBuilder` and `MediaQuery` based responsive layouts
- [ ] Define screen size breakpoints for different device categories:
  - [ ] Small Phone (< 360dp)
  - [ ] Standard Phone (360-480dp)
  - [ ] Large Phone / Small Tablet (480-600dp)
  - [ ] Tablet (600-900dp)
  - [ ] Desktop (> 900dp)
- [ ] Create responsive wrapper widgets for common layout patterns

### Task 4.2: Implement Adaptive Navigation
- [ ] Implement bottom navigation bar for mobile devices
- [ ] Implement navigation rail for tablets and landscape phones
- [ ] Implement persistent side drawer/navigation for desktop
- [ ] Ensure smooth transitions between navigation modes on window resize

### Task 4.3: Optimize Content Layouts
- [ ] Refactor main dashboard for responsive grid layout
- [ ] Optimize settings screens for different form factors
- [ ] Adapt map view and controls for larger screens
- [ ] Ensure touch targets are appropriate for touch devices vs mouse input

## Phase 5: Advanced UI & Visual Effects (In Progress)

### Task 5.1: "WOW" UI Overhaul
- [x] Design glassmorphic UI architecture.
- [x] Implement time-aware dynamic gradients.
- [x] Create enhanced Analog Clock with glow and shadow effects.
- [x] Refactor `main.dart` to use new visual components.
- [x] Verify build and fix any runtime issues.
- [x] Enter / sweep polish for Helio-style overlay homes (further motion still open).`n- [ ] Broader animation polish beyond overlay homes.

## Phase 6: Accessibility & Internationalization

### Task 6.1: Accessibility Implementation
- [ ] Add semantic labels for screen readers:
  - [ ] Clock face descriptions
  - [ ] Location information spoken format
  - [ ] Navigation element labels
- [ ] Implement high contrast mode:
  - [ ] Higher contrast color schemes
  - [ ] Larger touch targets
  - [ ] Bold text option
- [ ] Add reduced motion option:
  - [ ] Turn off non-essential animations
  - [ ] Simplified clock display
- [ ] Implement keyboard navigation support
- [ ] Test with screen readers on all platforms

### Task 6.2: Internationalization
- [ ] Set up app for internationalization:
  - [ ] Extract all strings to localization files
  - [ ] Add support for RTL languages
  - [ ] Configure different date/time formats
- [ ] Add initial language support:
  - [ ] English
  - [ ] Spanish
  - [ ] Other major languages as needed
- [ ] Test with different locales and language settings

## Phase 7: Performance Optimization & Final Polish

### Task 7.1: Performance Enhancements
- [ ] Optimize widget tree:
  - [ ] Reduce unnecessary rebuilds
  - [ ] Use const constructors where possible
  - [ ] Implement proper key usage
- [ ] Implement efficient solar time calculations:
  - [ ] Cache results when possible
  - [ ] Minimize update frequency when not needed
- [ ] Optimize map rendering:
  - [ ] Implement tile caching
  - [ ] Load maps only when visible
  - [ ] Reduce map redraws

### Task 7.2: Final UI Polish
- [ ] Add subtle animations:
  - [ ] Smooth clock digit transitions
  - [ ] Elegant page transitions
  - [ ] Loading state animations
- [ ] Implement proper error handling UI:
  - [ ] User-friendly error messages
  - [ ] Graceful degradation for offline mode
  - [ ] Recovery mechanisms
- [ ] Final visual design review:
  - [ ] Consistent styling across all screens
  - [ ] Proper spacing and alignment
  - [ ] Color contrast for accessibility

## Phase 8: Visual Enhancements (Completed)

### Task 8.1: Realistic Textures ✓
- [x] Implement procedural wood texture for "Wooden Workshop" skin.
- [x] Implement procedural starry sky texture for "Starry Observatory" skin.
- [x] Update `ThemeService` to support background textures.
- [x] Update `AnalogClock` to support custom face textures.
- [x] Refactor main layout to support full-screen background textures.
- [x] Refine wooden texture: reduce grains to 20, add even spacing with jitter, increase bending for realism, disable knots (circular spots).

### Task 8.2: Image-based Backgrounds ✓
- [x] Add backgroundImage and clockFaceImage fields to skin JSON configurations.
- [x] Modify JsonSkinConfig and SkinConfiguration to parse and store image paths.
- [x] Update ThemeService with methods to retrieve image paths for skins.
- [x] Modify main.dart UI to display background images when specified in skin config.
- [x] Debug asset loading issues: switched from .webp to .jpg, corrected paths to 'assets/images/'.
- [x] Implement clock face image support: load images asynchronously and draw as background texture with procedural elements on top.
- [x] Update AnalogClock to StatefulWidget for async image loading.
- [x] Modify ClockPainter to draw clockFaceImage as face background when available.
- [x] Ensure procedural clock elements (ticks, numbers, hands) are visible on top of image backgrounds.

## Phase 9: Visual skin platform & Helio era (2026-09) ✓

Status: **feature freeze** on current skins — see `docs/visual_skins_freeze_and_backlog.md`.

### Task 9.1: Theme path cleanup ✓
- [x] Unify runtime theme path: JSON skins → `ThemeService` → `ThemeData` / `ClockTheme`.
- [x] Remove dead / duplicate settings UI (`SettingsPage`, leftover manual/saved-location dialogs in `main.dart`).
- [x] Drop competing hardcoded clock palettes / AnalogClock legacy color params.
- [x] Remove ThemeService `case 'cyberpunk'` (and related hardcoded gradient helpers); skins are JSON-generic.
- [x] Fix FontWeight mapping and analog clock size plumbing for overlay homes.

### Task 9.2: Solar math & GPS hardening ✓
- [x] Use fractional timezone hours (`timeZoneOffset.inMinutes / 60`) for LSTM (half-hour zones).
- [x] Second-precision `Duration` correction (EoT + longitude); latitude kept on API but unused (no fake term).
- [x] Unit tests for solar calculator (Budapest, +5:30 zone, western lon).
- [x] GPS: last-known fallback, clean permission / services-off errors; drop unused `permission_handler`.
- [x] Helio loading state: digital `——:——:——` while GPS loading.

### Task 9.3: Helio default skin ✓
- [x] `helio` JSON skin + Fraunces / Figtree fonts.
- [x] Full-bleed solar-time atmosphere (stops 0/5/12/18.5) with crossfade.
- [x] Transparent clock face, brass CustomPaint hands, overlay AppBar, single glass map.
- [x] Default skin = `helio` (no first-frame flash to minimal).

### Task 9.4: Extensible `components` + showcase skins ✓
- [x] Generic JSON `components` (bezel / hand / hub / tick / overlay images, `faceMask`, `handRotationOffsetDegrees`).
- [x] Nature Retreat: vine bezel, twig hands, forest atmosphere (`enabled: true`).
- [x] Metropolis: city night HUD, cyan accent, IBM Plex Mono (`enabled: true`).
- [x] Cyberpunk: magenta+cyan denser HUD, Plex Mono, night-heavy atmosphere (`enabled: true`); no scanline/glitch.
- [x] Straighten image-hand PNGs to 12 o'clock so analog tips match digital seconds.
- [x] Ship set: Helio (default), Nature, Metropolis, Cyberpunk + classic/minimal builtins.
- [x] Parked: `wooden_workshop`, `starry_observatory` (`enabled: false`).

### Task 9.5: Docs ✓
- [x] `docs/visual_skins_freeze_and_backlog.md` — freeze status, settings bugs, later skins.
- [x] Pointer from `docs/skin_system_guide.md`.

## Phase 4 note (still open)

Responsive layout / adaptive navigation (Tasks 4.1–4.3) remain largely **not done**. Branch name `feature/responsive-phone-layouts` predates this; phone overlay home uses `MediaQuery` sizing but not a full breakpoint system.

## Backlog / Future (updated 2026-09-02)

Immediate (settings — do not block skin freeze merge):
- Apply button at top of settings does nothing (only bottom Save works).
- Location Source Selector vs Map visibility coupling.
- Tiny unreadable meta text (local time / GPS).
- Skin Preview should show live atmosphere + components, not a rough mock.
- Map hidden → FABs / location controls should reflow or hide.

Skins / platform:
- Re-do Wooden Workshop & Starry Observatory on `components` + `atmosphere` (not hex-only).
- Fill missing TOD stills where only aliases exist.
- Community skin platform later: ambient audio / tick sounds (defaults stay quiet).
- Sunrise/sunset, widgets, store listing (`com.example` / signing), web `dart:io` gate.

Older backlog (unchanged intent):
- Offline map tiles, educational content, desktop polish, cloud sync for saved locations.

- Android home-screen widget MVP (see `docs/visual_skins_freeze_and_backlog.md`): optional atmosphere + bezel PNG, simplified colored hands, background-off mode, cached location.

## Alpha release preparation — 2026-10-29

- [x] Explicit owner-signed public Android identity `eu.vargajoe.lampetia`;
  legacy debug identity/data preserved, no release debug-signer fallback.
- [x] Clean committed-source release builds and binary-only allowlist packaging,
  exact version/hash/size/provenance, dependency/font/art evidence and notices.
- [x] Static EN/HU presentation builder with verified-download publication gate.
- [ ] M4 full physical widget/offline/reboot/provenance/removal acceptance and
  the previously required standalone Python-free skin creator.
- [ ] Clean-profile/native platform qualification, offline signer backup,
  final anonymous download readback and owner publication approval.

Canonical detail: [release readiness](release-readiness.md),
[pipeline](release-pipeline.md), [licence audit](release-license-audit.md),
[website](website.md). This checklist does not close the product/device gates.
