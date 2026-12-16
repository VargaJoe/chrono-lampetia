# Alpha privacy and permissions

Chrono Lampetia has no account, developer-operated server, analytics SDK or
crash-upload service. Locations, settings and imported skins are stored locally
in the application's user profile. An Android system/cloud backup may include
app data according to the device's OS and backup settings; the app does not
implement an encrypted backup or cross-device sync.

- GPS is optional. The foreground location permission supplies a position for
  the clock; a recent device position can be used if a fresh fix fails. Denying
  location leaves manual/saved coordinates available. No background-location
  permission is requested.
- City search sends the entered text to Nominatim (OpenStreetMap). Map tiles
  come from OpenStreetMap and disclose the viewed area, IP address and normal
  HTTP metadata to that service. Search and maps need internet access and can
  fail independently of the clock. Hiding the map avoids its tile requests;
  avoid city search when working offline.
- Solar calculations and Today work offline with saved/manual coordinates and
  the device clock/time zone. They are approximations, not navigation or safety
  instruments. Local device-zone times need care when exploring distant places.
- Android network, reboot and alarm permissions support maps/search and widget
  refresh. Widget scheduling is subject to OS/battery restrictions. Exact
  minute refresh, Doze, reboot and imported-skin persistence are not yet fully
  qualified on physical devices. The merged manifest can additionally include
  network-state, wake-lock and foreground-service permissions from plugins.
- Import uses the system document picker and copies the selected package into
  app-owned storage. Only share a skin package if you have rights to its contents.

The static presentation site contains no JavaScript, tracking pixels or remote
fonts. Its hosting provider receives normal web request metadata. Download
links may lead to MEGA, which has its own service and privacy terms; APK/ZIP
checksums describe the exact prepared files, not the download provider.

Provider policies: [OSMF privacy](https://osmfoundation.org/wiki/Privacy_Policy),
[Nominatim policy](https://operations.osmfoundation.org/policies/nominatim/),
[tile policy](https://operations.osmfoundation.org/policies/tiles/).
