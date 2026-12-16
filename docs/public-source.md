# Build Chrono Lampetia from source

`Chrono-Lampetia-source.zip` contains the editable Flutter application, browser
Skin Creator, website, platform projects and build inputs for one release.
Its `SOURCE_REVISION` file identifies the source commit. See [LICENSE](../LICENSE)
and [NOTICE.md](../NOTICE.md) for licensing and attribution. You may share an
intact official app package and its unchanged matching official source archive
at no charge with all notices. Before redistributing your own build, replace
the restricted artwork or obtain separate permission. Share
the code at no charge and provide the matching editable source under the
same license, including changes to the code and build scripts.

Compare the ZIP's SHA-256 digest with the published digest for the **same release**
before extracting it. In PowerShell, run the following in the download directory.

```powershell
Get-FileHash -Algorithm SHA256 .\Chrono-Lampetia-source.zip
```

Extract to an empty directory and run the commands below from the extracted
root, alongside `pubspec.yaml`. Building the app and previewing the site require
no access to the development repository.

## Set up Flutter

Use Flutter 3.32.1 stable with its bundled Dart 3.8.1. Install the target toolchain
and check it with `flutter doctor -v`. The first build may download SDK artifacts,
Dart packages and native dependencies. Keep the included `pubspec.lock`.

```sh
flutter pub get --enforce-lockfile
```

The application starts in `lib/main.dart`. The project supplies its own skins,
images and fonts under `assets/`. The optional ChronoNeon font generator is
`tool/build_chrono_neon_font.py`. Its Python dependencies are pinned in
`tool/chrono_neon_font_requirements.txt`. The built font is included.

## Windows x64

On Windows, install Visual Studio 2022 with the Desktop development with C++
workload and a Windows SDK. Enable Developer Mode for plugin symlinks.

```powershell
flutter build windows --release --no-pub
.\build\windows\x64\runner\Release\solar_time.exe
```

Keep the executable, DLLs and data directory together.

## Android

Install the Android SDK, JDK 17 and NDK 27.0.12077973. Flutter generates the
local SDK configuration and Gradle wrapper on the build machine. Build a debug
APK with the local debug key for testing.

```sh
flutter build apk --debug --no-pub
```

The resulting file is `build/app/outputs/flutter-apk/app-debug.apk`. For an
independently signed build, set your own application ID and keystore details
in the build environment. The variables read by [Gradle](../android/app/build.gradle.kts)
are `CHRONO_ANDROID_APPLICATION_ID`, `CHRONO_ANDROID_KEYSTORE`,
`CHRONO_ANDROID_KEY_ALIAS`, `CHRONO_ANDROID_STORE_PASSWORD` and
`CHRONO_ANDROID_KEY_PASSWORD`. Then run `flutter build apk --release --no-pub`.
The original signing key is private. Choose a distinct application ID to
install your build alongside an official installation.

## Website and Skin Creator

Use Python 3.10+ and the standard library. Run `python website/build.py` for a
static preview with downloads pending. To include the browser editor, enable
Flutter web support and run the following instead.

```sh
python website/build.py --build-creator --require-creator
python -m http.server 8000 --bind 127.0.0.1 --directory website/dist
```

Open [English](http://127.0.0.1:8000/en/), [Hungarian](http://127.0.0.1:8000/hu/)
or [Skin Creator](http://127.0.0.1:8000/create/). The editor starts in
`lib/skin_creator_main.dart`. To compile just the editor, run
`python tool/build_skin_creator.py`. Serve its `build/skin-creator-web`
directory at the URL path `/create/`.

## Archive verification for maintainers

The following checks require a Git checkout containing the named commit.
Use the commit recorded for the release as the trusted reference. With
PowerShell, set `$revision` to that commit, then run the following.

```powershell
python tool/export_public_source.py --ref $revision --output build/public-source/Chrono-Lampetia-source.zip
python tool/export_public_source.py --ref $revision --verify build/public-source/Chrono-Lampetia-source.zip
```

The exporter reads [the file list](../tool/public-source-files.txt) and blobs
from the same commit, in sorted order, with fixed ZIP metadata. Verification
compares every byte with a fresh export. This checks the source package only.
Native build tools and signing keys can produce different binary packages.

Review changes to the list and the contents of every added file before
publishing. The automated checks reject missing build inputs, links, unexpected
application files and common credential or machine-path markers. Keep signing
materials, deployment settings, internal release records and development
history out of the list.
