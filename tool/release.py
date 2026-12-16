#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Local release and corresponding source preparation. Standard library; no upload/deploy actions."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

if __package__:
    from .build_skin_creator import creator_inputs_sha256
    from .export_public_source import export_source, verify_source
else:
    from build_skin_creator import creator_inputs_sha256
    from export_public_source import export_source, verify_source

ROOT = Path(__file__).resolve().parents[1]
DOCS = ("release-privacy.md", "release-readiness.md")
WIN_ROOT = {"solar_time.exe", "flutter_windows.dll", "native_assets.json",
            "file_selector_windows_plugin.dll", "geolocator_windows_plugin.dll",
            "permission_handler_windows_plugin.dll"}
GENERATED_REGISTRANTS = {
    "linux/flutter/generated_plugin_registrant.cc", "linux/flutter/generated_plugin_registrant.h",
    "linux/flutter/generated_plugins.cmake", "windows/flutter/generated_plugin_registrant.cc",
    "windows/flutter/generated_plugin_registrant.h", "windows/flutter/generated_plugins.cmake",
    "macos/Flutter/GeneratedPluginRegistrant.swift",
}


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def apk_architectures(apk):
    with zipfile.ZipFile(apk) as archive:
        names = set(archive.namelist())
    native = {name.split('/')[1] for name in names if name.startswith('lib/') and len(name.split('/')) == 3}
    supported = {abi for abi in native if
                 f'lib/{abi}/libapp.so' in names and f'lib/{abi}/libflutter.so' in names}
    require(supported, "APK has no complete Flutter AOT runtime")
    return sorted(supported), sorted(native - supported)


def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def run(command, cwd=ROOT, log=None):
    # No secret values are accepted as command arguments by this tool.
    if os.name == "nt" and command[0] in {"flutter", "gradle"}:
        command[0] = shutil.which(command[0]) or command[0]
    result = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, check=False)
    if log:
        Path(log).write_bytes(result.stdout)
    require(result.returncode == 0, f"Command failed ({result.returncode}): {command[0]}; see private log {log or ''}")
    return result.stdout


def version(source):
    match = re.search(r"^version:\s*(\S+)", (source / "pubspec.yaml").read_text(encoding="utf-8"), re.M)
    require(match and re.fullmatch(r"\d+\.\d+\.\d+-alpha\.\d+\+\d+", match[1]),
            "An explicit alpha version and increasing build number are required")
    return match[1]


def snapshot(ref, output):
    output = output.resolve()
    require(not output.exists(), "Snapshot destination already exists; use a fresh directory")
    sha = run(["git", "rev-parse", f"{ref}^{{commit}}" ]).decode().strip()
    tree = run(["git", "rev-parse", f"{sha}^{{tree}}"] ).decode().strip()
    data = run(["git", "archive", "--format=zip", sha])
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        for entry in archive.infolist():
            name = PurePosixPath(entry.filename)
            require(not name.is_absolute() and ".." not in name.parts and
                    "\\" not in entry.filename and ":" not in entry.filename,
                    "Unsafe tracked archive entry")
            require((entry.external_attr >> 16) & 0o170000 != 0o120000,
                    "Symlinks are not accepted in a release source snapshot")
        output.mkdir(parents=True)
        archive.extractall(output)
    write_json(output.parent / (output.name + "-source.json"),
               {"source_commit": sha, "source_tree": tree, "version": version(output),
                "pubspec_lock_sha256": digest(output / "pubspec.lock"),
                "source_files": {p.relative_to(output).as_posix(): digest(p)
                                 for p in sorted(output.rglob("*")) if p.is_file()}})
    print(json.dumps({"source_commit": sha, "snapshot": str(output)}))


def source_info(source):
    info = json.loads((source.parent / (source.name + "-source.json")).read_text(encoding="utf-8"))
    require(digest(source / "pubspec.lock") == info["pubspec_lock_sha256"], "Dependency lock changed")
    require(version(source) == info["version"], "Source version changed")
    for name, sha in info["source_files"].items():
        if name in GENERATED_REGISTRANTS:
            continue  # Flutter regenerates these from the pinned dependency lock.
        require(digest(source / name) == sha, f"Committed source changed: {name}")
    # Unexpected assets/source can affect Flutter's glob-based asset bundling.
    for directory in ("lib", "assets", "android/app/src", "windows/runner", "linux/runner"):
        for path in (source / directory).rglob("*"):
            if not path.is_file():
                continue
            name = path.relative_to(source).as_posix()
            require(name in info["source_files"] or name ==
                    "android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java",
                    f"Untracked build input: {name}")
    return info


