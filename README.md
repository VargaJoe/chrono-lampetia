# Chrono Lampetia

**Lampetia’s Watch — a solar timepiece, shaped by the Sun.**

Chrono Lampetia is a solar clock with sunrise/noon/sunset information and community skins. The project was previously named Solar Time. Private test installations retain their existing identity/settings; the public Android alpha uses a separate package and does not automatically migrate test data.

The simple C-orbit/L-clock emblem is the app icon. The illustrated wordmark appears on larger brand surfaces, including the in-app introduction. See [Brand identity](docs/brand_identity.md) for assets, export commands and the short RPG-inspired introduction.

## Features

- Real-time solar time calculation with analog clock display.
- Automatic location detection via GPS.
- Manual location input and saved locations management.
- Interactive maps for location visualization and selection:
  - Static map on main screen displaying current location
  - Interactive map in settings dialog for browsing and selecting locations
- Modern, minimalist UI with intuitive controls.
- Alpha candidates target Android and Windows x64. Other Flutter platform
  scaffolds are not qualified releases.

## Project Structure

The Flutter sources use a feature-first organization under `lib/src/`.

- `lib/src/`: Contains the source code for the application.
  - `core/`: Core business logic, independent of UI and frameworks.
  - `features/`: Feature-specific modules.
    - `feature_name/`
      - `data/`: Data sources and repositories.
      - `domain/`: Entities, use cases, and interfaces.
      - `presentation/`: UI components, view models.
  - `platform/`: Platform-specific implementations (e.g., native device features).
- `docs/`: Project documentation.
- `test/`: Unit and widget regression tests.

## Getting Started

This project is a Flutter application. For detailed setup instructions, refer to the [Testing Guide](docs/testing_guide.md).

### Quick Start

1. Ensure Flutter SDK is installed
2. Run `git clone https://github.com/VargaJoe/chrono-lampetia.git` and then `cd chrono-lampetia`
3. Run `flutter pub get` to install dependencies
4. Run `flutter run` to start the app on your connected device

For desktop city searches, optionally supply a Nominatim contact address:
```powershell
flutter run --dart-define=NOMINATIM_EMAIL=your_email@example.com
```

## Documentation

- [Alpha release readiness](docs/release-readiness.md) — open physical/product
  gates, explicit Android release identity, private repository and owner publication.
- [Release pipeline](docs/release-pipeline.md) — clean builds, corresponding source, binary
  packaging, notices, SHA-256 and provenance.
- [EN/HU presentation site](docs/website.md) — static local preview and strict
  final-download gate.
- [UI Guide](docs/ui_guide.md) - Overview of the user interface components and design
- [UI Testing Guide](docs/ui_testing_guide.md) - Guidelines for testing the UI components
- [Testing Guide](docs/testing_guide.md) - Instructions for testing on various platforms
- [Implementation Tasks](docs/implementation_tasks.md) - Project task tracking
- [Reliable Daily Clock (M1)](docs/reliable_daily_clock.md) - Location persistence, DST/fixed-time behavior, web entry and acceptance checks
- [Readable Responsive Clock (M2)](docs/readable_responsive_clock.md) - Four-skin readability, responsive layout, shared preview and visual evidence
- [Solar Day / Today (M3)](docs/solar_day.md) - Offline sunrise/noon/sunset, daylight timeline and explicit device time zone
- [Community skin packages (M4)](docs/community_skin_packages.md) - External authoring helper, validated Android/Windows import and shared rendering

## Source and licences

The [Chrono Lampetia Code License 1.0](LICENSE) permits use, modification
and free redistribution of the code. Charging for access or integrating
monetization such as advertising, sponsorships or data sales is prohibited.
Give recipients the corresponding source, including your changes, under
the same terms. Private changes need not be published.

[Artwork and designated skins](licenses/Lampetia-artwork.txt) may travel
with complete, unchanged official app releases and their matching official
source archives free of charge. Obtain permission or replace
these assets before distributing your own build. See the [notices](NOTICE.md)
and [build instructions](docs/public-source.md).

Official [community skin sharing](docs/community_skin_packages.md) is free.
Share only materials you have permission to redistribute.

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.
