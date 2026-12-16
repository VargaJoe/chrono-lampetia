# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
"""Publication-boundary checks; no Flutter, network or browser required."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import build_skin_creator as creator


def write_raw_fixture(directory: Path) -> Path:
    for name in creator.REQUIRED | {"flutter_bootstrap.js", "version.json", "flutter_service_worker.js",
                                    "canvaskit/canvaskit.js.symbols"}:
        target = directory / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(b"synthetic compiled/runtime fixture")
    config = {"engineRevision": "a" * 40, "builds": [{
        "compileTarget": "dart2js", "renderer": "canvaskit", "mainJsPath": "main.dart.js"}]}
    (directory / "flutter_bootstrap.js").write_text(
        "_flutter.buildConfig = " + json.dumps(config) + ";", encoding="utf-8")
    (directory / "flutter.js").write_bytes(b"compiled loader\n//# sourceMappingURL=flutter.js.map\n")
    (directory / "assets/FontManifest.json").write_text(json.dumps([
        {"family": "Figtree", "fonts": [{"asset": "assets/fonts/Figtree-Regular.ttf"}]}]), encoding="utf-8")
    return directory


class CreatorBuildTests(unittest.TestCase):
    def test_flutter_license_assets_match_project_and_reject_stale_terms(self):
        manifest = {}
        for name in creator.APP_TERMS:
            asset = self.raw / "assets" / name
            asset.parent.mkdir(exist_ok=True, parents=True)
            asset.write_bytes((creator.REPO / name).read_bytes())
            manifest[name] = [name]
        (self.raw / "assets/AssetManifest.json").write_text(json.dumps(manifest), encoding="utf-8")
        creator.package_creator(self.raw, self.output)
        files = creator.load_package(self.output)
        for name in creator.APP_TERMS:
            self.assertEqual(files["assets/" + name], (creator.REPO / name).read_bytes())
        (self.raw / "assets/LICENSE").write_bytes(b"old terms")
        with self.assertRaisesRegex(creator.CreatorBuildError, "license asset differs"):
            creator.package_creator(self.raw, self.output)

    def setUp(self):
        (creator.REPO / "build").mkdir(exist_ok=True)
        self.tmp = tempfile.TemporaryDirectory(prefix="creator-package-test-", dir=creator.REPO / "build")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.raw = write_raw_fixture(self.root / "raw")
        self.output = self.root / "package"

    def test_package_is_allowlisted_local_only_and_reproducible(self):
        creator.package_creator(self.raw, self.output)
        first = creator.load_package(self.output)
        creator.package_creator(self.raw, self.output)
        self.assertEqual(first, creator.load_package(self.output))
        self.assertEqual(set(first), creator.REQUIRED | creator.SHELL_FILES | creator.CREATOR_FILES.keys() | {creator.RECEIPT})
        self.assertNotIn(b"sourceMappingURL", first["flutter.js"])
        self.assertNotIn(b"google", first["index.html"] + first["creator_bootstrap.js"])
        self.assertIn(b'canvasKitBaseUrl: "/create/canvaskit/"', first["creator_bootstrap.js"])
        self.assertIn(b"useLocalCanvasKit", first["creator_bootstrap.js"])
        self.assertIn(b"fontFallbackBaseUrl", first["creator_bootstrap.js"])
        self.assertIn(b"initializeEngine(configuration)", first["creator_bootstrap.js"])
        self.assertIn("'wasm-unsafe-eval'", creator.CSP)
        # XFile reads browser-selected files through fetch(blob:...). Permit
        # those local object URLs without granting external HTTP(S) connections.
        self.assertIn("connect-src 'self' blob:;", creator.CSP)
        self.assertNotIn("'unsafe-eval'", creator.CSP)
        self.assertNotIn("http:", creator.CSP)
        self.assertNotIn("https:", creator.CSP)
        self.assertNotIn("blob:", creator.CSP.split("script-src", 1)[1].split(";", 1)[0])

    def test_licences_and_source_links_are_pinned_to_the_reviewed_web_package(self):
        creator.package_creator(self.raw, self.output)
        files = creator.load_package(self.output)
        for name in ("NOTICE.md", "LICENSE", "licenses/Lampetia-artwork.txt"):
            self.assertIn((creator.REPO / name).read_bytes().replace(b"\r\n", b"\n"),
                          files["lampetia-licenses.txt"])
        self.assertIn(b'/hu/#source', files["index.html"])
        self.assertIn(b'/en/#source', files["index.html"])
        forged = b"changed terms"
        (self.output / "lampetia-licenses.txt").write_bytes(forged)
        receipt = json.loads(files[creator.RECEIPT])
        receipt["files"]["lampetia-licenses.txt"] = hashlib.sha256(forged).hexdigest()
        (self.output / creator.RECEIPT).write_text(json.dumps(receipt), encoding="utf-8")
        with self.assertRaisesRegex(creator.CreatorBuildError, "shell"):
            creator.load_package(self.output)

    def test_creator_receipt_binds_compiled_inputs_and_detects_changes_during_build(self):
        digest = creator.creator_inputs_sha256(creator.REPO)
        self.assertRegex(digest, r"^[0-9a-f]{64}$")
        with patch.object(creator, "creator_inputs_sha256", side_effect=[digest, "0" * 64]), \
                patch.object(creator.subprocess, "run"), \
                self.assertRaisesRegex(creator.CreatorBuildError, "changed during compilation"):
            creator.compile_creator(self.output)
        self.assertFalse(self.output.exists())
        creator.package_creator(self.raw, self.output, inputs_sha256=digest)
        receipt = json.loads(creator.load_package(self.output)[creator.RECEIPT])
        self.assertEqual(receipt["creator_inputs_sha256"], digest)
        receipt["creator_inputs_sha256"] = "invalid"
        (self.output / creator.RECEIPT).write_text(json.dumps(receipt), encoding="utf-8")
        with self.assertRaisesRegex(creator.CreatorBuildError, "input digest"):
            creator.load_package(self.output)

    def test_local_roboto_is_injected_with_pinned_bytes_and_apache_notice(self):
        creator.package_creator(self.raw, self.output)
        files = creator.load_package(self.output)
        fonts = json.loads(files["assets/FontManifest.json"])
        self.assertEqual([font for font in fonts if font["family"] == "Roboto"], [creator.ROBOTO_MANIFEST])
        self.assertEqual(files["assets/font-fallback/Roboto-Regular.ttf"][:4], b"\x00\x01\x00\x00")
        for name, (_, digest) in creator.CREATOR_FILES.items():
            self.assertEqual(hashlib.sha256(files[name]).hexdigest(), digest)
        self.assertIn(b"Apache License", files["font-licenses/Roboto-APACHE-2.0.txt"])
        self.assertIn(b"Copyright 2011 Google Inc. All Rights Reserved.", files["font-licenses.txt"])
        self.assertIn(b"Apache License", files["font-licenses.txt"])
        # Injection affects only the publication copy, not Flutter/native input.
        raw_fonts = json.loads((self.raw / "assets/FontManifest.json").read_bytes())
        self.assertFalse(any(font["family"] == "Roboto" for font in raw_fonts))

    def test_noto_symbols_exact_sdk_fallback_path_has_pinned_woff2_and_ofl(self):
        creator.package_creator(self.raw, self.output)
        files = creator.load_package(self.output)
        exact = "assets/font-fallback/notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2"
        self.assertEqual(creator.SYMBOLS_FALLBACK, exact)
        self.assertEqual(files[exact][:4], b"wOF2")
        self.assertEqual(hashlib.sha256(files[exact]).hexdigest(),
                         "08202e258ea583254c036cff46a7077bb5af4f82c41a6c0a6775f6e44d99f1aa")
        notice = files["font-licenses/NotoSansSymbols-OFL.txt"]
        self.assertIn(b"Copyright 2022 The Noto Project Authors", notice)
        self.assertIn(b"SIL OPEN FONT LICENSE Version 1.1", notice)
        self.assertIn(notice.rstrip(b"\n"), files["font-licenses.txt"])

    def test_source_maps_native_binaries_secrets_and_unknown_assets_are_rejected(self):
        for name in ("main.dart.js.map", "source.dart", ".env", "app.exe", "private.json",
                     "assets/assets/skins/private.dart", "assets/assets/images/helio/private.png"):
            with self.subTest(name=name):
                path = self.raw / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b"private")
                with self.assertRaisesRegex(creator.CreatorBuildError, "Unrecognized"):
                    creator.package_creator(self.raw, self.output)
                self.assertFalse(self.output.exists())
                path.unlink()

    def test_missing_runtime_fails_before_output_changes(self):
        (self.raw / "main.dart.js").unlink()
        with self.assertRaisesRegex(creator.CreatorBuildError, "incomplete"):
            creator.package_creator(self.raw, self.output)
        self.assertFalse(self.output.exists())

    def test_missing_or_remote_font_reference_fails_before_output_changes(self):
        for reference in ("https://fonts.example.org/font.ttf", "assets/fonts/Figtree-Medium.ttf"):
            (self.raw / "assets/FontManifest.json").write_text(json.dumps([
                {"family": "Figtree", "fonts": [{"asset": reference}]}]), encoding="utf-8")
            with self.subTest(reference=reference), self.assertRaisesRegex(creator.CreatorBuildError, "asset manifest"):
                creator.package_creator(self.raw, self.output)
            self.assertFalse(self.output.exists())

    def test_receipt_detects_missing_tampered_and_extra_files(self):
        creator.package_creator(self.raw, self.output)
        path = self.output / "main.dart.js"
        original = path.read_bytes()
        path.write_bytes(b"tampered")
        with self.assertRaisesRegex(creator.CreatorBuildError, "hash mismatch"):
            creator.load_package(self.output)
        path.unlink()
        with self.assertRaisesRegex(creator.CreatorBuildError, "incomplete"):
            creator.load_package(self.output)
        path.write_bytes(original)
        (self.output / "private.dart").write_bytes(b"private")
        with self.assertRaisesRegex(creator.CreatorBuildError, "Unrecognized"):
            creator.load_package(self.output)

    def test_forged_shell_receipt_still_rejects_offsite_script(self):
        creator.package_creator(self.raw, self.output)
        path = self.output / "index.html"
        path.write_text('<script src="https://evil.example.org/upload.js"></script>', encoding="utf-8")
        receipt_path = self.output / creator.RECEIPT
        receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
        receipt["files"]["index.html"] = hashlib.sha256(path.read_bytes()).hexdigest()
        receipt_path.write_text(json.dumps(receipt), encoding="utf-8")
        with self.assertRaisesRegex(creator.CreatorBuildError, "shell"):
            creator.load_package(self.output)

    def test_unreviewed_flutter_target_or_paths_fail_closed(self):
        for config in (
            {"engineRevision": "a" * 40, "builds": [{"compileTarget": "dart2wasm", "renderer": "skwasm"}]},
            {"engineRevision": "a" * 40, "builds": [{"compileTarget": "dart2js", "renderer": "canvaskit", "mainJsPath": "https://evil.example.org/main.js"}]},
        ):
            with self.subTest(config=config), self.assertRaises(creator.CreatorBuildError):
                creator._build_config("_flutter.buildConfig = " + json.dumps(config) + ";")

    def test_foreign_output_is_preserved_and_output_cannot_overlap_raw(self):
        self.output.mkdir()
        foreign = self.output / "private.dart"
        foreign.write_bytes(b"private")
        with self.assertRaises(creator.CreatorBuildError):
            creator.package_creator(self.raw, self.output)
        self.assertEqual(foreign.read_bytes(), b"private")
        with self.assertRaises(creator.CreatorBuildError):
            creator.package_creator(self.raw, self.raw)
        with self.assertRaises(creator.CreatorBuildError):
            creator.package_creator(self.raw, self.raw / "child")

    def test_symlink_files_and_directories_are_rejected(self):
        external = self.root / "private.dart"
        external.write_bytes(b"private")
        link = self.raw / "main.dart.js"
        link.unlink()
        try:
            link.symlink_to(external)
        except OSError as exc:
            self.skipTest(f"Host does not permit creating symlinks: {exc}")
        with self.assertRaisesRegex(creator.CreatorBuildError, "symbolic"):
            creator.package_creator(self.raw, self.output)
        link.unlink()
        link.write_bytes(b"compiled")
        linked_dir = self.raw / "private"
        linked_dir.symlink_to(self.root / "elsewhere", target_is_directory=True)
        with self.assertRaisesRegex(creator.CreatorBuildError, "symbolic"):
            creator.package_creator(self.raw, self.output)


if __name__ == "__main__":
    unittest.main(verbosity=2)