def build(source, platform):
    source = source.resolve()
    info = source_info(source)
    log_dir = source.parent / (source.name + "-logs")
    log_dir.mkdir(exist_ok=True)
    if platform == "android":
        keys = ["APPLICATION_ID", "KEYSTORE", "KEY_ALIAS", "STORE_PASSWORD", "KEY_PASSWORD", "CERT_SHA256"]
        require(all(os.environ.get("CHRONO_ANDROID_" + k) for k in keys),
                "Owner-approved Android identity, signer and expected certificate are required")
        require(os.environ["CHRONO_ANDROID_APPLICATION_ID"] != "com.example.solar_time",
                "Public candidate cannot silently replace the personal debug application")
    runtime = json.loads(run(["flutter", "--version", "--machine"], source).decode())
    runtime.pop("flutterRoot", None)
    run(["flutter", "pub", "get", "--offline"], source, log_dir / "pub-get.txt")
    source_info(source)  # Offline pub get must retain the committed lock.
    target = "apk" if platform == "android" else "windows"
    run(["flutter", "build", target, "--release", "--no-pub"], source, log_dir / (platform + "-build.txt"))
    receipt = {k: v for k, v in info.items() if k != "source_files"}
    receipt.update(platform=platform, mode="release", toolchain=runtime)
    receipt["generated_registrants"] = {name: digest(source / name)
                                       for name in sorted(GENERATED_REGISTRANTS)
                                       if (source / name).is_file()}
    if platform == "android":
        sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
        require(sdk, "Set ANDROID_HOME to inspect the APK")
        tools = sorted((Path(sdk) / "build-tools").iterdir(), key=lambda p: tuple(int(x) for x in p.name.split('.') if x.isdigit()))[-1]
        apk = source / "build/app/outputs/flutter-apk/app-release.apk"
        cert = run([str(tools / "apksigner.bat"), "verify", "--verbose", "--print-certs", str(apk)], source)
        match = re.search(rb"Signer #1 certificate SHA-256 digest:\s*([0-9a-fA-F]+)", cert)
        expected = os.environ["CHRONO_ANDROID_CERT_SHA256"].replace(":", "").lower()
        require(match and match[1].decode().lower() == expected, "APK signer certificate differs from the approved fingerprint")
        badging = run([str(tools / "aapt2.exe"), "dump", "badging", str(apk)], source).decode()
        package = re.search(r"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", badging)
        require(package and package[1] == os.environ["CHRONO_ANDROID_APPLICATION_ID"], "APK application ID mismatch")
        name, number = info["version"].split("+")
        require(package[2] == number and package[3] == name, "APK version mismatch")
        require("application-debuggable" not in badging, "Debuggable APK is forbidden")
        with zipfile.ZipFile(apk) as archive:
            require(not any(x.endswith("kernel_blob.bin") for x in archive.namelist()), "JIT source payload in release APK")
            require(any(x.endswith("libapp.so") for x in archive.namelist()), "AOT binary missing")
        supported, supplemental = apk_architectures(apk)
        receipt.update(application_id=package[1], certificate_sha256=expected,
                       architectures=supported, supplemental_native_library_abis=supplemental)
        receipt["runtime_files"] = {"app-release.apk": digest(apk)}
    else:
        folder = source / "build/windows/x64/runner/Release"
        receipt["runtime_files"] = {name: digest(path) for name, path in windows_payload(folder).items()}
    write_json(source.parent / (source.name + "-" + platform + "-build.json"), receipt)
    print(json.dumps({"platform": platform, "mode": "release", "source_commit": info["source_commit"]}))


def zip_files(destination, files):
    require(not destination.exists(), f"Refusing to overwrite artifact {destination.name}")
    with zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name, path in sorted(files.items()):
            require(not Path(path).is_symlink(), "Symlink payload forbidden")
            entry = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, Path(path).read_bytes())


def verify_notice_archive(archive_path, expected):
    with zipfile.ZipFile(archive_path) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)) and set(names) == set(expected) and all(
            archive.read(name) == path.read_bytes() for name, path in expected.items()),
            "Existing notices.zip differs; use a fresh release output directory")


