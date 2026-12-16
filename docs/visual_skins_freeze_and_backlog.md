# Visual skins + settings — freeze & backlog

2026-10-23 status: this is the historical freeze/backlog. [M1](reliable_daily_clock.md) resolved Apply/web/location reliability, and [M2](readable_responsive_clock.md) implements atmosphere-home readability, independent map/selector controls, responsive reflow and the shared real skin preview. New skins and the remaining platform work stay deferred.

Status: **feature freeze** a jelenlegi skinekkel (`feature/responsive-phone-layouts` → develop merge OK vizuál oldalról).
2026-09-02. Implement a backlog tételekre **később**, nem ebben a merge-ben.

## Jelenlegi skinek (ship)

| id | Szerep |
|---|---|
| `helio` | Default. Tiszta műszer, ég-atmoszféra, Fraunces + Figtree. |
| `nature_retreat` | Showcase: indás bezel, gally-mutatók, `components` séma. |
| `metropolis` | City night: esős tető, cyan hajszál HUD, IBM Plex Mono. |
| `cyberpunk` | Neon: magenta+cyan denser HUD, Plex Mono. Scanline/glitch nélkül. |
| `classic` / `minimal` | Builtin fallback. |

Parkolva (`enabled: false`): `wooden_workshop`, `starry_observatory` (és ami még disabled a JSON-ben).

Platform sín (ne bontsd): `assets/skins/*.json` → ThemeService → ThemeData + ClockTheme, plusz generic `atmosphere` / `effects` / `components`.

Art / spec referencia (Iris box, nem a repo kötelező része): `/workspace/helio`, `/workspace/nature`, `/workspace/metropolis`, `/workspace/cyberpunk`.

---

## Pótlandó / későbbi skinek

- Wooden Workshop, Starry Observatory: újraélesztés **components + atmosphere** szinten (ne csak hex), Iris design körrel.
- További community/showcase skinek a bővíthető sémára.
- Hiányzó TOD stillök ahol csak alias van (pl. Cyberpunk night-heavy; Metropolis dawn/noon → dusk).
- Runtime hand PNG-k egységes 12-felé crop checklist minden image-hand skinre.
- Régi doksik (`ui_skin_designs.md`, `ui_guide.md`) elavult részei: hamburger / „Clock” title / Orbitron — igazítás vagy archive megjegyzés.

---

## Settings — ismert hibák (máskor)

2026-09-02. Nem blokkolják a develop merge-et, ha a skin freeze a cél.

1. **Apply gomb felül**
   A settings page tetején lévő Apply nem csinál semmit. Csak az alul lévő **Save Settings** ment.
   → Vagy kösd Apply-t ugyanarra, vagy vedd el a felső gombot.

2. **Location Source Selector vs Map**
   Show/Hide-ban külön kapcsoló a Location Source Selectorra, de a UI-n a selector egyben van a Location Map-pel.
   → Érdemes a külön Selector kapcsolót levenni (egy visibility a blokkra), vagy szétválasztani a layoutot.

3. **Olvasmányosság**
   Egyes elemek (local time, GPS location) annyira kicsik, hogy nem olvashatók.
   → Típusméret / kontraszt / Helio meta-sor ritmus igazítás.

4. **Preview UI Skins**
   A Preview-nek a **valós** skineket kellene mutatnia (atmosphere + components + overlay ritmus), nem egy elnagyolt mintát.
   → SkinPreviewPage kötése a live ThemeService / overlay home mintára.

5. **Location Map ki → FAB / controls**
   Ha a location map el van rejtve, a location settings és location refresh gomboknak az oldal alján kellene megjelenniük, vagy el kellene tűnniük (ne lebegjenek üres map-helyen).
   → Layout/visibility szabály a map off állapotra.

---

## Android home-screen widget (MVP — később)

Status: **backlog only**, no implementation until after usage reset / explicit go. 2026-09-04.

Not Flutter UI on the launcher — Android App Widget (RemoteViews / Glance). iOS WidgetKit separate later.

### Agreed compromise
1. **Optional background** — scaled-down skin atmosphere still (Helio / Nature / Metropolis / Cyberpunk).
2. **Bezel** — keep skin `bezel` PNG (same design language as the app).
3. **Hands** — simplified strokes tinted from skin clock colors (not rotating hand PNGs). Cheaper updates.
4. **Background off** — transparent tile: bezel + hands only over the launcher wallpaper.
5. **Location** — read app cache / saved location / last-known GPS (weather-app pattern). Do not GPS on every widget tick.
6. **Sizes** — start with 2×2 and one wider size (e.g. 4×2); digital solar time + offset on the larger size.

### Out of scope for MVP
- Full CustomPaint / image-hand parity with the in-app analog clock
- Second-by-second full-bitmap re-render
- iOS widgets in the first slice

### Effort (rough)
Android MVP with the compromise above: on the order of a few days once started; document-only until then.

---

## Merge

Vizuál / skin oldalról: **kész a freeze-hez** (PR #5 merged to develop).
Settings backlog, későbbi skinek, és a home widget MVP: fenti listák. Widget implement külön kör, reset / explicit go után.
## Android home widget (2026-09-05)

MVP shipped on develop (home_widget + RemoteViews bitmaps, transparent legibility dual/glow). Known follow-up: widget flicker / second-hand jump on reload — see docs/WIDGET_APPROACH.md.
