# Community skin examples - 1.2.5

This collection contains all 15 community examples. The two Cody
packages now use English names with the same `Cody - ` prefix:

| Name | ID | Version |
| --- | --- | --- |
| Cody - A Shared Walk | `community.cody_walk` | 1.0.1 |
| Cody - Thought Workshop | `community.cody_workshop` | 1.0.1 |

Version 1.2.5 applies the artwork and skin terms to 14 examples, including
Copper Dunes. You may use and modify these skins for yourself. Sharing them
or modified copies as standalone packages requires permission, even for free.
The exception for complete, unchanged official app releases and their matching
source archives does not cover this starter kit. See `licenses/Lampetia-artwork.txt`.

Ivory & Brass retains its CC0 dedication. Fonts retain their separate licenses.
See each package's `LICENSE.txt` for details and `LICENSE` for the Python tools.

Skin IDs, artwork, colors, clock faces, versions and behavior are unchanged. Use the
checksums from this collection when verifying the downloads.

The other examples are Classic Blue Legacy, Copper Dunes, Cyberpunk Legacy,
Cyberpunk Smooth, Cyberware Heavy Neon, Cyberware Stencil, Helio Legacy,
Helio Sunburst, Ivory & Brass, Metropolis Legacy, Nature Retreat Legacy,
Nature Naturalist and Urban Precision. See `catalog.json` for IDs and hashes.

## Try the updated skins

Import `cody-walk-1.0.1.solar-skin` or `cody-workshop-1.0.1.solar-skin` through
Settings > Community skin packages > Import skin package. If an earlier version
is installed, confirm replacement of that same package ID. Select Preview / choose,
then Use this skin and Settings > Apply. Preview settings lets you try the theme,
solar phase and clock face before applying the skin.

Both skins support all eight existing clock faces and analog/digital modes.
A Shared Walk uses the preserved personal photo. Thought Workshop uses the
existing C monogram, brass nameplate, fountain-pen hands and two authored scenes:
dawn/noon share the day scene, dusk/night share the night scene. Digital widgets
retain its bezel without analog markings or hands. The retained concept board
and accepted source photo are unchanged. Visual acceptance remains an owner review.

## Customize a skin for personal use

Extract `ChronoLampetia-community-starter-1.2.5.zip`. Python 3.10+ is sufficient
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

From a fresh repository checkout, build all 15 packages from the checked-in
sources and collection descriptor, then build a source kit in a separate output
directory. Python 3.10+ is the only preparation dependency:

```powershell
python tool/build_community_collection.py
python tool/build_community_starter.py --output build/community-starter-1.2.5
```

Matching existing archives are verified and preserved; mismatched files cause
an explicit error. The collection Flutter test runs the same preparation step
before importing its fixtures. `catalog.json` records each
archive's size and SHA-256. `ChronoLampetia-community-starter-1.2.5.zip.sha256`
records the source kit hash. The kit contains example sources and the portable
authoring helpers; importable `.solar-skin` archives are supplied alongside it.
