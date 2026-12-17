#!/usr/bin/env python3
# Copyright (c) 2025-2026 VargaJoe
# SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
"""Build the public website. Python 3.10+, standard library only.

Only allowlisted assets and generated files enter the output. Application
sources, release binaries, manifest paths and raw environment are never copied.
"""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import hashlib
import html
import ipaddress
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlsplit
import zipfile

SITE = Path(__file__).resolve().parent
REPO = SITE.parent
sys.path.insert(0, str(REPO))
from tool.build_skin_creator import (
    CreatorBuildError, PACKAGE_FILES, RECEIPT, compile_creator, creator_inputs_sha256,
    lampetia_licenses, load_package,
)


class BuildError(ValueError):
    """Invalid release input; no output should be published."""


def application_version(pubspec: Path) -> str:
    versions = re.findall(r"^version:[ \t]*(\S+)", pubspec.read_text(encoding="utf-8"), re.M)
    if len(versions) != 1 or not re.fullmatch(
            r"[0-9]+\.[0-9]+\.[0-9]+(?:-[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)*)?\+[0-9]+", versions[0]):
        raise BuildError("Expected one explicit app version and build number in pubspec.yaml")
    return versions[0]


VERSION = application_version(REPO / "pubspec.yaml")
RELEASE_VERSION = VERSION.split("+")[0]
FLUTTER_VERSION = "3.32.1"
FLUTTER_REVISION = "b25305a8832cfc6ba632a7f87ad455e319dccce8"
GITHUB_RELEASE = f"https://github.com/VargaJoe/chrono-lampetia/releases/download/v{RELEASE_VERSION}/"
PLATFORMS = ("android", "windows")
RELEASE_NAME = "chrono-lampetia-" + VERSION.replace("+", "-build.")
REQUIRED_DOWNLOADS = {
    "android": RELEASE_NAME + "-android.apk",
    "windows": RELEASE_NAME + "-windows-x64.zip",
    "notices": "notices.zip",
    "source": "Chrono-Lampetia-source.zip",
    "checksums": "SHA256SUMS",
}
ARTIFACT_KINDS = (*REQUIRED_DOWNLOADS, "provenance")
# MEGA handles from the immutable alpha.1 release, independent of keys or overrides.
PREVIOUS_HANDLES = {"HVkGSQgB", "nAMH2BAI", "Kc9nEbwZ", "GA8miaDB"}
PUBLIC_ORIGINS = {
    "en": "https://lampetia.vargajoe.eu",
    "hu": "https://lampetia.vargajoe.hu",
}
ANALYTICS_SCRIPT = "assets/analytics.js"
CONSENT_SCRIPT = "assets/consent.js"
GA_ENDPOINTS = "https://*.google-analytics.com https://*.analytics.google.com https://www.googletagmanager.com"
ASSETS = {
    "icon.png": "assets/brand/chrono_lampetia/icon.png",
    "wordmark.png": "assets/brand/chrono_lampetia/wordmark.png",
    **{
        f"{skin}.png": f"docs/images/m2/after_{skin}_light_night_390x844.png"
        for skin in ("helio", "nature_retreat", "metropolis", "cyberpunk")
    },
}
GENERATED = {"index.html", "en/index.html", "hu/index.html", "downloads.json", "SHA256SUMS.txt",
             "language-routes.json", "assets/style.css", "lampetia-licenses.txt"}
OUTPUT_FILES = GENERATED | {f"assets/{name}" for name in ASSETS}
SEARCH_PATHS = ("/robots.txt", "/sitemap.xml")
SEARCH_FILES = {lang + path for lang in PUBLIC_ORIGINS for path in SEARCH_PATHS}


def read_json(path: Path) -> dict:
    try:
        result = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise BuildError(f"Cannot read JSON {path.name}: {exc}") from exc
    if not isinstance(result, dict):
        raise BuildError(f"{path.name} must contain a JSON object")
    return result


