#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Export or verify Chrono Lampetia's public sources from one committed tree."""
from __future__ import annotations

import argparse
import hashlib
import io
from pathlib import Path, PurePosixPath
import re
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "tool/public-source-files.txt"
DEFAULT = ROOT / "build/public-source/Chrono-Lampetia-source.zip"
LICENSE_SHA256 = {
    "LICENSE": "57dc212b17c32f666534fde881df200d92343d35db281ba278b7716e2d079795",
    "licenses/Lampetia-artwork.txt": "2f3b9514aca498b7efe090a01dbfb95646fa1b5258832f6a3f442c0ec4708f10",
}

# Fixed inputs outside the app trees and indispensable build entry points.
# These sets constrain the committed allowlist. They never add files to it.
REQUIRED = {
    ".metadata", *LICENSE_SHA256, "NOTICE.md",
    "analysis_options.yaml", "pubspec.yaml", "pubspec.lock", "docs/public-source.md",
    MANIFEST, "tool/export_public_source.py", "tool/build_skin_creator.py",
    "tool/build_chrono_neon_font.py", "tool/chrono_neon_font_requirements.txt",
    "lib/main.dart", "lib/skin_creator_main.dart", "web/index.html",
    "android/app/build.gradle.kts", "android/settings.gradle.kts",
    "android/build.gradle.kts", "android/app/src/main/AndroidManifest.xml",
    "windows/CMakeLists.txt", "windows/runner/main.cpp", "linux/CMakeLists.txt",
    "ios/Runner.xcodeproj/project.pbxproj", "macos/Runner.xcodeproj/project.pbxproj",
    "assets/fonts/licenses/manifest.json",
    *(f"assets/fonts/licenses/{name}-OFL.txt" for name in
      ("ChronoNeon", "Figtree", "Fraunces", "IBMPlexMono")),
    "website/build.py", "website/content.json", "website/downloads.pending.json",
    "website/analytics.js", "website/consent.js", "website/style.css",
    "website/creator/NotoSansSymbols-Regular.woff2", "website/creator/NotoSansSymbols-OFL.txt",
    "website/creator/Roboto-Regular.ttf", "website/creator/Roboto-APACHE-2.0.txt",
    *(f"docs/images/m2/after_{skin}_light_night_390x844.png" for skin in
      ("helio", "nature_retreat", "metropolis", "cyberpunk")),
}
APP_DIRS = {"android", "assets", "ios", "lib", "linux", "macos", "web", "windows"}
EXCLUDED = {
    "android/solar_time_android.iml", "assets/fonts/README.md",
    "ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md",
    "website/creator/README.md", "website/download-config.example.json",
    "website/test_analytics.mjs", "website/test_build.py",
}
APP_EXTENSIONS = {
    ".cc", ".cmake", ".cpp", ".dart", ".entitlements", ".h", ".html", ".ico",
    ".json", ".kt", ".kts", ".manifest", ".pbxproj", ".plist", ".png", ".properties",
    ".rc", ".storyboard", ".swift", ".ttf", ".xcconfig", ".xcworkspacedata",
    ".xcscheme", ".xcsettings", ".xib", ".xml",
}
PRIVATE_NAME = re.compile(
    r"(?i)(?:^|[._-])(?:signing|credentials?|secrets?|private|passwords?|provenance|"
    r"local|key|keystore|tokens?|google-services|GoogleService-Info)(?:[._-]|$)"
)
PRIVATE_CONTENT = re.compile(
    rb"(?i)(?:[a-z]:[\\/]+(?:users|dev|projects|workspace)[\\/]|/(?:home|Users)/[\w.-]+/|"
    rb"(?:api[_-]?key|password|secret|(?:access[_-]?|auth[_-]?)?token)[\"']?\s*[:=]\s*[\"'][^\s\"']+|"
    rb"(?m:^[ \t]*(?:[\w.-]+[._-])?(?:password|secret|token|api[_-]?key)\s*[:=]\s*[a-z0-9._/-]+\s*$)|"
    rb"\b(?:gh[pousr]_|github_pat_|sk-live-|sk-proj-)[a-z0-9_-]{16,}|"
    rb"\bAKIA[A-Z0-9]{16}\b|https?://[^\s/:]+:[^\s/@]+@)"
)
BINARY_HEADERS = {
    ".png": b"\x89PNG\r\n\x1a\n", ".ttf": b"\x00\x01\x00\x00",
    ".ico": b"\x00\x00\x01\x00", ".woff2": b"wOF2",
}


def _git(*args: str, data: bytes = b"") -> bytes:
    try:
        return subprocess.check_output(
            ["git", "--no-replace-objects", *args], input=data, cwd=ROOT, stderr=subprocess.PIPE)
    except (OSError, subprocess.CalledProcessError) as exc:
        raise ValueError(f"Unable to read committed source with git {args[0]}") from exc


def _app_input(path: str) -> bool:
    # Also review new site inputs, even though only named site files can ship.
    return (path.partition("/")[0].casefold() in APP_DIRS | {"website", "licenses"}
            and path not in EXCLUDED
            and not path.startswith(("assets/brand/A/", "website/releases/", "website/test-helpers/"))
            and not path.endswith(("/.gitkeep", "/.gitignore")))


