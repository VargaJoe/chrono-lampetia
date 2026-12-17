# Chrono Lampetia alpha website

The independent static presentation/download site lives in `website/`. It uses
Python 3.10+ and the standard library to generate real English and Hungarian
HTML documents. The local-preview root is English; `/en/` and `/hu/` work without
JavaScript or language detection. The app interface itself is currently English.
The optional `/create/` browser skin creator has English and Hungarian controls.
The primary download is Android `1.0.0-alpha.2+6`. Windows x64 is an experimental
preview of the same version. The English and Hungarian
release notes describe skin import, synchronized clocks and Android reopening.

## Artwork and clock-face direction

The opening section gives the original gold Chrono Lampetia wordmark the main
visual role, followed by the introduction and download action. The four bundled
clock faces appear before the solar-time explanation. Both languages share this
layout; local design-comparison controls are not part of the generated site.

The former illustrative dial is preserved as
[`images/design/solar-dial-skin-concept.svg`](images/design/solar-dial-skin-concept.svg)
for a possible future app skin. It is a static design reference, not an
implemented skin; no existing skin has been selected for replacement. This
reference stays outside the generated website's asset allowlist.

## Release build

Run one command from the repository root with Python 3.10+ and Git:

```sh
python website/build.py --release
```

The command builds the English and Hungarian pages and Skin Studio in
`website/dist/`. It generates `language-routes.json` for the two public
origins and does not upload or publish anything.

The app version in `pubspec.yaml` selects
`website/releases/<version-without-build-number>.json`. Commit that manifest
when preparing each release. The full version including the build number,
GitHub tag, filenames, checksum list and editor source inputs must agree.
A missing or stale manifest fails before compilation. Download URL overrides
are ignored in this mode. To verify the actual files as well, add
`--artifact-dir <release-directory>`.

The build uses the pinned Flutter checkout on PATH when available. Otherwise
it retrieves a temporary SDK and verifies its revision before running Flutter.
Allow network access for the SDK and dependencies. Use `--flutter <executable>`
to require a specific matching installation or `--creator-dir <directory>`
to reuse a verified editor package for the same source. The build leaves
existing preview packages alone.

## Build and preview

From the repository root:

```powershell
python -B website/build.py
python -B website/test_build.py
python -B -m http.server 8765 --bind 127.0.0.1 --directory website/dist
```

Preview `http://127.0.0.1:8765/`, `/en/` and `/hu/`. Stop the server with Ctrl+C.
The default build uses `website/downloads.pending.json` and visibly marks the
Android, Windows, source, notices and checksum downloads as pending. It provides no
invented download links. `website/dist/` is ignored by Git and can be rebuilt.
Use `-B` to avoid a host-wide Python bytecode-cache configuration writing outside
this checkout.

Build the complete landing site and browser skin creator in one command:

```powershell
python -B website/build.py --build-creator --require-creator
```

This requires the project Flutter SDK; `--flutter <flutter.bat-path>` selects it
explicitly. To reuse its sanitized output, use `--creator-dir
build/skin-creator-web --require-creator` instead of `--build-creator`. The output
contains `/create/?lang=en` and `/create/?lang=hu`; localized navigation/buttons
appear only when the verified creator package is included. Landing-only previews
omit those links. See [browser skin creator](browser-skin-creator.md) for the user
flow, artifact boundary and manual checks.

## Host language defaults

Optional public language origins come from `CHRONO_LANGUAGE_ORIGINS`, a JSON
object containing exactly `en` and `hu`, or from `--language-origins <json-file>`.
The file takes precedence over the environment. Both are validated when supplied;
malformed environment input is not silently hidden by a file override.

Generic configuration example (supply the actual owner-approved origins through
the build environment or a local JSON file):

```json
{
  "en": "https://english.example.org",
  "hu": "https://magyar.example.org"
}
```

The values must be distinct public HTTPS origins. A trailing root slash and the
default HTTPS port are normalized. Credentials, query strings, fragments,
non-root paths, non-default ports, local/IP hosts and malformed hostnames fail
the build before output is changed. Language routing uses the supplied origins.