def validate_url(value: object, platform: str | None = None, *, filename: str | None = None) -> str | None:
    """Validate a public download URL, preserving its original MEGA fragment."""
    if value is None or value == "":
        return None
    if not isinstance(value, str) or re.search(r'[\s\x00-\x1f\x7f<>"\\]', value):
        raise BuildError("Download URL must be a valid HTTPS URL without whitespace")
    try:
        parsed = urlsplit(value)
        host = parsed.hostname or ""
        port = parsed.port
    except ValueError as exc:
        raise BuildError("Malformed download URL") from exc
    if parsed.scheme != "https" or not host or parsed.username is not None or parsed.password is not None:
        raise BuildError("Download URL requires HTTPS, a host, and no credentials")
    if port not in (None, 443):
        raise BuildError("Download URL must use the standard HTTPS port")
    host = host.lower().rstrip(".")
    if not re.fullmatch(r"[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?", host) or ".." in host:
        raise BuildError("Download URL requires a valid public DNS host")
    if "." not in host or host.endswith((".local", ".localhost", ".internal", ".lan", ".test", ".invalid")):
        raise BuildError("Local and private download hosts are forbidden")
    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        address = None
    if address is not None:
        raise BuildError("Use a public DNS download host, not an IP address")
    # Match the original string so URL parsing cannot hide escapes, an explicit
    # port or empty query/fragment delimiters. Reserve this route on other hosts.
    if platform in REQUIRED_DOWNLOADS and value == GITHUB_RELEASE + REQUIRED_DOWNLOADS[platform]:
        return value
    if platform == "provenance" and filename and value == GITHUB_RELEASE + validate_filename(filename, platform):
        return value
    path = unquote(parsed.path)
    if "/releases/download/" in path.lower() or any(host == domain or host.endswith("." + domain) for domain in (
        "github.com", "githubusercontent.com", "github.io", "githubassets.com",
        "gitlab.com", "bitbucket.org",
    )):
        raise BuildError("Repository links are not accepted for public downloads")
    decoded = unquote(value)
    if "alpha.1" in decoded.lower() or any(handle in decoded for handle in PREVIOUS_HANDLES):
        raise BuildError("Previous alpha download links cannot be reused")
    # Only the named source package or an opaque, single-file MEGA share may
    # carry the reviewed source record. No repository archive or redirect path.
    if platform == "source":
        if host == "mega.nz":
            if (not parsed.query and re.fullmatch(r"/file/[A-Za-z0-9_-]{8}", parsed.path)
                    and re.fullmatch(r"[A-Za-z0-9_-]{43}", parsed.fragment)):
                return value
            raise BuildError("Source MEGA download requires the complete single-file key")
        prefix, _, filename = parsed.path.rpartition("/")
        if (filename != REQUIRED_DOWNLOADS["source"] or parsed.query or parsed.fragment
                or not re.fullmatch(r"(?:/[A-Za-z0-9][A-Za-z0-9._+-]*)*", prefix)):
            raise BuildError("Source link must point directly to the controlled source ZIP")
        path = prefix
    decoded_path = path.lower()
    if re.search(r"(^|[/._+()-])(archive|archives|tarball|zipball|src|source|sources|repo|repository|git|raw|tree|blob)([/._+()-]|$)", decoded_path):
        raise BuildError("Source archive download paths are forbidden")
    if decoded_path.endswith((".tar", ".tar.gz", ".tgz", ".dart", ".py", ".js", ".git")):
        raise BuildError("Source archive download URLs are forbidden")
    return value


def validate_filename(value: object, platform: str) -> str:
    if not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._+()-]{0,179}", value):
        raise BuildError("Artifact filename must be a safe basename, not a path")
    if platform == "provenance":
        if (not value.lower().endswith((".json", ".zip"))
                or re.search(r"(^|[._+()-])(source|sources|src|repository|repo)([._+()-]|$)", value.lower())):
            raise BuildError("Provenance must be a JSON or ZIP without source")
    elif value != REQUIRED_DOWNLOADS[platform]:
        raise BuildError(f"Expected {REQUIRED_DOWNLOADS[platform]} for {platform}")
    return value


def verify_source_archive(archive: Path, commit: str) -> None:
    """Local byte verification is separate from the metadata-only hosted build."""
    try:
        from tool.export_public_source import verify_source
        verify_source(commit, archive)
        with zipfile.ZipFile(archive) as source:
            if source.read("SOURCE_REVISION") != (commit + "\n").encode("ascii"):
                raise BuildError("Source archive revision mismatch")
    except (ValueError, KeyError, zipfile.BadZipFile, ImportError) as exc:
        raise BuildError(f"Source archive verification failed: {exc}") from exc


def checksum_bytes(records: list[dict]) -> bytes:
    """Canonical SHA256SUMS format shared with the release packager."""
    return "".join(f'{r["sha256"]}  {r["filename"]}\n'
                   for r in sorted(records, key=lambda x: x["filename"])
                   if r["platform"] != "checksums").encode("ascii")


