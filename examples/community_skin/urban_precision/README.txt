Urban Precision 1.0.0 — community.urban_precision

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: docs/design/metropolis/metropolis-concept-a-urban-precision-01.png
Original concept prompt: docs/design/metropolis/metropolis-concept-a-urban-precision-01.prompt.txt
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/metropolis.json
Template SHA256 at preparation: 7d7440029929d5b5e28179cd74b82904c270355a3c4679d0db71d7c2325c3563

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: lancet; centered component bezel; functional markingsRadius=0.84.
The existing native hand vectors are used directly; no hand/hub PNGs are included.
Default: framedQuarterTicks; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
Two independent day/night paintings. Dawn/noon reuse day.png; dusk/night reuse night.png.
The standard atmosphere renderer can cross-fade them. No fixedScene, relighting script,
or matching geography across the two paintings is claimed.
Fonts use app-bundled aliases: Figtree body and IBMPlexMono display, weight400.

Asset source and attribution
  assets/bezel.png
    original Flutter Canvas geometric bezel; no functional indices or hands
    source: tool/build_community_concept_art_test.dart
  assets/day.png
    new independent day image_gen concept reconstruction; no geometry-lock claim
    source: docs/design/metropolis/metropolis-concept-a-urban-precision-01.png
  assets/night.png
    new independent night image_gen concept reconstruction; no geometry-lock claim
    source: docs/design/metropolis/metropolis-concept-a-urban-precision-01.png
The bezel/day/night rasters are new project-owned image_gen reconstructions of the preserved A direction.
They are independent assets rather than crops or exact copies of the concept board.
New reconstruction PNGs were generated for these alternatives, not copied from the
external owner reference images shown while discussing the concepts.
Exact new-raster jobs/prompts: docs/design/community-examples-20261111/raster-jobs.json
Accepted generated-file mapping (discarded Helio attempt excluded): docs/design/community-examples-20261111/raster-produced.json
Native geometric bezels are reproducible from tool/build_community_concept_art_test.dart.
Source and archive hashes are recorded in artifacts/community-examples/1.2.5/concept-examples.manifest.json.

Rebuild and verify (repository root)
  flutter test --no-pub tool/build_community_concept_art_test.dart
  flutter test --no-pub tool/build_community_concept_hands_test.dart
  build/skin-review/font-authoring-venv/Scripts/python.exe tool/build_chrono_stencil_font.py
  python tool/create_concept_community_examples.py --prepare
  python tool/create_concept_community_examples.py --build
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/urban_precision-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
