#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
"""Compile and package the browser skin creator; Python 3.10+, no dependencies.

Only named compiled Flutter outputs and existing public runtime assets enter the
package. The repository, native builds, source maps and development files do not.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

REPO = Path(__file__).resolve().parent.parent
TARGET = "lib/skin_creator_main.dart"
BASE = "/create/"
RECEIPT = "creator-build.json"
APP_TERMS = ("LICENSE", "licenses/Lampetia-artwork.txt")
RUNTIME = {
    *("assets/" + name for name in APP_TERMS),
    "main.dart.js", "flutter.js", "canvaskit/canvaskit.js",
    "canvaskit/canvaskit.wasm", "canvaskit/chromium/canvaskit.js",
    "canvaskit/chromium/canvaskit.wasm", "assets/AssetManifest.bin",
    "assets/AssetManifest.bin.json", "assets/AssetManifest.json",
    "assets/FontManifest.json", "assets/NOTICES",
    "assets/fonts/MaterialIcons-Regular.otf", "assets/shaders/ink_sparkle.frag",
    "assets/packages/flutter_map/lib/assets/flutter_map_logo.png",
}
PUBLIC_ASSETS = {
    "brand/chrono_lampetia/icon.png", "brand/chrono_lampetia/wordmark.png",
    *(f"fonts/{name}.ttf" for name in (
        "ChronoNeon", "Figtree-Regular", "Figtree-Medium", "Fraunces-VF",
        "IBMPlexMono-Regular", "IBMPlexMono-Medium")),
    *(f"skins/{name}.json" for name in (
        "helio", "nature_retreat", "metropolis", "cyberpunk",
        "wooden_workshop", "starry_observatory")),
    *(f"images/{skin}/{name}.png" for skin, names in {
        "helio": ("atmosphere_dawn", "atmosphere_dusk", "atmosphere_night", "atmosphere_noon",
                  "symbolic_bezel", "symbolic_dawn", "symbolic_dusk", "symbolic_night", "symbolic_noon"),
        "nature_retreat": ("atmosphere_day", "atmosphere_dusk", "bezel", "center_hub", "hand_hour",
                           "hand_minute", "hand_second", "storybook_bezel", "storybook_dawn",
                           "storybook_dusk", "storybook_night", "storybook_noon"),
        "metropolis": ("atmosphere_dusk", "atmosphere_night", "bezel", "center_hub", "hand_hour",
                       "hand_minute", "hand_second", "deco_bezel", "deco_scene_master", "deco_scene_sunlit_v2"),
        "cyberpunk": ("atmosphere_night", "bezel", "center_hub", "hand_hour", "hand_minute",
                      "hand_second", "modular_bezel"),
    }.items() for name in names),
}
RUNTIME |= {f"assets/assets/{name}" for name in PUBLIC_ASSETS}
# Standard Flutter build metadata is inspected but never published. New SDK
# output names fail closed until this contract has been reviewed.
OMITTED = {
    "index.html", "flutter_bootstrap.js", "flutter_service_worker.js", "version.json", ".last_build_id",
    "manifest.json", "favicon.png", "icons/Icon-192.png", "icons/Icon-512.png",
    "icons/Icon-maskable-192.png", "icons/Icon-maskable-512.png",
    "canvaskit/canvaskit.js.symbols", "canvaskit/chromium/canvaskit.js.symbols",
    "canvaskit/skwasm.js", "canvaskit/skwasm.wasm", "canvaskit/skwasm.js.symbols",
}
FONT_LICENSES = {f"{family}-OFL.txt" for family in ("ChronoNeon", "Figtree", "Fraunces", "IBMPlexMono")}
SYMBOLS_FALLBACK = "assets/font-fallback/notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2"
CREATOR_FILES = {
    "assets/font-fallback/Roboto-Regular.ttf": (
        "website/creator/Roboto-Regular.ttf", "79e851404657dac2106b3d22ad256d47824a9a5765458edb72c9102a45816d95"),
    "font-licenses/Roboto-APACHE-2.0.txt": (
        "website/creator/Roboto-APACHE-2.0.txt", "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30"),
    SYMBOLS_FALLBACK: (
        "website/creator/NotoSansSymbols-Regular.woff2", "08202e258ea583254c036cff46a7077bb5af4f82c41a6c0a6775f6e44d99f1aa"),
    "font-licenses/NotoSansSymbols-OFL.txt": (
        "website/creator/NotoSansSymbols-OFL.txt", "b118dd41337806a5d4797052c77caf3bd096aed783e5eb21b4d11154351e1ac0"),
}
ROBOTO_MANIFEST = {"family": "Roboto", "fonts": [{"asset": "font-fallback/Roboto-Regular.ttf", "weight": 400}]}
SHELL_FILES = {"index.html", "creator_bootstrap.js", "creator.css", "font-licenses.txt", "lampetia-licenses.txt"}
PACKAGE_FILES = RUNTIME | SHELL_FILES | CREATOR_FILES.keys() | {RECEIPT}
REQUIRED = {
    "main.dart.js", "flutter.js", "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm",
    "assets/AssetManifest.bin", "assets/FontManifest.json", "assets/NOTICES",
    "assets/assets/fonts/Figtree-Regular.ttf",
}
CSP = ("default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; "
       "style-src 'self' 'unsafe-inline'; img-src 'self' blob: data:; "
       "font-src 'self' blob: data:; connect-src 'self' blob:; worker-src 'none'; "
       "base-uri 'self'; form-action 'none'; object-src 'none'; frame-src 'none'")
INDEX = f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="{CSP}">
<meta name="referrer" content="no-referrer"><meta name="theme-color" content="#111b27">
<meta name="description" content="Create a Chrono Lampetia skin locally in your browser.">
<base href="/create/"><title>Chrono Lampetia — Skin Creator</title>
<link rel="stylesheet" href="creator.css">
<link rel="license" href="font-licenses.txt">
<link rel="license" href="lampetia-licenses.txt">
<script defer src="flutter.js"></script><script defer src="creator_bootstrap.js"></script>
</head><body><div id="creator-loading" role="status">Loading Skin Creator…</div>
<p id="creator-notices"><a href="/en/#source" lang="en">Source code</a> · <a href="/hu/#source" lang="hu">Forráskód</a> · <a href="lampetia-licenses.txt"><span lang="en">Licences</span> / <span lang="hu">Licencek</span></a></p>
<noscript>JavaScript is required. A JavaScript futtatása szükséges.</noscript>
</body></html>
'''
CSS = '''html,body{margin:0;width:100%;height:100%;background:#111b27;color:#f3efe5;font-family:Arial,sans-serif}#creator-loading{padding:3rem;text-align:center}noscript{display:block;padding:2rem}
#creator-notices{display:none;text-align:center}#creator-loading+#creator-notices{display:block}#creator-notices a{color:#f3d9a1}
'''


class CreatorBuildError(ValueError):
    """Unsafe or incomplete creator build; publish nothing."""


def _linked(path: Path) -> bool:
    return path.is_symlink() or getattr(path, "is_junction", lambda: False)()


def creator_inputs_sha256(source: Path) -> str:
    """Bind the compiled editor to its source, independent of later URL-only commits."""
    names = {
        "pubspec.yaml", "pubspec.lock", "LICENSE", "NOTICE.md", "licenses/Lampetia-artwork.txt",
        "tool/build_skin_creator.py", "web/index.html", "assets/fonts/licenses/manifest.json",
        *(f"assets/fonts/licenses/{name}" for name in FONT_LICENSES),
        *(f"assets/{name}" for name in PUBLIC_ASSETS),
        *(name for name, _ in CREATOR_FILES.values()),
        *(path.relative_to(source).as_posix() for path in (source / "lib").rglob("*.dart")),
    }
    if TARGET not in names:
        raise CreatorBuildError("Creator source target is missing")
    digest = hashlib.sha256()
    for name in sorted(names):
        path = source / name
        if _linked(path) or path.absolute() != path.resolve() or not path.is_file():
            raise CreatorBuildError(f"Missing or linked creator input: {name}")
        data = path.read_bytes()
        if path.suffix not in (".png", ".woff2", ".ttf"):
            data = data.replace(b"\r\n", b"\n")
        digest.update(name.encode("utf-8") + b"\0" + hashlib.sha256(data).digest())
    return digest.hexdigest()


def lampetia_licenses() -> bytes:
    """Include the original notices for code and artwork in each web package."""
    notices = []
    for label, name in (("Lampetia notices", "NOTICE.md"), ("Lampetia code", "LICENSE"),
                        ("Lampetia artwork", "licenses/Lampetia-artwork.txt")):
        path = REPO / name
        if _linked(path) or path.absolute() != path.resolve() or not path.is_file():
            raise CreatorBuildError(f"Missing or linked licence: {name}")
        notices.append(f"=== {label} ===\n\n".encode() + path.read_bytes().replace(b"\r\n", b"\n"))
    return b"\n".join(notices)


def tree_files(directory: Path, allowed: set[str]) -> dict[str, Path]:
    if _linked(directory) or not directory.is_dir() or directory.absolute() != directory.resolve():
        raise CreatorBuildError("Creator directory is missing or uses a symbolic link/junction")
    result = {}
    for path in directory.rglob("*"):
        if _linked(path):
            raise CreatorBuildError("Creator files and directories must not be symbolic links/junctions")
        if path.is_file():
            name = path.relative_to(directory).as_posix()
            if name not in allowed:
                raise CreatorBuildError(f"Unrecognized creator output (source/maps/private files forbidden): {name}")
            result[name] = path
    return result


def _build_config(source: str) -> dict:
    marker = re.search(r"_flutter\.buildConfig\s*=\s*", source)
    if marker is None:
        raise CreatorBuildError("Flutter bootstrap has no build configuration")
    try:
        config, end = json.JSONDecoder().raw_decode(source[marker.end():])
    except (ValueError, TypeError) as exc:
        raise CreatorBuildError("Flutter build configuration must be JSON") from exc
    if not source[marker.end() + end:].lstrip().startswith(";"):
        raise CreatorBuildError("Unexpected Flutter build configuration terminator")
    if (not isinstance(config, dict) or set(config) - {"engineRevision", "builds", "useLocalCanvasKit"}
            or not isinstance(config.get("engineRevision"), str)
            or not re.fullmatch(r"[0-9a-f]{40}", config["engineRevision"])
            or config.get("builds") != [{"compileTarget": "dart2js", "renderer": "canvaskit", "mainJsPath": "main.dart.js"}]):
        raise CreatorBuildError("Only the reviewed release dart2js/CanvasKit build is supported")
    return {"engineRevision": config["engineRevision"], "builds": config["builds"], "useLocalCanvasKit": True}


def bootstrap(config: dict) -> str:
    return '''"use strict";
const language = new URLSearchParams(location.search).get("lang");
document.documentElement.lang = language === "hu" ? "hu" : "en";
document.getElementById("creator-loading").textContent = language === "hu" ? "A Skin Creator betöltése…" : "Loading Skin Creator…";
_flutter.buildConfig = ''' + json.dumps(config, separators=(",", ":")) + ''';
const configuration = {
  renderer: "canvaskit", canvasKitBaseUrl: "/create/canvaskit/",
  fontFallbackBaseUrl: "/create/assets/font-fallback/"
};
_flutter.loader.load({config: configuration, onEntrypointLoaded: async function(initializer) {
  const runner = await initializer.initializeEngine(configuration);
  document.getElementById("creator-loading").remove();
  await runner.runApp();
}});
'''


def _without_source_map(data: bytes) -> bytes:
    return re.sub(rb"(?m)^//# sourceMappingURL=[^\r\n]*(?:\r?\n|$)", b"", data)


def font_notices() -> bytes:
    directory = REPO / "assets/fonts/licenses"
    manifest_path = directory / "manifest.json"
    if _linked(directory) or _linked(manifest_path):
        raise CreatorBuildError("Font licence evidence cannot be a link")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    families = manifest["families"]
    if {family["license_file"] for family in families} != FONT_LICENSES:
        raise CreatorBuildError("Font licence evidence does not match the reviewed font set")
    notices = []
    for family in sorted(families, key=lambda item: item["family"]):
        path = directory / family["license_file"]
        if _linked(path):
            raise CreatorBuildError("Font licence evidence cannot be a link")
        data = path.read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() != family["license_sha256_lf"]:
            raise CreatorBuildError("Font licence evidence hash mismatch")
        notices.append(f"=== {family['family']} ===\n\n".encode() + data.rstrip(b"\n") + b"\n")
    static_files = creator_static_files()
    roboto = static_files["font-licenses/Roboto-APACHE-2.0.txt"]
    notices.append(b"=== Roboto ===\n\nCopyright 2011 Google Inc. All Rights Reserved.\n\n" + roboto.rstrip(b"\n") + b"\n")
    symbols = static_files["font-licenses/NotoSansSymbols-OFL.txt"]
    notices.append(b"=== Noto Sans Symbols ===\n\n" + symbols.rstrip(b"\n") + b"\n")
    return b"\n".join(notices)


def creator_static_files() -> dict[str, bytes]:
    result = {}
    for name, (source, digest) in CREATOR_FILES.items():
        path = REPO / source
        if _linked(path) or path.absolute() != path.resolve() or not path.is_file():
            raise CreatorBuildError("Creator font and licence sources must be ordinary local files")
        data = path.read_bytes()
        if name.endswith(".txt"):
            data = data.replace(b"\r\n", b"\n")
        if hashlib.sha256(data).hexdigest() != digest:
            raise CreatorBuildError(f"Creator font/licence source hash mismatch: {name}")
        result[name] = data
    return result


def validate_runtime_assets(files: dict[str, bytes]) -> None:
    for name in APP_TERMS:
        asset = "assets/" + name
        if asset in files and files[asset].replace(b"\r\n", b"\n") != (REPO / name).read_bytes().replace(b"\r\n", b"\n"):
            raise CreatorBuildError(f"Creator license asset differs from the project: {name}")
    try:
        fonts = json.loads(files["assets/FontManifest.json"])
        if not isinstance(fonts, list) or not any(font["family"] == "Figtree" for font in fonts):
            raise ValueError("Bundled Figtree UI font is required")
        if [font for font in fonts if font["family"] == "Roboto"] != [ROBOTO_MANIFEST]:
            raise ValueError("The pinned local Roboto fallback must be declared exactly once")
        for family in fonts:
            for font in family["fonts"]:
                asset = "assets/" + font["asset"]
                if asset not in RUNTIME | CREATOR_FILES.keys() or asset not in files:
                    raise ValueError("Font manifest refers to a missing or unrecognized asset")
        if "assets/AssetManifest.json" in files:
            manifest = json.loads(files["assets/AssetManifest.json"])
            if not isinstance(manifest, dict):
                raise ValueError("Asset manifest must be an object")
            for variants in manifest.values():
                if not isinstance(variants, list):
                    raise ValueError("Asset manifest variants must be a list")
                for variant in variants:
                    asset = "assets/" + variant
                    if asset not in RUNTIME or asset not in files:
                        raise ValueError("Asset manifest refers to a missing or unrecognized asset")
    except (ValueError, TypeError, KeyError) as exc:
        raise CreatorBuildError(f"Invalid creator runtime asset manifest: {exc}") from exc


def load_package(directory: Path, *, replacing: bool = False) -> dict[str, bytes]:
    """Verify the exact publication receipt and file bytes before a site copy."""
    paths = tree_files(directory, PACKAGE_FILES)
    if RECEIPT not in paths:
        raise CreatorBuildError("Creator package is incomplete; rebuild with tool/build_skin_creator.py")
    try:
        receipt = json.loads(paths[RECEIPT].read_text(encoding="utf-8"))
    except (OSError, UnicodeError, ValueError) as exc:
        raise CreatorBuildError("Invalid creator build receipt") from exc
    # Allow overwriting a verified schema 1 output, never using it as build input.
    legacy = replacing and isinstance(receipt, dict) and receipt.get("schema_version") == 1
    shell = SHELL_FILES - {"lampetia-licenses.txt"} if legacy else SHELL_FILES
    if not (REQUIRED | shell | CREATOR_FILES.keys()) <= paths.keys():
        raise CreatorBuildError("Creator package is incomplete; rebuild with tool/build_skin_creator.py")
    fields = {"schema_version", "target", "base_href", "files"}
    if not legacy:
        fields.add("creator_inputs_sha256")
    if (not isinstance(receipt, dict) or set(receipt) != fields
            or receipt.get("schema_version") != (1 if legacy else 2) or receipt.get("target") != TARGET
            or receipt.get("base_href") != BASE or not isinstance(receipt.get("files"), dict)
            or set(receipt["files"]) != paths.keys() - {RECEIPT}):
        raise CreatorBuildError("Creator build receipt does not match the publication contract")
    inputs = receipt.get("creator_inputs_sha256")
    if inputs is not None and (not isinstance(inputs, str) or not re.fullmatch(r"[a-f0-9]{64}", inputs)):
        raise CreatorBuildError("Invalid creator input digest")
    result = {name: path.read_bytes() for name, path in paths.items()}
    for name, digest in receipt["files"].items():
        if digest != hashlib.sha256(result[name]).hexdigest():
            raise CreatorBuildError(f"Creator build receipt hash mismatch: {name}")
    if any(result[name] != data for name, data in creator_static_files().items()):
        raise CreatorBuildError("Creator fallback font/licence does not match the pinned publication source")
    if legacy:
        valid_shell = ("lampetia-licenses.txt" not in paths
                       and receipt["files"]["index.html"] == "ddf4c15159e5ed6ec55cbec89ab7dcaf1cdafea0eaf073bfc230f0548a3e615e"
                       and receipt["files"]["creator.css"] == "23ab22cb8539deb3f9926f801bd7007492ec69981b31ceda4cc3c35b0fcfea54")
    else:
        valid_shell = (result["index.html"] == INDEX.encode() and result["creator.css"] == CSS.encode()
                       and result["lampetia-licenses.txt"] == lampetia_licenses())
    if not valid_shell or result["font-licenses.txt"] != font_notices():
        raise CreatorBuildError("Creator shell does not match the local-only publication contract")
    try:
        script = result["creator_bootstrap.js"].decode("utf-8")
    except UnicodeError as exc:
        raise CreatorBuildError("Creator bootstrap must be UTF-8") from exc
    if script != bootstrap(_build_config(script)):
        raise CreatorBuildError("Creator bootstrap does not match the local-only publication contract")
    validate_runtime_assets(result)
    return result


def package_creator(source: Path, output: Path, *, inputs_sha256: str | None = None) -> Path:
    paths = tree_files(source, RUNTIME | OMITTED)
    if not (REQUIRED | {"flutter_bootstrap.js"}) <= paths.keys():
        raise CreatorBuildError("Flutter creator build is incomplete")
    try:
        config = _build_config(paths["flutter_bootstrap.js"].read_text(encoding="utf-8"))
    except UnicodeError as exc:
        raise CreatorBuildError("Flutter bootstrap must be UTF-8") from exc
    files = {name: _without_source_map(path.read_bytes()) if name.endswith(".js") else path.read_bytes()
             for name, path in paths.items() if name in RUNTIME}
    try:
        font_manifest = json.loads(files["assets/FontManifest.json"])
        if not isinstance(font_manifest, list) or any(font["family"] == "Roboto" for font in font_manifest):
            raise ValueError("Expected the application font manifest without a Roboto override")
        font_manifest.append(ROBOTO_MANIFEST)
        files["assets/FontManifest.json"] = json.dumps(font_manifest, separators=(",", ":")).encode()
    except (ValueError, TypeError, KeyError) as exc:
        raise CreatorBuildError(f"Invalid creator runtime asset manifest: {exc}") from exc
    files.update(creator_static_files())
    files.update({"index.html": INDEX.encode(), "creator.css": CSS.encode(), "lampetia-licenses.txt": lampetia_licenses(),
                  "creator_bootstrap.js": bootstrap(config).encode(), "font-licenses.txt": font_notices()})
    validate_runtime_assets(files)
    receipt = {"schema_version": 2, "target": TARGET, "base_href": BASE,
               "creator_inputs_sha256": inputs_sha256,
               "files": {name: hashlib.sha256(data).hexdigest() for name, data in sorted(files.items())}}
    files[RECEIPT] = (json.dumps(receipt, indent=2) + "\n").encode()
    # Never overwrite source or an arbitrary directory. Existing exact creator
    # packages may be rebuilt; foreign content is preserved and fails closed.
    if (_linked(output) or output.absolute() != output.resolve()
            or not output.resolve().is_relative_to(REPO / "build") or output.resolve() == (REPO / "build")):
        raise CreatorBuildError("Creator output must be a dedicated directory inside this checkout's build/")
    if source.resolve() == output.resolve() or source.resolve().is_relative_to(output.resolve()) or output.resolve().is_relative_to(source.resolve()):
        raise CreatorBuildError("Flutter build and creator package directories must be separate")
    if output.exists():
        old_files = load_package(output, replacing=True)
        for name in old_files.keys() - files.keys():
            (output / name).unlink()
    for name, data in files.items():
        target = output / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    load_package(output)
    return output


def compile_creator(output: Path, flutter: str = "flutter") -> Path:
    inputs = creator_inputs_sha256(REPO)
    raw = REPO / "build/skin-creator-flutter"
    if raw.exists():
        tree_files(raw, RUNTIME | OMITTED)
    command = [flutter, "build", "web", "--release", "--target", TARGET,
               "--base-href", BASE, "--no-web-resources-cdn", "--pwa-strategy=none",
               "--output", str(raw)]
    try:
        subprocess.run(command, cwd=REPO, check=True)
    except (OSError, subprocess.CalledProcessError) as exc:
        raise CreatorBuildError(f"Flutter release build failed: {exc}") from exc
    if creator_inputs_sha256(REPO) != inputs:
        raise CreatorBuildError("Creator inputs changed during compilation; rebuild from the reviewed inputs")
    return package_creator(raw, output, inputs_sha256=inputs)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--flutter", default="flutter", help="Flutter executable (or full flutter.bat path)")
    parser.add_argument("--output", type=Path, default=REPO / "build/skin-creator-web")
    args = parser.parse_args()
    try:
        result = compile_creator(args.output, args.flutter)
    except (CreatorBuildError, OSError) as exc:
        print(f"Skin Creator build failed: {exc}", file=sys.stderr)
        return 1
    print(f"Built local-only Skin Creator package: {result}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
