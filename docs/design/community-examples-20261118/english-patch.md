# Community skin examples - 1.3.0

This collection contains 17 community examples. Two new minimal designs use
native drawing and app-bundled fonts. Both offer all eight standard clock
faces and open with a frame and four quarter marks.

| Name | ID | Version |
| --- | --- | --- |
| Napív | `community.sun_arc` | 1.0.0 |
| Korong | `community.disc` | 1.0.0 |

The artwork and skin terms apply to 16 examples, including
Copper Dunes. You may use and modify these skins for yourself. Sharing them
or modified copies as standalone packages requires permission, even for free.
The exception for complete, unchanged official app releases and their matching
source archives does not cover this starter kit. See `licenses/Lampetia-artwork.txt`.

Ivory & Brass retains its CC0 dedication. Fonts retain their separate licenses.
See each package's `LICENSE.txt` for details and `LICENSE` for the Python tools.

The previous 15 archives are unchanged. These include Classic Blue Legacy,
Cody - A Shared Walk, Cody - Thought Workshop, Copper Dunes, Cyberpunk Legacy,
Cyberpunk Smooth, Cyberware Heavy Neon, Cyberware Stencil, Helio Legacy,
Helio Sunburst, Ivory & Brass, Metropolis Legacy, Nature Retreat Legacy,
Nature Naturalist and Urban Precision. See `catalog.json` for IDs and hashes.

## Try the minimal skins

Use an app build that supports `effects.minimalStyle`. Earlier builds reject
this field. Import `sun-arc-1.0.0.solar-skin` or `disc-1.0.0.solar-skin` through
Settings > Community skin packages > Import skin package. Select Preview / choose,
then Use this skin and Settings > Apply. Preview settings lets you try the theme,
solar phase and clock face before applying the skin.

Napív draws a solar arc over a layered horizon and uses Figtree digits.
Korong pairs a monochrome dial and moving seconds dot with IBM Plex Mono digits.
To build the archives directly from the extracted starter kit, run:

```powershell
python skin_package.py build examples/sun_arc sun-arc-1.0.0.solar-skin
python skin_package.py build examples/disc disc-1.0.0.solar-skin
```

## Customize a skin for personal use

Extract `ChronoLampetia-community-starter-1.3.0.zip`. Python 3.10+ is sufficient
for the included helper; a Flutter checkout is not needed.

```powershell
python skin_package.py init "My Workshop" --template examples/cody_workshop
python skin_package.py edit "My Workshop"
python skin_package.py validate "My Workshop"
python skin_package.py build "My Workshop" "My Workshop.solar-skin"
python skin_package.py validate "My Workshop.solar-skin"
```

Use `examples/cody_walk` for the photo template. Give your skin a unique
`community.*` ID, name and author. Replace the monogram, nameplate, images and
palette with your own, and document the source and rights for shared artwork.
Keep live time, numerals and hands out of the background. See `AUTHORING.md`
for supported fields and each template's `README.txt` / `LICENSE.txt` for provenance.

For a skin you plan to share, start with `examples/ivory_brass` or your own
design. Share only material you have the right to redistribute. Sharing through
official community channels must be free of charge.

## Repository verification

From a fresh repository checkout, build all 17 packages from the checked-in
sources and collection descriptor, then build a source kit in a separate output
directory. Python 3.10+ is the only preparation dependency:

```powershell
python tool/build_community_collection.py
python tool/build_community_starter.py --output build/community-starter-1.3.0
```

Matching existing archives are verified and preserved; mismatched files cause
an explicit error. The collection Flutter test runs the same preparation step
before importing its fixtures. `catalog.json` records each
archive's size and SHA-256. `ChronoLampetia-community-starter-1.3.0.zip.sha256`
records the source kit hash. The kit contains example sources and the portable
authoring helpers; importable `.solar-skin` archives are supplied alongside it.
