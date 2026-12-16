Cyberware Stencil 1.0.0 — community.cyberware_stencil

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: docs/design/cyberpunk/cyberpunk-concept-02-modular.png
Original concept prompt: docs/design/cyberpunk/cyberpunk-concept-02-modular.prompt.txt
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/cyberpunk.json
Template SHA256 at preparation: 733f60b416fef067804d09aaa3f0f12b014bc11ede3f90aa0a01fb91a3faf14b

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: cybernetic; centered component bezel; functional markingsRadius=0.46.
Original Canvas hand/hub PNGs override the native fixed-length vectors so the hands fit the measured
clear bezel opening at every angle. Transparent top padding retains the exact bottom-center pivot.
The native family still supplies marker/construction policy; the PNG material colors are authored
rather than recolored by the theme. Helio/Nature maximum visible reach is .65R; Heavy is .45R.
Default: framedAllTicks; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
The same original Cyberpunk night background is reused byte-for-byte at all four solar stops.
This is an intentionally nocturnal skin; no day photograph or relighting is invented.
TYPE A is the actual original ChronoStencil TTF in assets/, registered through manifest fonts.
Its two diagonal cuts are distinct from TYPE B slats; full OFL and provenance are in LICENSE.txt.

Asset source and attribution
  assets/night.png
    byte-exact approved reusable background
    source: assets/images/cyberpunk/atmosphere_night.png
  assets/bezel.png
    new image_gen concept reconstruction; independent RGBA bezel, not a board crop
    source: docs/design/cyberpunk/cyberpunk-concept-02-modular.png
  assets/ChronoStencil.ttf
    original TYPE A vector geometry, diagonal stencil cuts, OFL-1.1
    source: tool/build_chrono_stencil_font.py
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
Old reused Cyberpunk raster attribution: Iris.
docs/release-license-audit.md records the project artwork provenance. The original skins
and backgrounds were generated for the project with no external source reported.
That is owner-attested provenance, not an independently reconstructed generation log.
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
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/cyberware_stencil-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