def windows_payload(folder):
    require((folder / "solar_time.exe").is_file() and (folder / "data/app.so").is_file(),
            "Complete Windows AOT release output is required")
    metadata = {"AssetManifest.bin", "AssetManifest.json", "FontManifest.json",
                "NativeAssetsManifest.json", "NOTICES.Z"}
    files = {}
    manifest_path = folder / "data/flutter_assets/AssetManifest.json"
    asset_names = set(json.loads(manifest_path.read_text(encoding="utf-8"))) if manifest_path.exists() else set()
    asset_names.update({"fonts/MaterialIcons-Regular.otf", "shaders/ink_sparkle.frag"})
    for path in folder.rglob("*"):
        if path.is_dir():
            continue
        rel = path.relative_to(folder).as_posix()
        allowed_data = rel in {"data/app.so", "data/icudtl.dat"} or (
            rel.startswith("data/flutter_assets/") and
            rel.removeprefix("data/flutter_assets/") in metadata | asset_names)
        require(allowed_data or rel in WIN_ROOT, f"Unexpected Windows payload: {rel}")
        require(path.suffix.lower() not in {".dart", ".py", ".cpp", ".h", ".pdb", ".jks", ".keystore"},
                f"Source, symbols or key in runtime payload: {rel}")
        require(not rel.endswith("kernel_blob.bin"), "JIT payload in Windows release")
        files[rel] = path
    return files


def filenames(release_version):
    require(re.fullmatch(r"\d+\.\d+\.\d+-alpha\.\d+\+\d+", release_version), "Invalid release version")
    base = "chrono-lampetia-" + release_version.replace("+", "-build.")
    return {"android": base + "-android.apk", "windows": base + "-windows-x64.zip",
            "source": "Chrono-Lampetia-source.zip", "notices": "notices.zip", "checksums": "SHA256SUMS"}


def artifact_record(platform, path):
    return {"platform": platform, "filename": path.name, "size": path.stat().st_size,
            "sha256": digest(path), "url": None}


def checksums(records):
    return "".join(f'{r["sha256"]}  {r["filename"]}\n'
                   for r in sorted(records, key=lambda x: x["filename"])
                   if r["platform"] != "checksums").encode("ascii")


def validate_records(manifest, output, expected):
    names = filenames(manifest.get("version", ""))
    require(re.fullmatch("[a-f0-9]{40}", manifest.get("source_commit", "")), "Invalid source commit")
    records = manifest["artifacts"]
    require(len(records) == len(expected) and {r["platform"] for r in records} == expected,
            "Incomplete or duplicate artifact list")
    for record in records:
        name = names[record["platform"]]
        require(record["filename"] == name, "Unexpected artifact filename")
        path = output / name
        require(not path.is_symlink() and path.is_file() and path.stat().st_size == record["size"]
                and digest(path) == record["sha256"], "Artifact hash/size mismatch")
    require((output / names["checksums"]).read_bytes() == checksums(records), "Incomplete checksum list")


