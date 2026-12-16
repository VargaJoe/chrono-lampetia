# Responsive UI Implementation Plan

Status (2026-10-23): this is the original broad proposal. The implemented M2 atmosphere-home slice, actual breakpoints, tests and remaining limits are documented in [Readable Responsive Clock](readable_responsive_clock.md). Adaptive navigation and app-wide settings redesign remain outside that slice.

This document outlines the strategy for implementing responsive layouts in the Solar-Time app to ensure optimal user experience across different device sizes and orientations.

## Responsive Architecture

### Layout Strategy

We'll implement a comprehensive responsive layout system using Flutter's built-in capabilities:

1. **Widget-Based Responsiveness**:
   - Use `LayoutBuilder` to adapt layouts based on available constraints
   - Use `MediaQuery` to detect screen size, orientation, and platform attributes
   - Create responsive utility classes to standardize size breakpoints

2. **Composite Layout Pattern**:
   - Implement layout factories that return different layouts based on detected device characteristics
   - Apply the strategy pattern to select the appropriate layout implementation at runtime

### Screen Size Breakpoints

Define consistent breakpoints across the application:

```dart
class ResponsiveBreakpoints {
  // Device width breakpoints
  static const double smallPhoneMax = 359;
  static const double phoneMax = 599;
  static const double smallTabletMax = 839;
  static const double tabletMax = 1279;
  
  // Layout helpers
  static bool isSmallPhone(double width) => width <= smallPhoneMax;
  static bool isPhone(double width) => width <= phoneMax;
  static bool isSmallTablet(double width) => width > phoneMax && width <= smallTabletMax;
  static bool isTablet(double width) => width > phoneMax && width <= tabletMax;
  static bool isLargeTablet(double width) => width > tabletMax;
}
```

### Responsive Utility

Create a responsive utility class to simplify device detection:

```dart
class ResponsiveLayout {
  static bool isPhone(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width <= ResponsiveBreakpoints.phoneMax;
  }
  
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width > ResponsiveBreakpoints.phoneMax;
  }
  
  static bool isLandscape(BuildContext context) {
    return MediaQuery.of(context).orientation == Orientation.landscape;
  }
  
  static Widget builder({
    required Widget Function(BuildContext) phonePortrait,
    required Widget Function(BuildContext) phoneLandscape,
    required Widget Function(BuildContext) tabletPortrait,
    required Widget Function(BuildContext) tabletLandscape,
  }) {
    return Builder(
      builder: (context) {
        final isLandscape = ResponsiveLayout.isLandscape(context);
        final isTablet = ResponsiveLayout.isTablet(context);
        
        if (isTablet) {
          return isLandscape ? tabletLandscape(context) : tabletPortrait(context);
        } else {
          return isLandscape ? phoneLandscape(context) : phonePortrait(context);
        }
      }
    );
  }
  
  static double getFontScaleFactor(BuildContext context, {
    double base = 1.0,
    double smallPhoneFactor = 0.8,
    double phoneFactor = 1.0,
    double tabletFactor = 1.2,
    double largeTabletFactor = 1.5,
  }) {
    final width = MediaQuery.of(context).size.width;
    
    if (width <= ResponsiveBreakpoints.smallPhoneMax) {
      return base * smallPhoneFactor;
    } else if (width <= ResponsiveBreakpoints.phoneMax) {
      return base * phoneFactor;
    } else if (width <= ResponsiveBreakpoints.smallTabletMax) {
      return base * tabletFactor;
    } else {
      return base * largeTabletFactor;
    }
  }
}
```

## Layout Implementations

### Main Clock Screen

#### Phone Portrait Layout

```dart
class PhonePortraitClockLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top section with clock display (takes ~40% of height)
        Expanded(
          flex: 4,
          child: Center(child: ClockDisplay()),
        ),
        
        // Middle section with offset information
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 24.0),
          child: OffsetInfoDisplay(),
        ),
        
        // Bottom section with location information and map
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: LocationInfoCard(),
          ),
        ),
        
        // Action buttons at bottom
        ActionButtonBar(),
      ],
    );
  }
}
```