When configured, all three documents use the matching language's origin root
for their canonical link, and both origin roots for `hreflang` and the visible
EN/HU language switcher. The EN root is also `x-default`. Explicit `/en/` and
`/hu/` documents remain available on either host; their canonical points to the
corresponding language's preferred host root. Assets stay local relative URLs.

Configured public builds also emit localized Open Graph and large-image Twitter
card metadata. Their canonical page and image URLs are absolute HTTPS URLs on
the matching language origin. The sharing image reuses the original gold
wordmark, with its PNG type, 1860×846 dimensions and localized alternative text.
Unconfigured localhost builds omit these public-only tags.

Every build emits provider-neutral `language-routes.json`:

- `schema_version`: `1`.
- `default_language`: `en`, the unconfigured static root document.
- `origins`: the normalized EN/HU configuration, or `{}` for local preview.
- `routes` lists exact host/path rewrites with `origin`, `path`, `target`,
  `kind: "rewrite"` and `status: 200`. All configured builds map `/` and `/index.html`
  to `/en/` or `/hu/` on the matching HTTPS host. The public pair adds the
  search paths below.
- `preserve_paths`: `/en`, `/hu`, `/en/`, `/hu/`, `/en/index.html`, `/hu/index.html`.
  With a creator build, also `/create`, `/create/`, `/create/index.html`, and the
  `/create/*` asset subtree. These are preservation hints, never wildcard language
  rewrites.

A hosting adapter can translate these exact rules into its native configuration
after the generic build. Serve each configured host's root and `/index.html`
from the target language document while preserving the browser's root URL.
Do not add a wildcard language rule or redirect the explicit language paths;
visitors must be able to choose either language. The route map is descriptive:
it does not configure DNS or routing by itself. A plain local HTTP server ignores
it and continues to serve the English root with relative language links. With
no origins, `routes` is empty and canonical tags are omitted.

Provider-specific setup and any hosting adapter command belong in operational
memory, outside this provider-independent source. Deploy from a fresh generated
directory; rerunning the generic builder rejects unrecognized files that a
hosting adapter has added to its previous output.

## Search discovery

With the two official language origins below, the build generates each
language's `robots.txt` and `sitemap.xml` alongside its HTML. The route map adds
eight exact HTTP and HTTPS rules serving `/robots.txt` and `/sitemap.xml` from
the corresponding language directory. Apply all rules as forced 200 rewrites
before any fallback. No other host receives a root discovery file.

Each robots file advertises its own HTTPS sitemap. Each sitemap lists only the
canonical HTTPS root. Language aliases, section anchors, assets and downloads
stay out. When adding a canonical page, update `search_documents()` and its
tests in the same change. A preview rebuild removes the generated search files.
Generation is independent of analytics and does not submit anything to Google.

## Optional website analytics

The production build uses the existing language origins and the shared VargaJoe
GA4 stream. The settings below are public build inputs.

```dotenv
CHRONO_LANGUAGE_ORIGINS={"en":"https://lampetia.vargajoe.eu","hu":"https://lampetia.vargajoe.hu"}
GA4_MEASUREMENT_ID=G-V26X7NBFRV
GA4_STREAM_CONFIGURED=true
```

Set `GA4_STREAM_CONFIGURED=true` after confirming Enhanced Measurement is off on
the shared stream, including its automatic outbound, download and history-based
events. Missing or invalid settings, and any pair other than the two official
origins, leave analytics disabled. The runtime also checks the exact HTTPS
origin, public landing path and document language. Both host roots, their
`/index.html` aliases and the explicit `/en/` and `/hu/` documents are covered.
The privacy section is part of the landing document at `#privacy`.

Only acceptance loads Google's tag. Advertising consent stays denied. The
script sets `send_page_view:false` globally and on the stream, then sends one
explicit `page_view` with `app_name=lampetia`, the language, a fixed title and a
clean page URL. Referrers are reduced to the origin. Enabled builds add the local
shared preference script followed by the app adapter, and narrowly scoped Google
endpoints to their existing content policy.