def package(source, platform, output, notices, inventory):
    source, output, notices, inventory = source.resolve(), output.resolve(), notices.resolve(), inventory.resolve()
    info = source_info(source)
    receipt = json.loads((source.parent / (source.name + "-" + platform + "-build.json")).read_text())
    require(receipt["platform"] == platform and receipt["mode"] == "release" and
            all(receipt[key] == info[key] for key in ("source_commit", "source_tree", "version", "pubspec_lock_sha256")),
            "Build provenance mismatch")
    require(notices.is_file() and notices.stat().st_size > 1000, "Complete third-party notices are required")
    require(inventory.is_file() and isinstance(json.loads(inventory.read_text(encoding="utf-8")), dict),
            "Third-party inventory JSON is required")
    legal = json.loads(inventory.read_text(encoding="utf-8"))
    require(set(legal.get("platforms", [])) == {"android", "windows"} and
            legal.get("pubspec_lock_sha256") == info["pubspec_lock_sha256"] and legal.get("licenses"),
            "Expected complete inventory for this dependency lock and both platforms")
    require(legal.get("unresolved") == [], "Unresolved third-party evidence; do not package a release candidate")
    receipt["packaging"] = {"tool_sha256": digest(Path(__file__)),
        "notices_sha256": digest(notices), "inventory_sha256": digest(inventory)}
    output.mkdir(parents=True, exist_ok=True)
    names = filenames(info["version"])
    manifest_file = output / "release.json"
    manifest = {"version": info["version"], "source_commit": info["source_commit"], "artifacts": []}
    if manifest_file.exists():
        manifest = json.loads(manifest_file.read_text(encoding="utf-8"))
        require(manifest["source_commit"] == info["source_commit"] and manifest["version"] == info["version"],
                "Mixed source/version artifacts")
        validate_records(manifest, output, set(names) - {platform})
    else:
        require(not any(output.iterdir()), "Use an empty release directory")
    source_path = output / names["source"]
    if source_path.exists():
        verify_source(info["source_commit"], source_path)
    else:
        export_source(info["source_commit"], source_path)
    source_record = dict(artifact_record("source", source_path), source_commit=info["source_commit"],
                         creator_inputs_sha256=creator_inputs_sha256(source))
    files = {"LICENSE.txt": source / "LICENSE", "NOTICE.md": source / "NOTICE.md",
             "licenses/Lampetia-artwork.txt": source / "licenses/Lampetia-artwork.txt",
             "THIRD-PARTY-NOTICES.txt": notices,
             "third-party-inventory.json": inventory,
             "READ-ME.txt": source / "docs/release-user-guide.txt"}
    files.update({"docs/" + name: source / "docs" / name for name in DOCS})
    notice_path = output / names["notices"]
    if notice_path.exists():
        verify_notice_archive(notice_path, files)
    else:
        zip_files(notice_path, files)
    artifact = output / names[platform]
    if platform == "windows":
        runtime_files = windows_payload(source / "build/windows/x64/runner/Release")
        require({name: digest(path) for name, path in runtime_files.items()} == receipt["runtime_files"],
                "Windows runtime changed since the verified build")
        files.update(runtime_files)
        zip_files(artifact, files)
    else:
        require(receipt.get("application_id") != "com.example.solar_time" and receipt.get("certificate_sha256"), "Android identity not verified")
        require(not artifact.exists(), "Refusing to overwrite APK")
        require(digest(source / "build/app/outputs/flutter-apk/app-release.apk") == receipt["runtime_files"]["app-release.apk"],
                "APK changed since verified signing/build")
        shutil.copyfile(source / "build/app/outputs/flutter-apk/app-release.apk", artifact)
    record = artifact_record(platform, artifact)
    write_json(output / (platform + "-provenance.json"), {**receipt, "artifact": record})
    records = [r for r in manifest["artifacts"] if r["platform"] in ("windows", "android")]
    records.extend([record, artifact_record("notices", notice_path), source_record])
    sums = output / names["checksums"]
    sums.write_bytes(checksums(records))
    records.append(artifact_record("checksums", sums))
    manifest["artifacts"] = records
    write_json(manifest_file, manifest)
    print(json.dumps(record))


def check_runtime_paths(path, private_roots):
    """Reject absolute local paths embedded in compiled Flutter snapshots."""
    roots = set()
    for root in private_roots:
        if root == Path(root.anchor):
            continue
        roots.update((root.as_posix().rstrip("/") + "/", root.as_uri().rstrip("/") + "/"))
    markers = {value.lower().encode(encoding) for value in roots
               for encoding in ("utf-8", "utf-16le")}
    with zipfile.ZipFile(path) as archive:
        for entry in archive.infolist():
            if not entry.filename.endswith(("/libapp.so", "/app.so")):
                continue
            data = archive.read(entry).lower().replace(b"\\", b"/")
            require(not any(marker in data for marker in markers),
                    "Local checkout or user profile path embedded in Flutter binary. "
                    "Build from a neutral, physical snapshot directory.")


def verify_release_terms(source, notices):
    """Git archives may use CRLF on Windows while the source export uses LF."""
    for path in ("LICENSE", "NOTICE.md", "licenses/Lampetia-artwork.txt"):
        name = "LICENSE.txt" if path == "LICENSE" else path
        require(source.read(path).replace(b"\r\n", b"\n") == notices.read(name).replace(b"\r\n", b"\n"),
                f"Release terms differ from the verified source: {name}")


def verify_app_terms(artifact, platform, source):
    prefix = {"android": "assets/flutter_assets/", "windows": "data/flutter_assets/"}[platform]
    with zipfile.ZipFile(artifact) as app:
        for path in ("LICENSE", "licenses/Lampetia-artwork.txt"):
            name = prefix + path
            require(app.namelist().count(name) == 1 and
                    app.read(name).replace(b"\r\n", b"\n") == source.read(path).replace(b"\r\n", b"\n"),
                    f"Missing or mismatched {platform} license: {path}")


