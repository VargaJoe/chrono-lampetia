Cody - Thought Workshop / 1.0.1

A functional reconstruction of the retained personal Cody concept (docs/design/cody/cody-personal-concept-01.png), supplied for phone review in community collection 1.2.1. Version 1.0.1 updates the English name and documentation. Original code-native artwork: petrol/brass bezel with open C monogram and CODY / 01 plate, separate fountain-pen hands, warm paper/deep petrol bookcloth, notebook and pen. The image_gen concept board remains unchanged; this is a native reconstruction, not a promise of pixel-identical textures. Two authored background assets are used: dawn/noon share day, dusk/night share night. The four phase keys are not four separate paintings. Theme mode and solar phase retain normal app behavior.

All eight existing dial choices remain selectable; default quarterNumbers. Analog/digital visibility, theme and other app settings remain free. Digital widgets retain the C/nameplate bezel, but no analog numerals, ticks or hands. No skin-schema or layout extension. Figtree/Fraunces are application-bundled fonts; this archive contains no font files or renderer code. No real person or personal location is documented by these motifs.

See LICENSE.txt for personal use and redistribution terms.

Make it yours: copy the template; choose a unique community.* identity/name/author; replace the C monogram, CODY / 01 nameplate, background scene and palette with your own. Keep live time, numbers and marks out of background/bezel art. Hand source images point up with a bottom-center pivot, following the existing native component contract.

Author assets (full repo): flutter test --no-pub tool/build_cody_workshop_art_test.dart
Build (full repo): python tool/skin_package.py build examples/community_skin/cody_workshop artifacts/community-examples/1.2.5/cody-workshop-1.0.1.solar-skin
Standalone starter: python skin_package.py init "My Workshop" --template examples/cody_workshop
Then use edit, validate and build in the supplied skin_package.py helper.
