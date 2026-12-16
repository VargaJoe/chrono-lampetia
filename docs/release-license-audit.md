# Chrono Lampetia release license evidence

## Alpha.2 distribution

Original code uses the [Chrono Lampetia Code License 1.0](../LICENSE).
Distribute the exact [release source](public-source.md) with the app and
compiled browser editor or link to a free copy for recipients. See the
[artwork terms](../licenses/Lampetia-artwork.txt) and [separate notices](../NOTICE.md).
The pre-publication development history, signer and working snapshots remain
private. Re-run the
collector on each candidate. The historical findings below describe the
2026-10-29 alpha.1 audit and are not technical evidence for later binaries.

## Findings

| Area | Evidence and release requirement |
| --- | --- |
| Dart runtime packages | 77 packages in the transitive closure of the application's **main** dependencies, including Flutter SDK packages. Local package-cache `LICENSE`/`NOTICE` files supply the texts. Hosted packages are MIT/BSD/Apache families; no hosted GPL/AGPL/LGPL license was found. The collector excludes 13 packages reachable only from development dependencies. Platform-federated packages are conservatively retained even when another target uses them. |
| Flutter framework/engine | SDK 3.32.1, engine `1425e5e9ec5eeb4f225c401d8db69b860e0fde9a`. Preserve the framework license, full `sky_engine/LICENSE` aggregate and the exact release artifact license references. Those artifact references explicitly point to that engine aggregate. The existing Windows Release `NOTICES.Z` also contains the MPL item described below; a GNU-family keyword in an MPL definition is not evidence of a GPL/LGPL component. |
| MPL covered dependency | `fallback_root_certificates` in the shipped engine notices is MPL-2.0. Preserve the license and the specific dependency source pointer. The upstream directory was verified HTTP 200 on the review date. This is a dependency source-availability obligation; no obligation to publish independent app source was identified. |
| App fonts | Fraunces 1.000, Figtree 2.001 and IBM Plex Mono 2.004 embed OFL-1.1 identification in their TTF name tables. Official family-repository OFL texts and a manifest of five exact font hashes are now in `assets/fonts/licenses/`. Preserve both the embedded copyright strings and full family license texts. IBM reserves the name **Plex**; altered fonts need the OFL name/modification assessment. The historic download URLs were not recorded, so no claim of an independently reconstructed byte-identical upstream download is made. |
| Material Icons | `uses-material-design: true` bundles the Material Icons font. The installed Flutter SDK supplies `materialicons_license.txt` under CC-BY-4.0. Include this exact text and Google attribution; disclose possible font subsetting by Flutter release tooling. Current upstream repository licensing must not silently replace the license supplied with this SDK artifact. |
| Android native dependencies | Offline `releaseRuntimeClasspath` report resolves 116 Maven coordinates. Official POMs (including inherited parent licenses) declare Apache-2.0 for 106, BSD-3-Clause for 2, Android SDK terms for 4 Google Play services artifacts; the other 4 are Flutter engine artifacts covered by its aggregate. This graph includes metadata/BOM nodes; it is not a count of JAR/AAR files shipped. Extract embedded notices, including `third_party_licenses.txt` in Google Play services AARs. |
| Windows plugins | Runtime native plugins: `file_selector_windows`, `geolocator_windows`, `permission_handler_windows`. Their package licenses cover their native source too. The latter two CMake files resolve Microsoft.Windows.CppWinRT 2.0.220418.1 / 2.0.210806.1; cached NuGet packages contain MIT licenses, which the collector includes. NuGet executables and googletest are build/test tools, not app payloads. Recheck the actual final bundle before adding other DLLs, especially Microsoft C/C++ redistributables. |
| Branding | `docs/brand_identity.md`, the two production prompts in `docs/branding/`, and the approved PNG masters record the built-in image-generator origin and project approval. No third-party reference picture is recorded as bundled. |
| Built-in skin images | The rights holder confirmed that the four original skins and their backgrounds were generated for this project. No external source was reported. See each skin for the artwork credits. |