def load_downloads(manifest: Path, config: Path | None = None,
                   environ: dict | None = None, artifact_dir: Path | None = None,
                   require_downloads: bool = False) -> list[dict]:
    env = os.environ if environ is None else environ
    data = read_json(manifest)
    if manifest.resolve() == SITE / "downloads.pending.json" and data == {"artifacts": []}:
        data["version"] = VERSION
    if data.get("version") != VERSION:
        raise BuildError(f"Manifest version must be {VERSION}")
    records = data.get("artifacts")
    if not isinstance(records, list):
        raise BuildError("Manifest artifacts must be a list")
    commit = data.get("source_commit")
    if records and (not isinstance(commit, str) or not re.fullmatch(r"[0-9a-f]{40}", commit)):
        raise BuildError("Release requires an exact source_commit")
    # Validate every input layer, even overridden and currently unused links.
    supplied_urls = {}
    if env.get("CHRONO_DOWNLOAD_CONFIG"):
        try:
            env_config = json.loads(env["CHRONO_DOWNLOAD_CONFIG"])
        except (TypeError, json.JSONDecodeError) as exc:
            raise BuildError("CHRONO_DOWNLOAD_CONFIG must be a JSON object") from exc
        if not isinstance(env_config, dict):
            raise BuildError("CHRONO_DOWNLOAD_CONFIG must be a JSON object")
        supplied_urls.update(_config_urls(env_config))
    if config is not None:
        supplied_urls.update(_config_urls(read_json(config)))
    for platform in ARTIFACT_KINDS:
        key = f"CHRONO_{platform.upper()}_URL"
        if key in env:
            supplied_urls[platform] = validate_url(env[key], platform)
    result = {}
    for record in records:
        if not isinstance(record, dict):
            raise BuildError("Each artifact must be an object")
        platform = record.get("platform")
        if platform not in ARTIFACT_KINDS or platform in result:
            raise BuildError(f"Artifact platform must be unique and one of {', '.join(ARTIFACT_KINDS)}")
        if "mandatory" in record and not isinstance(record["mandatory"], bool):
            raise BuildError("Artifact mandatory flag must be a boolean")
        filename = validate_filename(record.get("filename"), platform)
        if record.get("source_commit", commit) != commit or record.get("version", VERSION) != VERSION:
            raise BuildError("Mixed source commits or release versions")
        if platform == "source":
            inputs = record.get("creator_inputs_sha256")
            if record.get("source_commit") != commit or not isinstance(inputs, str) or not re.fullmatch(r"[0-9a-f]{64}", inputs):
                raise BuildError("Source artifact must identify the exact source_commit and creator_inputs_sha256")
        size = record.get("size")
        sha256 = record.get("sha256")
        if not isinstance(size, int) or isinstance(size, bool) or size <= 0:
            raise BuildError("Artifact size must be a positive integer number of bytes")
        if not isinstance(sha256, str) or not re.fullmatch(r"[0-9a-fA-F]{64}", sha256):
            raise BuildError("Artifact SHA-256 must contain exactly 64 hexadecimal characters")
        # Validate the manifest URL even when configuration overrides it.
        url = validate_url(record.get("url"), platform, filename=filename)
        if platform in supplied_urls:
            url = supplied_urls[platform]
        if artifact_dir is not None:
            root = artifact_dir.resolve(strict=True)
            source = root / filename
            if source.is_symlink() or not source.is_file() or source.resolve().parent != root:
                raise BuildError(f"Artifact is missing or escapes artifact directory: {filename}")
            digest = hashlib.sha256()
            with source.open("rb") as stream:
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    digest.update(block)
            if source.stat().st_size != size or digest.hexdigest() != sha256.lower():
                raise BuildError(f"Artifact size or SHA-256 mismatch: {filename}")
            if platform == "source":
                verify_source_archive(source, commit)
        result[platform] = {"platform": platform, "filename": filename, "size": size,
                            "sha256": sha256.lower(), "url": url,
                            "mandatory": platform in REQUIRED_DOWNLOADS or record.get("mandatory", False)}
        if platform == "source":
            result[platform].update(source_commit=commit, creator_inputs_sha256=inputs)
    required = set(REQUIRED_DOWNLOADS) | {key for key, value in result.items() if value["mandatory"]}
    if require_downloads and any(not result.get(key, {}).get("url") for key in required):
        raise BuildError("Release gate requires Android, Windows, notices, source, checksums and every mandatory artifact with final HTTPS URLs")
    if any(result.get(key, {}).get("url") for key in PLATFORMS) and not result.get("source", {}).get("url"):
        raise BuildError("App downloads require the matching source link")
    if REQUIRED_DOWNLOADS.keys() <= result.keys():
        # Optional provenance is outside the release packager's five records.
        sums = checksum_bytes([result[key] for key in REQUIRED_DOWNLOADS])
        record = result["checksums"]
        if record["size"] != len(sums) or record["sha256"] != hashlib.sha256(sums).hexdigest():
            raise BuildError("Checksums do not cover the exact release files and matching source ZIP")
    destinations = [urlsplit(item["url"]) for item in result.values() if item["url"]]
    if len({(url.hostname, unquote(url.path)) for url in destinations}) != len(destinations):
        raise BuildError("Release artifacts require distinct download destinations")
    return [result[platform] for platform in ARTIFACT_KINDS if platform in result]


def _config_urls(config: dict) -> dict:
    if set(config) - {"downloads"} or not isinstance(config.get("downloads"), dict):
        raise BuildError("Download config must contain only a downloads object")
    urls = config["downloads"]
    if set(urls) - set(ARTIFACT_KINDS):
        raise BuildError("Unknown artifact kind in download config")
    return {key: validate_url(value, key) for key, value in urls.items()}


