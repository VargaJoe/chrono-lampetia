Ivory & Brass 1.0.0

Real Chrono Lampetia community skin: community.ivory_brass.
Default face: All Hours. All eight released face presets remain selectable.
Light: ivory paper and dial, blue steel eyelet hands, fine brass frame.
Dark: midnight blue background and dial, pale blue hands, warm ivory lettering.
Roman numerals, hands, ticks and frame are native dynamic clock geometry.
Digital time uses app-bundled Fraunces; the SOLAR TIME caption and metadata use Figtree.
The portable package contract uses 100-step font weights, so heading/body use 400.
Clear launcher widgets use their own dual silhouette; no glow or atmosphere art.

Provenance
Original design created for Chrono Lampetia in 2026. This is the owner's selected
Classic concept B, kept as an independent community package while concept A
becomes Classic. Visual references in the source repository:
  docs/design/classic/concept-b-light.png
  docs/design/classic/concept-b-dark.png
The review-only drawing in tool/capture_classic_review_test.dart is a concept
reference; actual app and widget rendering use the shared production painter.
No raster images, copied watch dial, external font file, or executable plugin is
included. The source is declarative JSON; no personal or runtime data is included.
Figtree and Fraunces refer to the application's separately licensed bundled fonts.
Native renderer code remains part of the application, not of this archive.

Build from the repository root (the output must not already exist):
  python tool/skin_package.py build examples/community_skin/ivory_brass artifacts/skin-review/ivory-brass-1.0.0.solar-skin
  python tool/skin_package.py validate artifacts/skin-review/ivory-brass-1.0.0.solar-skin
  Get-FileHash artifacts/skin-review/ivory-brass-1.0.0.solar-skin -Algorithm SHA256
The helper writes sorted entries with fixed timestamps for reproducible output.

Requires the app version with eyelet hands, numeralStyle and solidBackground.
A build from the source revision implementing these capabilities is required;
earlier installed builds do not support this package. No device import is implied.
Import the .solar-skin file through Settings > Community skin packages, review
the preview, then choose Apply. Import and preview are separate from selecting
the active skin. This example never installs itself into the owner's store.