def _check_paths(entries: dict[str, tuple[str, str]], selected: list[str]) -> None:
    folded = {name.casefold() for name in selected}
    if len(folded) != len(selected) or selected != sorted(selected):
        raise ValueError("Public source paths must be sorted, unique and case-distinct")
    for path in selected:
        p = PurePosixPath(path)
        if path not in REQUIRED:
            if (not _app_input(path) or p.parts[0] not in APP_DIRS
                    or (p.suffix not in APP_EXTENSIONS and p.name != "CMakeLists.txt")
                    or (p.parts[0] == "lib" and p.suffix != ".dart")):
                raise ValueError(f"Unapproved public source path: {path}")
            for part in path.split("/"):
                if (not re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_@.-]*", part)
                        or part.endswith(".") or PRIVATE_NAME.search(part)
                        or re.fullmatch(r"(?i)(con|prn|aux|nul|com[0-9]|lpt[0-9])", part.split(".")[0])):
                    raise ValueError(f"Unsafe public source path: {path}")
        if any(str(parent).casefold() in folded for parent in p.parents):
            raise ValueError(f"File and directory collision: {path}")
        if entries.get(path, ("", ""))[0] not in {"100644", "100755"}:
            raise ValueError(f"Expected a committed regular file: {path}")
    missing = (REQUIRED | {name for name in entries if _app_input(name)}) - set(selected)
    if missing:
        raise ValueError("Review missing source inputs: " + ", ".join(sorted(missing)))


def _check_content(path: str, data: bytes) -> None:
    if not data or data.startswith(b"version https://git-lfs.github.com/spec/"):
        raise ValueError(f"Missing file contents: {path}")
    if (path in LICENSE_SHA256
            and hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest() != LICENSE_SHA256[path]):
        raise ValueError(f"Expected the complete license text in {path}")
    if b"-----BEGIN " in data and re.search(rb"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----", data):
        raise ValueError(f"Private key marker in {path}")
    header = BINARY_HEADERS.get(PurePosixPath(path).suffix)
    if header:
        if not data.startswith(header):
            raise ValueError(f"Unexpected binary format in {path}")
        # Catch obvious local metadata without interpreting binary formats as source text.
        binary = data.lower()
        if any(marker in binary for marker in (b"/users/", b"/home/", b"\\users\\", b"\\dev\\",
                                               b"file://", b"password", b"api_key", b"access_token")):
            raise ValueError(f"Local metadata or credential in {path}")
    elif b"\x00" in data or PRIVATE_CONTENT.search(data):
        raise ValueError(f"Unexpected binary, local path or credential in {path}")


def _write_entry(archive: zipfile.ZipFile, path: str, mode: str, data: bytes) -> None:
    # ZipInfo's fixed 1980 timestamp and stored bytes avoid clock and zlib differences.
    entry = zipfile.ZipInfo(path)
    entry.create_system = 3
    entry.external_attr = int(mode, 8) << 16
    archive.writestr(entry, data)


def _snapshot(ref: str) -> bytes:
    commit = _git("rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()
    entries = {}
    for row in _git("ls-tree", "-r", "-z", commit).decode().split("\0"):
        if row:
            attrs, path = row.split("\t", 1)
            mode, _, oid = attrs.split()
            entries[path] = mode, oid
    if MANIFEST not in entries or entries[MANIFEST][0] != "100644":
        raise ValueError("Missing or invalid committed public source allowlist")
    selected = _git("cat-file", "blob", entries[MANIFEST][1]).decode("ascii").splitlines()
    _check_paths(entries, selected)
    ids = "".join(entries[path][1] + "\n" for path in selected)
    blobs = io.BytesIO(_git("cat-file", "--batch", data=ids.encode("ascii")))
    output = io.BytesIO()
    with zipfile.ZipFile(output, "w") as archive:
        for path in selected:
            oid, kind, size = blobs.readline().decode().split()
            mode, expected = entries[path]
            if kind != "blob" or oid != expected:
                raise ValueError(f"Invalid source blob: {path}")
            payload = blobs.read(int(size))
            if blobs.read(1) != b"\n":
                raise ValueError(f"Truncated source blob: {path}")
            _check_content(path, payload)
            _write_entry(archive, path, mode, payload)
        _write_entry(archive, "SOURCE_REVISION", "100644", (commit + "\n").encode("ascii"))
    return output.getvalue()


def _check_archive_path(path: Path) -> None:
    if path.is_symlink() or path.absolute() != path.resolve() or (path.exists() and not path.is_file()):
        raise ValueError("Source archive must use a regular file without links or junctions")


def export_source(ref: str, output: Path) -> None:
    """Atomically publish the validated archive to a local destination."""
    try:
        _check_archive_path(output)
        payload = _snapshot(ref)
        output.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=output.parent) as temp:
            candidate = Path(temp) / "source.zip"
            candidate.write_bytes(payload)
            candidate.replace(output)
    except OSError as exc:
        raise ValueError("Unable to write the source ZIP") from exc


def verify_source(ref: str, archive: Path) -> None:
    """Compare every byte, including order, metadata and any trailing content."""
    try:
        _check_archive_path(archive)
        expected = _snapshot(ref)
        if archive.stat().st_size != len(expected) or archive.read_bytes() != expected:
            raise ValueError("Source archive differs from the exact committed export")
    except OSError as exc:
        raise ValueError("Unable to read the source ZIP") from exc


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", default="HEAD", help="Source commit or Git ref (default HEAD)")
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--output", type=Path, default=DEFAULT, help="Destination ZIP")
    action.add_argument("--verify", type=Path, help="Verify an existing ZIP instead of exporting")
    args = parser.parse_args()
    path = args.verify or args.output
    try:
        if args.verify:
            verify_source(args.ref, path)
        else:
            export_source(args.ref, path)
        print(f"{path.name}  SHA-256 {hashlib.sha256(path.read_bytes()).hexdigest()}")
    except (OSError, ValueError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