Primary source references: [MPL 2.0 FAQ, executable distribution and proprietary larger works](https://www.mozilla.org/en-US/MPL/2.0/FAQ/), [exact engine root-certificate source directory](https://dart.googlesource.com/sdk/+/87965ab4864e444c521023820eb06e569d007059/third_party/fallback_root_certificates/), [official Fraunces OFL](https://raw.githubusercontent.com/undercasetype/Fraunces/master/OFL.txt), [official Figtree OFL](https://raw.githubusercontent.com/erikdkennedy/figtree/master/OFL.txt), [official IBM Plex OFL](https://raw.githubusercontent.com/IBM/plex/master/LICENSE.txt), [CC-BY-4.0 legal text](https://creativecommons.org/licenses/by/4.0/legalcode.en).

Google Play services' `third_party_licenses.json` maps its GNU GPL/LGPL headings to the broad **Kotlin** notice entry. That entry explicitly lists `kotlinc/lib/trove4j.jar` and compiler material, plus a Rhino dual-license text. A targeted scan of the 101 cached physical runtime JAR/AAR archives found no `gnu/trove/`, `org/mozilla/javascript/`, `org/jetbrains/kotlin/cli/` class paths or embedded `trove4j`, `kotlin-compiler`, `rhino` JAR names. Preserve the entire upstream notice rather than removing these passages. These aggregate headings alone do not establish that compiler code ships in the APK; final physical inventory and APK review remain necessary. The JSON collector retains such review markers without claiming they license the application.

## Release evidence and remaining gates

1. The final universal Android physical manifest now resolves 116 components and 106 artifact entries, including all three release ABIs. Metadata-only Maven nodes are distinguished from physical JAR/AAR files. The initial offline missing-artifact condition is resolved; keep this final manifest local as build evidence.
2. The four unchanged Google Play services client libraries are classified for documented inclusion in a compiled Android app, with exact coordinates, POM hashes, AAR hashes and embedded-notice presence checked as described below. Their actual vendor license names and full third-party notices remain intact. New versions, changed artifacts/metadata or other unreviewed SDK licenses still require assessment.
3. Built-in art provenance was resolved by the rights holder's attestation above;
   do not represent it as an independent audit of the generating service.
4. Notice generation against the final clean source and universal manifest passes with zero unresolved technical evidence items. Package the generated `THIRD-PARTY-NOTICES.txt`, `third-party-inventory.json`, and the root `LICENSE` as `LICENSE.txt`; retain Flutter's own built `NOTICES.Z` in its asset location. Make the notices accessible with the distributed app and beside the downloads. Keep source separate from runtime packages and exclude symbols, caches and private build logs.

The standalone skin creator is a separate product gate: `docs/brand_identity.md` explicitly requires a platform executable without a separate Python installation. Python-based developer tooling is not that public creator. This audit does not implement or waive that gate.

The earlier arm64-only exporter check resolved 114 components / 104 artifacts and initially left four vendor-terms classification markers. The final universal evidence and the scoped classification below supersede those temporary markers.

## Reviewed Google app clients

Google's [official overview](https://developers.google.com/android/guides/overview) describes lightweight client libraries included in Android apps, communicating with the installed Google Play services application. Its [setup guide](https://developers.google.com/android/guides/setup) demonstrates the location client as an app-level `implementation` dependency. These primary sources support classifying this release's compiled-app integration as the documented use of vendor clients, rather than treating every SDK-named license as an unknown/copyleft blocker. This is a technical inference about distribution scope, not legal certification, a contract acceptance, a license exemption or permission to redistribute an SDK standalone.

The reviewed artifacts are:

| Maven coordinate | AAR SHA-256 |
| --- | --- |
| `com.google.android.gms:play-services-base:18.3.0` | `94066a46047e3d593eb652383e7767e0630385ecd75133e68c21124aa96b8dc2` |
| `com.google.android.gms:play-services-basement:18.3.0` | `6c11ae3eb2dd7f17373f919c4c557a70e4cf891bc0c9b66926a0a6445d654352` |
| `com.google.android.gms:play-services-location:21.2.0` | `bcb06d69ca8a44b358388e0c20e50fe15a58b593a4cb99c8cd24f6e0115baad6` |
| `com.google.android.gms:play-services-tasks:18.1.0` | `d60575eae39350e6234858bc9d7d775375707ae82a684e6caf7f3e41a12e25a2` |

`GOOGLE_APP_CLIENT_EVIDENCE` in the collector pins these AAR digests and the exact official POM digests. Classification also requires the unchanged **Android Software Development Kit License** declaration, its [vendor terms URL](https://developer.android.com/studio/terms.html), and extraction of both `third_party_licenses.txt` and `third_party_licenses.json`. The generated inventory records the classification, review date, evidence URLs and hashes. It does not relabel the clients as Apache-licensed. Other coordinates, changed license declarations, absent notices or changed hashes remain blocked for review.

Google's [open-source notices guidance](https://developers.google.com/android/guides/opensource) leaves notice compliance with the app developer and describes tools for collecting/displaying the relevant material. The full upstream notices are preserved in the release's collected notices; the application source remains private. This classification does not waive notice delivery or any applicable vendor terms.

Validation: the final all-platform collector passes, repeated outputs are byte-identical, and the complete notice text is unchanged from the pre-classification output. Twenty negative classification cases covering changed coordinates, POM/AAR hashes, terms URLs and missing notices were rejected. A full collection with a changed but readable location AAR returned status 2 and the single corresponding artifact-review item.

## Deterministic collector

The standard-library-only `tool/release_notices.py` uses `pubspec.lock`, `.dart_tool/package_graph.json`, `.dart_tool/package_config.json`, the official SDK/package caches, font license manifest, generated plugin inventory and native evidence. It verifies matching package versions and font hashes. It reads license text, copyright metadata and dependency metadata, never application source. It writes no local cache paths, credentials or user environment to the public notices/inventory. The **private** Gradle artifact input contains local paths and must never be published.

Run from the repository root after `flutter pub get`. First generate a temporary Gradle init script:

```powershell
python tool/release_notices.py --emit-gradle-init build/alpha-audit/release-license.init.gradle
```

Run the physical export from `android/`, supplying an absolute private output path appropriate to this checkout:

```powershell
./gradlew.bat :app:chronoReleaseLicenseArtifacts --console=plain `
  --init-script ../build/alpha-audit/release-license.init.gradle `
  -PchronoLicenseOutput=<absolute-private-output>/android-artifacts.json
```

Use `--offline` if all chosen artifacts are already cached. This task resolves dependencies without compiling the app. It excludes project artifacts, so it does not require Flutter plugin binaries to have been built. Then collect notices:

```powershell
python tool/release_notices.py --output-dir build/alpha-audit/notices `
  --platform android `
  --android-artifacts build/alpha-audit/android-artifacts.json `
  --fetch-native-metadata
```

`--fetch-native-metadata` retrieves only public POM metadata from Google Maven, Maven Central and Flutter's official artifact repository. It also follows parent POMs for inherited licenses. Omit the flag and use `--native-pom-dir` to reuse the already fetched metadata offline. POM metadata cannot replace embedded AAR/JAR notices; both are gathered. The collector includes full engine, Dart, font and discovered native notice texts, plus explicit native license declarations and hashes in JSON.

For the Windows package, select its scope explicitly; it does not require Android evidence or Google SDK terms review:

```powershell
python tool/release_notices.py --platform windows --output-dir build/alpha-audit/notices-windows
```

`--project-root` can point to the exact clean build snapshot; its font-license directory and Windows NuGet build evidence must be present. The Windows collector was verified with zero unresolved evidence items, byte-identical repeated outputs, the explicit MPL dependency source pointer and no local-root leakage. A deliberately stale lockfile returned status 2 and left no stale notices. These checks establish collector behavior, not legal/publication approval.

For an initial draft without physical inventory, `--android-report build/alpha-audit/android-dependencies.txt` accepts a successful Gradle `:app:dependencies --configuration releaseRuntimeClasspath --console=plain` report. This mode intentionally remains blocked pending physical inventory. Missing/unknown licenses, stale inputs, changed fonts, missing native artifacts and unclassified SDK license/artifact records return a nonzero exit status. Draft files remain useful evidence but are not a public-release approval.

Only `THIRD-PARTY-NOTICES.txt` and `third-party-inventory.json` are public outputs. `native-metadata/`, Gradle inputs, logs and init scripts are local build evidence. `--platform all` is the default and checks both supported release platforms. A zero evidence result would still not close art provenance, signing, testing or owner publication approval.