#### Phone Landscape Layout

```dart
class PhoneLandscapeClockLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left side with clock (takes ~45% of width)
        Expanded(
          flex: 45,
          child: Center(child: ClockDisplay()),
        ),
        
        // Right side with information (takes ~55% of width)
        Expanded(
          flex: 55,
          child: Column(
            children: [
              // Location information with map on top
              Expanded(
                flex: 3,
                child: LocationInfoCard(),
              ),
              
              // Offset information in middle
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                child: OffsetInfoDisplay(),
              ),
              
              // Action buttons at bottom
              ActionButtonBar(),
            ],
          ),
        ),
      ],
    );
  }
}
```

#### Tablet Portrait Layout

```dart
class TabletPortraitClockLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top section with larger clock display
        Expanded(
          flex: 5,
          child: Center(
            child: ClockDisplay(isLarge: true),
          ),
        ),
        
        // Middle section with offset info
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 32.0),
          child: OffsetInfoDisplay(isLarge: true),
        ),
        
        // Bottom section with expanded map and location info side by side
        Expanded(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              children: [
                // Location information
                Expanded(
                  flex: 3,
                  child: LocationInfoCard(showDetailedInfo: true),
                ),
                
                // Expanded map
                Expanded(
                  flex: 5,
                  child: LocationMap(interactive: true),
                ),
              ],
            ),
          ),
        ),
        
        // Extended action bar at bottom
        ActionButtonBar(isExpanded: true),
      ],
    );
  }
}
```

#### Tablet Landscape Layout

```dart
class TabletLandscapeClockLayout extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left side with clock and offset (takes ~40% of width)
        Expanded(
          flex: 4,
          child: Column(
            children: [
              // Clock display
              Expanded(
                flex: 4,
                child: Center(
                  child: ClockDisplay(isLarge: true),
                ),
              ),
              
              // Offset information
              Expanded(
                flex: 1,
                child: OffsetInfoDisplay(isLarge: true),
              ),
            ],
          ),
        ),
        
        // Right side with map and information (takes ~60% of width)
        Expanded(
          flex: 6,
          child: Column(
            children: [
              // Interactive map on top
              Expanded(
                flex: 7,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: LocationMap(interactive: true),
                ),
              ),
              
              // Location information on bottom
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      // Location info card
                      Expanded(
                        flex: 3,
                        child: LocationInfoCard(showDetailedInfo: true),
                      ),
                      
                      // Action buttons
                      Expanded(
                        flex: 2,
                        child: ActionButtonBar(
                          isExpanded: true,
                          isVertical: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
```

### Location Settings Screen

Implement similar responsive layouts for the Location Settings screen, with these key characteristics:

- **Phone Portrait**: Stacked layout with sections for source selection, coordinate input, map, and saved locations
- **Phone Landscape**: Two-column layout with controls on left, map on right
- **Tablet Portrait**: Enhanced two-column layout with larger touch targets and expanded information
- **Tablet Landscape**: Three-column layout with settings, map, and saved locations

### Settings Screen

- **Phone Portrait**: Single column with sections for different settings categories
- **Phone Landscape**: Two-column layout with category navigation and settings detail
- **Tablet**: Master-detail view with persistent category navigation and expanded settings detail

## Component Adaptations

### Adaptive Clock Display

```dart
class AdaptiveClockDisplay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveLayout.isTablet(context);
    final isLandscape = ResponsiveLayout.isLandscape(context);
    
    // Determine optimal clock size based on device and orientation
    double clockSize;
    if (isTablet) {
      clockSize = isLandscape ? 320 : 280;
    } else {
      clockSize = isLandscape ? 180 : 240;
    }
    
    // Determine text size scaling for digital display
    final textScaleFactor = ResponsiveLayout.getFontScaleFactor(context);
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Analog clock with adaptive size
        AnalogClock(
          size: clockSize,
          // Other clock properties...
        ),
        
        // Digital time with adaptive text size
        Text(
          '12:34:56', // Actual time will be dynamic
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            fontSize: 36 * textScaleFactor,
          ),
        ),
      ],
    );
  }
}
```

