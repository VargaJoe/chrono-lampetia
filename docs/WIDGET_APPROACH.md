# Android home-screen widget MVP — approach

## Choice

**`home_widget` 0.9.2 + classic `AppWidgetProvider` / RemoteViews + Dart Canvas bitmaps.**

Glance/Compose was skipped: this look needs atmosphere stills, optional bezel PNGs, and
stroke hands that already live in Flutter's skin/theme stack. Rendering one PNG per
size in Dart (then binding it to an `ImageView`) is the smallest path that matches
Iris's stack without reimplementing skins in Kotlin.

## Sizes

| Widget | Cells | Provider info | Content PNG (logical) |
|--------|-------|---------------|------------------------|
| Analog | 2x2 | `solar_time_widget_2x2_info.xml` (~110dp min) | 140x140 bezel + hands |
| Digital | 2x2 | `solar_time_widget_2x2_digital_info.xml` | 140x140 bezel + digital in inset (no hands) |
| Wide | 4x2 | `solar_time_widget_4x2_info.xml` (~250x110dp min) | 320x140 (clock ~40% left; `HH:mm` + `SOLAR` right) |

Digital 2×2 layout pref: `widgetDigital2x2Layout` = `stacked` (default) | `inline`.
Iris v2 fills: Helio brass `#8A6A38`, Cyber cyan `#00FFF0` + magenta caption,
Nature `#2F5233` + bark caption, Metropolis cyan HUD + soft cyan caption.
Transparent dual/glow pipeline unchanged (Cyber fill cyan, not mint).

## Refresh schedule (minute-aligned)

System `updatePeriodMillis` remains 30 minutes as a backstop. The reliable path is:

1. `SolarTimeWidgetScheduler.ensureScheduled` computes the next wall-clock minute
   (`((now/60000)+1)*60000`) and sets `AlarmManager.RTC_WAKEUP`.
2. Prefer `setExactAndAllowWhileIdle` when `canScheduleExactAlarms()` (API 31+) or on
   older APIs; otherwise `setAndAllowWhileIdle` still aimed at that RTC instant.
3. `SolarTimeWidgetAlarmReceiver` fires → `SolarHomeWidgetRefresh` enqueues
   `HomeWidgetBackgroundWorker` with WorkManager `REPLACE` (`solartime://widget/tick`)
   → Dart `SolarHomeWidgetService.update()` → **always** reschedules the following minute.
   (Do not use stock `HomeWidgetBackgroundIntent` / `APPEND` — a single FAILED worker
   poisons the unique chain and leaves the bitmap stuck while alarms keep firing.)
4. Bootstrap-only nudge from `onUpdate`/`onEnabled` (no image yet); do **not** fire background
   intent on every `onUpdate` (avoids WorkManager `APPEND` loops / flicker).

**Why not ELAPSED_REALTIME +60s:** under Doze, `setAndAllowWhileIdle(ELAPSED_REALTIME_WAKEUP, now+60s)`
was deferred for long stretches, so the widget stayed stale until the app opened.

Manifest: `SCHEDULE_EXACT_ALARM` + `USE_EXACT_ALARM` (clock-style app). If the user (or OEM)
revokes exact-alarm capability, the scheduler falls back to inexact RTC still aligned to the
minute boundary — may batch under deep Doze; opening the app / widget `onUpdate` re-bootstraps.

App resume / location / skin changes also call `SolarHomeWidgetService.update()`.

## Widget face (no seconds)

Widgets refresh once per minute, so the PNG has:

- Analog 2×2: hour + minute hands only (no moving second hand).
- Digital 2×2: bezel only; stacked HH/mm or inline `HH:mm` (no seconds, no SOLAR).
- Digital (4×2): `HH:mm` + `SOLAR ±h:mm` caption; text block on vertical midline.
- Solar time still computed for the current instant; at the minute boundary second≈0 so
  minute-aligned solar time stays correct.

## Prefs keys

| Key | Writer | Reader |
|-----|--------|--------|
| `selectedSkin` | app | widget Dart |
| `savedLocations` | app | widget Dart (fallback) |
| `widgetLastLatitude` / `widgetLastLongitude` | app on GPS/manual fix | widget Dart (primary) |
| `widgetShowAtmosphere` | app/settings (default true) | widget Dart |
| `widgetTransparentBackground` | app/settings (default false) | widget Dart — bg off → clear PNG |
| `widgetDigital2x2Layout` | app/settings (`stacked` default) | widget Dart |
| `widget_image_2x2` / `widget_image_2x2_digital` / `widget_image_4x2` | `HomeWidget.saveFile` | Kotlin providers |

**No live GPS in the widget tick** — only cached prefs / saved locations / Budapest defaults.

## Showcase skins

Helio (default brass ring + quarter ticks) and Nature (`components.bezelImage` + stroke
hands). Same template works for Cyber/Metropolis later. Hand PNGs are never packaged
into the widget render path.

## Known issues (post-smoke)

- **Flicker / placeholder flash:** **Fixed (2026-09-05).** Root cause: (1) `onUpdate` always fired `HomeWidgetBackgroundIntent`, and Dart `updateWidget` re-entered `onUpdate`, so WorkManager `APPEND` chained extra renders; (2) in-place `saveFile` could truncate the live PNG while `BitmapFactory` decoded it, and failed decode pushed the default placeholder RemoteViews. Fix: bootstrap-only background nudge from `onUpdate`/`onEnabled`; skip `updateAppWidget` when a prior image path exists but decode fails (keep last frame); atomic PNG write to a new file before swapping the prefs path.
- **Stale until app open:** **Fixed (2026-09-06).** Root cause: ELAPSED_REALTIME +60s under Doze. Fix: RTC_WAKEUP at next whole minute + exact-while-idle when allowed + receiver reschedule chain; widget face without seconds.
- **Alarm fires but bitmap stuck:** **Fixed (2026-09-06).** Root cause: HomeWidgetBackgroundIntent enqueues HomeWidgetBackgroundWorker with WorkManager ExistingWorkPolicy.APPEND. One FAILED worker (e.g. bootstrap before callback registered) permanently poisons unique work home_widget_background, so later ticks never run Dart while AlarmManager keeps waking. Fix: SolarHomeWidgetRefresh enqueues the same worker with REPLACE from the alarm / bootstrap paths. Logcat tag: SolarHomeWidget.
- **In-app second parity:** Settings → Analog → “Smooth second hand” (default on). Off = discrete jump; both modes share `ValueNotifier` sync so digital `HH:mm:ss` matches the analog second.
