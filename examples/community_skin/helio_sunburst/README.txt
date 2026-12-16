Helio Sunburst 1.0.0 — community.helio_sunburst

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: docs/design/helio/helio-symbolic-concept-01.png
Original concept prompt: docs/design/helio/helio-symbolic-concept-01.prompt.txt
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/helio.json
Template SHA256 at preparation: a2d5625f363ece986da04e98a8b2243f52ca95c15ae89130134f5173fcf9ad56

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: sculpted; centered component bezel; functional markingsRadius=0.65.
Original Canvas hand/hub PNGs override the native fixed-length vectors so the hands fit the measured
clear bezel opening at every angle. Transparent top padding retains the exact bottom-center pivot.
The native family still supplies marker/construction policy; the PNG material colors are authored
rather than recolored by the theme. Helio/Nature maximum visible reach is .65R; Heavy is .45R.
Default: framedQuarterTicks; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
Four existing symbolic Helio paintings are reused byte-for-byte; no fixedScene or geometry-lock claim.
Fonts use app-bundled aliases: Figtree body and Fraunces display, weight400.

Asset source and attribution
  assets/dawn.png
    byte-exact approved reusable background
    source: assets/images/helio/symbolic_dawn.png
  assets/noon.png
    byte-exact approved reusable background
    source: assets/images/helio/symbolic_noon.png
  assets/dusk.png
    byte-exact approved reusable background
    source: assets/images/helio/symbolic_dusk.png
  assets/night.png
    byte-exact approved reusable background
    source: assets/images/helio/symbolic_night.png
  assets/bezel.png
    new image_gen concept reconstruction; independent RGBA bezel, not a board crop
    source: docs/design/helio/helio-symbolic-concept-01.png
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
The four symbolic Helio skies are approved project-owned image_gen artwork, credited to Joe & Cody.
They are reused as supplied; this package does not claim they came from concept01.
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
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/helio_sunburst-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
