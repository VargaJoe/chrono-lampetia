# Creator-only default and symbol fonts

`Roboto-Regular.ttf` is the unchanged Roboto 2.137 (2017) regular font copied from
the project's Flutter SDK `bin/cache/artifacts/material_fonts/roboto-regular.ttf`.
Its name table identifies `Roboto`, `Copyright 2011 Google Inc. All Rights
Reserved.`, and Apache License 2.0. `Roboto-APACHE-2.0.txt` is the SDK's complete
`roboto_license.txt`, preserved with CRLF-to-LF normalization allowed by the build.

Source SDK engine: `1425e5e9ec5eeb4f225c401d8db69b860e0fde9a`.
Its `bin/internal/material_fonts.version` pins the material-font archive to
`flutter_infra_release/flutter/fonts/3012db47f3130e62f7cc0beabff968a33cbec8d8/fonts.zip`.
No download takes place during the website build.

SHA-256:

```text
79e851404657dac2106b3d22ad256d47824a9a5765458edb72c9102a45816d95  Roboto-Regular.ttf
cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30  Roboto-APACHE-2.0.txt (LF)
```

The creator packager verifies these bytes, publishes the font at
`create/assets/font-fallback/Roboto-Regular.ttf`, appends one `Roboto` family to
the generated publication `FontManifest.json`, and includes the Apache notice
both separately and in `font-licenses.txt`. This stops CanvasKit's unconditional
default Roboto download: the exact SDK's
`flutter_web_sdk/lib/_engine/engine/canvaskit/fonts.dart:96-114` only skips that
download when the manifest declares a family named `Roboto`.

The app's pubspec, native packages, built-in typography and Flutter intermediate
output are unchanged. The authoring UI keeps Figtree. CanvasKit's remaining
glyph-fallback base stays local; external font/network access is not allowed.

## Noto Sans Symbols

`NotoSansSymbols-Regular.woff2` is the unchanged 69,116-byte font downloaded on
2026-11-28 from Google's exact URL requested by the pinned Flutter engine:

<https://fonts.gstatic.com/s/notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2>

Google Fonts' [official family metadata](https://github.com/google/fonts/blob/main/ofl/notosanssymbols/METADATA.pb)
identifies the family, OFL licence, `Copyright 2022 The Noto Project Authors
(https://github.com/notofonts/symbols)`, and upstream source commit
`b61fa7f86fb7d4163ee11d46d0977393f98d4f7a` (Noto Sans Symbols v2.003).
`NotoSansSymbols-OFL.txt` is the complete official copyright and SIL OFL 1.1 text,
retrieved from the immutable Google Fonts revision:

<https://raw.githubusercontent.com/google/fonts/1bd2cbfd14e39ad228268880c7596c407f0eb992/ofl/notosanssymbols/OFL.txt>

SHA-256:

```text
08202e258ea583254c036cff46a7077bb5af4f82c41a6c0a6775f6e44d99f1aa  NotoSansSymbols-Regular.woff2
b118dd41337806a5d4797052c77caf3bd096aed783e5eb21b4d11154351e1ac0  NotoSansSymbols-OFL.txt (LF)
```

The WOFF2 signature and exact byte hash are verified by tests. The packager
publishes it only at the exact engine fallback path under
`create/assets/font-fallback/notosanssymbols/v43/`, preserving its original URL
basename. The licence is published separately and included in `font-licenses.txt`.
The engine can request and register this symbol fallback locally; no external
origin is added to the CSP and no build-time download is required.
