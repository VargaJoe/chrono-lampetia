# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
"""Release-boundary tests; no browser, network, Flutter or dependencies needed."""
from __future__ import annotations

import hashlib
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import runpy
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.parse import unquote, urljoin, urlsplit
from xml.etree import ElementTree
import zipfile

import build
from tool import build_skin_creator as creator

GITHUB_RELEASE = f"https://github.com/VargaJoe/chrono-lampetia/releases/download/v{build.VERSION.split('+')[0]}/"


class Page(HTMLParser):
    def __init__(self, source):
        super().__init__(convert_charrefs=True)
        self.tags = []
        self.ids = set()
        self.feed(source)

    def handle_starttag(self, tag, attrs):
        values = dict(attrs)
        self.tags.append((tag, values))
        if "id" in values:
            self.ids.add(values["id"])


class WebsiteTests(unittest.TestCase):
    def setUp(self):
        (build.REPO / "build").mkdir(exist_ok=True)
        self.tmp = tempfile.TemporaryDirectory(prefix="chrono-site-test-", dir=build.REPO / "build")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.manifest = self.root / "manifest.json"
        self.records = []
        self.commit = "a" * 40
        for platform, filename in build.REQUIRED_DOWNLOADS.items():
            path = self.root / filename
            if platform == "source":
                with zipfile.ZipFile(path, "w") as archive:
                    archive.writestr("SOURCE_REVISION", self.commit + "\n")
            elif platform == "checksums":
                path.write_bytes("".join(f'{r["sha256"]}  {r["filename"]}\n'
                                         for r in sorted(self.records, key=lambda x: x["filename"])).encode())
            else:
                path.write_bytes(f"synthetic binary fixture for {platform}".encode())
            record = {"platform": platform, "filename": filename, "size": path.stat().st_size,
                      "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                      "url": f"https://downloads.example.org/{filename}"}
            if platform == "source":
                record.update(source_commit=self.commit, creator_inputs_sha256="b" * 64)
            self.records.append(record)
        self.write_manifest()

    def write_manifest(self, records=None, version=build.VERSION):
        self.manifest.write_text(json.dumps({"version": version, "source_commit": self.commit,
                                             "artifacts": self.records if records is None else records}), encoding="utf-8")

    def load(self, **kwargs):
        return build.load_downloads(self.manifest, environ={}, **kwargs)

    def test_release_uses_exact_manifest_and_ignores_local_download_overrides(self):
        release_dir = self.root / "releases"
        release_dir.mkdir()
        for record in self.records:
            record["url"] = GITHUB_RELEASE + record["filename"]
        self.write_manifest()
        selected = release_dir / f"{build.RELEASE_VERSION}.json"
        shutil.copyfile(self.manifest, release_dir / "99.0.0-alpha.1.json")
        with patch.object(build, "SITE", self.root), patch.dict(
                os.environ, {"CHRONO_ANDROID_URL": "old", "CHRONO_DOWNLOAD_CONFIG": "old"}):
            with self.assertRaises(build.BuildError):
                build.release_downloads()
            shutil.copyfile(self.manifest, selected)
            with self.assertRaisesRegex(build.BuildError, "Skin Studio inputs"):
                build.release_downloads()
            with patch.object(build, "creator_inputs_sha256", return_value="b" * 64):
                self.assertEqual([r["url"] for r in build.release_downloads()],
                                 [r["url"] for r in self.records])
            self.records[0]["url"] = "https://downloads.example.org/unrelated.apk"
            self.write_manifest()
            shutil.copyfile(self.manifest, selected)
            with self.assertRaisesRegex(build.BuildError, "matching GitHub release"):
                build.release_downloads()

    def test_release_provenance_is_optional_and_bound_to_its_filename(self):
        for record in self.records:
            record["url"] = GITHUB_RELEASE + record["filename"]
        extra = dict(self.records[0], platform="provenance", filename="provenance.json", url=None)
        self.records.append(extra)
        selected = self.root / "releases" / f"{build.RELEASE_VERSION}.json"
        selected.parent.mkdir()
        with patch.object(build, "SITE", self.root), patch.object(build, "creator_inputs_sha256", return_value="b" * 64):
            for url in (None, GITHUB_RELEASE + "provenance.json"):
                extra["url"] = url
                self.write_manifest()
                shutil.copyfile(self.manifest, selected)
                self.assertEqual(build.release_downloads()[-1]["url"], url)
            extra["url"] = GITHUB_RELEASE + "different.json"
            self.write_manifest()
            shutil.copyfile(self.manifest, selected)
            with self.assertRaises(build.BuildError):
                build.release_downloads()

    def test_release_rejects_overrides_and_missing_manifest_before_compilation(self):
        output = self.root / "site"
        with patch.object(build, "compile_release_creator") as compile_sdk:
            for args in (["--manifest", str(self.manifest)], ["--config", "override.json"]):
                self.assertEqual(build.main(["--release", "--output", str(output), *args]), 1)
            with patch.object(build, "SITE", self.root):
                self.assertEqual(build.main(["--release", "--output", str(output)]), 1)
            compile_sdk.assert_not_called()
        self.assertFalse(output.exists())

    def test_app_version_drives_tag_and_filenames(self):
        site = self.root / "website"
        site.mkdir()
        shutil.copyfile(build.SITE / "build.py", site / "build.py")
        pubspec = self.root / "pubspec.yaml"
        pubspec.write_text("version: 2.4.0-alpha.38+74\n")
        with patch.object(sys, "path", sys.path.copy()):
            other = runpy.run_path(str(site / "build.py"))
        self.assertEqual(other["VERSION"], "2.4.0-alpha.38+74")
        self.assertEqual(other["RELEASE_VERSION"], "2.4.0-alpha.38")
        self.assertTrue(other["GITHUB_RELEASE"].endswith("/v2.4.0-alpha.38/"))
        self.assertEqual(other["REQUIRED_DOWNLOADS"]["android"],
                         "chrono-lampetia-2.4.0-alpha.38-build.74-android.apk")
        with self.assertRaises(other["BuildError"]):
            other["validate_url"](GITHUB_RELEASE + "notices.zip", "notices")
        for version in ("../../bad+2", "1.0.0", "1.0.0+1\nversion: 2.0.0+1"):
            pubspec.write_text(f"version: {version}\n")
            with self.assertRaises(build.BuildError):
                build.application_version(pubspec)

    def test_release_sdk_must_match_before_running_flutter(self):
        with patch.object(build.shutil, "which", return_value=None), \
                patch.object(build.subprocess, "run") as git, \
                patch.object(build, "sdk_matches", return_value=False), \
                patch.object(build, "compile_creator") as compile_sdk:
            with self.assertRaisesRegex(build.BuildError, "supplied"):
                build.compile_release_creator(self.root / "creator", "missing-flutter")
            git.assert_not_called()
            with self.assertRaisesRegex(build.BuildError, "revision"):
                build.compile_release_creator(self.root / "creator", None)
            self.assertIn(build.FLUTTER_VERSION, git.call_args.args[0])
            compile_sdk.assert_not_called()

    def test_release_uses_installed_sdk_or_cleans_temporary_sdk_after_failure(self):
        installed = str(self.root / "sdk/bin/flutter")
        output = self.root / "creator"
        with patch.object(build.shutil, "which", return_value=installed) as which, \
                patch.object(build.subprocess, "run") as git, \
                patch.object(build, "sdk_matches", return_value=True), \
                patch.object(build, "compile_creator", return_value=output) as compile_sdk:
            self.assertEqual(build.compile_release_creator(output, None), output)
            compile_sdk.assert_called_once_with(output, installed)
            git.assert_not_called()
            which.return_value = None
            for failure in (None, build.CreatorBuildError("failed")):
                compile_sdk.side_effect = failure
                if failure:
                    with self.assertRaises(build.CreatorBuildError):
                        build.compile_release_creator(output, None)
                else:
                    self.assertEqual(build.compile_release_creator(output, None), output)
                checkout = Path(git.call_args.args[0][-1])
                self.assertEqual(Path(compile_sdk.call_args.args[1]).parent, checkout / "bin")
                self.assertFalse(checkout.exists())

    def test_release_gate_verifies_local_source_and_all_five_artifacts(self):
        with patch("tool.export_public_source.verify_source") as verify:
            self.assertEqual(len(self.load(artifact_dir=self.root, require_downloads=True)), 5)
            verify.assert_called_once_with(self.commit, self.root / "Chrono-Lampetia-source.zip")
        with patch("tool.export_public_source.verify_source", side_effect=ValueError("unexpected archive")):
            with self.assertRaisesRegex(build.BuildError, "unexpected archive"):
                self.load(artifact_dir=self.root, require_downloads=True)

    def test_source_revision_must_match_manifest_even_after_rehash(self):
        self.commit = "d" * 40
        self.records[3]["source_commit"] = self.commit
        self.write_manifest()
        with patch("tool.export_public_source.verify_source"):
            with self.assertRaisesRegex(build.BuildError, "revision mismatch"):
                self.load(artifact_dir=self.root)

    def test_release_checksums_guard_the_source_hash_even_without_local_artifacts(self):
        self.records[3]["sha256"] = "0" * 64
        self.write_manifest()
        with self.assertRaisesRegex(build.BuildError, "Checksums"):
            self.load(require_downloads=True)

    def test_mixed_missing_and_incomplete_source_rejected_without_local_bytes(self):
        for index, fields in ((0, {"version": "1.0.0-alpha.1+2"}), (0, {"source_commit": "b" * 40}),
                              (3, {"source_commit": "b" * 40}), (3, {"source_commit": None}),
                              (3, {"creator_inputs_sha256": "bad"}), (3, {"creator_inputs_sha256": None}),
                              (3, {"url": None}), (3, {"filename": "repository.zip"}),
                              (1, {"filename": "Chrono-Lampetia-source.zip"})):
            records = self.records.copy()
            records[index] = dict(records[index], **fields)
            self.write_manifest(records)
            with self.subTest(fields=fields), self.assertRaises(build.BuildError):
                self.load()
        for commit in (None, "a" * 39, "f" * 64):
            self.commit = commit
            self.write_manifest()
            with self.assertRaisesRegex(build.BuildError, "source_commit"):
                self.load()

    def test_previous_downloads_and_filenames_cannot_be_relabelled(self):
        self.write_manifest(version="1.0.0-alpha.1+2")
        with self.assertRaisesRegex(build.BuildError, "version"):
            self.load()
        self.write_manifest()
        for handle in build.PREVIOUS_HANDLES:
            key = "CHRONO_ANDROID_URL"
            url = f"https://mega.nz/file/{handle}#" + "x" * 43
            with self.subTest(key=key), self.assertRaisesRegex(build.BuildError, "Previous alpha"):
                build.load_downloads(self.manifest, environ={key: url})
        with self.assertRaises(build.BuildError):
            build.validate_filename("chrono-lampetia-1.0.0-alpha.1-build.2-android.apk", "android")

    def test_only_reviewed_external_source_shape_allowed(self):
        filename = "Chrono-Lampetia-source.zip"
        host = "https://downloads.example.org/"
        for url in (host + filename, host + "releases/alpha.2/" + filename,
                    "https://mega.nz/file/abcdefgh#" + "x" * 43):
            with self.subTest(url=url):
                self.assertEqual(build.validate_url(url, "source"), url)
                self.assertEqual(build.load_downloads(self.manifest, environ={"CHRONO_SOURCE_URL": url})[3]["url"], url)
        for url in ("https://github.com/owner/project/" + filename, "https://raw.githubusercontent.com/" + filename,
                    "https://codeload.github.com/owner/project/zip/main", "https://gitlab.com/project/" + filename,
                    "https://mega.nz/folder/abcdefgh#folder", "https://mega.nz/file/abcdefgh#short",
                    host + filename + "?redirect=example.org", host + "archive/" + filename,
                    host + "src/" + filename, host + "repo/" + filename, host + "release.git/" + filename,
                    host + "%61rchive/" + filename, host + "main.zip", host + "source.zip", host + "notices.zip"):
            with self.subTest(url=url), self.assertRaises(build.BuildError):
                build.validate_url(url, "source")
        with self.assertRaises(build.BuildError):
            build.validate_url(host + filename, "windows")
        mega = "https://mega.nz/file/abcdefgh#" + "x" * 43
        with self.assertRaisesRegex(build.BuildError, "distinct"):
            build.load_downloads(self.manifest, environ={"CHRONO_SOURCE_URL": mega, "CHRONO_NOTICES_URL": mega})

    def test_localized_source_link_is_visible_and_separate_from_notices_and_no_zip_is_staged(self):
        records = self.load(require_downloads=True)
        output = build.build(self.root / "output", records, origins=build.PUBLIC_ORIGINS)
        for lang, label in (("en", "Download source code (ZIP)"), ("hu", "A forráskód letöltése (ZIP)")):
            document = (output / lang / "index.html").read_text(encoding="utf-8")
            page = Page(document)
            self.assertIn("source", page.ids)
            links = {a["data-download"]: a["href"] for t, a in page.tags if t == "a" and "data-download" in a}
            self.assertEqual(links["source"], records[3]["url"])
            self.assertEqual(links["notices"], records[2]["url"])
            self.assertIn('href="#source"', document)
            self.assertIn(label, document)
            self.assertIn('href="../lampetia-licenses.txt" rel="license"', document)
            self.assertIn("View licences" if lang == "en" else "Licencek megtekintése", document)
            self.assertNotRegex(document, r"\b(?:MPL|MIT|Mozilla Public License)\b")
            self.assertIn(records[3]["sha256"], document)
            self.assertNotIn("alpha.1", document)
        self.assertIn("Chrono-Lampetia-source.zip", (output / "SHA256SUMS.txt").read_text())
        self.assertEqual(build.read_json(output / "downloads.json")["source_commit"], self.commit)
        self.assertFalse(any(output.rglob("*.zip")))
        self.assertFalse(any(output.rglob("*.dart")))

    def test_release_gate_rejects_missing_artifact_and_missing_url(self):
        for records in ([], self.records[:1], [dict(self.records[0], url=None), self.records[1]],
                        self.records[:-1], [r for r in self.records if r["platform"] != "source"]):
            with self.subTest(records=records):
                self.write_manifest(records)
                with self.assertRaisesRegex(build.BuildError, "every mandatory artifact"):
                    self.load(require_downloads=True)

    def test_empty_preview_manifest_has_no_fake_downloads(self):
        self.write_manifest([])
        records = self.load()
        output = build.build(self.root / "output", records)
        for path in (output / "index.html", output / "en/index.html", output / "hu/index.html"):
            page = Page(path.read_text(encoding="utf-8"))
            self.assertIn("source", page.ids)
            self.assertFalse(any("data-download" in attrs for _, attrs in page.tags))
            self.assertFalse(any("download" in attrs.get("class", "").split() for tag, attrs in page.tags if tag == "a"))
        self.assertIn("Download pending", (output / "index.html").read_text(encoding="utf-8"))
        self.assertIn("A letöltés még készül", (output / "hu/index.html").read_text(encoding="utf-8"))

    def test_release_version_must_match_site(self):
        self.write_manifest(version="0.0.0")
        with self.assertRaisesRegex(build.BuildError, "version"):
            self.load()

    def test_platforms_are_unique_and_allowlisted(self):
        for records in ([self.records[0], self.records[0]], [dict(self.records[0], platform="ios")]):
            self.write_manifest(records)
            with self.assertRaisesRegex(build.BuildError, "platform"):
                self.load()

    def test_sha_and_size_are_validated(self):
        for invalid in ({"size": 0}, {"size": -1}, {"size": True}, {"size": "100"},
                        {"sha256": "a" * 63}, {"sha256": "g" * 64}, {"sha256": "<script>"}):
            with self.subTest(invalid=invalid):
                self.write_manifest([dict(self.records[0], **invalid)])
                with self.assertRaises(build.BuildError):
                    self.load()

    def test_real_artifact_sha_and_size_are_compared(self):
        for invalid in ({"size": 999}, {"sha256": "0" * 64}):
            with self.subTest(invalid=invalid):
                self.write_manifest([dict(self.records[0], **invalid)])
                with self.assertRaisesRegex(build.BuildError, "mismatch"):
                    self.load(artifact_dir=self.root)

    def test_missing_binary_fails_explicit_byte_verification(self):
        (self.root / self.records[0]["filename"]).unlink()
        with self.assertRaisesRegex(build.BuildError, "missing"):
            self.load(artifact_dir=self.root)

    def test_unsafe_and_source_filenames_are_rejected(self):
        for filename in ("../app.zip", "C:\\app.zip", "/app.zip", "app source.zip", "app-source.zip", "src.zip", "repo.zip", "app.dart", "app.zip<script>"):
            with self.subTest(filename=filename), self.assertRaises(build.BuildError):
                build.validate_filename(filename, "windows")
        with self.assertRaises(build.BuildError):
            build.validate_filename("app.zip", "android")
        self.assertEqual(build.validate_filename("SHA256SUMS", "checksums"), "SHA256SUMS")
        with self.assertRaises(build.BuildError):
            build.validate_filename("arbitrary", "checksums")

    def test_insecure_private_github_and_source_urls_are_rejected(self):
        invalid = (
            "http://files.example.org/app.zip", "javascript:alert(1)", "//files.example.org/app.zip",
            "https://user:password@files.example.org/app.zip", "https://localhost/app.zip",
            "https://127.0.0.1/app.zip", "https://192.168.1.1/app.zip", "https://[::1]/app.zip",
            "https://nas.local/app.zip", "https://nas.internal/app.zip", "https://files.invalid/app.zip",
            "https://github.com/private/repository/releases/download/alpha/app.zip",
            "https://GITHUB.COM./owner/repo/archive/main.zip", "https://codeload.github.com/owner/repo/zip/main",
            "https://raw.githubusercontent.com/owner/repo/main/file.zip", "https://owner.github.io/app.zip",
            "https://files.example.org/app-source.zip", "https://files.example.org/archive/main.zip",
            "https://files.example.org/%73ource.zip", "https://files.example.org/app.tar.gz",
            "https://files.example.org:8080/app.zip", "https://files.example.org/app.zip\n",
            'https://files.example.org/app.zip"onclick="alert(1)', "https://files.example.org\\@github.com/app.zip",
        )
        for url in invalid:
            with self.subTest(url=url), self.assertRaises(build.BuildError):
                build.validate_url(url)

    def test_github_release_checks_local_artifacts_and_publishes_exact_links_in_both_languages(self):
        for record in self.records:
            record["url"] = GITHUB_RELEASE + record["filename"]
        self.write_manifest()
        with patch("tool.export_public_source.verify_source") as verify:
            records = self.load(artifact_dir=self.root, require_downloads=True)
            verify.assert_called_once_with(self.commit, self.root / "Chrono-Lampetia-source.zip")
        output = build.build(self.root / "output", records)
        expected = {r["platform"]: r["url"] for r in self.records}
        published = build.read_json(output / "downloads.json")["artifacts"]
        self.assertEqual({r["platform"]: r["url"] for r in published}, expected)
        for lang, preview in (("en", "Experimental preview"), ("hu", "Kísérleti előzetes")):
            document = (output / lang / "index.html").read_text(encoding="utf-8")
            links = {a["data-download"]: a for tag, a in Page(document).tags if tag == "a" and "data-download" in a}
            self.assertEqual({kind: a["href"] for kind, a in links.items()}, expected)
            self.assertIn("button", links["android"]["class"].split())
            self.assertNotIn("button", links["windows"]["class"].split())
            self.assertIn(preview, document)
            self.assertNotRegex(document, r"(?i)\bmega\b")

    def test_github_release_requires_exact_url_and_matching_artifact(self):
        for kind, filename in build.REQUIRED_DOWNLOADS.items():
            url = GITHUB_RELEASE + filename
            for other in (*build.ARTIFACT_KINDS, None):
                if other != kind:
                    with self.subTest(kind=kind, other=other), self.assertRaises(build.BuildError):
                        build.validate_url(url, other)
            for invalid in (
                url.replace("https:", "http:"), url.replace("github.com", "user@github.com"),
                url.replace("github.com", "github.com:443"), url.replace("github.com", "github.com."),
                url.replace("github.com", "github.com.example.org"), url.replace("github.com", "files.example.org"),
                url.replace("VargaJoe", "another"), url.replace("/chrono-lampetia/", "/solar-time/"),
                url.replace(f"v{build.RELEASE_VERSION}", "latest"), url.replace("download/", "download/../download/"),
                url.replace("VargaJoe", "%56argaJoe"), url.replace(filename, f"%{ord(filename[0]):02X}" + filename[1:]),
                url + "/", url + "?", url + "#", url + "?download=1", url + "#fragment",
            ):
                with self.subTest(kind=kind, url=invalid), self.assertRaises(build.BuildError):
                    build.validate_url(invalid, kind)

    def test_mega_fragment_and_query_survive_validation_rendering_and_json(self):
        url = "https://mega.nz/file/AbCdEfGh?download=1&mode=public#RealKey-123_abc"
        self.records[0]["url"] = url
        self.write_manifest()
        records = self.load(require_downloads=True)
        output = build.build(self.root / "output", records)
        page = Page((output / "index.html").read_text(encoding="utf-8"))
        self.assertIn(url, [attrs.get("href") for tag, attrs in page.tags if tag == "a"])
        public = json.loads((output / "downloads.json").read_text(encoding="utf-8"))
        self.assertEqual(public["artifacts"][0]["url"], url)

    def test_config_and_environment_precedence(self):
        config = self.root / "config.json"
        config.write_text(json.dumps({"downloads": {"android": "https://files.example.org/from-file.apk"}}), encoding="utf-8")
        env = {"CHRONO_DOWNLOAD_CONFIG": json.dumps({"downloads": {"android": "https://files.example.org/from-json.apk"}})}
        records = build.load_downloads(self.manifest, config, environ=env)
        self.assertIn("from-file.apk", records[0]["url"])
        env["CHRONO_ANDROID_URL"] = "https://mega.nz/file/abc#key"
        records = build.load_downloads(self.manifest, config, environ=env)
        self.assertEqual(records[0]["url"], env["CHRONO_ANDROID_URL"])

    def test_malformed_and_unknown_config_fail(self):
        for value in ("not-json", "[]", '{"downloads":{"ios":"https://files.example.org/app.zip"}}', '{"downloads":{},"secret":"x"}'):
            with self.subTest(value=value), self.assertRaises(build.BuildError):
                build.load_downloads(self.manifest, environ={"CHRONO_DOWNLOAD_CONFIG": value})
        self.write_manifest([])
        with self.assertRaises(build.BuildError):
            build.load_downloads(self.manifest, environ={"CHRONO_ANDROID_URL": "http://insecure.example.org/app.apk"})

    def test_unsafe_manifest_url_cannot_be_hidden_by_override(self):
        self.records[0]["url"] = "https://github.com/private/repo/file.apk"
        self.write_manifest()
        with self.assertRaises(build.BuildError):
            build.load_downloads(self.manifest, environ={"CHRONO_ANDROID_URL": "https://files.example.org/app.apk"})

    def test_every_local_link_asset_and_anchor_resolves(self):
        output = build.build(self.root / "output", self.load())
        for file in output.rglob("*.html"):
            page = Page(file.read_text(encoding="utf-8"))
            for tag, attrs in page.tags:
                for name in ("href", "src"):
                    if name not in attrs:
                        continue
                    url = urlsplit(attrs[name])
                    if url.scheme:
                        self.assertEqual(url.scheme, "https")
                        continue
                    target = file if not url.path else (file.parent / unquote(url.path)).resolve()
                    if target.is_dir():
                        target /= "index.html"
                    self.assertTrue(target.is_relative_to(output), attrs[name])
                    self.assertTrue(target.is_file(), f"{file.name}: {attrs[name]}")
                    if url.fragment:
                        target_page = Page(target.read_text(encoding="utf-8"))
                        self.assertIn(url.fragment, target_page.ids)

    def test_languages_are_complete_and_real_documents(self):
        output = build.build(self.root / "output", [])
        content = build.read_json(build.SITE / "content.json")
        self.assertEqual(set(content["en"]), set(content["hu"]))
        for relative, lang in (("index.html", "en"), ("en/index.html", "en"), ("hu/index.html", "hu")):
            source = (output / relative).read_text(encoding="utf-8")
            page = Page(source)
            self.assertIn(("html", {"lang": lang}), page.tags)
            self.assertEqual(sum(tag == "h1" for tag, _ in page.tags), 1)
            self.assertIn(content[lang]["privacy_body"], source)
            self.assertIn(content[lang]["alpha_title"], source)
            self.assertEqual(sum(attrs.get("aria-current") == "page" for _, attrs in page.tags), 1)
        self.assertEqual((output / "index.html").read_text(encoding="utf-8").count('href="hu/"'), 2)

    def test_output_is_no_js_no_external_assets_and_exactly_allowlisted(self):
        output = build.build(self.root / "output", self.load())
        files = {path.relative_to(output).as_posix() for path in output.rglob("*") if path.is_file()}
        self.assertEqual(files, build.OUTPUT_FILES)
        for file in output.rglob("*.html"):
            page = Page(file.read_text(encoding="utf-8"))
            for tag, attrs in page.tags:
                self.assertNotIn(tag, ("script", "iframe", "object", "embed", "form"))
                self.assertFalse(any(key.startswith("on") for key in attrs))
                if tag == "img" or (tag == "link" and attrs.get("rel") == "stylesheet"):
                    self.assertFalse(urlsplit(attrs.get("src", attrs.get("href", ""))).scheme)
            self.assertTrue(any(tag == "meta" and attrs.get("http-equiv") == "Content-Security-Policy" and "script-src 'none'" in attrs.get("content", "") for tag, attrs in page.tags))
        css = (output / "assets/style.css").read_text(encoding="utf-8")
        self.assertNotIn("@import", css)
        self.assertNotIn("http:", css)
        self.assertNotIn("https:", css)
        self.assertIn("max-width: 760px", css)

    def test_rebuild_accepts_own_output_but_rejects_foreign_content(self):
        output = build.build(self.root / "output", [])
        build.build(output, [])
        foreign = output / "application-source.dart"
        foreign.write_text("must never be published", encoding="utf-8")
        with self.assertRaisesRegex(build.BuildError, "unrecognized"):
            build.build(output, [])
        self.assertEqual(foreign.read_text(encoding="utf-8"), "must never be published")

    def test_source_directory_cannot_be_an_output(self):
        for path in (build.SITE, build.REPO, build.SITE.parent.parent):
            with self.subTest(path=path), self.assertRaises(build.BuildError):
                build.build(path, [])

    def test_extra_private_record_fields_are_never_published(self):
        self.records[0].update({"path": "C:/private/release.apk", "token": "DO_NOT_PUBLISH"})
        self.write_manifest()
        output = build.build(self.root / "output", self.load())
        public = (output / "downloads.json").read_text(encoding="utf-8")
        self.assertNotIn("private", public)
        self.assertNotIn("DO_NOT_PUBLISH", public)
        self.assertNotIn("token", public)

    def test_notices_are_required_and_optional_mandatory_records_are_gated(self):
        self.write_manifest(self.records[:2])
        with self.assertRaisesRegex(build.BuildError, "notices"):
            self.load(require_downloads=True)
        provenance = dict(self.records[0], platform="provenance", filename="provenance.json", url=None, mandatory=True)
        self.write_manifest([*self.records, provenance])
        with self.assertRaises(build.BuildError):
            self.load(require_downloads=True)
        provenance["mandatory"] = False
        self.write_manifest([*self.records, provenance])
        self.assertEqual(len(self.load(require_downloads=True)), 6)

    def test_local_checksum_file_matches_release_records(self):
        self.write_manifest(self.records[:-1])
        records = self.load()
        output = build.build(self.root / "output", records)
        lines = (output / "SHA256SUMS.txt").read_text(encoding="utf-8").splitlines()
        self.assertEqual(lines, [f'{record["sha256"]}  {record["filename"]}'
                                 for record in sorted(records, key=lambda x: x["filename"])])
        source = (output / "hu/index.html").read_text(encoding="utf-8")
        self.assertIn('href="../SHA256SUMS.txt"', source)
        self.assertIn("Microsoft Visual C++ x64", source)
        self.assertIn("Az alkalmazás felülete jelenleg angol", source)

    def test_unconfigured_preview_keeps_relative_links_and_no_host_rules(self):
        self.assertEqual(build.load_language_origins(environ={}), {})
        output = build.build(self.root / "output", [])
        routes = json.loads((output / "language-routes.json").read_text(encoding="utf-8"))
        self.assertEqual(routes["origins"], {})
        self.assertEqual(routes["routes"], [])
        for file in output.rglob("*.html"):
            page = Page(file.read_text(encoding="utf-8"))
            self.assertFalse(any(tag == "link" and attrs.get("rel") == "canonical" for tag, attrs in page.tags))
            self.assertFalse(any(tag == "meta" and attrs.get("property", "").startswith("og:") for tag, attrs in page.tags))
            alternates = [attrs["href"] for tag, attrs in page.tags if tag == "link" and attrs.get("rel") == "alternate"]
            self.assertTrue(alternates)
            self.assertTrue(all(not urlsplit(url).scheme for url in alternates))

    def test_configured_origins_create_exact_host_defaults_and_preserve_explicit_paths(self):
        origins = {"en": "https://en.example.org", "hu": "https://hu.example.org"}
        output = build.build(self.root / "output", [], origins)
        routes = json.loads((output / "language-routes.json").read_text(encoding="utf-8"))
        self.assertEqual(routes["schema_version"], 1)
        self.assertEqual(routes["default_language"], "en")
        self.assertEqual(routes["origins"], origins)
        self.assertEqual(routes["preserve_paths"], ["/en", "/hu", "/en/", "/hu/", "/en/index.html", "/hu/index.html"])
        self.assertEqual(routes["routes"], [
            {"origin": origins[lang], "path": path, "target": f"/{lang}/", "kind": "rewrite", "status": 200}
            for lang in ("en", "hu") for path in ("/", "/index.html")
        ])
        self.assertTrue((output / "en/index.html").is_file())
        self.assertTrue((output / "hu/index.html").is_file())

    def test_search_documents_advertise_only_each_public_canonical_root_without_analytics(self):
        origins = {"en": "https://lampetia.vargajoe.eu", "hu": "https://lampetia.vargajoe.hu"}
        output = build.build(self.root / "output", self.load(), origins)
        namespace = "{http://www.sitemaps.org/schemas/sitemap/0.9}"
        for lang, origin in origins.items():
            page = Page((output / lang / "index.html").read_text(encoding="utf-8"))
            canonical = [attrs["href"] for tag, attrs in page.tags if tag == "link" and attrs.get("rel") == "canonical"]
            self.assertEqual(canonical, [origin + "/"])
            robots = (output / lang / "robots.txt").read_text(encoding="utf-8")
            self.assertEqual(robots, f"User-agent: *\nAllow: /\n\nSitemap: {origin}/sitemap.xml\n")
            sitemap = ElementTree.parse(output / lang / "sitemap.xml").getroot()
            self.assertEqual(sitemap.tag, namespace + "urlset")
            self.assertEqual([node.tag for node in sitemap], [namespace + "url"])
            self.assertEqual([node.tag for node in sitemap[0]], [namespace + "loc"])
            self.assertEqual(sitemap[0][0].text, canonical[0])

    def test_public_search_routes_require_exact_hosts_and_rewrite_to_existing_files(self):
        output = build.build(self.root / "output", [], build.PUBLIC_ORIGINS)
        routes = json.loads((output / "language-routes.json").read_text(encoding="utf-8"))["routes"]
        roots = [
            {"origin": origin, "path": path, "target": f"/{lang}/", "kind": "rewrite", "status": 200}
            for lang, origin in build.PUBLIC_ORIGINS.items() for path in ("/", "/index.html")
        ]
        search = [
            {"origin": f"{scheme}://lampetia.vargajoe.{domain}", "path": path, "target": f"/{lang}{path}",
             "kind": "rewrite", "status": 200}
            for lang, domain in (("en", "eu"), ("hu", "hu")) for scheme in ("https", "http")
            for path in ("/robots.txt", "/sitemap.xml")
        ]
        self.assertCountEqual(routes, roots + search)
        for rule in search:
            self.assertTrue((output / rule["target"].lstrip("/")).is_file())
            self.assertFalse((output / rule["path"].lstrip("/")).exists())

    def test_preview_rebuild_removes_both_hosts_search_documents(self):
        output = self.root / "output"
        for origins in (None, dict(build.PUBLIC_ORIGINS, en="https://preview.example.org")):
            build.build(output, [], build.PUBLIC_ORIGINS)
            build.build(output, [], origins)
            files = {path.relative_to(output).as_posix() for path in output.rglob("*") if path.is_file()}
            self.assertEqual(files, build.OUTPUT_FILES)
            routes = json.loads((output / "language-routes.json").read_text(encoding="utf-8"))["routes"]
            self.assertTrue(all(rule["path"] in ("/", "/index.html") for rule in routes))

    def test_configured_language_links_canonicals_and_hreflang_use_origin_roots(self):
        origins = {"en": "https://en.example.org", "hu": "https://hu.example.org"}
        output = build.build(self.root / "output", [], origins)
        for relative, lang in (("index.html", "en"), ("en/index.html", "en"), ("hu/index.html", "hu")):
            page = Page((output / relative).read_text(encoding="utf-8"))
            canonical = [attrs["href"] for tag, attrs in page.tags if tag == "link" and attrs.get("rel") == "canonical"]
            content = build.read_json(build.SITE / "content.json")[lang]
            metadata = {attrs.get("property", attrs.get("name")): attrs.get("content")
                        for tag, attrs in page.tags if tag == "meta"}
            self.assertEqual(metadata["og:title"], content["title"])
            self.assertEqual(metadata["og:description"], content["description"])
            self.assertEqual(metadata["og:url"], origins[lang] + "/")
            self.assertEqual(metadata["og:locale"], {"en": "en_US", "hu": "hu_HU"}[lang])
            self.assertEqual(metadata["og:image"], origins[lang] + "/assets/wordmark.png")
            self.assertTrue((output / urlsplit(metadata["og:image"]).path.lstrip("/")).is_file())
            self.assertEqual(metadata["og:image:type"], "image/png")
            self.assertEqual((metadata["og:image:width"], metadata["og:image:height"]), ("1860", "846"))
            self.assertEqual(metadata["og:image:alt"], content["sharing_image_alt"])
            self.assertEqual(metadata["twitter:card"], "summary_large_image")
            self.assertEqual(metadata["twitter:image"], metadata["og:image"])
            self.assertEqual(canonical, [origins[lang] + "/"])
            alternates = {attrs["hreflang"]: attrs["href"] for tag, attrs in page.tags if tag == "link" and attrs.get("rel") == "alternate"}
            self.assertEqual(alternates, {"en": origins["en"] + "/", "hu": origins["hu"] + "/", "x-default": origins["en"] + "/"})
            switches = {attrs["lang"]: attrs["href"] for tag, attrs in page.tags if tag == "a" and "hreflang" in attrs}
            self.assertEqual(switches, {code: origin + "/" for code, origin in origins.items()})
            # A host may serve /hu/index.html by rewriting its root. Relative
            # images/styles must still resolve to the same static /assets path.
            for tag, attrs in page.tags:
                if tag == "img" or (tag == "link" and attrs.get("rel") == "stylesheet"):
                    asset = attrs.get("src", attrs.get("href"))
                    served_paths = ("/", "/index.html") if relative == "index.html" else ("/", "/index.html", f"/{lang}/", f"/{lang}/index.html")
                    for served_path in served_paths:
                        resolved = urlsplit(urljoin(origins[lang] + served_path, asset))
                        self.assertTrue(resolved.path.startswith("/assets/"), resolved.path)
                        self.assertTrue((output / resolved.path.lstrip("/")).is_file())

    def test_language_origins_support_json_environment_and_file_override(self):
        env_origins = {"en": "https://EN.example.org/", "hu": "https://hu.example.org:443"}
        expected = {"en": "https://en.example.org", "hu": "https://hu.example.org"}
        env = {"CHRONO_LANGUAGE_ORIGINS": json.dumps(env_origins)}
        self.assertEqual(build.load_language_origins(environ=env), expected)
        path = self.root / "origins.json"
        file_origins = {"en": "https://english.example.org", "hu": "https://magyar.example.org"}
        path.write_text(json.dumps(file_origins), encoding="utf-8")
        self.assertEqual(build.load_language_origins(path, environ=env), file_origins)

    def test_invalid_language_origin_configuration_fails_closed(self):
        valid = {"en": "https://en.example.org", "hu": "https://hu.example.org"}
        for value in ("", "not json", "[]", "null", "{}", '{"en":"https://en.example.org"}'):
            with self.subTest(value=value), self.assertRaises(build.BuildError):
                build.load_language_origins(environ={"CHRONO_LANGUAGE_ORIGINS": value})
        for value in (dict(valid, extra="x"), dict(valid, hu=valid["en"]), dict(valid, en=None)):
            with self.subTest(value=value), self.assertRaises(build.BuildError):
                build.validate_language_origins(value)
        invalid = (
            "http://en.example.org", "//en.example.org", "https://en.example.org/en/",
            "https://en.example.org//", "https://en.example.org/%2F", "https://en.example.org?x=1",
            "https://en.example.org?", "https://en.example.org#", "https://en.example.org/#fragment",
            "https://user:password@en.example.org", "https://@en.example.org", "https://en.example.org:444",
            "https://en.example.org:bad", "https://localhost", "https://127.0.0.1", "https://[::1]",
            "https://en.local", "https://en.internal", "https://en.invalid", "https://en.example.org.",
            "https://-en.example.org", "https://en..example.org", "https://en.example.org\n",
            'https://en.example.org"', "https://en.example.org\\evil", "https://éxample.org",
        )
        for origin in invalid:
            with self.subTest(origin=origin), self.assertRaises(build.BuildError):
                build.validate_language_origins(dict(valid, en=origin))
        output = self.root / "invalid-output"
        with self.assertRaises(build.BuildError):
            build.build(output, [], dict(valid, hu="http://hu.example.org"))
        self.assertFalse(output.exists())

    def test_privacy_copy_discloses_os_backup_without_claiming_app_encryption(self):
        output = build.build(self.root / "output", [])
        english = (output / "en/index.html").read_text(encoding="utf-8")
        hungarian = (output / "hu/index.html").read_text(encoding="utf-8")
        self.assertIn("Android system or cloud backups may include app data", english)
        self.assertIn("no encrypted backup or sync feature", english)
        self.assertIn("Az Android rendszer- vagy felhőmentése", hungarian)
        self.assertIn("nincs saját titkosított mentési vagy szinkronizálási", hungarian)

    def test_optional_analytics_on_official_origins_and_clean_disabled_rebuild(self):
        output = self.root / "analytics"
        settings = {"GA4_STREAM_CONFIGURED": "true", "GA4_MEASUREMENT_ID": "G-SYNTH01"}
        origins = build.PUBLIC_ORIGINS
        records = self.load()
        build.build(output, records, origins=origins, environ=settings)
        script = output / build.ANALYTICS_SCRIPT
        consent = output / build.CONSENT_SCRIPT
        self.assertTrue(script.is_file())
        self.assertEqual(consent.read_bytes(), (build.SITE / "consent.js").read_bytes())
        self.assertEqual(
            {path.relative_to(output).as_posix() for path in output.rglob("*") if path.is_file()},
            build.OUTPUT_FILES | build.SEARCH_FILES | {build.CONSENT_SCRIPT, build.ANALYTICS_SCRIPT},
        )
        for filename, lang in (("index.html", "en"), ("en/index.html", "en"), ("hu/index.html", "hu")):
            source = (output / filename).read_text(encoding="utf-8")
            page = Page(source)
            shared, analytics = [attrs for tag, attrs in page.tags if tag == "script"]
            self.assertEqual(shared["src"], "/" + build.CONSENT_SCRIPT)
            self.assertIn("defer", shared)
            self.assertEqual(analytics["src"], "/" + build.ANALYTICS_SCRIPT)
            self.assertEqual(json.loads(analytics["data-config"]), {
                "measurementId": "G-SYNTH01", "origins": origins, "lang": lang, "version": build.VERSION,
            })
            preferences, = [attrs for tag, attrs in page.tags if attrs.get("id") == "cookie-preferences"]
            self.assertEqual(preferences["href"], "#analytics-consent")
            self.assertIn("hidden", preferences)
            self.assertIn("analytics-consent", page.ids)
            self.assertIn("Your choice applies to all VargaJoe sites." if lang == "en" else "A beállításod a vargajoe oldalakra vonatkozik.", source)
            self.assertEqual(sum(attrs.get("referrerpolicy") == "origin" for _, attrs in page.tags), 2)
            self.assertEqual(
                {attrs["data-download"] for tag, attrs in page.tags if "data-download" in attrs},
                {"android", "windows", "notices", "source", "checksums"},
            )
        for case_origins, case_settings in (
            (origins, {}),
            (origins, dict(settings, GA4_MEASUREMENT_ID="<invalid>")),
            ({"en": "https://preview.example.org", "hu": origins["hu"]}, settings),
        ):
            build.build(output, records, origins=case_origins, environ=case_settings)
            self.assertFalse(script.exists())
            self.assertFalse(consent.exists())
            page = Page((output / "en/index.html").read_text(encoding="utf-8"))
            self.assertNotIn("cookie-preferences", page.ids)
            self.assertFalse(any(tag == "script" for tag, attrs in page.tags))


class CreatorWebsiteTests(unittest.TestCase):
    def setUp(self):
        (build.REPO / "build").mkdir(exist_ok=True)
        self.tmp = tempfile.TemporaryDirectory(prefix="creator-site-test-", dir=build.REPO / "build")
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        raw = self.root / "raw"
        for name in creator.REQUIRED | {"flutter_bootstrap.js"}:
            target = raw / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b"synthetic compiled/runtime fixture")
        (raw / "flutter_bootstrap.js").write_text(creator.bootstrap({
            "engineRevision": "a" * 40, "builds": [{"compileTarget": "dart2js",
                "renderer": "canvaskit", "mainJsPath": "main.dart.js"}]}), encoding="utf-8")
        (raw / "assets/FontManifest.json").write_text(json.dumps([
            {"family": "Figtree", "fonts": [{"asset": "assets/fonts/Figtree-Regular.ttf"}]}]), encoding="utf-8")
        self.raw = raw
        self.package = creator.package_creator(raw, self.root / "creator")
        self.output = self.root / "site"

    def test_release_command_builds_both_locales_and_editor(self):
        with patch.dict(os.environ, {}, clear=True), \
                patch.object(build, "release_downloads", return_value=[]), \
                patch.object(build, "compile_release_creator", return_value=self.package) as compile_sdk:
            self.assertEqual(build.main(["--release", "--output", str(self.output)]), 0)
            compile_sdk.assert_called_once()
            self.assertFalse(compile_sdk.call_args.args[0].parent.exists())
            self.assertTrue((self.output / "create/main.dart.js").is_file())
            for lang in ("hu", "en"):
                page = (self.output / lang / "index.html").read_text(encoding="utf-8")
                self.assertIn(build.VERSION, page)
                self.assertNotIn("{version}", page)
            routes = build.read_json(self.output / "language-routes.json")
            self.assertEqual(routes["origins"], build.PUBLIC_ORIGINS)
            self.assertEqual(len(routes["routes"]), 12)

    def test_candidate_and_published_creator_require_matching_source_before_output_changes(self):
        source = {"platform": "source", "filename": "Chrono-Lampetia-source.zip", "size": 20,
                  "sha256": "a" * 64, "source_commit": "b" * 40, "creator_inputs_sha256": "c" * 64,
                  "url": "https://downloads.example.org/Chrono-Lampetia-source.zip"}
        for digest in (None, "d" * 64):
            creator.package_creator(self.raw, self.package, inputs_sha256=digest)
            for url in (None, source["url"]):
                with self.subTest(digest=digest, url=url), self.assertRaisesRegex(build.BuildError, "source inputs"):
                    build.build(self.output, [dict(source, url=url)], creator_dir=self.package)
                self.assertFalse(self.output.exists())
        creator.package_creator(self.raw, self.package, inputs_sha256=source["creator_inputs_sha256"])
        build.build(self.output, [source], creator_dir=self.package)
        document = (self.output / "create/index.html").read_text(encoding="utf-8")
        for lang in ("en", "hu"):
            self.assertIn(f'href="/{lang}/#source"', document)
            landing = (self.output / lang / "index.html").read_text(encoding="utf-8")
            self.assertIn(source["url"], landing)
        self.assertEqual((self.output / "create/lampetia-licenses.txt").read_bytes(),
                         (self.output / "lampetia-licenses.txt").read_bytes())

    def test_localized_creator_links_resolve_at_host_roots_and_language_paths(self):
        origins = {"en": "https://en.example.org", "hu": "https://hu.example.org"}
        build.build(self.output, [], origins=origins, creator_dir=self.package, require_creator=True)
        for filename, lang, label in (("index.html", "en", "Create your own skin"),
                                      ("en/index.html", "en", "Create your own skin"),
                                      ("hu/index.html", "hu", "Készíts saját skint")):
            source = (self.output / filename).read_text(encoding="utf-8")
            self.assertIn(label, source)
            links = [attrs["href"] for tag, attrs in Page(source).tags
                     if tag == "a" and "create/?" in attrs.get("href", "")]
            self.assertEqual(len(links), 2)
            for path in ("/", "/index.html", "/en/", "/hu/", "/en/index.html", "/hu/index.html"):
                for link in links:
                    target = urlsplit(urljoin(origins[lang] + path, link))
                    self.assertEqual(target.path, "/create/")
                    self.assertEqual(target.query, f"lang={lang}")
                    self.assertEqual(target.netloc, urlsplit(origins[lang]).netloc)
        routes = json.loads((self.output / "language-routes.json").read_text(encoding="utf-8"))
        self.assertIn("/create/*", routes["preserve_paths"])
        self.assertEqual(len(routes["routes"]), 4)

    def test_public_rebuild_preserves_search_routes_and_creator_paths_together(self):
        routes_file = self.output / "language-routes.json"
        build.build(self.output, [], origins=build.PUBLIC_ORIGINS)
        landing = json.loads(routes_file.read_text(encoding="utf-8"))
        search = {name: (self.output / name).read_bytes() for name in build.SEARCH_FILES}

        build.build(self.output, [], origins=build.PUBLIC_ORIGINS, creator_dir=self.package)
        combined = json.loads(routes_file.read_text(encoding="utf-8"))
        self.assertEqual(combined["routes"], landing["routes"])
        self.assertCountEqual(combined["preserve_paths"], landing["preserve_paths"] +
                              ["/create", "/create/", "/create/index.html", "/create/*"])
        for name, data in search.items():
            self.assertEqual((self.output / name).read_bytes(), data)

        build.build(self.output, [], creator_dir=self.package)
        preview = json.loads(routes_file.read_text(encoding="utf-8"))
        self.assertEqual(preview["routes"], [])
        self.assertEqual(preview["preserve_paths"], combined["preserve_paths"])
        self.assertTrue((self.output / "create/index.html").is_file())
        self.assertFalse(any((self.output / name).exists() for name in search))

    def test_creator_is_exactly_packaged_and_excluded_from_enabled_analytics(self):
        build.build(self.output, [], origins=build.PUBLIC_ORIGINS,
                    environ={"GA4_MEASUREMENT_ID": "G-SYNTH01", "GA4_STREAM_CONFIGURED": "true"},
                    creator_dir=self.package)
        files = {path.relative_to(self.output).as_posix() for path in self.output.rglob("*") if path.is_file()}
        self.assertEqual(files, build.OUTPUT_FILES | build.SEARCH_FILES | {build.CONSENT_SCRIPT, build.ANALYTICS_SCRIPT}
                         | {f"create/{name}" for name in creator.load_package(self.package)})
        source = (self.output / "create/index.html").read_text(encoding="utf-8")
        page = Page(source)
        scripts = [attrs for tag, attrs in page.tags if tag == "script"]
        self.assertEqual([attrs["src"] for attrs in scripts], ["flutter.js", "creator_bootstrap.js"])
        self.assertTrue(all(not urlsplit(attrs["src"]).scheme for attrs in scripts))
        policy, = [attrs["content"] for tag, attrs in page.tags
                   if tag == "meta" and attrs.get("http-equiv") == "Content-Security-Policy"]
        self.assertEqual(policy, creator.CSP)
        self.assertIn("connect-src 'self' blob:;", policy)
        self.assertNotIn("google", policy + source)
        self.assertNotIn("analytics", source)
        self.assertNotIn("consent", source)
        self.assertNotIn("'unsafe-eval'", policy)
        self.assertIn("'wasm-unsafe-eval'", policy)

    def test_missing_creator_hides_links_or_fails_required_release_before_changes(self):
        build.build(self.output, [])
        for file in (self.output / "index.html", self.output / "hu/index.html"):
            self.assertNotIn("create/?", file.read_text(encoding="utf-8"))
        before = (self.output / "index.html").read_bytes()
        with self.assertRaisesRegex(build.BuildError, "requires --creator-dir"):
            build.build(self.output, [], require_creator=True)
        self.assertEqual(before, (self.output / "index.html").read_bytes())
        with self.assertRaisesRegex(build.BuildError, "Unrecognized"):
            build.build(self.output, [], creator_dir=self.root / "raw")

    def test_rebuild_keeps_creator_then_removes_it_without_leaving_broken_links(self):
        build.build(self.output, [], creator_dir=self.package)
        build.build(self.output, [], creator_dir=self.package)
        self.assertTrue((self.output / "create/index.html").is_file())
        build.build(self.output, [])
        self.assertFalse((self.output / "create").exists())
        self.assertNotIn("create/?", (self.output / "index.html").read_text(encoding="utf-8"))
        self.assertEqual({path.relative_to(self.output).as_posix() for path in self.output.rglob("*") if path.is_file()},
                         build.OUTPUT_FILES)

    def test_tampered_existing_creator_is_preserved_and_blocks_site_rebuild(self):
        build.build(self.output, [], creator_dir=self.package)
        original = (self.output / "index.html").read_bytes()
        foreign = self.output / "create/private-source.dart"
        foreign.write_bytes(b"must preserve")
        with self.assertRaisesRegex(build.BuildError, "unrecognized"):
            build.build(self.output, [], creator_dir=self.package)
        self.assertEqual(foreign.read_bytes(), b"must preserve")
        self.assertEqual((self.output / "index.html").read_bytes(), original)


if __name__ == "__main__":
    unittest.main(verbosity=2)
