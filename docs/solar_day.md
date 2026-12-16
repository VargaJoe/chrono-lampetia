# Solar Day / Today (M3)

The live clock's Today action opens an offline daily view using the same
committed location and running/fixed civil time. It shows sunrise, upper solar
transit, sunset, daylight within the device civil day, both clocks, a daylight
timeline and a short explanation of longitude, equation of time and civil offset.

All event times are real UTC instants converted to the **device** time zone,
including for remote locations; the app does not infer the remote place's IANA
zone. Each event shows its own offset. Consecutive local calendar midnights
define the UTC calculation window, preserving 23/25-hour and fractional DST
days. Missing/polar events are explicit; repeated events are all listed.

`SolarDayCalculator` uses offline NOAA/Meeus solar-position coefficients with
numerical horizon crossings at −0.833° and upper meridian transits. It includes
altitude extrema between samples to retain short polar-transition days. Actual
daylight intervals are clipped to the civil window and summed. The existing
apparent-solar-clock calculator remains unchanged: its UTC-marked value is a
clock representation, not an event instant to timezone-convert.

Sources: [NOAA calculation details](https://gml.noaa.gov/grad/solcalc/calcdetails.html),
[NOAA coefficients](https://gml.noaa.gov/grad/solcalc/main.js),
[USNO reference API](https://aa.usno.navy.mil/data/api).
The NOAA website is no longer actively maintained; the app makes no runtime
request to it. Tests store independent USNO minute-rounded rise/transit/set
fixtures for eight reference days, with a two-minute comparison tolerance.
Numerical precision is not a promise of observed horizon accuracy: terrain,
observer height and actual weather/refraction are not modeled.

The view caches event calculations by coordinates and UTC day bounds. Per-second
clock updates only move/read the current position. Location/date changes
recalculate; returning leaves session/preferences unchanged. The existing skin,
scenic/panel preference and English UI are retained. Seasonal scenery changes,
notifications, timezone lookup and widget scheduling are outside M3.

## Verification

```powershell
flutter test --no-pub test/features/solar_day
flutter test --no-pub --reporter expanded
flutter analyze --no-pub lib test tool
flutter build web --release --no-pub
flutter build windows --debug --no-pub
Push-Location android
.\gradlew.bat :app:assembleDebug --offline --console plain
Pop-Location
```

Manual: open Today with a manual sample location; compare device/solar clocks
and events; return without losing selection. Test fixed summer/winter dates,
polar coordinates, date-line/remote positions and the DST day 2026-10-25. Scroll
at 320×568 / 568×320 and 200% text. Reference tests cover 23/25-hour windows,
fractional shifts, year rollover, repeated events and short polar-transition
days. UI tests cover navigation/state, missing/polar states, calculation caching,
fractional-day notice and every skin on small screens with enlarged text.

The integrated suite passed 222 tests, retaining the 18 existing exact goldens;
the final Today slice passed its 27-test recheck after visual refinements. Web
release, Windows debug and targeted offline Android builds passed. Analyzer
retains the existing baseline (no errors, one warning and 94 infos). Real
release-browser and native Windows checks exercised Today on the actual
25-hour 2026-10-25 device day. Native data stayed private; public captures use
only the labelled Budapest sample. No Android device was USB-connected for
this milestone, so its APK has not been physically installed/tested yet.

Public release-browser capture (390×844, Budapest sample, 2026-10-25):

![Today with the 25-hour device-day notice](images/m3/today_budapest_390x844.jpg)

## Following milestones

M4 is the required [external community-skin package proof](community_skin_packages.md).
M5 is platform/widget qualification and release, after that proof. Bundled JSON
skins do not already satisfy the package-import requirement.
