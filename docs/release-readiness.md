# Chrono Lampetia 1.0.0-alpha.2+6

This candidate awaits owner review. Keep the development repository private.
Make the matching **Chrono-Lampetia-source.zip** available alongside the
binaries and browser editor. Never distribute a repository snapshot, history,
private GitHub download link or token-bearing asset proxy.

## Supported candidate targets

- Windows x64 ZIP, extracted and run with its complete `data/` and DLLs.
  This is a portable distribution, **not portable settings**: preferences and
  skins remain in the user's application-data directory. The historical Windows
  company/internal names remain unchanged because path_provider uses them for
  storage identity. Do not change those fields as cosmetic cleanup.
  The executable is unsigned; Windows may show SmartScreen. Microsoft Visual
  C++ x64 runtime is a prerequisite on a clean machine; it is not bundled.
- Android APK, API 23 or later. A release must use an explicitly approved
  application ID and owner-controlled durable signer. The old debug application
  remains `com.example.solar_time` and must never be uninstalled/cleared to make
  a release install succeed. Different IDs install side by side and have separate
  data; there is no automatic migration/export in this alpha.
  The universal candidate has complete Flutter AOT runtimes for arm64-v8a,
  armeabi-v7a and x86_64. It does not support 32-bit x86: a dependency's x86-only
  helper library in the APK is not a complete Flutter runtime. API 23 is the
  compiled minimum, not physical acceptance of every OS/device combination.
- No iOS, macOS, Linux, browser clock-app or store-distribution acceptance is
  claimed. The separate browser skin creator is an authoring tool, with its own
  generated-site/browser checks.

## Publication gates

1. Owner approved `eu.vargajoe.lampetia` and a new durable signer; the old test
   app remains separate. The release key was generated outside the repository
   with current-user protection. Verify its portable offline backup/custody.
   The EN/HU domain pair is approved; hosting operations stay in project memory.
   A missing release key is a build failure, with no debug-signer fallback.
2. Complete M4 post-install fresh-package provenance, actual picker, app/Today/
   dials/placed-widget artwork, offline, reboot, source deletion, invalid package
   and removal/fallback acceptance. Historical successful imports and unit tests
   do not close this gate.
3. Include the [Python-free browser skin creator](browser-skin-creator.md) before
   public release. Verify the exact `/create/` publication subtree in a real
   browser, including local-only file handling, download/reopen, EN/HU entry,
   narrow layout and native import of an exported package. Build with
   `--require-creator`; Python helper success alone does not satisfy this gate.
4. Dependency, font and art licences/provenance are complete for the exact
   binaries. Missing evidence blocks the public upload; retain all notices.
5. Candidate Windows native smoke on a clean profile/machine and exact signed
   APK install/start acceptance. Existing personal/runtime data must be preserved.
6. Exact artifact manifest, hashes, sizes, source SHA and toolchain receipt;
   five public download links (including the matching source ZIP) verified by anonymous full byte readback. Preserve the entire
   `#` fragment. `--require-downloads` must pass before public site promotion.
7. Owner reviews feature → develop through a pull request with squash merge.
   Release promotion is develop → master with `git merge --ff-only develop`,
   preserving commits without creating a new merge commit. Owner approves private prerelease/tag and public site
   publication. No automatic merge/deploy or repository-visibility changes.

## Review and delivery

Use [the release pipeline](release-pipeline.md), [licence audit](release-license-audit.md),
[privacy](release-privacy.md) and [website guide](website.md). A private GitHub
prerelease is a record for repository readers, not an anonymous download host.
GitHub automatically supplies source archives to authorized readers: never
link those archives from the public site.

References: [GitHub releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases),
[Android signing](https://developer.android.com/studio/publish/app-signing),
[Flutter Android release](https://docs.flutter.dev/deployment/android).
