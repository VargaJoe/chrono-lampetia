# Local release pipeline

Use Flutter 3.32.1 / Dart 3.8.1, the committed pubspec.lock, JDK 17,
Android SDK/NDK from the Gradle configuration and Visual Studio C++ build tools.
No hosted Actions workflow, paid service or deployment is introduced.

Commit the reviewed implementation first, then build **only a fresh committed
snapshot**. The snapshot is private working material; never upload it.
Flutter may embed the absolute path of a generated Dart file in the APK and
Windows runtime. Use a short, neutral physical build directory outside the
checkout and user profile. A drive alias can resolve back to the original path.
Keep verified outputs and receipts under the project's ignored artifacts folder.

```powershell
$dir = (New-Item -ItemType Directory -Path "D:\LampetiaBuild-$(git rev-parse --short HEAD)").FullName
python tool/release.py snapshot --ref HEAD --output "$dir/src"
python tool/release.py build --source "$dir/src" --platform windows
pwsh -NoProfile -File tool/build_signed_android.ps1 -Source "$dir/src"
python tool/release_notices.py --emit-gradle-init "$dir/license.init.gradle"
Push-Location "$dir/src/android"
./gradlew.bat :app:chronoReleaseLicenseArtifacts --console=plain --init-script "$dir/license.init.gradle" "-PchronoLicenseOutput=$dir/android-artifacts.json"
Pop-Location
python tool/release_notices.py --project-root "$dir/src" --android-artifacts "$dir/android-artifacts.json" --output-dir "$dir/legal" --fetch-native-metadata
foreach ($target in 'android','windows') {
  python tool/release.py package --source "$dir/src" --platform $target --output "$dir/review" --notices "$dir/legal/THIRD-PARTY-NOTICES.txt" --inventory "$dir/legal/third-party-inventory.json"
}
python tool/release.py verify --output "$dir/review"
python website/build.py --manifest "$dir/review/release.json" --artifact-dir "$dir/review" --build-creator --require-creator --output "$dir/site"
```

Use a new source/output directory for a new commit; artifacts are never silently
overwritten. Toolchain commands write private build logs beside the snapshot.
The Windows ZIP has sorted entries, stable timestamps and only compiled runtime files,
bundled app assets, licence/notices and user documentation. APK/ZIP SHA-256,
size, version, commit/tree, lock hash and toolchain are recorded. This makes the
process repeatable and traceable; it does not claim independent bit-identical
Flutter/Gradle builds. Keep the original tested bytes for owner upload.
Flutter regenerates only the explicitly listed platform plugin registrants in
the private snapshot from the pinned dependencies; their resulting hashes are
recorded separately. All other committed input files must retain their hashes.

## Android signing

Supply these through the owner process/environment, not shell-history literals,
tracked files, public build logs or a website environment:

`CHRONO_ANDROID_APPLICATION_ID`, `CHRONO_ANDROID_KEYSTORE` (absolute file path),
`CHRONO_ANDROID_KEY_ALIAS`, `CHRONO_ANDROID_STORE_PASSWORD`,
`CHRONO_ANDROID_KEY_PASSWORD`, `CHRONO_ANDROID_CERT_SHA256` (public certificate
fingerprint). Set `ANDROID_HOME` for APK inspection. Retain a protected offline
backup of the durable keystore/passwords; losing the signer prevents updates.

```powershell
python tool/release.py build --source "$dir/src" --platform android
```

Debug builds retain com.example.solar_time. Release builds fail closed without
the explicit ID/key. The packaging pipeline checks APK version, ID, certificate,
non-debuggable/AOT status. It never installs an APK or changes phone data.

The owner-approved key helper is `tool/new_release_key.ps1`. It creates a new
RSA-4096 PKCS12 key outside the repository with a current-user-only ACL and
Windows DPAPI-protected random password; it refuses existing directories.
`tool/build_signed_android.ps1 -Source "$dir/src"` loads this local
credential into the child process environment without printing it. DPAPI is
machine/user-bound: a copied password.dpapi file alone is **not** a portable
backup. Owner must verify an encrypted offline key/password recovery backup
before publication. Never replace an existing signer or expose its password.

For a portable encrypted backup, run `tool/export_release_key_backup.ps1
-BackupDirectory <new-offline-directory>` in your own terminal. It asks for a
new recovery passphrase, re-encrypts the **same** private key, reopens it and
checks the public certificate. Keep the passphrase separately from the backup.
It refuses an existing destination and any location inside this repository.
The agent's local key generation does not itself verify offline recovery custody.

## Owner delivery and publication

Review [all open gates](release-readiness.md). Upload only the APK, Windows ZIP,
notices.zip, Chrono-Lampetia-source.zip and SHA256SUMS after those gates pass.
The checksum file covers the four payloads. Its own digest is in release.json.
The [public source archive](public-source.md) is byte-checked against the same
commit as both builds. Ensure it remains available to recipients of this version
when a later release is promoted. Rebuild on the final revision if squashing or
merging changes the candidate commit. The website checks the compiled creator
inputs independently so a URL-only promotion can follow that build.
Keep provenance JSON for review; release.json is the website's metadata input.
Never upload the source snapshot, QA, settings, keys or personal screenshots.
Return complete public URLs, including every MEGA `#` fragment. Configure URLs
through JSON/environment per [website guide](website.md); do not parse them as
unquoted dotenv. The final site build must pass `--require-downloads`.

Before publication, anonymously download every complete payload and compare
byte count/SHA-256 to this exact manifest. Then verify EN/HU links, domain HTTPS
and static page bytes. A private GitHub prerelease is separate owner-approved
bookkeeping with binary assets; its source archive links stay private.
