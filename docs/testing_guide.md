# Chrono Lampetia App Testing Guide

This guide provides instructions on how to set up your environment and run the Chrono Lampetia application for testing on various platforms.

> **Updated:** This guide has been updated to reflect the new UI design implemented in May 2025. For details on the UI components and design, please refer to the [UI Guide](ui_guide.md).

## General Prerequisites

1.  **Flutter SDK:** Ensure you have the Flutter SDK installed and configured correctly.
2.  **IDE (VS Code):** This guide assumes you are using Visual Studio Code with the Flutter extension.
3.  **Project Code:** You have the latest version of the [Chrono Lampetia repository](https://github.com/VargaJoe/chrono-lampetia).

## Testing on Android

### 1. Set up an Android Device or Emulator

*   **Physical Android Device:**
    1.  **Enable Developer Options & USB Debugging:**
        *   On your Android device, go to **Settings > About phone**.
        *   Tap on **Build number** seven times until you see "You are now a developer!"
        *   Go back to **Settings > System > Developer options** (or search for "Developer options").
        *   Enable **USB debugging**.
    2.  **Connect your device:** Connect your Android device to your computer via a USB cable.
    3.  **Install USB Drivers (if needed on Windows):** Windows might require specific USB drivers. Check your device manufacturer's website.
    4.  **Authorize your computer:** On your Android device, a prompt "Allow USB debugging?" should appear. Tap "Allow" or "OK".

*   **Android Emulator (via Android Studio):**
    1.  **Install Android Studio:** Download and install from [https://developer.android.com/studio](https://developer.android.com/studio).
    2.  **Set up Android SDK and Emulator:**
        *   Open Android Studio.
        *   Go to **Tools > SDK Manager** to install/update Android SDK Platforms.
        *   Go to **Tools > AVD Manager** (Android Virtual Device Manager).
        *   Click **+ Create Virtual Device...**.
        *   Choose a device definition (e.g., Pixel) and click **Next**.
        *   Select a system image (e.g., latest stable Android version). Download if necessary. Click **Next**.
        *   Verify configuration and click **Finish**.
    3.  **Launch the Emulator:** In AVD Manager, click the play button next to your emulator.

### 2. Select the Target Device in VS Code

*   Once your physical device is connected/authorized or your emulator is running, VS Code should detect it.
*   In the bottom-right corner of VS Code, click the device name (e.g., "Windows", "No device").
*   Select your Android device/emulator from the list.

### 3. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon (play button with a bug) and choose "Run Without Debugging" or "Start Debugging."
*   Flutter will build and install the app on the selected Android device/emulator.

### 4. Test Geocoding and Location Features

*   **Location Permissions:**
    *   The app will request location permissions when a feature needs it (like geocoding). Grant permission.
    *   Manually check/grant permissions in **Settings > Apps > Solar Time > Permissions > Location**.
*   **Enable Location Services:** Ensure location services are ON for the device/emulator (**Settings > Location** or quick settings).
*   **Test Geocoding by City Name:**
    *   Use the "Geocode City" feature in the app. On Android, this uses the `geocoding` package and does **not** require the `NOMINATIM_EMAIL` environment variable.
*   **Network Connectivity:** Ensure the device/emulator has an active internet connection.
*   **Emulator Location Simulation:** Use the emulator's extended controls ("...") to set a specific GPS location for testing.

---

## Testing on iOS

### 1. Prerequisites

*   **macOS:** iOS development requires a macOS machine.
*   **Xcode:** Install the latest version of Xcode from the Mac App Store.
*   **CocoaPods:** Install CocoaPods if not already present (`sudo gem install cocoapods`).
*   **Apple Developer Account:** Required for deploying to a physical iOS device (free for development).

### 2. Set up an iOS Device or Simulator

*   **Physical iOS Device:**
    1.  Connect your iPhone or iPad to your Mac via USB.
    2.  Trust the computer on your iOS device and trust the device on your Mac.
    3.  In Xcode, select your device as the build target. You may need to register the device with your developer account in Xcode.
*   **iOS Simulator (via Xcode):**
    1.  Open Xcode.
    2.  Go to **Xcode > Settings (or Preferences) > Platforms (or Components)** and ensure you have iOS simulators installed.
    3.  You can select a simulator when running the app from VS Code or Xcode.

### 3. Select the Target Device in VS Code

*   Once your physical device is connected or a simulator is running, VS Code should detect it.
*   In the bottom-right corner of VS Code, click the device name.
*   Select your iOS device/simulator from the list.

### 4. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon and choose "Run Without Debugging" or "Start Debugging."
*   Flutter will build and install the app on the selected iOS device/simulator.

### 5. Test Geocoding and Location Features

*   **Location Permissions:**
    *   The app will request location permissions. Grant permission.
    *   Configure `NSLocationWhenInUseUsageDescription` in `ios/Runner/Info.plist` if you haven't already (the `geocoding` or `geolocator` package setup usually guides this).
    *   Manually check/grant permissions in **Settings > Privacy > Location Services > Solar Time**.
*   **Enable Location Services:** Ensure location services are ON for the device/simulator (**Settings > Privacy > Location Services**).
*   **Test Geocoding by City Name:**
    *   Uses the `geocoding` package. Does **not** require `NOMINATIM_EMAIL`.
*   **Network Connectivity:** Ensure active internet connection.

---

## Testing on Windows (Desktop)

### 1. Prerequisites

*   **Windows 10 or later.**
*   **Visual Studio:** Install Visual Studio (e.g., 2022 Community Edition) with the "Desktop development with C++" workload. Ensure the MSVC v142 - VS 2019 C++ x64/x86 build tools (or newer equivalent) and the Windows SDK are included.

### 2. Select the Target Device in VS Code

*   In the bottom-right corner of VS Code, click the device name.
*   Select "Windows (windows)" from the list.

### 3. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon.
*   **For City Geocoding (Nominatim):**
    *   To enable the "Geocode City" feature, you **must** run the app with the `NOMINATIM_EMAIL` environment variable defined. Example in PowerShell:
        ```powershell
        flutter run --dart-define=NOMINATIM_EMAIL=your_email@example.com
        ```
    *   If not provided, the "Geocode City" button will be disabled.

### 4. Test Geocoding and Location Features

*   **Test Geocoding by City Name:**
    *   If `NOMINATIM_EMAIL` is provided, this uses the Nominatim API via `http`.
    *   Requires an active internet connection.
    *   Adheres to rate limiting (1 req/sec) and caching implemented in the app.
*   **Direct Coordinate Input:** This should work regardless of geocoding setup.

---

## Testing on Web

### 1. Prerequisites

*   **Chrome Browser:** Recommended for the best Flutter web development experience.

### 2. Select the Target Device in VS Code

*   In the bottom-right corner of VS Code, click the device name.
*   Select "Chrome (web-javascript)" or "Edge (web-javascript)" from the list.

### 3. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon.
*   The app will open in your selected web browser.

### 4. Test Geocoding and Location Features

*   **Geocoding by City Name:**
    *   The current implementation uses platform-specific geocoding. For web, the `geocoding` package might have limitations or rely on browser location services/APIs which might not be as robust as native.
    *   The `_geocodeCityPlatformSpecific` function currently does not have a web-specific implementation path for geocoding city names, so it will likely fall to the "Geocoding not supported on this platform" message.
    *   To enable geocoding on the web, you would typically need to integrate with a web-specific geocoding service (like Google Maps JavaScript API, Mapbox Geocoding API, or even Nominatim directly via JavaScript, respecting its policies).
*   **Direct Coordinate Input:** This should work.
*   **Browser Location Services:** If you were to implement current location fetching on the web, the browser would ask for permission to access the user's location.

---

## Testing on Linux (Desktop)

### 1. Prerequisites

*   **Linux Distribution.**
*   **Build Tools:** Ensure you have the necessary build tools installed. This typically includes `clang`, `cmake`, `gtk3-devel` (or `libgtk-3-dev`), `pkg-config`, and `ninja-build`.
    ```bash
    sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev # Debian/Ubuntu
    # or equivalent for your distribution
    ```

### 2. Select the Target Device in VS Code

*   In the bottom-right corner of VS Code, click the device name.
*   Select "Linux (linux-x64)" from the list.

### 3. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon.

### 4. Test Geocoding and Location Features

*   **Geocoding by City Name:**
    *   The `_geocodeCityPlatformSpecific` function currently does not have a Linux-specific implementation path for geocoding city names, so it will likely fall to the "Geocoding not supported on this platform" message.
    *   Implementing reliable geocoding on Linux desktop would require integrating a suitable service or library, similar to the considerations for web or Windows (if not using Nominatim).
*   **Direct Coordinate Input:** This should work.

---

## Testing on macOS (Desktop)

### 1. Prerequisites

*   **macOS.**
*   **Xcode:** Ensure Xcode is installed (for command-line tools and build dependencies).

### 2. Select the Target Device in VS Code

*   In the bottom-right corner of VS Code, click the device name.
*   Select "macOS (darwin)" from the list.

### 3. Run the App

*   Open `lib/main.dart`.
*   Press **F5** or click the "Run" icon.

### 4. Test Geocoding and Location Features

*   **Geocoding by City Name:**
    *   The `_geocodeCityPlatformSpecific` function currently uses the `geocoding` package for iOS. This package also supports macOS.
    *   This does **not** require the `NOMINATIM_EMAIL` environment variable.
*   **Direct Coordinate Input:** This should work.
*   **Network Connectivity:** Ensure an active internet connection for geocoding.

---

## Important Note on Geocoding

*   **Windows (Nominatim):** City name geocoding on Windows uses the Nominatim API. To enable this feature, you must launch the application with the `NOMINATIM_EMAIL` Dart environment variable defined. For example, using PowerShell:
    `flutter run --dart-define=NOMINATIM_EMAIL=your_valid_email@example.com`
    Replace `your_valid_email@example.com` with an actual email address. If this is not provided, the "Geocode City" button will be disabled on Windows.
*   **Android/iOS/macOS:** City name geocoding uses the `geocoding` Flutter package, which relies on native platform services. No special environment variables are needed for these platforms for the geocoding feature to work.
*   **Web/Linux:** The current implementation does not support city name geocoding out-of-the-box for these platforms. The "Geocode City" button will likely indicate that the feature is not supported.
