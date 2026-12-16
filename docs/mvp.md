Technical Requirements – SolarTime App (MVP)
📱 Platform Requirements
The app must run natively on both Android and iOS.

The app must support offline mode using last known location and cached calculations.

The UI must adapt to different screen sizes and support light/dark mode.

🧭 Location Handling
The app must detect the user's location using device GPS (with proper permissions).

Users must be able to manually set their location by:

Entering latitude and longitude

Selecting a location from a map view or city search

🌞 Solar Time Calculation
The app must calculate solar noon, sunrise, and sunset using an astronomical library:

For Flutter: sunrise_sunset, solar_calculator, or similar

For JavaScript/React Native: suncalc

The app must calculate the solar time by offsetting current system time based on the solar noon:

ini
Copy
Edit
solar_time = system_time - (solar_noon - 12:00)
The app must automatically update the solar time every second.

⏰ Clock Display
The app must display a digital clock UI showing current solar time (HH:mm:ss).

The app must display the offset from the official system time in minutes (e.g. “+08 min”).

(Optional Phase 2) Support an analog clock display.

⚙️ Settings & State
The app must store:

Last used location (manual or auto)

Last solar calculation result (for offline use)

Display preferences (e.g. dark mode)

Use local storage (e.g., SharedPreferences or SecureStorage) for persistence.

🧪 Testing Requirements
Unit tests for:

Solar time calculation logic

Offset computation

UI tests for:

Clock display

Location switching

Permission handling for location services must be tested on both platforms.

🔒 Security & Privacy
The app must not store or transmit any user data to external servers.

All calculations and data handling must be done locally on the device.

GPS usage must respect user privacy, including proper runtime permissions.

📦 Dependencies (suggested)
For Flutter:

geolocator – for GPS location

sunrise_sunset or solar_calculator – for sun position calculation

shared_preferences – for storing settings

provider or riverpod – for state management (optional)

For React Native:

react-native-geolocation-service

suncalc – for solar calculations

@react-native-async-storage/async-storage – for persistent settings

react-navigation, redux or zustand – state & navigation (optional)