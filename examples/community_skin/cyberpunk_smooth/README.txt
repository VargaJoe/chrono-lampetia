Cyberpunk Smooth 1.0.0 — community.cyberpunk_smooth

This is a real, independently importable community package reconstructed from a
preserved alternative design concept. It is NOT an original production snapshot,
a pixel-identical implementation of the raster board, or an owner-store install claim.
Board: docs/design/cyberpunk/cyberpunk-concept-01.png
Original concept prompt: docs/design/cyberpunk/cyberpunk-concept-01.prompt.txt
Reconstruction author: Joe & Cody; original concept boards generated with image_gen.
Declarative palette/template source: assets/skins/cyberpunk.json
Template SHA256 at preparation: 733f60b416fef067804d09aaa3f0f12b014bc11ede3f90aa0a01fb91a3faf14b

See LICENSE.txt for personal use and redistribution terms.

Implementation and preserved limits
Native hand style: lancet; centered component bezel; functional markingsRadius=0.83.
The existing native hand vectors are used directly; no hand/hub PNGs are included.
Default: framedAllTicks; all eight canonical functional faces remain selectable.
The shared app renderer supplies hands, ticks, numbers and normal app controls.
Those functional dial elements are never baked into the independent bezel image.
Native hand style is the closest existing supported construction, not a tracing of board hands.
Readability panels and map/location controls remain normal application preferences.
The same original Cyberpunk night background is reused byte-for-byte at all four solar stops.
This is an intentionally nocturnal skin; no day photograph or relighting is invented.
Fonts use app-bundled aliases: Figtree body and IBMPlexMono display, weight400.

Asset source and attribution
  assets/night.png
    byte-exact approved reusable background
    source: assets/images/cyberpunk/atmosphere_night.png
  assets/bezel.png
    original Flutter Canvas geometric bezel; no functional indices or hands
    source: tool/build_community_concept_art_test.dart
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
  python tool/skin_package.py validate artifacts/community-examples/1.2.5/cyberpunk_smooth-1.0.0.solar-skin
The native bezel/font steps are needed only for the packages that use them. Generated
raster sources are preserved inputs; the package builder does not regenerate or edit them.
Import/preview/apply using Community skin packages in a capability-compatible build.
No application code, private configuration, device data or executable is inside this package.
