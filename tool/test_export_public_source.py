# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Source publication boundary tests. Git and the Python standard library only."""
from __future__ import annotations

from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

if __package__:
    from . import export_public_source as source
else:
    import export_public_source as source


MANIFEST = (source.ROOT / source.MANIFEST).read_text(encoding="ascii").splitlines()


class PublicSourcePolicyTests(unittest.TestCase):
    def test_checkout_includes_all_tracked_app_inputs(self):
        tracked = source._git("ls-files", "-z").decode().split("\0")
        # Also works while the reviewed files are newly added in the working tree.
        entries = dict.fromkeys(set(tracked) | set(MANIFEST), ("100644", ""))
        source._check_paths(entries, MANIFEST)
        for path in MANIFEST:
            with self.subTest(path=path):
                source._check_content(path, (source.ROOT / path).read_bytes())

    def test_unsafe_or_unrelated_paths_cannot_be_added_to_allowlist(self):
        for path in (
            "lib/../secret.dart", "lib/a\\b.dart", "lib/COM1.dart", "lib/file.dart:more.dart",
            "lib/.env", "lib/a//b.dart", "/lib/extra.dart", "lib/AUX/X.dart", "lib/MAIN.dart",
            "lib/main.dart", "lib/notes.txt", "android/key.properties", "android/secrets/values.xml",
            "assets/id.pem", "assets/owner-token.json",
            "assets/signing/upload.jks", "website/releases/release.json", "docs/design/private.png",
            "tool/release.py", "test/smoke_test.dart", "examples/photo.png", ".git/config",
        ):
            with self.subTest(path=path), self.assertRaises(ValueError):
                selected = sorted(MANIFEST + [path])
                source._check_paths(dict.fromkeys(selected, ("100644", "")), selected)

    def test_expected_regular_blobs_and_complete_application(self):
        entries = dict.fromkeys(MANIFEST, ("100644", ""))
        for mode in ("120000", "160000", "040000"):
            with self.subTest(mode=mode), self.assertRaisesRegex(ValueError, "regular file"):
                source._check_paths({**entries, "lib/main.dart": (mode, "")}, MANIFEST)
        for name in ("lib/new.dart", "assets/images/new.png", "android/new.kt", "website/extra.js"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "missing source"):
                source._check_paths({**entries, name: ("100644", "")}, MANIFEST)
        for name in ("LICENSE", "NOTICE.md", "lib/main.dart", "tool/build_skin_creator.py"):
            reduced = [path for path in MANIFEST if path != name]
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "missing source"):
                source._check_paths(dict.fromkeys(reduced, ("100644", "")), reduced)

    def test_unsafe_contents(self):
        for payload in (
            b"-----BEGIN OPENSSH " + b"PRIVATE KEY-----", b'{"apiKey":"test-value"}',
            b"STORE_PASSWORD=not-a-real-password", b"https://sample:secret@host.test/path",
            b"const token = 'example';", rb"C:\Users" + rb"\example\file", b"/home/" + b"example/checkout",
            b"version https://git-lfs.github.com/spec/v1", b"\x00secret", b"",
        ):
            with self.subTest(payload=payload), self.assertRaises(ValueError):
                source._check_content("lib/app.dart", payload)
        with self.assertRaises(ValueError):
            source._check_content("LICENSE", b"Abbreviated license")
        with self.assertRaises(ValueError):
            source._check_content("assets/brand/icon.png", b"password=example")
        with self.assertRaises(ValueError):
            source._check_content("assets/icon.png", source.BINARY_HEADERS[".png"] + b"/home/" + b"example/a")


class CommittedExportTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Two commits in a throwaway repo exercise HEAD, a pinned ref, local edits
        # and a tracked non-public file, independently of the caller's Git index.
        build = source.ROOT / "build"
        build.mkdir(exist_ok=True)
        tmp = tempfile.TemporaryDirectory(dir=build, prefix="source-export-test-")
        cls.addClassCleanup(tmp.cleanup)
        cls.repo = Path(tmp.name)
        licenses = {path: (source.ROOT / path).read_bytes() for path in source.LICENSE_SHA256}
        root = patch.object(source, "ROOT", cls.repo)
        root.start()
        cls.addClassCleanup(root.stop)

        def git(*args):
            return subprocess.check_output(
                ["git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                 "-c", "core.autocrlf=false", "-c", "core.hooksPath=disabled-hooks",
                 "-c", "commit.gpgsign=false", *args], cwd=cls.repo)

        git("init", "--quiet")
        for path in MANIFEST:
            file = cls.repo / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(source.BINARY_HEADERS.get(file.suffix, b"fixture\n"))
        (cls.repo / source.MANIFEST).write_bytes(("\n".join(MANIFEST) + "\n").encode())
        for path, data in licenses.items():
            (cls.repo / path).write_bytes(data)
        (cls.repo / "docs/private.txt").write_bytes(b"developer-only\n")
        git("add", "--force", "--", *MANIFEST, "docs/private.txt")
        git("commit", "--quiet", "-m", "Original source")
        cls.first = git("rev-parse", "HEAD").decode().strip()
        (cls.repo / "lib/main.dart").write_bytes(b"changed\n")
        git("commit", "--quiet", "-am", "Change an app file")
        (cls.repo / source.MANIFEST).write_bytes(b"docs/private.txt\n")
        (cls.repo / "lib/main.dart").write_bytes(b"local edit\n")

    def test_exact_ref_dirty_checkout_and_identical_bytes(self):
        one = self.repo / "out/one.zip"
        two = self.repo / "out/two.zip"
        source.export_source(self.first, one)
        source.export_source("HEAD~1", two)
        self.assertEqual(one.read_bytes(), two.read_bytes())
        source.verify_source(self.first, two)
        with zipfile.ZipFile(one) as archive:
            self.assertEqual(archive.namelist(), MANIFEST + ["SOURCE_REVISION"])
            self.assertEqual(archive.read("SOURCE_REVISION"), (self.first + "\n").encode())
            self.assertEqual(archive.read("lib/main.dart"), b"fixture\n")
        with self.assertRaises(ValueError):
            source.verify_source("HEAD", one)
        source.export_source("HEAD", two)
        with zipfile.ZipFile(two) as archive:
            self.assertEqual(archive.read("lib/main.dart"), b"changed\n")

    def test_tampering_and_failed_export(self):
        path = self.repo / "damaged.zip"
        source.export_source("HEAD", path)
        data = path.read_bytes()
        for altered in (data[:-1], data + b"hidden", data.replace(b"changed", b"altered")):
            path.write_bytes(altered)
            with self.assertRaises(ValueError):
                source.verify_source("HEAD", path)
        with self.assertRaises(ValueError):
            source.export_source("missing-ref", path)
        self.assertEqual(path.read_bytes(), altered)


if __name__ == "__main__":
    unittest.main()