### Adaptive Map Component

```dart
class AdaptiveLocationMap extends StatelessWidget {
  final bool isInteractive;
  
  const AdaptiveLocationMap({
    this.isInteractive = false,
    Key? key,
  }) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveLayout.isTablet(context);
    final isLandscape = ResponsiveLayout.isLandscape(context);
    
    // On tablets or landscape phones, enable more map features
    final shouldEnableZoom = isTablet || (isLandscape && isInteractive);
    final initialZoom = isTablet ? 12.0 : 10.0; // Closer zoom on tablets
    
    return FlutterMap(
      options: MapOptions(
        initialZoom: initialZoom,
        interactionOptions: InteractionOptions(
          flags: shouldEnableZoom && isInteractive
              ? InteractiveFlag.all
              : InteractiveFlag.none,
        ),
        // Other map options...
      ),
      // Map layers...
    );
  }
}
```

## Platform-Specific Adaptations

### Platform-Aware Navigation

```dart
class PlatformAwareNavigation extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveLayout.isTablet(context);
    
    if (Platform.isIOS) {
      return CupertinoTabScaffold(
        tabBar: CupertinoTabBar(
          items: [
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.clock),
              label: 'Clock',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.map),
              label: 'Map',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.settings),
              label: 'Settings',
            ),
          ],
        ),
        tabBuilder: (context, index) {
          // Return appropriate tab content...
        },
      );
    } else if (isTablet && MediaQuery.of(context).size.width > 1100) {
      // Large tablet with side navigation
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: true,
              destinations: [
                NavigationRailDestination(
                  icon: Icon(Icons.access_time),
                  label: Text('Clock'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.map),
                  label: Text('Map'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings),
                  label: Text('Settings'),
                ),
              ],
              selectedIndex: 0, // Controlled by state
              onDestinationSelected: (index) {
                // Handle navigation
              },
            ),
            Expanded(
              child: pageContent, // Current page content
            ),
          ],
        ),
      );
    } else {
      // Android phone or small tablet with bottom navigation
      return Scaffold(
        body: pageContent, // Current page content
        bottomNavigationBar: NavigationBar(
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.access_time),
              label: 'Clock',
            ),
            NavigationDestination(
              icon: Icon(Icons.map),
              label: 'Map',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
          selectedIndex: 0, // Controlled by state
          onDestinationSelected: (index) {
            // Handle navigation
          },
        ),
      );
    }
  }
}
```

## Implementation Phases

1. **Core Responsive Framework** (Week 1)
   - Implement responsive utilities and helper classes
   - Define breakpoints and base layout strategies
   - Set up platform detection utilities

2. **Main Screen Adaptations** (Week 2)
   - Implement responsive layouts for main clock screen
   - Test on multiple device sizes and orientations
   - Address orientation change handling

3. **Settings Screens Adaptations** (Week 3)
   - Implement responsive layouts for location settings
   - Implement responsive layouts for general settings
   - Test navigation flow on different device sizes

4. **Platform-Specific Styling** (Week 4)
   - Implement Material Design for Android
   - Implement Cupertino styling for iOS
   - Test platform-specific behaviors

5. **Advanced Adaptations & Testing** (Week 5)
   - Add support for specialty devices (foldables, large tablets)
   - Implement accessibility adaptations
   - Comprehensive testing across device matrix

## Testing Strategy

- **Device Matrix Testing**: Test on a representative set of devices covering all size categories
- **Orientation Testing**: Verify layouts in both portrait and landscape modes
- **Platform Testing**: Verify platform-specific behaviors on both Android and iOS
- **Automated UI Tests**: Create widget tests for responsive behaviors
- **Visual Regression Testing**: Compare screenshots across different device sizes

---

*This Responsive UI Implementation Plan outlines the strategy for ensuring the Solar-Time app provides an optimal user experience across all supported device types and screen sizes. Last updated: May 16, 2025.*
