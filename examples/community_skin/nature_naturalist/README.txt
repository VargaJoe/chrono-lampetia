Nature Naturalist 1.0.0 — community.nature_naturalist

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: docs/design/nature-retreat/nature-concept-a-natural-01.png
Original concept prompt: docs/design/nature-retreat/nature-concept-a-natural-01.prompt.txt
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/nature_retreat.json
Template SHA256 at preparation: abe7a94be58b60dc907208df7222a6d652ed849dab6897aab8db0e1f92be8957

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: botanical; centered component bezel; functional markingsRadius=0.7.
Original Canvas hand/hub PNGs override the native fixed-length vectors so the hands fit the measured
clear bezel opening at every angle. Transparent top padding retains the exact bottom-center pivot.
The native family still supplies marker/construction policy; the PNG material colors are authored
rather than recolored by the theme. Helio/Nature maximum visible reach is .65R; Heavy is .45R.
Default: framedQuarterTicks; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
Two independent day/night paintings. Dawn/noon reuse day.png; dusk/night reuse night.png.
The standard atmosphere renderer can cross-fade them. No fixedScene, relighting script,
or matching geography across the two paintings is claimed.
Fonts use app-bundled aliases: Figtree body and Fraunces display, weight400.

Asset source and attribution
  assets/bezel.png
    new image_gen concept reconstruction; independent RGBA bezel, not a board crop
    source: docs/design/nature-retreat/nature-concept-a-natural-01.png
  assets/day.png
    new independent day image_gen concept reconstruction; no geometry-lock claim
    source: docs/design/nature-retreat/nature-concept-a-natural-01.png
  assets/night.png
    new independent night image_gen concept reconstruction; no geometry-lock claim
    source: docs/design/nature-retreat/nature-concept-a-natural-01.png
  assets/hand_hour.png
    original Canvas hand/hub art; bottom-center pivot and fit padding, no baked dial marks
    source: tool/build_community_concept_hands_test.dart
  assets/hand_minute.png
    original Canvas hand/hub art; bottom-center pivot and fit padding, no baked dial marks
    source: tool/build_community_concept_hands_test.dart
  assets/hand_second.png
    original Canvas hand/hub art; bottom-center pivot and fit padding, no baked dial marks
    source: tool/build_community_concept_hands_test.dart
  assets/center_hub.png
    original Canvas hand/hub art; bottom-center pivot and fit padding, no baked dial marks
    source: tool/build_community_concept_hands_test.dart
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
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/nature_naturalist-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
