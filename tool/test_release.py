# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Release boundary tests, independent of the installed Flutter toolchain."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile

if __package__:
    from . import release
else:
    import release


class ReleaseTests(unittest.TestCase):
    def test_native_apps_must_include_exact_code_and_artwork_terms(self):
        names = ("LICENSE", "licenses/Lampetia-artwork.txt")
        with zipfile.ZipFile(self.root / "source.zip", "w") as source:
            for name in names:
                source.writestr(name, name + "\n")
            for platform, prefix in (("android", "assets/"), ("windows", "data/")):
                for changed in (None, *names, "missing"):
                    with self.subTest(platform=platform, changed=changed):
                        path = self.root / "app.zip"
                        with zipfile.ZipFile(path, "w") as app:
                            for name in names:
                                if changed != "missing":
                                    text = "altered" if name == changed else name + "\r\n"
                                    app.writestr(prefix + "flutter_assets/" + name, text)
                        if changed:
                            with self.assertRaisesRegex(ValueError, "Missing or mismatched"):
                                release.verify_app_terms(path, platform, source)
                        else:
                            release.verify_app_terms(path, platform, source)

    def test_release_terms_ignore_only_windows_line_endings(self):
        names = ("LICENSE", "NOTICE.md", "licenses/Lampetia-artwork.txt")
        with zipfile.ZipFile(self.root / "source.zip", "w") as source:
            for name in names:
                source.writestr(name, b"Original\nterms\n")
            for changed in (None, *names):
                with self.subTest(changed=changed), zipfile.ZipFile(self.root / "notices.zip", "w") as notices:
                    for name in names:
                        text = b"Altered\r\nterms\r\n" if name == changed else b"Original\r\nterms\r\n"
                        notices.writestr("LICENSE.txt" if name == "LICENSE" else name, text)
                    if changed:
                        with self.assertRaisesRegex(ValueError, "Release terms differ"):
                            release.verify_release_terms(source, notices)
                    else:
                        release.verify_release_terms(source, notices)

    def test_flutter_binaries_reject_local_build_paths(self):
        private = self.root / "example folder"
        target = self.root / "runtime.zip"
        for entry in ("lib/arm64-v8a/libapp.so", "data/app.so"):
            for path in (private.as_uri(), private.as_posix(), str(private)):
                for encoding in ("utf-8", "utf-16le"):
                    with zipfile.ZipFile(target, "w") as archive:
                        archive.writestr(entry, (path.upper() + "/app/.dart_tool/hooks.dart").encode(encoding))
                    with self.assertRaisesRegex(ValueError, "neutral"):
                        release.check_runtime_paths(target, (private,))
        with zipfile.ZipFile(target, "w") as archive:
            archive.writestr("data/app.so", b"file:///build/app/.dart_tool/hooks.dart")
        release.check_runtime_paths(target, (private,))

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def runtime(self):
        folder = self.root / "runtime"
        (folder / "data").mkdir(parents=True)
        (folder / "solar_time.exe").write_bytes(b"MZ runtime")
        (folder / "data/app.so").write_bytes(b"AOT")
        return folder

    def test_rejects_private_source_and_symbols(self):
        for name in ("main.dart", "app.pdb", "owner.jks", "settings.json"):
            with self.subTest(name=name):
                folder = self.runtime() if not (self.root / "runtime").exists() else self.root / "runtime"
                (folder / name).write_bytes(b"private")
                with self.assertRaises(ValueError):
                    release.windows_payload(folder)
                (folder / name).unlink()

    def test_rejects_jit_payload(self):
        folder = self.runtime()
        (folder / "data/kernel_blob.bin").write_bytes(b"source")
        with self.assertRaises(ValueError):
            release.windows_payload(folder)

    def test_rejects_arbitrary_nested_data(self):
        folder = self.runtime()
        for name in ("private-settings.json", "application-source.zip"):
            path = folder / "data" / name
            path.write_bytes(b"private")
            with self.assertRaises(ValueError):
                release.windows_payload(folder)
            path.unlink()

    def test_requires_aot_binary(self):
        folder = self.runtime()
        (folder / "data/app.so").unlink()
        with self.assertRaises(ValueError):
            release.windows_payload(folder)

    def test_existing_notices_rejects_stale_or_private_entries(self):
        notice = self.root / "NOTICE.txt"
        notice.write_bytes(b"correct licence")
        for name in ("LICENSE.txt", "private-source.dart"):
            archive_path = self.root / (name + ".zip")
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr(name, b"private")
            with self.assertRaises(ValueError):
                release.verify_notice_archive(archive_path, {"LICENSE.txt": notice})

    def test_existing_notices_rejects_hidden_duplicate(self):
        notice = self.root / "NOTICE.txt"
        notice.write_bytes(b"correct licence")
        archive_path = self.root / "duplicate.zip"
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(archive_path, "w") as archive:
                archive.writestr("LICENSE.txt", b"private source hidden in earlier entry")
                archive.writestr("LICENSE.txt", notice.read_bytes())
        with self.assertRaises(ValueError):
            release.verify_notice_archive(archive_path, {"LICENSE.txt": notice})

    def test_zip_is_deterministic_and_refuses_overwrite(self):
        folder = self.runtime()
        files = release.windows_payload(folder)
        one, two = self.root / "one.zip", self.root / "two.zip"
        release.zip_files(one, files)
        release.zip_files(two, dict(reversed(list(files.items()))))
        self.assertEqual(one.read_bytes(), two.read_bytes())
        with self.assertRaises(ValueError):
            release.zip_files(one, files)
        with zipfile.ZipFile(one) as archive:
            self.assertEqual(archive.namelist(), sorted(files))

    def test_version_requires_alpha_and_build(self):
        for value in ("1.0.0", "1.0.0+1", "1.0.0-beta.1+2"):
            (self.root / "pubspec.yaml").write_text("version: " + value)
            with self.assertRaises(ValueError):
                release.version(self.root)
        (self.root / "pubspec.yaml").write_text("version: 1.0.0-alpha.1+2")
        self.assertEqual(release.version(self.root), "1.0.0-alpha.1+2")

    def release_records(self):
        names = release.filenames("1.0.0-alpha.2+6")
        records = []
        for platform, name in names.items():
            path = self.root / name
            if platform == "checksums":
                path.write_bytes(release.checksums(records))
            else:
                path.write_bytes(platform.encode())
            records.append(release.artifact_record(platform, path))
        return {"source_commit": "a" * 40, "version": "1.0.0-alpha.2+6", "artifacts": records}

    def test_verifier_detects_tamper(self):
        manifest = self.release_records()
        expected = set(release.filenames(manifest["version"]))
        release.validate_records(manifest, self.root, expected)
        (self.root / "Chrono-Lampetia-source.zip").write_bytes(b"tamper")
        with self.assertRaisesRegex(ValueError, "hash/size"):
            release.validate_records(manifest, self.root, expected)

    def test_verifier_rejects_missing_or_duplicate_source(self):
        manifest = self.release_records()
        records = manifest["artifacts"]
        records.remove(next(r for r in records if r["platform"] == "source"))
        for _ in range(2):
            release.write_json(self.root / "release.json", manifest)
            with self.assertRaisesRegex(ValueError, "Incomplete or duplicate"):
                release.verify(self.root)
            records.append(records[0])

    def test_rejects_incomplete_checksum_list_even_with_updated_metadata(self):
        manifest = self.release_records()
        path = self.root / "SHA256SUMS"
        path.write_bytes(release.checksums(manifest["artifacts"][:2]))
        manifest["artifacts"][-1] = release.artifact_record("checksums", path)
        release.write_json(self.root / "release.json", manifest)
        with self.assertRaisesRegex(ValueError, "checksum list"):
            release.verify(self.root)

    def test_verifier_rejects_parent_path(self):
        manifest = self.release_records()
        manifest["artifacts"][0]["filename"] = "../secret.zip"
        release.write_json(self.root / "release.json", manifest)
        with self.assertRaisesRegex(ValueError, "filename"):
            release.verify(self.root)

    def test_displayed_version_and_guide_match_release(self):
        app_version = release.version(release.ROOT)
        brand = release.ROOT / "lib/src/core/brand/app_brand.dart"
        self.assertIn(f"version = '{app_version}'", brand.read_text(encoding="utf-8"))
        guide = release.ROOT / "docs/release-user-guide.txt"
        self.assertIn(app_version, guide.read_text(encoding="utf-8"))

    def test_source_snapshot_rejects_changed_source(self):
        source = self.root / "source"
        source.mkdir()
        (source / "pubspec.yaml").write_text("version: 1.0.0-alpha.1+2")
        (source / "pubspec.lock").write_text("locked")
        (source / "main.dart").write_text("original")
        release.write_json(self.root / "source-source.json", {
            "version": "1.0.0-alpha.1+2", "pubspec_lock_sha256": release.digest(source / "pubspec.lock"),
            "source_files": {"main.dart": release.digest(source / "main.dart")}})
        release.source_info(source)
        (source / "main.dart").write_text("changed")
        with self.assertRaises(ValueError):
            release.source_info(source)

    def test_source_snapshot_rejects_new_assets(self):
        source = self.root / "source"
        (source / "assets/skins").mkdir(parents=True)
        (source / "pubspec.yaml").write_text("version: 1.0.0-alpha.1+2")
        (source / "pubspec.lock").write_text("locked")
        release.write_json(self.root / "source-source.json", {
            "version": "1.0.0-alpha.1+2", "pubspec_lock_sha256": release.digest(source / "pubspec.lock"),
            "source_files": {}})
        (source / "assets/skins/private-settings.json").write_text("private")
        with self.assertRaises(ValueError):
            release.source_info(source)

    def test_partial_native_abi_is_not_claimed_as_supported(self):
        apk = self.root / "release.apk"
        with zipfile.ZipFile(apk, "w") as archive:
            for abi in ("arm64-v8a", "armeabi-v7a", "x86_64"):
                archive.writestr(f"lib/{abi}/libapp.so", b"AOT")
                archive.writestr(f"lib/{abi}/libflutter.so", b"engine")
            archive.writestr("lib/x86/libdatastore_shared_counter.so", b"supplemental")
        supported, supplemental = release.apk_architectures(apk)
        self.assertEqual(supported, ["arm64-v8a", "armeabi-v7a", "x86_64"])
        self.assertEqual(supplemental, ["x86"])


if __name__ == "__main__":
    unittest.main()
