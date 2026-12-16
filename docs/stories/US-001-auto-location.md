### US-001: Auto-location
**As a** user  
**I want** the app to detect my current location automatically using GPS  
**So that** I can see solar time without configuring anything manually.

#### Acceptance Criteria:
- On app start, if location permissions are granted, the app attempts to get the current GPS location.
- If successful, the location is used to calculate and display solar time.
- If permissions are not granted, the user is prompted to grant location permissions.
- If GPS is unavailable or fails, an appropriate message is shown to the user (e.g., "Could not determine location. Please try again or enter manually.").
- The app should not continuously poll for location to conserve battery; update frequency should be reasonable (e.g., when app is brought to foreground, or on manual refresh).
