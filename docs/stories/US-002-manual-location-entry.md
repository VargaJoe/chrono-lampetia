### US-002: Manual Location Entry
**As a** user  
**I want** to manually set my location (by entering coordinates or choosing a place)  
**So that** I can view solar time for a different or fixed location.

#### Acceptance Criteria:
- User can access a screen or dialog to input a location.
- User can input location as latitude and longitude coordinates.
- User can input location by searching for a city or address (requires geocoding service).
- Upon successful input/selection, the solar time for the specified location is displayed.
- Invalid inputs are handled gracefully with clear error messages.
- The manually entered location should be remembered for the session or until changed.