The footer's **Cookie preferences** opens the panel and shows the current
choice. Declining disables collection for that host, including in other tabs.
The byte-identical shared `consent.js` owns the 180-day `vj-consent` and
`vj-consent-explicit` cookies (Path=/, Secure, SameSite=Lax). Participating public
sites share the choice under .vargajoe.hu or .vargajoe.eu; the two parent domains
keep separate choices. A host's previous localStorage choice is imported once
only if no shared preference exists, and never replaces a shared denial. Reads
use an optional `vj-consent-legacy-denied` guard for imported denials, expiring
by May 24, 2027; explicit choices take precedence. Local/HTTP/nonstandard-port
preferences use separate `vj-consent-local*` host-only names. Reads
do not refresh expiry. Legacy `vj_consent` URL markers are removed without
granting permission, preserving `_gl`, other query fields and fragments.
Language links never export consent. Shared changes refresh on focus, page
lifecycle and interactions, with a polling fallback; withdrawal clears visible
analytics cookies and applies across participating sites on that parent domain.

App download events contain the platform (`android` or `windows`) and release
version. Release-information download events omit those two fields. The Windows
runtime and the two map-service policy links emit outbound events. Click events
send the destination hostname, app name and language. Download URLs, paths,
filenames, query values and MEGA keys stay out of the event payload. Internal
anchors and language links stay out of the click metrics.
The creator has its own local-only CSP and never includes consent or analytics
scripts. Its local file/project/export activity is outside landing analytics.

