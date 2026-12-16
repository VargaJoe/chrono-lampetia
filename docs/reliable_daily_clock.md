# Reliable daily clock (M1)

M1 unifies the app's location and clock state, fixes daylight-saving transitions,
freezes fixed-time mode, and makes settings and web location entry reliable.

## Location and storage

`ClockController` owns the selected source, separate manual/GPS locations, GPS
capture time, saved places and fixed-time settings. All clock ticks and map
coordinates use the committed active location. A delayed GPS response cannot
replace a newer manual choice, and an older OS fix cannot replace a newer
application GPS cache.

The controller serializes writes to one `clockSession.v1` preference document.
It commits in-memory state after persistence succeeds. Existing `savedLocations`
and `widgetLastLatitude` / `widgetLastLongitude` preferences remain available for
migration; loading them never replaces a real location with a default coordinate.
Malformed individual saved entries are skipped without losing valid entries.
The last manual draft is retained when switching to GPS.

Without a fresh GPS fix the app can use its previously accepted GPS location,
with a visible cached-location notice. With no usable location, it displays
placeholders and offers manual entry. This is a location-cache fallback; it does
not imply that map tiles or city search work offline.

Display preferences are saved together in `displaySettings.v1`, with fallback to
the existing individual theme/skin/display keys. Both Apply and Save Settings
await the time and display writes. Errors keep the settings route open so the
user can retry. General settings edits and duplicate submissions are blocked
while saving.

Android widget renders read the same committed location and selected skin. The
widget keeps live time even when the app's test clock is frozen. This milestone
does not change Android scheduling: the existing bitmap widget cannot promise
one-minute freshness in every Doze state; physical-device refresh testing remains
a separate follow-up.

## Solar clock representation

`SolarTimeCalculator.calculateSolarTime` returns a UTC-marked `DateTime` whose
calendar fields represent the solar clock. It is a display value, not a second
astronomical instant. Format its fields directly; do not call `toLocal()` on it.
`calculateOffset` compares solar and civil calendar fields, rather than their
underlying timestamps. Calculating from the input UTC instant avoids adding a
local `Duration` across a daylight-saving boundary.

The existing equation-of-time approximation and whole-second correction are
retained. A seconds display is not a claim of one-second astronomical accuracy.
Fixed-time mode preserves the calculated seconds; it stops both the analog
ticker and the shared digital value instead of rounding the result to a minute.
Hiding the analog clock does not stop the digital clock's updates.

## Web and city search

Manual coordinates, saved locations and map selection work without `dart:io`
platform checks. Nonfinite values and coordinates outside latitude ±90 / longitude
±180 are rejected before saving. Saved places have stable keys, so different
coordinates can share a display name.

Android/iOS use their native geocoding provider. Web and desktop use a shared
`NominatimGeocoder`: explicit city searches only, a bounded session cache,
serialized requests at least one second apart, and a ten-second HTTP timeout.
Browsers send their normal Referer; native clients identify Solar Time through
User-Agent. Search errors leave coordinate/map entry available.

Follow the [Nominatim usage policy](https://operations.osmfoundation.org/policies/nominatim/).
The per-app queue does not enforce aggregate limits across many web users. A
larger deployment must choose a suitable endpoint. The endpoint can be supplied
with `--dart-define=NOMINATIM_SEARCH_ENDPOINT=https://your-provider.example/search`;
the provider must implement the Nominatim search response contract. Desktop
identification can include `--dart-define=NOMINATIM_EMAIL=contact@example.com`.

## Automated checks

Run from the repository root using the installed Flutter SDK:

```powershell
flutter test --no-pub --reporter expanded
flutter analyze --no-pub lib test
flutter build web --no-pub --release
flutter build windows --no-pub --debug
flutter build apk --no-pub --debug
```

The analyzer still reports existing theme/clock-style warnings and older lint
and deprecation findings. Its default nonzero exit is not a compilation failure;
review the actual diagnostics. Do not include local `_qa*` or `tmp_qa` artifacts
when assessing production diagnostics or preparing a commit.

Regression coverage includes DST/year boundaries and fractional zones; location
migration/restart; GPS freshness and delayed responses; concurrent writes and
failed-write retries; fixed analog/digital clocks; shared Apply/Save behavior;
manual-location CRUD, duplicate names and validation; and HTTP search contracts,
caching and request throttling.

### M1 validation results (2026-10-23)

- All 106 unit/widget tests passed.
- Web release and Windows debug builds passed.
- Android app APK build passed from the `android/` directory with
  `.\gradlew.bat :app:assembleDebug --offline --console plain`. The broader root
  `assembleDebug` task could not
  package a geocoding plugin's lint annotations because AGP lint artifacts were
  unavailable in the offline cache; the application target completed normally.
- `flutter analyze --no-pub lib test` reported no errors, two existing warnings
  and 116 lint/deprecation infos. The analyzer gate remains nonzero for that debt.
- Live web checks covered a real city search/map response, invalid coordinate
  rejection, manual save and reload, both settings buttons, fixed digital time
  while analog is hidden, restored fixed analog/digital display, and return to
  advancing live time.
- Windows UI launch approval timed out, so only its build is verified. Physical
  GPS/permission, Android launcher/Doze and iOS/macOS/Linux runtime checks remain
  unrun.

## Manual acceptance checklist

Use branch `feature/daily-clock-reliability`. Build the desired target from the
reviewed commit. Test in a separate browser origin/profile when using disposable
sample locations.

1. Start without a location: placeholders appear; choose manual entry. Search a
   public city, select a map point, enter coordinates, and reject `NaN`, infinity
   and out-of-range input without losing the form.
2. Save and activate a place. Rename/delete saved entries, including two with the
   same name. A manual place does not need to be in the favorites list to remain
   active. Reload/restart and verify source and coordinates are restored.
3. Accept a GPS fix on a device with location access, then watch the app for at
   least two minutes. The time must keep using those coordinates. Disable GPS or
   lose a fix: keep the last accepted position and show the cached notice.
4. Switch from manual A to GPS B and back to manual: A remains the draft. A late
   GPS response must not replace a more recent manual selection.
5. Change display preferences and fixed time with Apply, then with Save Settings.
   Reload/restart after each. Fixed mode must freeze both clocks, including when
   analog is hidden. Return to live mode and verify both advance together.
6. Check Budapest spring/fall DST and a western longitude in fixed mode. Compare
   the displayed civil/solar difference with the calculator regression cases.

Physical GPS/permission and Android launcher/Doze behavior require a real-device
smoke; widget bitmap tests or a successful build do not substitute for it.
