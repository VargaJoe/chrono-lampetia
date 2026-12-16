# Chrono Lampetia 1.0.0-alpha.2+6 — owner review draft

## Changes since alpha.1

- Import all four browser Skin Studio templates on Android and Windows.
  The updated importer understands their dial styles, visual effects and
  Chrono Neon font. Reopen an existing download in the editor or import the
  same file in alpha.2. No conversion or reduced export is needed.
- The analogue and digital clocks now update together.
- Reopening the Android app returns to the running clock.

## Before testing

Keep existing installations and user data. Android uses the release identity
`eu.vargajoe.lampetia` and the existing owner signer. The debug installation
has separate data. Extract the entire Windows x64 ZIP and run solar_time.exe.
Windows requires the Visual C++ x64 runtime and may warn about unsigned code.
Saved coordinates work offline. City search and map tiles use external services.

This is a local candidate. See [release readiness](release-readiness.md) for
physical device, widget, clean Windows, signing backup and publication checks.
A successful automated import does not establish physical acceptance.