The live check follows a separately authorized release and uses its deploy ID.
Verify one page view per loaded page after acceptance, no measurement before
acceptance or after decline, parent-domain sharing and separate .hu/.eu choices.
See [Google's consent guide](https://developers.google.com/tag-platform/security/guides/consent)
and [manual page views](https://developers.google.com/analytics/devguides/collection/ga4/views).

## Manual candidate checks

Use the reviewed output of the [release pipeline](release-pipeline.md). Run
the site checks locally against the exact release files and a freshly compiled
creator from the same application inputs. Example with project-local paths
for an already prepared candidate and its approved link configuration:

```powershell
python -B website/build.py --manifest build/release/release.json --artifact-dir build/release --download-config build/download-config.json --require-downloads --build-creator --require-creator
```

For a local alpha.2 check, use `--manifest website/releases/1.0.0-alpha.2.json`
in place of the sample manifest and omit `--download-config`. Point
`--artifact-dir` at the five downloaded assets. The manifest contains the
exact release URLs. Keep this output local while the repository is private.
Verify anonymous access to all five files before deploying either language.

The pending manifest intentionally fails this command with exit code 1. The
gate requires **Android, Windows, source, notices and checksums** with distinct
final HTTPS links, plus every additional record marked `mandatory: true`.
Even without the strict gate, app links require a matching source link.
Invalid inputs fail before changing website output.

`--artifact-dir` compares local sizes and SHA-256 digests, regenerates the
allowlisted source export from the identified Git commit for byte comparison,
and checks its `SOURCE_REVISION`. Run this check in the private checkout with
that commit available. Keep binaries, source ZIPs and private metadata outside
the published directory. Once a reviewed, sanitized manifest with verified
public links exists, a hosted build can omit `--artifact-dir` and use
`--manifest <approved-manifest> --require-downloads --build-creator --require-creator`.
This verifies metadata, checksums and creator inputs without needing the release
files or Git history. It cannot verify the bytes at a remote URL. Before release,
download every final link anonymously and compare the size and SHA-256 with the
candidate. Repeat after any link change.

Only the generated `website/dist/` directory is a public site artifact. Never
publish the repository root, `website/` source directory, build folders, signing
material or a source tree as the site. Distribute the verified source ZIP
separately. The builder performs no uploads or deployment.

## Source access and retention

The app and Skin Creator direct recipients to `/en/#source` or `/hu/#source`.
The loading and JavaScript-disabled page at `/create/` also sends visitors to
these local anchors. Each language provides a dedicated source download,
file name, size and digest separate from the notices ZIP. Source recipients
can follow [the build instructions](public-source.md) in the archive.
Both the landing site and the creator include `lampetia-licenses.txt` assembled
from `NOTICE.md`, `LICENSE` and `licenses/Lampetia-artwork.txt`. Existing font and
third-party notices retain their own terms.

Preserve the immutable alpha.1 manifest in `website/releases/` for historical
checks. Never reuse its MEGA links for alpha.2. When promoting another
release, keep each previous source ZIP, hash and version available and retain
the previous download entries under both source anchors. The stable filename
applies within each release. Use separate permanent hosted files or versioned
directories so an older link continues to deliver its own source. Verify old
and new links anonymously before replacing either landing page.

## Release manifest contract

The release manifest has version `1.0.0-alpha.2+6`, a 40-character lowercase
hexadecimal `source_commit` and an `artifacts` array. The empty preview can omit
the commit. Each record has the following public fields.

| Field | Meaning |
| --- | --- |
| `platform` | Unique `android`, `windows`, `source`, `notices`, `checksums` or `provenance` |
| `filename` | Exact approved basename for this release |
| `size` | Positive integer, exact byte count |
| `sha256` | Exactly 64 hexadecimal characters |
| `url` | Final public HTTPS URL, or absent/null while pending |
| `mandatory` | Optional boolean; adds a required download to the strict gate |
| `source_commit` | Required on the source record and identical to the release commit |
| `creator_inputs_sha256` | Required on the source record, 64 lowercase hex characters |

The required files are `chrono-lampetia-1.0.0-alpha.2-build.6-android.apk`,
`chrono-lampetia-1.0.0-alpha.2-build.6-windows-x64.zip`, `notices.zip`,
`Chrono-Lampetia-source.zip` and `SHA256SUMS`. Optional provenance accepts
`.json` or `.zip` without sources. Only the dedicated controlled source ZIP
may contain app, creator and site source. The notices package remains separate.

The creator build compares `creator_inputs_sha256()` before and after compilation
and stores it in the schema 2 receipt. The digest includes Dart, assets, fonts,
dependency files, creator build code and project licences. The release manifest
must match this digest when supplying a source link. Later URL-only changes
leave the digest intact. Old schema 1 packages can only be replaced after
verification. Recompile the creator to include the new licences and receipt.

The builder always writes `SHA256SUMS.txt` from the manifest's non-checksum
artifact records in filename order, using `hash`, two spaces, `filename` and LF.
Both languages link to that local file during partial previews. A release must
link to the external `SHA256SUMS` record, whose size and digest must match the
four required payloads including source. The generated list can additionally
include optional provenance. Neither checksum file hashes itself.

`downloads.json` in the output contains only the canonical public artifact fields
above. Extra input fields such as local paths or private release-tool metadata
are discarded. Do not put secrets in any public URL or field.

## Supplying download URLs

URLs can be included directly in manifest records, supplied in a configuration
file, or injected with environment variables. Precedence, lowest to highest:

1. Manifest record `url`.
2. `CHRONO_DOWNLOAD_CONFIG`, a JSON object in the same format as the config file.
3. `--download-config <path>` (alias: `--config`).
4. `CHRONO_ANDROID_URL`, `CHRONO_WINDOWS_URL`, `CHRONO_NOTICES_URL`, `CHRONO_SOURCE_URL`,
   `CHRONO_CHECKSUMS_URL`, `CHRONO_PROVENANCE_URL`.

The JSON config shape is `{ "downloads": { "android": "…", "windows": "…",
"notices": "…", "source": "…", "checksums": "…" } }`. The file
`website/download-config.example.json` starts with blank
values. A blank override explicitly makes that download pending, even if the
manifest had a URL. A URL alone never creates a download without matching artifact
metadata. Unknown config keys and malformed configuration fail the build.

Only HTTPS on the normal TLS port, without credentials or whitespace, is
accepted. The source URL must end in the exact `Chrono-Lampetia-source.zip`
basename without query or fragment, or use a single-file MEGA share with
its full decryption key. Local/private hosts, IP addresses, repository paths
and other source archive paths fail validation. GitHub downloads must match
`https://github.com/VargaJoe/chrono-lampetia/releases/download/v1.0.0-alpha.2/`
followed by the exact filename for that artifact. Other repository links,
raw, codeload, GitHub Pages, GitLab and Bitbucket links are rejected. MEGA HTTPS links
are supported, and the complete `#decryption-fragment` survives validation,
HTML escaping and the public JSON manifest. The builder never requests these
URLs, logs environment values or copies artifact binaries.

## Public asset boundary and provenance

`build.py` has an explicit six-image allowlist; there is no recursive source
directory copy:

- Brand: `assets/brand/chrono_lampetia/icon.png` and `wordmark.png`.
- Four generated test captures:
  `docs/images/m2/after_{helio,nature_retreat,metropolis,cyberpunk}_light_night_390x844.png`.
- Landing styles come only from `website/style.css`.

The capture provenance is documented in `docs/images/m2/README.md`: fixed public
Budapest coordinates, civil time 2026-10-23 00:00:00, solar sample 23:32:07, hidden
map, Flutter test renderer. The gallery captions in both languages disclose that
the images are generated fixtures and contain no personal device/location data.
Live, native and browser screenshots are not on the public allowlist.

The output contains three HTML documents, one CSS file, those six images,
`downloads.json`, `SHA256SUMS.txt`, `lampetia-licenses.txt` and `language-routes.json`. Official builds add four
search files. Enabling analytics adds `assets/consent.js` and `assets/analytics.js`.
The builder refuses a source or ancestor directory, symlinks and unrecognized
files. When analytics is disabled, the Content
Security Policy blocks script execution and browser connections from the page.
The privacy section discloses ordinary hosting and download-provider logs.
An optional verified `create/` subtree adds the compiled browser authoring tool,
its local shell, runtime assets, font notices and hash receipt. Its allowlist is
separate from the landing images; application source, native release files,
source maps and unknown files are rejected. The creator's policy permits only
same-origin connections plus local `blob:` reads for browser-selected files;
scripts and WebAssembly stay local, and analytics is excluded. This does not
allow external HTTP(S) uploads.

## Content and acceptance limits

`website/content.json` owns EN/HU visitor copy; matching language keys are checked.
It explains solar versus civil time, approximate solar events, basic location
and display setup, optional foreground GPS, local coordinate/preferences storage,
optional Nominatim city search and OpenStreetMap tiles (including requests/IP and
viewed-area disclosure), widget permissions and uncertain refresh timing. It also
discloses that Android OS/cloud backups may include app data according to device
settings; the app has no encrypted backup or sync feature.

The page identifies these outstanding alpha limits:

- The public Android app is a separate installation from earlier private test
  builds; their data is not automatically migrated.
- Complete physical Android widget/offline/reboot acceptance is still open.
- Community skin packages are experimental; browser exports should be checked
  in the Android/Windows app before sharing.
- Windows portable means extracted-folder execution. Preferences retain the
  per-user AppData location; it is not a folder-portable settings profile.
- The Windows package is unsigned and may trigger SmartScreen. It requires
  Microsoft Visual C++ x64 Runtime, which is not bundled.

The linked [Nominatim usage policy](https://operations.osmfoundation.org/policies/nominatim/)
and [OpenStreetMap privacy policy](https://osmfoundation.org/wiki/Privacy_Policy)
were checked on 2026-10-29. The website makes no requests to these services.

## Verification

`node --test website/test_analytics.mjs` runs the shipped shared module and app
adapter with a synthetic DOM and cookie jar. It checks one sanitized page view,
exact click metadata, sibling-site withdrawal, legacy denial precedence,
separate .hu/.eu choices, blocked cookies and excluded local/preview/private pages.

`python -B website/test_build.py` tests strict release gating, both complete HTML
languages, all local links/assets/anchors, exact output allowlisting, no-script
and no-external-asset behavior, pending states, hash syntax and actual file-byte
verification, configuration precedence, unsafe URLs and filenames, exact GitHub
release links, repository archive rejection, MEGA fragment preservation, mandatory notices,
the dedicated external source ZIP, revision and creator digest checks,
optional mandatory provenance, generated checksums, and output-directory safety.
It also tests public-origin validation, JSON/environment precedence, exact host
root rewrites, host-specific search routes and files, preview cleanup,
stable explicit language paths, canonical/hreflang/switcher URLs,
local assets when a language document is served at a host root, local-preview
fallback and the OS-backup privacy wording in both languages.
Creator cases cover language/host links, exact package copy, separate CSP,
analytics exclusion, required-build failure and clean creator removal on rebuild.
`python -B tool/test_build_skin_creator.py` checks compiled-file allowlisting,
source/map/native/symlink rejection, receipt tampering and runtime/font references.

Browser visual checks, phone installation and physical widget acceptance are
separate from these builder tests. Publishing requires final owner-supplied
release links and release authority; a local preview is not a deployment.
