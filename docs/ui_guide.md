# Solar-Time App User Interface Guide

This document outlines the user interface components of the Solar-Time application, explaining the new design and how to use its features.

## Main Screen

The main screen of Solar-Time features a clean, minimal design focused on the analog clock display.

### Top Navigation Bar

- **Hamburger Menu (Left)**: Opens the side drawer with additional settings and options.
- **Title with Clock Icon (Center)**: Shows the app title "Clock" with a purple clock icon.
- **Location Icon (Top Right)**: Displays current location info and allows changing location settings.
- **Settings Icon (Far Right)**: Access app settings.

### Analog Clock Display

- A large analog clock occupies the central portion of the screen.
- The clock shows the current solar time based on your selected location and time mode.
- The clock face has hour, minute, and second hands that update in real-time.

### Information Section

- Below the clock, you'll find the digital display of the solar time and its offset from standard time.
- The offset shows how much your local solar time differs from your device's time zone.
- A location map displays the current position (either GPS or manually selected).

### Location Map

- A static map shows the current location with a purple marker.
- The map updates automatically when your location changes.
- The map is for visual reference only and is not interactive on the main screen.
- Map data is sourced from OpenStreetMap.

## Location Settings Dialog

The location settings dialog allows you to configure your manual location:

1. **City Name Input**: Enter a city name to geocode (look up coordinates).
2. **Saved Locations Dropdown**: Select from previously saved locations.
3. **Coordinate Input**: Manually enter latitude and longitude.
4. **Interactive Map**: Browse and select a location directly on a map:
   - Drag to pan, scroll to zoom, or tap to select a precise location.
   - The map and coordinate fields update each other automatically.
   - "Center Map" button resets the view to the current selected location.
5. **Save Location Option**: Save the current coordinates with a custom name.
6. **Time Settings**: Set a specific date/time for fixed time mode.

### Search & Navigation

- **Search Field**: A labeled input field with search icon allows you to search for locations.
- **Menu Items**: Quick access menu items appear below the search field, providing shortcuts to commonly used features.

## Side Drawer

The side drawer provides access to additional settings:

1. **Location Settings**: Change your location source or set manual coordinates.
2. **Time Mode Toggle**: Switch between real-time mode and fixed time mode.
3. **About Solar Time**: Information about solar time calculations and how they work.

## Time Modes

### Real-Time Mode

- The clock updates continuously with current solar time.
- Location can be determined by GPS or manually selected.
- Display updates automatically every minute to keep the time current.

### Fixed Time Mode

- Shows solar time for a specific date and time you select.
- Useful for planning or educational purposes.
- Time does not update automatically in this mode.

## Location Sources

### GPS Location

- Uses your device's built-in GPS to determine your precise coordinates.
- Most accurate for calculating your exact local solar time.

### Manual/Saved Location

- Enter coordinates manually or select from saved locations.
- Useful for checking solar time in different locations without being there.
- Locations can be saved for future use.
- Interactive map available for browsing and selecting locations visually.

## Maps and Location Visualization

- **Location Map**: A static map displays your current active location on the main screen.
- **Interactive Map Selection**: When setting manual coordinates, an interactive map allows you to visually browse and select locations.
- **Map Features**:
  - Pan, zoom, and tap to select precise locations
  - Current location displayed with a purple marker
  - Automatic coordinate updates when browsing the map
  - "Center Map" button to refocus on your selected location
