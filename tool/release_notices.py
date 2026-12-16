#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

"""Gather third-party license evidence without copying application source.

Uses only the standard library. Run after `flutter pub get` and the release
dependency report; see docs/release-license-audit.md. Missing evidence exits 2.
This is an evidence collector, not a legal approval or an asset-rights waiver.
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import tarfile
import tempfile
from urllib.parse import unquote, urlparse
from urllib.request import urlopen
import xml.etree.ElementTree as ET
import zipfile


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def verified_font_license(path: Path, family: dict) -> bytes:
    # Git can convert text between CRLF and LF on Windows. Normalize only that
    # representation detail; all other bytes, whitespace and Unicode stay exact.
    data = path.read_bytes().replace(b"\r\n", b"\n")
    if sha256(data) != family["license_sha256_lf"]:
        raise ValueError(f"Font license changed: {family['family']}")
    return data


def check_font_license_checkouts(root: Path, revision: str) -> int:
    """Regression: real Git archive, Windows checkout representation, tampering."""
    manifest = read_json(root / "assets/fonts/licenses/manifest.json")
    if manifest.get("license_hash_normalization") != "CRLF-to-LF only":
        raise ValueError("Unsupported font license hash normalization")
    result = subprocess.run(
        ["git", "archive", "--format=tar", revision, "assets/fonts/licenses"],
        cwd=root, check=True, capture_output=True)
    with tarfile.open(fileobj=io.BytesIO(result.stdout), mode="r:") as archive:
        with tempfile.TemporaryDirectory(prefix="chrono-license-check-") as temporary:
            path = Path(temporary) / "license.txt"
            for family in manifest["families"]:
                member = archive.extractfile("assets/fonts/licenses/" + family["license_file"])
                if member is None:
                    raise ValueError("Font license missing from Git archive")
                archive_bytes = member.read()
                path.write_bytes(archive_bytes)
                canonical = verified_font_license(path, family)
                path.write_bytes(canonical.replace(b"\n", b"\r\n"))
                if verified_font_license(path, family) != canonical:
                    raise ValueError("CRLF checkout changed canonical license bytes")
                path.write_bytes(canonical + b" ")
                try:
                    verified_font_license(path, family)
                except ValueError:
                    pass
                else:
                    raise ValueError("License whitespace tampering was accepted")
                path.write_bytes(canonical.replace(b"Copyright", b"Copywrong", 1))
                try:
                    verified_font_license(path, family)
                except ValueError:
                    pass
                else:
                    raise ValueError("License content tampering was accepted")
    print(f"PASS: {len(manifest['families'])} archived font licenses; LF/CRLF checkouts agree; "
          "content and whitespace tampering rejected.")
    return 0


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


GOOGLE_APP_CLIENT_EVIDENCE = {
    "com.google.android.gms:play-services-base:18.3.0": {
        "pom_sha256": "f6d2bf5e81d80cf9d1b07ea6950fb72d206336c52fab5ce605937e545867a034",
        "aar_sha256": "94066a46047e3d593eb652383e7767e0630385ecd75133e68c21124aa96b8dc2",
    },
    "com.google.android.gms:play-services-basement:18.3.0": {
        "pom_sha256": "9cef5dc9a6950ff09a85ff522b476f855eb7ef2373aa4c17339cb114ac5397e2",
        "aar_sha256": "6c11ae3eb2dd7f17373f919c4c557a70e4cf891bc0c9b66926a0a6445d654352",
    },
    "com.google.android.gms:play-services-location:21.2.0": {
        "pom_sha256": "f0488a672acbc2baa2333c89b0bad869f8c4559c6718692ec9cc178d8be64e7c",
        "aar_sha256": "bcb06d69ca8a44b358388e0c20e50fe15a58b593a4cb99c8cd24f6e0115baad6",
    },
    "com.google.android.gms:play-services-tasks:18.1.0": {
        "pom_sha256": "cf29ed846108d7a8f2c17d8ef5b63399735757c5a09bb663d7e784e02ad84bcd",
        "aar_sha256": "d60575eae39350e6234858bc9d7d775375707ae82a684e6caf7f3e41a12e25a2",
    },
}


def reviewed_google_app_client(record: dict) -> dict | None:
    """Classify only the audited vendor clients embedded in this compiled app.

    Google's own integration docs describe inclusion in an Android app. This
    does not relicense the clients, accept a contract, certify legal compliance,
    or authorize standalone SDK distribution. Unreviewed bytes stay blocked.
    """
    expected = GOOGLE_APP_CLIENT_EVIDENCE.get(record["coordinate"])
    if not expected or record.get("pom_sha256") != expected["pom_sha256"]:
        return None
    _, artifact, version = record["coordinate"].split(":")
    if record["artifacts"] != [dict(file=f"{artifact}-{version}.aar",
                                    sha256=expected["aar_sha256"])]:
        return None
    if record["licenses"] != [dict(name="Android Software Development Kit License",
                                   url="https://developer.android.com/studio/terms.html")]:
        return None
    if not {"third_party_licenses.txt", "third_party_licenses.json"}.issubset(
            record.get("embedded_notice_files", [])):
        return None
    return dict(classification="vendor-client-embedded-in-compiled-android-app",
                reviewed_on="2026-10-29", source_evidence=[
                    "https://developers.google.com/android/guides/overview",
                    "https://developers.google.com/android/guides/setup",
                    "https://developers.google.com/android/guides/opensource"],
                scope="Unchanged app client libraries; preserve vendor terms and all embedded notices. "
                      "Not standalone SDK redistribution or legal certification.")


def root_from_uri(config: Path, uri: str) -> Path:
    parsed = urlparse(uri)
    if parsed.scheme == "file":
        value = unquote(parsed.path)
        if re.match(r"^/[A-Za-z]:/", value):
            value = value[1:]
        return Path(value)
    if parsed.scheme:
        raise ValueError("Unsupported package root URI scheme")
    return (config.parent / unquote(uri)).resolve()


def lock_versions(path: Path) -> dict[str, str]:
    # pub's generated lockfile has a deliberately narrow, stable indentation.
    result, current = {}, None
    for line in path.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"  ([a-zA-Z0-9_]+):", line)
        if match:
            current = match[1]
        match = re.fullmatch(r'    version: [\'"]?([^\'"\s]+)[\'"]?', line)
        if match and current:
            result[current] = match[1]
    if not result:
        raise ValueError("No package versions found in pubspec.lock")
    return result


def license_kind(text: str) -> str:
    if "Attribution 4.0 International" in text and "Creative Commons" in text:
        return "CC-BY-4.0"
    if "SIL OPEN FONT LICENSE Version 1.1" in text:
        return "OFL-1.1"
    if "Mozilla Public License Version 2.0" in text:
        return "aggregate-including-MPL-2.0" if len(text) > 100000 else "MPL-2.0"
    if re.search(r"GNU (?:LESSER |AFFERO )?GENERAL PUBLIC LICENSE", text):
        return "copyleft-review-required"
    if "Permission is hereby granted, free of charge" in text:
        return "MIT-family"
    if "Redistribution and use in source and binary forms" in text:
        return "BSD-family"
    if "Apache License" in text or "www.apache.org/licenses/LICENSE-2.0" in text:
        return "Apache-2.0"
    return "review-required"


def font_names(path: Path) -> dict[str, str]:
    data = path.read_bytes()
    table_count = struct.unpack_from(">H", data, 4)[0]
    offset = None
    for index in range(table_count):
        tag, _, start, _ = struct.unpack_from(">4sIII", data, 12 + index * 16)
        if tag == b"name":
            offset = start
            break
    if offset is None:
        raise ValueError("Font lacks name table")
    _, count, storage = struct.unpack_from(">HHH", data, offset)
    names = {}
    for index in range(count):
        platform, _, _, name_id, length, start = struct.unpack_from(
            ">HHHHHH", data, offset + 6 + index * 12)
        if name_id not in (0, 1, 5, 13, 14) or str(name_id) in names:
            continue
        value = data[offset + storage + start:offset + storage + start + length]
        names[str(name_id)] = value.decode(
            "utf-16-be" if platform in (0, 3) else "latin-1", errors="replace")
    return names


def android_coordinates(report: Path) -> list[str]:
    text = report.read_text(encoding="utf-8-sig")
    if "BUILD SUCCESSFUL" not in text or "releaseRuntimeClasspath" not in text:
        raise ValueError("Android report is not a successful releaseRuntimeClasspath report")
    if re.search(r"\bFAILED\b|\bNo dependencies\b", text):
        raise ValueError("Android dependency resolution is incomplete")
    result = set()
    for line in text.splitlines():
        if "(c)" in line:  # constraints alone are not packaged dependencies
            continue
        match = re.search(
            r"(?:\+---|\\---) ([\w.\-]+):([\w.\-]+):([^\s]+)(?: -> ([^\s]+))?",
            line)
        if not match:
            continue
        group, artifact, version, selected = match.groups()
        if selected:
            if ":" in selected:
                group, artifact, version = selected.split(":")
            else:
                version = selected
        result.add(f"{group}:{artifact}:{version}")
    if not result:
        raise ValueError("No Android runtime dependency coordinates found")
    return sorted(result)


def pom_urls(coordinate: str) -> list[str]:
    group, artifact, version = coordinate.split(":")
    suffix = f"{group.replace('.', '/')}/{artifact}/{version}/{artifact}-{version}.pom"
    if group == "io.flutter":
        return ["https://storage.googleapis.com/download.flutter.io/" + suffix]
    if group.startswith(("androidx.", "com.google.android.")):
        return ["https://dl.google.com/dl/android/maven2/" + suffix]
    return ["https://repo.maven.apache.org/maven2/" + suffix]


def fetch_pom(coordinate: str, directory: Path) -> None:
    target = directory / (coordinate.replace(":", "__") + ".pom")
    if target.is_file():
        return
    for url in pom_urls(coordinate):
        try:
            with urlopen(url, timeout=30) as response:
                data = response.read(2000000)
            ET.fromstring(data)
            target.write_bytes(data)
            return
        except Exception:
            continue  # The collector reports a concrete missing coordinate below.


def pom_licenses(coordinate: str, directory: Path, cache: Path, fetch: bool,
                 seen=None) -> tuple[list[dict], str | None]:
    """Maven license declarations may be inherited from a parent POM."""
    seen = set() if seen is None else seen
    if coordinate in seen or len(seen) > 12:
        return [], None
    seen.add(coordinate)
    group, artifact, version = coordinate.split(":")
    candidates = sorted((cache / group / artifact / version).glob("*/*.pom"))
    downloaded = directory / (coordinate.replace(":", "__") + ".pom")
    if fetch and not downloaded.is_file() and not candidates:
        fetch_pom(coordinate, directory)
    if downloaded.is_file():
        candidates = [downloaded]
    if not candidates:
        return [], None
    pom = ET.parse(candidates[0]).getroot()
    digest = sha256(candidates[0].read_bytes())
    licenses = [dict(name=item.findtext("{*}name", ""), url=item.findtext("{*}url", ""))
                for item in pom.findall("./{*}licenses/{*}license")]
    if not licenses:
        parent = pom.find("{*}parent")
        if parent is not None:
            parent_coordinate = ":".join(parent.findtext("{*}" + key, "")
                                         for key in ("groupId", "artifactId", "version"))
            if all(parent_coordinate.split(":")):
                licenses, _ = pom_licenses(parent_coordinate, directory, cache, fetch, seen)
                licenses = [dict(item, inherited_from=parent_coordinate) for item in licenses]
    return licenses, digest


GRADLE_INIT = r'''// Generated by tool/release_notices.py; local evidence only, never publish.
import groovy.json.JsonOutput
import org.gradle.api.artifacts.component.ModuleComponentIdentifier
gradle.projectsEvaluated {
    def app = gradle.rootProject.findProject(':app')
    if (app == null) return
    app.tasks.register('chronoReleaseLicenseArtifacts') {
        doLast {
            def config = app.configurations.getByName('releaseRuntimeClasspath')
            def artifacts = config.incoming.artifactView {
                componentFilter { id -> id instanceof ModuleComponentIdentifier }
            }.artifacts.artifacts.collect { artifact ->
                def id = artifact.id.componentIdentifier
                if (!(id instanceof ModuleComponentIdentifier)) return null
                [coordinate: "${id.group}:${id.module}:${id.version}",
                 path: artifact.file.absolutePath, file: artifact.file.name]
            }.findAll { it != null }.sort { it.coordinate + ':' + it.file }
            def components = config.incoming.resolutionResult.allComponents.collect { item ->
                def id = item.id
                id instanceof ModuleComponentIdentifier ? "${id.group}:${id.module}:${id.version}" : null
            }.findAll { it != null }.sort()
            def output = new File(app.findProperty('chronoLicenseOutput').toString())
            output.parentFile.mkdirs()
            output.text = JsonOutput.prettyPrint(JsonOutput.toJson(
                [configuration: 'releaseRuntimeClasspath', components: components, artifacts: artifacts])) + '\n'
            println "Chrono license manifest: ${components.size()} components; ${artifacts.size()} artifacts"
        }
    }
}
'''


def embedded_licenses(path: Path) -> list[tuple[str, bytes]]:
    result = []
    with zipfile.ZipFile(path) as archive:
        for name in sorted(archive.namelist()):
            if name.endswith("/"):
                continue
            if re.search(r"(?:license|licence|notice|copying)", name, re.I):
                if archive.getinfo(name).file_size > 16000000:
                    raise ValueError("Oversized embedded license entry")
                result.append((name, archive.read(name)))
            elif name == "classes.jar":
                with zipfile.ZipFile(io.BytesIO(archive.read(name))) as classes:
                    for inner in sorted(classes.namelist()):
                        if not inner.endswith("/") and re.search(
                                r"(?:license|licence|notice|copying)", inner, re.I):
                            result.append((name + "!/" + inner, classes.read(inner)))
    return result


def collect(args) -> int:
    root, out = args.project_root.resolve(), args.output_dir.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for filename in ("THIRD-PARTY-NOTICES.txt", "third-party-inventory.json"):
        (out / filename).unlink(missing_ok=True)
    issues, entries, sections = [], [], []

    def add(component, version, origin, name, data, kind=None):
        text = data.decode("utf-8-sig", errors="replace").replace("\r\n", "\n").strip()
        if not text:
            issues.append(f"Empty license: {component}/{name}")
            return
        # Never serialize cache roots, application sources, environment or tokens.
        if re.search(r"(?:[A-Za-z]:[\\/](?:Users|dev)[\\/]|/Users/|/home/)", text):
            raise ValueError(f"Local absolute path in license text for {component}")
        kind = kind or license_kind(text)
        markers = [label for label in ("GNU LESSER GENERAL PUBLIC LICENSE",
                                       "GNU GENERAL PUBLIC LICENSE",
                                       "GNU AFFERO GENERAL PUBLIC LICENSE",
                                       "Mozilla Public License Version 2.0") if label in text]
        entries.append(dict(component=component, version=version, origin=origin,
                            file=name, sha256=sha256(data), license=kind,
                            review_markers=markers))
        sections.append(f"{'=' * 80}\n{component} {version}\n{origin}\n{name}\n\n{text}\n")
        if kind in ("copyleft-review-required", "review-required"):
            issues.append(f"License review required: {component}/{name}")

    config_path = root / ".dart_tool/package_config.json"
    config = {item["name"]: item for item in read_json(config_path)["packages"]}
    graph_json = read_json(root / ".dart_tool/package_graph.json")
    graph = {item["name"]: item for item in graph_json["packages"]}
    roots = graph_json["roots"]
    if len(roots) != 1:
        raise ValueError("Exactly one private application root is required")
    own = roots[0]
    versions = lock_versions(root / "pubspec.lock")
    runtime, queue = set(), list(graph[own]["dependencies"])
    while queue:
        name = queue.pop()
        if name in runtime or name == own:
            continue
        if name not in graph or name not in config:
            raise ValueError(f"Unresolved runtime package {name}")
        runtime.add(name)
        queue.extend(graph[name].get("dependencies", []))
    flutter = root_from_uri(config_path, config["flutter"]["rootUri"]).parents[1]
    flutter_version = read_json(flutter / "bin/cache/flutter.version.json")
    for name in sorted(runtime):
        version = graph[name]["version"]
        if versions.get(name) != version:
            raise ValueError(f"Stale lock/package graph version for {name}")
        package = root_from_uri(config_path, config[name]["rootUri"])
        license_files = sorted(path for path in package.iterdir() if path.is_file()
                               and re.fullmatch(r"(?:license|licence|notice|copying)(?:\..*)?",
                                                path.name, re.I))
        origin = f"https://pub.dev/packages/{name}/versions/{version}"
        if version == "0.0.0":
            origin = f"Flutter SDK {flutter_version['flutterVersion']}"
        if not license_files and name == "flutter_web_plugins":
            # The SDK package has copyright headers; it inherits SDK LICENSE.
            license_files = [flutter / "LICENSE"]
        if not license_files:
            issues.append(f"Missing runtime Dart license: {name}")
        for path in license_files:
            add(name, version, origin, path.name, path.read_bytes())

    fonts_manifest = args.font_license_manifest or root / "assets/fonts/licenses/manifest.json"
    # A corrected audit manifest can validate an immutable existing build snapshot.
    # Always read that snapshot's license texts and font binaries, not the override's.
    font_license_dir = root / "assets/fonts/licenses"
    font_assets = set()
    manifest = read_json(fonts_manifest)
    if manifest.get("license_hash_normalization") != "CRLF-to-LF only":
        raise ValueError("Unsupported font license hash normalization")
    for family in manifest["families"]:
        path = font_license_dir / family["license_file"]
        license_bytes = verified_font_license(path, family)
        add(f"font/{family['family']}", "bundled", family["license_source"],
            family["license_file"], license_bytes)
        for font in family["fonts"]:
            path = root / font["asset"]
            if sha256(path.read_bytes()) != font["sha256"]:
                raise ValueError(f"Font binary changed: {font['asset']}")
            names = font_names(path)
            if "SIL Open Font License" not in names.get("13", ""):
                raise ValueError(f"Bundled font lacks OFL metadata: {font['asset']}")
            font_assets.add(font["asset"])
            add(f"font/{family['family']}", names.get("5", "unknown"), font["asset"],
                "embedded-copyright-and-license.txt", (names.get("0", "") + "\n" +
                names.get("13", "") + "\n" + names.get("14", "")).encode(), "OFL-1.1")
    actual_fonts = {path.relative_to(root).as_posix() for path in (root / "assets/fonts").glob("*.ttf")}
    if font_assets != actual_fonts:
        raise ValueError("Font license manifest does not match bundled TTF files")

    material_license = flutter / "bin/cache/artifacts/material_fonts/materialicons_license.txt"
    if material_license.is_file():
        add("font/MaterialIcons", "Flutter SDK " + flutter_version["flutterVersion"],
            "Material Icons by Google; https://github.com/google/material-design-icons; "
            "release builds may subset the font with Flutter tooling",
            "materialicons_license.txt", material_license.read_bytes())
    else:
        issues.append("Missing Flutter Material Icons font license")

    engine_revision = flutter_version["engineRevision"]
    engine = flutter / "bin/cache/artifacts/engine"
    engine_artifacts = [
        ("windows-x64-release", "license.windows_flutter.md"),
        ("android-arm-release", "license.flutter_jar_zip.md"),
        ("android-arm64-release", "license.flutter_jar_zip.md"),
        ("android-x64-release", "license.flutter_jar_zip.md"),
    ]
    for artifact, filename in engine_artifacts:
        if args.platform == "windows" and not artifact.startswith("windows-"):
            continue
        if args.platform == "android" and not artifact.startswith("android-"):
            continue
        path = engine / artifact / filename
        if not path.is_file():
            issues.append(f"Missing Flutter engine artifact notice: {artifact}/{filename}")
        else:
            add("flutter-engine/" + artifact, engine_revision, "Flutter SDK artifact cache",
                filename, path.read_bytes(), "engine-aggregate-reference")

    plugins = read_json(root / ".flutter-plugins-dependencies")["plugins"]
    platforms = ("android", "windows") if args.platform == "all" else (args.platform,)
    native_plugins = {platform: sorted(item["name"] for item in plugins[platform]
                                    if not item.get("dev_dependency", False))
                      for platform in platforms}
    native = []
    if args.platform != "windows" and (args.android_report or args.android_artifacts):
        resolved_artifacts = None
        if args.android_artifacts:
            resolved_artifacts = read_json(args.android_artifacts)
            if resolved_artifacts["configuration"] != "releaseRuntimeClasspath":
                raise ValueError("Native manifest is not from the release runtime configuration")
            coordinates = sorted(set(resolved_artifacts["components"]))
            if not coordinates or not resolved_artifacts["artifacts"]:
                raise ValueError("Native artifact manifest is empty")
            embedding = "io.flutter:flutter_embedding_release:1.0.0-" + engine_revision
            if embedding not in coordinates:
                raise ValueError("Native artifact manifest does not match the release Flutter engine")
            if any(item["coordinate"] not in coordinates for item in resolved_artifacts["artifacts"]):
                raise ValueError("Native artifact is absent from its component inventory")
        else:
            coordinates = android_coordinates(args.android_report)
        pom_dir = args.native_pom_dir or out / "native-metadata"
        if args.fetch_native_metadata:
            pom_dir.mkdir(parents=True, exist_ok=True)
            with ThreadPoolExecutor(max_workers=8) as pool:
                list(pool.map(lambda coordinate: fetch_pom(coordinate, pom_dir), coordinates))
        for coordinate in coordinates:
            group, artifact, version = coordinate.split(":")
            base = args.gradle_cache / group / artifact / version
            record = dict(coordinate=coordinate, pom_source=pom_urls(coordinate)[0],
                          licenses=[], artifacts=[])
            licenses, pom_hash = pom_licenses(coordinate, pom_dir, args.gradle_cache,
                                               args.fetch_native_metadata)
            record["licenses"] = licenses
            if pom_hash is None:
                issues.append(f"Missing native Maven license metadata: {coordinate}")
            else:
                record["pom_sha256"] = pom_hash
                if not record["licenses"] and group != "io.flutter":
                    issues.append(f"No license declared by native Maven POM: {coordinate}")
            for item in record["licenses"]:
                if "Software Development Kit" not in item["name"] and not re.search(
                        r"Apache|BSD|MIT", item["name"], re.I):
                    issues.append(f"Review native Maven license declaration: {coordinate}")
            if record["licenses"]:
                declarations = "\n".join(item["name"] + "\n" + item["url"]
                                           for item in record["licenses"])
                add("android/" + coordinate, version, record["pom_source"],
                    "Maven license declaration", declarations.encode(), "native-license-declaration")
            if resolved_artifacts is not None:
                artifacts = sorted(Path(item["path"]) for item in resolved_artifacts["artifacts"]
                                   if item["coordinate"] == coordinate)
                record["metadata_only"] = not artifacts
            else:
                artifacts = sorted(path for path in base.glob("*/*") if path.suffix in (".jar", ".aar"))
                if not artifacts:
                    issues.append(f"Physical native inventory required (possibly metadata-only): {coordinate}")
            embedded_notice_files = set()
            for path in artifacts:
                record["artifacts"].append(dict(file=path.name, sha256=sha256(path.read_bytes())))
                for filename, data in embedded_licenses(path):
                    embedded_notice_files.add(filename)
                    add("android/" + coordinate, version, record["pom_source"],
                        filename, data, "native-artifact-notice")
            record["embedded_notice_files"] = sorted(embedded_notice_files)
            if any("Software Development Kit" in item["name"] for item in record["licenses"]):
                review = reviewed_google_app_client(record)
                if review is None:
                    issues.append(f"Review unclassified SDK client license/artifact: {coordinate}")
                else:
                    record["distribution_review"] = review
            native.append(record)
    elif args.platform != "windows":
        issues.append("Android releaseRuntimeClasspath report was not supplied")
    if args.platform != "windows" and not args.android_artifacts:
        issues.append("Resolved Android physical artifact manifest was not supplied")

    for platform in (("windows",) if args.platform != "android" else ()):
        for name in native_plugins[platform]:
            package = root_from_uri(config_path, config[name]["rootUri"])
            cmake = package / "windows/CMakeLists.txt"
            if not cmake.is_file():
                continue
            match = re.search(r'set\(CPPWINRT_VERSION "([^"]+)"\)', cmake.read_text())
            if not match:
                continue
            version = match[1]
            filename = f"Microsoft.Windows.CppWinRT.{version}.nupkg"
            path = root / "build/windows/x64/packages" / filename[:-6] / filename
            if not path.is_file():
                issues.append(f"Missing native Windows NuGet license evidence: {filename}")
                continue
            for inner, data in embedded_licenses(path):
                add("Microsoft.Windows.CppWinRT", version,
                    f"https://www.nuget.org/packages/Microsoft.Windows.CppWinRT/{version}",
                    inner, data)

    source_links = []
    for entry, section in zip(entries, sections):
        if entry["component"] == "sky_engine":
            # Flutter's aggregate wraps this one upstream source URL across lines.
            joined = section.replace("\n/third_party/", "/third_party/")
            source_links = sorted(set(re.findall(
                r"https://dart\.googlesource\.com/sdk/\+/[0-9a-f]+/third_party/fallback_root_certificates/",
                joined)))
    if not source_links:
        issues.append("Engine MPL fallback_root_certificates source pointer was not found")
    else:
        sections.insert(0, "MPL-2.0 covered fallback root certificates: source available under MPL-2.0 at\n" +
                        "\n".join(source_links) + "\nChrono Lampetia source is provided separately in Chrono-Lampetia-source.zip under the Chrono Lampetia Code License 1.0.\n")

    inventory = dict(schema_version=1, platforms=list(platforms), runtime_dart_packages=sorted(runtime),
                     excluded_dev_only_packages=sorted(set(graph) - runtime - {own}),
                     own_application_source_included=False,
                     pubspec_lock_sha256=sha256((root / "pubspec.lock").read_bytes()),
                     flutter_version=flutter_version["flutterVersion"],
                     flutter_engine_revision=engine_revision, native_plugins=native_plugins,
                     android_runtime_components=native, licenses=entries,
                     dependency_source_links=source_links, unresolved=sorted(set(issues)),
                     scope="License evidence only. Native POM declarations and embedded notices require review; asset provenance and release approval are separate gates.")
    # Keep draft outputs useful, but never signal success if evidence is missing.
    (out / "THIRD-PARTY-NOTICES.txt").write_text(
        "Chrono Lampetia - third-party notices\n\n" + "\n".join(sections), encoding="utf-8")
    (out / "third-party-inventory.json").write_text(
        json.dumps(inventory, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Collected {len(runtime)} runtime Dart packages and {len(native)} native Android components; "
          f"{len(inventory['unresolved'])} unresolved evidence items.")
    for issue in inventory["unresolved"]:
        print("BLOCKED: " + issue, file=sys.stderr)
    return 2 if issues else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--font-license-manifest", type=Path,
                        help="Corrected audit manifest; texts/fonts still read from the project snapshot")
    parser.add_argument("--platform", choices=("windows", "android", "all"), default="all")
    parser.add_argument("--output-dir", type=Path)
    parser.add_argument("--android-report", type=Path)
    parser.add_argument("--android-artifacts", type=Path,
                        help="Private manifest from chronoReleaseLicenseArtifacts Gradle task")
    parser.add_argument("--gradle-cache", type=Path,
                        default=Path.home() / ".gradle/caches/modules-2/files-2.1")
    parser.add_argument("--native-pom-dir", type=Path)
    parser.add_argument("--fetch-native-metadata", action="store_true",
                        help="Fetch POMs from official Google/Maven Central/Flutter repositories")
    parser.add_argument("--emit-gradle-init", type=Path,
                        help="Write a Gradle init script to export the physical release inventory, then exit")
    parser.add_argument("--check-font-license-checkouts", nargs="?", const="HEAD", metavar="GIT_REF",
                        help="Regression check against real Git archive bytes, CRLF checkout and tampering")
    args = parser.parse_args()
    if args.check_font_license_checkouts:
        return check_font_license_checkouts(args.project_root.resolve(), args.check_font_license_checkouts)
    if args.emit_gradle_init:
        args.emit_gradle_init.parent.mkdir(parents=True, exist_ok=True)
        args.emit_gradle_init.write_text(GRADLE_INIT, encoding="utf-8")
        return 0
    if not args.output_dir:
        parser.error("--output-dir is required unless --emit-gradle-init is used")
    try:
        return collect(args)
    except (OSError, ValueError, KeyError, ET.ParseError, zipfile.BadZipFile) as error:
        # Do not expose local paths or environment in release logs.
        print(f"BLOCKED: notice collection failed ({type(error).__name__}); check inputs and local evidence.",
              file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
