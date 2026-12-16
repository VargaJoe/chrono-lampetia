Cody - A Shared Walk / 1.0.1 community photo example

Owner-approved personal-photo example, included in community collection 1.2.1. Version 1.0.1 updates the English name and documentation. The accepted source photo is copied byte-for-byte. This illustrates how makers can use their own family, pet, travel or everyday photographs. The Cody scene is AI-generated illustration based on the owner-selected fictional persona reference, not a real autobiographical photograph. Original prompt/provenance: docs/design/cody/cody-and-poodle-photo-01.* in the project repository. Source photo SHA256: 48ce5477087e68cb569790512109e25de85067a9446d0457d8efe7b99b83866a.

All eight existing dial options remain available; frameAndHands is the default. Analog and digital modes are both supported. Digital-only with readability panels off is a suggested photo-friendly setting, not a restriction. The owner also approved the graceful analog frame around Cody and the dog. The package does not override display preferences. Existing centered responsive layout and standard cover cropping are retained; wide widgets may crop out faces. No day/night repainting is applied to this personal memory. Figtree is bundled by the application.

See LICENSE.txt for personal use and redistribution terms.

Make it yours (standalone starter kit):
python skin_package.py init "My Photo Clock" --template examples/cody_walk
python skin_package.py edit "My Photo Clock"
Replace assets/photo.png with your own image, set a unique community.* id/name/author in manifest.json and skin.json, and adjust the palette. Keep backgroundImage pointing to your image. Use your own image or one you have permission to share. The clock hands, time, markings and numerals remain functional app elements; do not paint them onto the photograph.
python skin_package.py validate "My Photo Clock"
python skin_package.py build "My Photo Clock" "My Photo Clock.solar-skin"

Repository build: python tool/skin_package.py build examples/community_skin/cody_walk artifacts/community-examples/1.2.5/cody-walk-1.0.1.solar-skin