def validate_language_origins(value: object) -> dict[str, str]:
    """Accept two distinct public HTTPS origins, never a URL with a path."""
    if not isinstance(value, dict) or set(value) != {"en", "hu"}:
        raise BuildError("Language origins must contain exactly en and hu")
    result = {}
    for lang, origin in value.items():
        if not isinstance(origin, str) or re.search(r'[\s\x00-\x1f\x7f<>"\\?#]', origin):
            raise BuildError("Language origin must be a plain public HTTPS origin")
        try:
            parsed = urlsplit(origin)
            host = parsed.hostname or ""
            port = parsed.port
        except ValueError as exc:
            raise BuildError("Malformed language origin") from exc
        if (parsed.scheme != "https" or parsed.username is not None or parsed.password is not None
                or port not in (None, 443) or parsed.path not in ("", "/")):
            raise BuildError("Language origin requires HTTPS with no credentials, port or path")
        labels = host.lower().split(".")
        if (len(host) > 253 or len(labels) < 2
                or any(not re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", label) for label in labels)
                or not re.search(r"[a-z]", labels[-1])
                or labels[-1] in {"local", "localhost", "internal", "lan", "test", "invalid", "example"}):
            raise BuildError("Language origin requires a public DNS hostname")
        result[lang] = "https://" + host.lower()
    if result["en"] == result["hu"]:
        raise BuildError("Language origins must be distinct for host-specific defaults")
    return result


def load_language_origins(config: Path | None = None, environ: dict | None = None) -> dict[str, str]:
    env = os.environ if environ is None else environ
    origins = {}
    if "CHRONO_LANGUAGE_ORIGINS" in env:
        try:
            value = json.loads(env["CHRONO_LANGUAGE_ORIGINS"])
        except (TypeError, json.JSONDecodeError) as exc:
            raise BuildError("CHRONO_LANGUAGE_ORIGINS must be an EN/HU JSON object") from exc
        origins = validate_language_origins(value)
    if config is not None:
        origins = validate_language_origins(read_json(config))
    return origins


def search_documents(origins: dict[str, str]) -> dict[str, str]:
    """Only the public language roots are canonical pages."""
    if origins != PUBLIC_ORIGINS:
        return {}
    files = {}
    for lang, origin in origins.items():
        files[f"{lang}/robots.txt"] = f"User-agent: *\nAllow: /\n\nSitemap: {origin}/sitemap.xml\n"
        files[f"{lang}/sitemap.xml"] = (
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
            f'  <url><loc>{origin}/</loc></url>\n'
            '</urlset>\n'
        )
    return files


def language_route_map(origins: dict[str, str], creator_available: bool = False) -> dict:
    """Provider-neutral input for a host's exact-path rewrite configuration."""
    routes = [
        {"origin": origins[lang], "path": path, "target": f"/{lang}/", "kind": "rewrite", "status": 200}
        for lang in ("en", "hu") if lang in origins for path in ("/", "/index.html")
    ]
    if origins == PUBLIC_ORIGINS:
        for lang, origin in PUBLIC_ORIGINS.items():
            for source in (origin, origin.replace("https://", "http://", 1)):
                for path in SEARCH_PATHS:
                    routes.append({"origin": source, "path": path, "target": f"/{lang}{path}",
                                   "kind": "rewrite", "status": 200})
    return {
        "schema_version": 1,
        "default_language": "en",
        "origins": origins,
        "routes": routes,
        "preserve_paths": ["/en", "/hu", "/en/", "/hu/", "/en/index.html", "/hu/index.html"]
                          + (["/create", "/create/", "/create/index.html", "/create/*"] if creator_available else []),
    }


def esc(value: object) -> str:
    return html.escape(str(value), quote=True)


def linebreaks(value: str) -> str:
    return esc(value).replace("&lt;br&gt;", "<br>")


def analytics_measurement(origins: dict[str, str], environ: dict) -> str | None:
    measurement = environ.get("GA4_MEASUREMENT_ID", "").strip()
    if (origins == PUBLIC_ORIGINS and environ.get("GA4_STREAM_CONFIGURED") == "true"
            and re.fullmatch(r"G-[A-Z0-9]{4,20}", measurement)):
        return measurement
    return None


def download_card(platform: str, c: dict, records: dict) -> str:
    record = records.get(platform)
    if record and record["url"]:
        style = "button" if platform == "android" else "text-link"
        action = f'<a class="{style} download" href="{esc(record["url"])}" rel="noreferrer" data-download="{platform}">{esc(c[platform + "_download"])} <span aria-hidden="true">↓</span></a>'
    else:
        action = f'<p class="pending"><span class="status-dot" aria-hidden="true"></span>{esc(c["pending"])}</p><p class="pending-detail">{esc(c["pending_body"])}</p>'
    if record:
        metadata = f'''<dl class="file-meta"><div><dt>{esc(c["file"])}</dt><dd>{esc(record["filename"])}</dd></div>
<div><dt>{esc(c["size"])}</dt><dd>{record["size"]:,} {esc(c["bytes"])}</dd></div></dl>
<details class="checksum"><summary>{esc(c["checksum"])}</summary><p>{esc(c["checksum_help"])}</p><code>{esc(record["sha256"])}</code></details>'''
    else:
        metadata = f'<p class="metadata-pending">{esc(c["artifact_pending"])}</p>'
    runtime = f'<p class="runtime-link"><a href="https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist" rel="noreferrer" data-outbound>{esc(c["windows_runtime"])}</a></p>' if platform == "windows" else ""
    return f'''<article class="download-card"><p class="eyebrow">{esc(c[platform + "_kind"])}</p>
<h3>{esc(c[platform + "_title"])}</h3><p>{esc(c[platform + "_body"])}</p>{runtime}{action}{metadata}</article>'''


def release_information(c: dict, records: dict, base: str) -> str:
    items = []
    for kind in ("source", "notices", "checksums", "provenance"):
        record = records.get(kind)
        if kind == "provenance" and record is None:
            continue
        local_checksums = kind == "checksums" and any(key != "checksums" for key in records)
        url = record.get("url") if record else None
        if local_checksums and not url:
            url = base + "SHA256SUMS.txt"
        title = esc(c[kind + "_title"])
        if url:
            label = esc(c["source_download"]) if kind == "source" else title
            action = f'<a class="text-link" href="{esc(url)}" rel="noreferrer" data-download="{kind}">{label} ↓</a>'
        else:
            action = f'<p class="pending"><span class="status-dot" aria-hidden="true"></span>{esc(c["pending"])}</p>'
        metadata = f'<p class="support-meta">{esc(record["filename"])} · {record["size"]:,} {esc(c["bytes"])}</p><details class="checksum"><summary>SHA-256</summary><code>{esc(record["sha256"])}</code></details>' if record else ""
        anchor = ""
        if kind == "source":
            anchor = ' id="source"'
            action += f'<p><a class="text-link" href="{base}lampetia-licenses.txt" rel="license">{esc(c["source_terms"])}</a></p>'
        items.append(f'<article{anchor}><h3>{title}</h3><p>{esc(c[kind + "_body"])}</p>{action}{metadata}</article>')
    return f'<div class="release-information"><h3>{esc(c["release_information"])}</h3><div class="support-grid">{"".join(items)}</div></div>'


def render_page(lang: str, c: dict, downloads: list[dict], root: bool = False,
                origins: dict[str, str] | None = None, measurement: str | None = None,
                creator_available: bool = False) -> str:
    base = "" if root else "../"
    locale_urls = {code: origins[code] + "/" if origins else f"{base}{code}/" for code in ("en", "hu")}
    canonical = f'<link rel="canonical" href="{esc(locale_urls[lang])}">' if origins else ""
    sharing = ""
    if origins:
        image_url = origins[lang] + "/assets/wordmark.png"
        locales = {"en": "en_US", "hu": "hu_HU"}
        sharing = f'''<meta property="og:type" content="website">
<meta property="og:site_name" content="Chrono Lampetia">
<meta property="og:title" content="{esc(c["title"])}">
<meta property="og:description" content="{esc(c["description"])}">
<meta property="og:url" content="{esc(locale_urls[lang])}">
<meta property="og:locale" content="{locales[lang]}">
<meta property="og:locale:alternate" content="{locales['hu' if lang == 'en' else 'en']}">
<meta property="og:image" content="{esc(image_url)}">
<meta property="og:image:type" content="image/png">
<meta property="og:image:width" content="1860">
<meta property="og:image:height" content="846">
<meta property="og:image:alt" content="{esc(c["sharing_image_alt"])}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{esc(c["title"])}">
<meta name="twitter:description" content="{esc(c["description"])}">
<meta name="twitter:image" content="{esc(image_url)}">
<meta name="twitter:image:alt" content="{esc(c["sharing_image_alt"])}">'''
    sections = ("about", "faces", "downloads", "source", "privacy")
    nav = "".join(f'<a href="#{key}">{esc(label)}</a>' for key, label in zip(sections, c["nav"]))
    creator_action = ""
    if creator_available:
        creator_url = f"/create/?lang={lang}"
        nav += f'<a href="{creator_url}">{esc(c["creator_cta"])}</a>'
        creator_action = f'<div class="creator-action"><p>{esc(c["creator_body"])}</p><a class="button" href="{creator_url}">{esc(c["creator_cta"])}</a><a class="text-link" href="#source">{esc(c["source_title"])}</a></div>'
    current = {lang: ' aria-current="page"'}
    language_analytics = ' data-language referrerpolicy="origin"' if measurement else ""
    languages = "".join(
        f'<a href="{esc(locale_urls[code])}" lang="{code}" hreflang="{code}"'
        f'{language_analytics}{current.get(code, "")}>{label}</a>'
        for code, label in (("en", "EN"), ("hu", "HU"))
    )
    intro = "".join(f'<article><span class="item-number">0{i}</span><h3>{esc(title)}</h3><p>{esc(body)}</p></article>'
                    for i, (title, body) in enumerate(c["intro_items"], 1))
    faces = "".join(f'''<figure class="skin"><div class="screen"><img src="{base}assets/{skin}.png" width="390" height="844" loading="lazy" alt="{esc(c["screenshot_alt"].format(skin=label))}"></div><figcaption><span>{esc(label)}</span><span aria-hidden="true">0{i}</span></figcaption></figure>'''
                    for i, (skin, label) in enumerate(zip(("helio", "nature_retreat", "metropolis", "cyberpunk"), c["skin_labels"]), 1))
    cards = "".join(download_card(platform, c, {r["platform"]: r for r in downloads}) for platform in PLATFORMS)
    support = release_information(c, {r["platform"]: r for r in downloads}, base)
    changes = "".join(f'<li>{esc(item)}</li>' for item in c["changes"])
    alpha = "".join(f'<li>{esc(item)}</li>' for item in c["alpha_items"])
    guide = "".join(f'<li><h3>{esc(title)}</h3><p>{esc(body)}</p></li>' for title, body in c["guide_steps"])
    privacy_items = [*c["privacy_items"]]
    img_src, script_src, connect_src = "'self'", "'none'", "'none'"
    analytics_script = consent = preferences = ""
    if measurement:
        privacy_items.append(c["analytics_privacy"])
        img_src += " " + GA_ENDPOINTS
        script_src = "'self' https://www.googletagmanager.com"
        connect_src = GA_ENDPOINTS + " https://www.google.com"
        config = json.dumps({"measurementId": measurement, "origins": origins, "lang": lang, "version": VERSION})
        analytics_script = f'<script defer src="/{CONSENT_SCRIPT}"></script><script defer src="/{ANALYTICS_SCRIPT}" data-config="{esc(config)}"></script>'
        preferences = f'<a class="text-link" href="#analytics-consent" id="cookie-preferences" hidden>{esc(c["cookie_preferences"])}</a>'
        consent = f'''<aside id="analytics-consent" aria-labelledby="analytics-consent-title" hidden>
<div class="consent-heading"><h2 id="analytics-consent-title" tabindex="-1">{esc(c["cookie_preferences"])}</h2><button type="button" data-consent-close aria-label="{esc(c["cookie_close"])}">×</button></div>
<p>{esc(c["cookie_message"])}</p>
<div class="consent-actions"><button type="button" data-consent="granted" aria-pressed="false">{esc(c["cookie_accept"])}</button><button type="button" data-consent="denied" aria-pressed="false">{esc(c["cookie_decline"])}</button><a href="#privacy">{esc(c["nav"][-1])}</a></div>
</aside>'''
    privacy = "".join(f'<article><h3>{esc(title)}</h3><p>{esc(body)}</p></article>' for title, body in privacy_items)
    return f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="dark">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src {img_src}; style-src 'self'; base-uri 'none'; form-action 'none'; object-src 'none'; script-src {script_src}; connect-src {connect_src}">
<meta name="referrer" content="no-referrer">
<meta name="description" content="{esc(c["description"])}">
<meta name="theme-color" content="#101010">
<title>{esc(c["title"])}</title>
<link rel="icon" href="{base}assets/icon.png" type="image/png">
<link rel="stylesheet" href="{base}assets/style.css">
{canonical}
{sharing}
<link rel="alternate" hreflang="en" href="{esc(locale_urls["en"])}">
<link rel="alternate" hreflang="hu" href="{esc(locale_urls["hu"])}">
<link rel="alternate" hreflang="x-default" href="{esc(locale_urls["en"])}">
{analytics_script}
</head>
<body id="top">
<a class="skip-link" href="#main">{esc(c["skip"])}</a>
<header class="site-header wrap">
<a class="brand" href="#top"><img src="{base}assets/icon.png" alt="" width="30" height="30"><span>CHRONO LAMPETIA</span></a>
<nav class="main-nav" aria-label="{esc(c["nav_label"])}">{nav}</nav>
<nav class="language-nav" aria-label="{esc(c["language_label"])}">{languages}</nav>
</header>
<main id="main">
<section class="brand-hero wrap" aria-labelledby="hero-title">
<div class="brand-identity"><p class="eyebrow">{esc(c["hero_eyebrow"])}</p><img class="brand-art" src="{base}assets/wordmark.png" width="1860" height="846" alt="Chrono Lampetia" fetchpriority="high"></div>
<div class="brand-story"><h1 id="hero-title">{esc(c["hero_title"])}</h1><p class="hero-body">{esc(c["hero_body"])}</p><div class="hero-actions"><a class="button" href="#downloads">{esc(c["hero_cta"])} <span aria-hidden="true">↓</span></a><a class="text-link" href="#faces">{esc(c["hero_secondary"])} <span aria-hidden="true">↗</span></a></div><p class="release-note">{esc(c["hero_note"])}</p><p class="app-language">{esc(c["app_language"])}</p></div>
</section>
<section id="faces" class="section faces" aria-labelledby="faces-title"><div class="wrap"><p class="eyebrow">{esc(c["looks_eyebrow"])}</p><div class="section-heading"><h2 id="faces-title">{linebreaks(c["looks_title"])}</h2><p>{esc(c["looks_body"])}</p></div><div class="skin-grid">{faces}</div><p class="fixture-note">{esc(c["fixture_note"])}</p>{creator_action}</div></section>
<section id="about" class="section about wrap" aria-labelledby="about-title"><p class="eyebrow">{esc(c["intro_eyebrow"])}</p><div class="section-heading"><h2 id="about-title">{esc(c["intro_title"])}</h2><p>{esc(c["intro_body"])}</p></div><div class="intro-grid">{intro}</div></section>
<section id="downloads" class="section wrap" aria-labelledby="downloads-title"><p class="eyebrow">{esc(c["downloads_eyebrow"])}</p><div class="section-heading"><h2 id="downloads-title">{esc(c["downloads_title"])}</h2><p>{esc(c["downloads_body"])}</p></div><div class="download-grid">{cards}</div>{support}
<aside class="alpha-note"><h3>{esc(c["changes_title"])}</h3><ul>{changes}</ul></aside>
<aside class="alpha-note"><h3>{esc(c["alpha_title"])}</h3><ul>{alpha}</ul></aside></section>
<section class="section guide wrap" aria-labelledby="guide-title"><div><p class="eyebrow">{esc(c["guide_eyebrow"])}</p><h2 id="guide-title">{esc(c["guide_title"])}</h2></div><ol>{guide}</ol></section>
<section id="privacy" class="section privacy wrap" aria-labelledby="privacy-title"><p class="eyebrow">{esc(c["privacy_eyebrow"])}</p><div class="section-heading"><h2 id="privacy-title">{linebreaks(c["privacy_title"])}</h2><p>{esc(c["privacy_body"])}</p></div><div class="privacy-grid">{privacy}</div><p class="service-links">{esc(c["third_party"])} <a href="https://operations.osmfoundation.org/policies/nominatim/" rel="noreferrer" data-outbound>{esc(c["nominatim"])}</a> · <a href="https://osmfoundation.org/wiki/Privacy_Policy" rel="noreferrer" data-outbound>{esc(c["osm"])}</a></p></section>
</main>
<footer class="site-footer wrap"><div><span class="footer-brand">Chrono Lampetia</span><p>{esc(c["footer_line"])}</p></div><div class="footer-meta"><p>{esc(c["footer_note"])}</p>{preferences}<a class="text-link" href="#top">{esc(c["back_to_top"])}</a></div></footer>
{consent}
</body></html>
'''


def build(output: Path, downloads: list[dict], origins: dict[str, str] | None = None,
          environ: dict | None = None, creator_dir: Path | None = None,
          require_creator: bool = False) -> Path:
    if require_creator and creator_dir is None:
        raise BuildError("Release gate requires --creator-dir with a verified browser skin creator")
    try:
        creator_files = load_package(creator_dir) if creator_dir is not None else {}
        licenses = lampetia_licenses()
    except CreatorBuildError as exc:
        raise BuildError(str(exc)) from exc
    source_record = next((record for record in downloads if record["platform"] == "source"), None)
    if creator_files and source_record:
        compiled_inputs = json.loads(creator_files[RECEIPT])["creator_inputs_sha256"]
        if not compiled_inputs or compiled_inputs != source_record["creator_inputs_sha256"]:
            raise BuildError("Compiled creator does not match release source inputs")
    origins = validate_language_origins(origins) if origins is not None else {}
    measurement = analytics_measurement(origins, environ if environ is not None else {})
    if output.is_symlink():
        raise BuildError("Output cannot be a symbolic link")
    output = output.resolve()
    if output == SITE or output in (REPO, *SITE.parents) or output.is_symlink():
        raise BuildError("Output must be a dedicated static-site directory")
    # Refuse existing foreign content instead of deleting or accidentally
    # publishing it. Rebuilds of exactly this allowlisted output are supported.
    if output.exists():
        allowed_files = (OUTPUT_FILES | SEARCH_FILES | {CONSENT_SCRIPT, ANALYTICS_SCRIPT}
                         | {f"create/{name}" for name in PACKAGE_FILES})
        for file in output.rglob("*"):
            if file.is_symlink() or (file.is_file() and file.relative_to(output).as_posix() not in allowed_files):
                raise BuildError("Output contains unrecognized files; use an empty dedicated directory")
    old_creator = {}
    if (output / "create").exists():
        try:
            old_creator = load_package(output / "create", replacing=True)
        except CreatorBuildError as exc:
            raise BuildError(str(exc)) from exc
    content = read_json(SITE / "content.json")
    if set(content) != {"en", "hu"} or set(content["en"]) != set(content["hu"]):
        raise BuildError("EN and HU content must have matching complete keys")
    for strings in content.values():
        for key in ("hero_note", "downloads_body"):
            strings[key] = strings[key].replace("{version}", VERSION)
    # Render and validate every source before changing the output.
    pages = {
        name: render_page(lang, content[lang], downloads, root=root, origins=origins, measurement=measurement,
                          creator_available=bool(creator_files))
        for name, lang, root in (("index.html", "en", True), ("en/index.html", "en", False), ("hu/index.html", "hu", False))
    }
    pages.update(search_documents(origins))
    sources = {f"assets/{name}": REPO / source for name, source in ASSETS.items()}
    if measurement:
        sources[CONSENT_SCRIPT] = SITE / "consent.js"
        sources[ANALYTICS_SCRIPT] = SITE / "analytics.js"
    for source in sources.values():
        if source.is_symlink() or not source.is_file() or not source.resolve().is_relative_to(REPO):
            raise BuildError("Allowlisted site asset is missing or is an unsafe link")
    styles = (SITE / "style.css").read_text(encoding="utf-8")
    output.mkdir(parents=True, exist_ok=True)
    (output / "assets").mkdir(exist_ok=True)
    for name, page in pages.items():
        target = output / name
        target.parent.mkdir(exist_ok=True)
        target.write_text(page, encoding="utf-8")
    for name in SEARCH_FILES - pages.keys():
        (output / name).unlink(missing_ok=True)
    (output / "assets/style.css").write_text(styles, encoding="utf-8")
    (output / "lampetia-licenses.txt").write_bytes(licenses)
    if not measurement:
        for script_name in (CONSENT_SCRIPT, ANALYTICS_SCRIPT):
            stale_script = output / script_name
            if stale_script.is_file():
                stale_script.unlink()
    for name, source in sources.items():
        shutil.copyfile(source, output / name)
    public = {"version": VERSION, "artifacts": downloads}
    if source_record:
        public["source_commit"] = source_record["source_commit"]
    (output / "downloads.json").write_text(json.dumps(public, indent=2) + "\n", encoding="utf-8")
    (output / "SHA256SUMS.txt").write_bytes(checksum_bytes(downloads))
    for name in old_creator.keys() - creator_files.keys():
        (output / "create" / name).unlink()
    for name, data in creator_files.items():
        target = output / "create" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    # Only empty generated directories are removed; foreign content was rejected
    # during preflight, before any output was changed.
    if old_creator and not creator_files:
        for directory in sorted((output / "create").rglob("*"), key=lambda path: len(path.parts), reverse=True):
            if directory.is_dir():
                directory.rmdir()
        (output / "create").rmdir()
    (output / "language-routes.json").write_text(json.dumps(language_route_map(origins, bool(creator_files)), indent=2) + "\n", encoding="utf-8")
    return output


def release_downloads(artifact_dir: Path | None = None) -> list[dict]:
    """Select the app's exact release, independently of local preview overrides."""
    manifest = SITE / "releases" / f"{RELEASE_VERSION}.json"
    records = load_downloads(manifest, environ={}, artifact_dir=artifact_dir, require_downloads=True)
    if any(record["url"] and record["url"] != GITHUB_RELEASE + record["filename"] for record in records):
        raise BuildError("Release downloads must use the matching GitHub release")
    source = next(record for record in records if record["platform"] == "source")
    if source["creator_inputs_sha256"] != creator_inputs_sha256(REPO):
        raise BuildError("Skin Studio inputs differ from the selected release source")
    return records


def sdk_matches(root: Path) -> bool:
    if not (root / ".git").exists():
        return False
    result = subprocess.run(["git", "-C", str(root), "rev-parse", "HEAD"],
                            capture_output=True, text=True)
    return result.returncode == 0 and result.stdout.strip() == FLUTTER_REVISION


def compile_release_creator(output: Path, flutter: str | None) -> Path:
    installed = shutil.which(flutter or "flutter")
    if installed and sdk_matches(Path(installed).resolve().parent.parent):
        return compile_creator(output, installed)
    if flutter:
        raise BuildError(f"Expected Flutter {FLUTTER_VERSION} at the supplied --flutter path")
    # A clean machine needs no permanent SDK installation.
    with tempfile.TemporaryDirectory(prefix="lampetia-flutter-") as directory:
        subprocess.run(["git", "clone", "--quiet", "--depth", "1", "--branch", FLUTTER_VERSION,
                        "https://github.com/flutter/flutter.git", directory], check=True)
        if not sdk_matches(Path(directory)):
            raise BuildError("Unexpected Flutter SDK revision")
        executable = "flutter.bat" if os.name == "nt" else "flutter"
        return compile_creator(output, str(Path(directory) / "bin" / executable))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true",
                        help="Build the complete bilingual site and Skin Studio for the current app version")
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--download-config", "--config", type=Path)
    parser.add_argument("--artifact-dir", type=Path, help="Also verify release bytes; binaries are never copied")
    parser.add_argument("--language-origins", type=Path, help="EN/HU HTTPS origin JSON; otherwise CHRONO_LANGUAGE_ORIGINS or local links")
    parser.add_argument("--require-downloads", action="store_true", help="Require HTTPS links for Android, Windows, notices, source, checksums and mandatory records")
    parser.add_argument("--creator-dir", type=Path, help="Verified build/skin-creator-web package to mount at /create/")
    parser.add_argument("--build-creator", action="store_true", help="Compile and include the browser creator in one site build")
    parser.add_argument("--flutter", help="Flutter executable used by --build-creator or --release")
    parser.add_argument("--require-creator", action="store_true", help="Fail if the browser skin creator package is omitted")
    parser.add_argument("--output", type=Path, default=SITE / "dist")
    args = parser.parse_args(argv)
    with ExitStack() as staging:
        return run_build(args, staging)


def run_build(args: argparse.Namespace, staging: ExitStack) -> int:
    try:
        if args.build_creator and args.creator_dir is not None:
            raise BuildError("Choose --build-creator or a prebuilt --creator-dir, not both")
        origins = load_language_origins(args.language_origins)
        creator_dir = args.creator_dir
        if args.release:
            if args.manifest or args.download_config:
                raise BuildError("--release selects its own manifest and download links")
            downloads = release_downloads(args.artifact_dir)
            origins = origins or PUBLIC_ORIGINS
            if creator_dir is None:
                # Keep release packaging independent of an older local preview.
                (REPO / "build").mkdir(exist_ok=True)
                stage = staging.enter_context(tempfile.TemporaryDirectory(
                    prefix="release-creator-", dir=REPO / "build"))
                creator_dir = compile_release_creator(Path(stage) / "creator", args.flutter)
        else:
            downloads = load_downloads(args.manifest or SITE / "downloads.pending.json", args.download_config,
                                       artifact_dir=args.artifact_dir, require_downloads=args.require_downloads)
            if args.build_creator:
                creator_dir = compile_creator(REPO / "build/skin-creator-web", args.flutter or "flutter")
        result = build(args.output, downloads, origins=origins or None, environ=os.environ,
                       creator_dir=creator_dir, require_creator=args.require_creator or args.release)
    except (BuildError, CreatorBuildError, OSError, subprocess.CalledProcessError) as exc:
        print(f"Website build failed: {exc}", file=sys.stderr)
        return 1
    ready = sum(bool(item["url"]) for item in downloads if item["platform"] in REQUIRED_DOWNLOADS)
    print(f"Built {result} — {ready}/{len(REQUIRED_DOWNLOADS)} mandatory final download links; version {VERSION}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