def verify(output):
    manifest = json.loads((output / "release.json").read_text(encoding="utf-8"))
    names = filenames(manifest.get("version", ""))
    validate_records(manifest, output, set(names))
    expected = set(names.values()) | {"release.json", "android-provenance.json", "windows-provenance.json"}
    require({p.name for p in output.iterdir()} == expected, "Unexpected or missing release files")
    records = {r["platform"]: r for r in manifest["artifacts"]}
    commit = manifest["source_commit"]
    require(records["source"]["source_commit"] == commit, "Mismatched source revision")
    source_zip = output / names["source"]
    verify_source(commit, source_zip)
    # Only extract after byte-for-byte verification against the committed allowlist.
    with tempfile.TemporaryDirectory(dir=output.parent) as temp, zipfile.ZipFile(source_zip) as archive:
        archive.extractall(temp)
        require(version(Path(temp)) == manifest["version"], "Source version mismatch")
        require(creator_inputs_sha256(Path(temp)) == records["source"]["creator_inputs_sha256"],
                "Creator source does not match the release")
    with zipfile.ZipFile(output / names["notices"]) as notices, zipfile.ZipFile(source_zip) as source:
        notice_hashes = {name: hashlib.sha256(notices.read(name)).hexdigest() for name in notices.namelist()}
        require(len(notice_hashes) == len(notices.namelist()) and
                {"LICENSE.txt", "NOTICE.md", "licenses/Lampetia-artwork.txt", "READ-ME.txt", "THIRD-PARTY-NOTICES.txt",
                 "third-party-inventory.json", *("docs/" + name for name in DOCS)} == set(notice_hashes),
                "Incomplete or duplicate legal documents")
        verify_release_terms(source, notices)
        for platform in ("windows", "android"):
            verify_app_terms(output / names[platform], platform, source)
    for platform in ("windows", "android"):
        check_runtime_paths(output / names[platform], (ROOT, Path.home()))
        receipt = json.loads((output / (platform + "-provenance.json")).read_text(encoding="utf-8"))
        require(receipt["source_commit"] == commit and receipt["version"] == manifest["version"]
                and receipt["mode"] == "release" and receipt["platform"] == platform
                and receipt["artifact"] == records[platform]
                and receipt["packaging"]["notices_sha256"] == notice_hashes["THIRD-PARTY-NOTICES.txt"]
                and receipt["packaging"]["inventory_sha256"] == notice_hashes["third-party-inventory.json"],
                "Mismatched build or notice receipt")
        if platform == "windows":
            with zipfile.ZipFile(output / names[platform]) as archive:
                files = {**receipt["runtime_files"], **notice_hashes}
                require(sorted(archive.namelist()) == sorted(files) and all(
                    hashlib.sha256(archive.read(k)).hexdigest() == v for k, v in files.items()),
                    "Windows payload differs from the verified build")
        else:
            require(receipt.get("application_id") == "eu.vargajoe.lampetia" and receipt.get("certificate_sha256")
                    and receipt["runtime_files"]["app-release.apk"] == records[platform]["sha256"],
                    "Unsigned or mismatched APK")
    print(json.dumps({"verified_platforms": [x["platform"] for x in manifest["artifacts"]],
                      "source_commit": manifest["source_commit"], "publication_ready": False}))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("snapshot"); p.add_argument("--ref", default="HEAD"); p.add_argument("--output", type=Path, required=True)
    p = sub.add_parser("build"); p.add_argument("--source", type=Path, required=True); p.add_argument("--platform", choices=["windows", "android"], required=True)
    p = sub.add_parser("package"); p.add_argument("--source", type=Path, required=True); p.add_argument("--platform", choices=["windows", "android"], required=True); p.add_argument("--output", type=Path, required=True); p.add_argument("--notices", type=Path, required=True); p.add_argument("--inventory", type=Path, required=True)
    p = sub.add_parser("verify"); p.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "snapshot": snapshot(args.ref, args.output)
    elif args.command == "build": build(args.source, args.platform)
    elif args.command == "package": package(args.source, args.platform, args.output, args.notices, args.inventory)
    else: verify(args.output)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError) as error:
        print(f"Release preparation stopped: {error}", file=sys.stderr)
        sys.exit(1)
