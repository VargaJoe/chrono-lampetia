# Solar-Time App Implementation Guide

## Overview

This guide provides detailed instructions for implementing the Solar-Time app across Android, iOS, and tablet platforms. It serves as a practical companion to the UI Design Documentation, focusing on technical implementation details.

## Project Structure

Solar-Time follows Clean Architecture with feature-first organization:

```
lib/
├── main.dart                 # App entry point
├── src/
    ├── core/                 # Core functionality
    │   ├── constants/        # App-wide constants
    │   ├── errors/           # Error handling
    │   ├── solar_calculator/ # Solar time calculation algorithm
    │   └── utils/            # Utility functions
    │
    ├── features/             # Feature modules
    │   ├── clock/            # Clock display feature
    │   │   ├── presentation/ # UI components
    │   │   ├── application/  # Use cases
    │   │   └── domain/       # Business logic
    │   │
    │   ├── location/         # Location feature
    │   │   ├── presentation/
    │   │   ├── application/
    │   │   └── domain/
    │   │
    │   └── settings/         # Settings feature
    │       ├── presentation/
    │       ├── application/
    │       └── domain/
    │
    └── platform/            # Platform-specific implementations
        ├── android/
        ├── ios/
        └── common/
```

## Key Technical Components

### 1. Solar Time Calculation

The core algorithm for calculating solar time requires:

```dart
// Key formula for solar time calculation
DateTime calculateSolarTime(double latitude, double longitude, DateTime dateTime) {
  // Step 1: Calculate the day of year (1-366)
  int dayOfYear = dateTime.difference(DateTime(dateTime.year, 1, 1)).inDays + 1;
  
  // Step 2: Calculate B parameter (angular parameter)
  double b = 2 * pi * (dayOfYear - 81) / 365;
  
  // Step 3: Calculate the Equation of Time (EoT) in minutes
  double eot = 9.87 * sin(2 * b) - 7.53 * cos(b) - 1.5 * sin(b);
  
  // Step 4: Calculate solar correction based on longitude
  double longitudeCorrection = 4 * longitude; // 4 minutes per degree
  
  // Step 5: Calculate total correction in minutes
  double totalCorrection = eot + longitudeCorrection;
  
  // Step 6: Adjust the input time by the correction
  return dateTime.add(Duration(minutes: totalCorrection.round()));
}
```

Implementation notes:
- Use high-precision math calculations
- Cache results when possible
- Update calculations as needed based on movement

### 2. Location Services Integration

#### Android Implementation

```dart
Future<Position> getCurrentLocation() async {
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return Future.error('Location services are disabled.');
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      return Future.error('Location permissions are denied');
    }
  }
  
  if (permission == LocationPermission.deniedForever) {
    return Future.error(
      'Location permissions are permanently denied, cannot request permissions.');
  }

  return await Geolocator.getCurrentPosition();
}
```

#### iOS Implementation

iOS requires adding permissions to `Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>This app needs access to location to calculate solar time.</string>
<key>NSLocationAlwaysUsageDescription</key>
<string>This app needs access to location to calculate solar time even when in the background.</string>
```

### 3. Responsive UI Implementation

Use Flutter's layout system for responsive design:

```dart
class ResponsiveClockDisplay extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Get available space
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final isTablet = size.width > 600;

    if (isTablet && isLandscape) {
      return LargeTabletLayout();
    } else if (isTablet) {
      return TabletLayout();
    } else if (isLandscape) {
      return PhoneLandscapeLayout();
    } else {
      return PhonePortraitLayout();
    }
  }
}
```

### 4. Clock Display Component

#### Digital Clock Implementation

```dart
class DigitalClockDisplay extends StatelessWidget {
  final DateTime solarTime;
  final bool showSeconds;

  const DigitalClockDisplay({
    required this.solarTime,
    this.showSeconds = true,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLargeScreen = MediaQuery.of(context).size.width > 600;
    
    final format = showSeconds ? 'HH:mm:ss' : 'HH:mm';
    final timeString = DateFormat(format).format(solarTime);
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Solar Time',
          style: textTheme.titleLarge,
        ),
        Text(
          timeString,
          style: textTheme.displayLarge?.copyWith(
            fontSize: isLargeScreen ? 80 : 60,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
```

#### Analog Clock Implementation

```dart
class AnalogClock extends StatelessWidget {
  final DateTime time;
  
  const AnalogClock({required this.time, Key? key}) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.0,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: CustomPaint(
          painter: ClockPainter(
            time: time,
            themeData: Theme.of(context),
          ),
        ),
      ),
    );
  }
}

class ClockPainter extends CustomPainter {
  final DateTime time;
  final ThemeData themeData;
  
  ClockPainter({required this.time, required this.themeData});
  
  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    final center = Offset(centerX, centerY);
    final radius = min(centerX, centerY);
    
    // Draw clock face
    // Draw hour markers
    // Draw hands based on time
    // Implementation details omitted for brevity
  }
  
  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}
```

### 5. Map Integration

Use `flutter_map` package with OpenStreetMap:

```dart
class LocationMap extends StatelessWidget {
  final double latitude;
  final double longitude;
  final bool interactive;
  
  const LocationMap({
    required this.latitude,
    required this.longitude,
    this.interactive = true,
    Key? key,
  }) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: MapOptions(
        center: LatLng(latitude, longitude),
        zoom: 13.0,
        interactiveFlags: interactive 
            ? InteractiveFlag.all 
            : InteractiveFlag.none,
      ),
      layers: [
        TileLayerOptions(
          urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
          subdomains: ['a', 'b', 'c'],
          attributionBuilder: (_) => const Text('© OpenStreetMap contributors'),
        ),
        MarkerLayerOptions(
          markers: [
            Marker(
              width: 40.0,
              height: 40.0,
              point: LatLng(latitude, longitude),
              builder: (ctx) => Container(
                child: Icon(
                  Icons.location_on,
                  color: Theme.of(context).colorScheme.primary,
                  size: 40.0,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
```

### 6. Persistent Storage

Use `shared_preferences` to store app settings and saved locations:

```dart
class SettingsRepository {
  static const String _keyThemeMode = 'theme_mode';
  static const String _keyClockType = 'clock_type';
  static const String _keyTimeFormat = 'time_format';
  static const String _keyShowSeconds = 'show_seconds';
  static const String _keySavedLocations = 'saved_locations';
  
  final SharedPreferences _prefs;
  
  SettingsRepository(this._prefs);
  
  // Theme settings
  ThemeMode getThemeMode() {
    final value = _prefs.getString(_keyThemeMode) ?? 'system';
    return ThemeMode.values.firstWhere(
      (mode) => mode.toString() == 'ThemeMode.$value',
      orElse: () => ThemeMode.system,
    );
  }
  
  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_keyThemeMode, mode.toString().split('.').last);
  }
  
  // Saved locations
  List<SavedLocation> getSavedLocations() {
    final locationsJson = _prefs.getStringList(_keySavedLocations) ?? [];
    return locationsJson
        .map((json) => SavedLocation.fromJson(jsonDecode(json)))
        .toList();
  }
  
  Future<void> saveSavedLocations(List<SavedLocation> locations) async {
    final locationsJson = locations
        .map((location) => jsonEncode(location.toJson()))
        .toList();
    await _prefs.setStringList(_keySavedLocations, locationsJson);
  }
  
  // Additional settings methods...
}
```

## Platform Adaptation Implementations

### Android-Specific Adaptations

#### Status Bar and Navigation Bar Theming

```dart
void configureAndroidStatusBar(ThemeMode themeMode) {
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: 
        themeMode == ThemeMode.dark ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: 
        themeMode == ThemeMode.dark ? Colors.black : Colors.white,
    systemNavigationBarIconBrightness: 
        themeMode == ThemeMode.dark ? Brightness.light : Brightness.dark,
  ));
}
```

#### Android Back Button Handling

```dart
class MainScreen extends StatefulWidget {
  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  DateTime? lastBackPressTime;
  
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (lastBackPressTime == null || 
            DateTime.now().difference(lastBackPressTime!) > Duration(seconds: 2)) {
          lastBackPressTime = DateTime.now();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Press back again to exit')),
          );
          return false;
        }
        return true;
      },
      child: Scaffold(
        // Main screen content
      ),
    );
  }
}
```

### iOS-Specific Adaptations

#### Safe Area Handling

```dart
@override
Widget build(BuildContext context) {
  return Scaffold(
    body: SafeArea(
      bottom: false, // Keep bottom padding for home indicator
      child: ClockScreen(),
    ),
  );
}
```

#### iOS-Style Pull to Refresh

```dart
class RefreshableClockView extends StatelessWidget {
  final Function onRefresh;
  
  const RefreshableClockView({required this.onRefresh, Key? key}) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        CupertinoSliverRefreshControl(
          onRefresh: () async {
            await onRefresh();
          },
        ),
        SliverFillRemaining(
          child: ClockDisplay(),
        ),
      ],
    );
  }
}
```

### Tablet Optimizations

#### Master-Detail Layout for Tablets

```dart
class TabletHomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    
    if (isLandscape && size.width > 840) {
      // Large landscape tablet - side by side layout
      return Row(
        children: [
          Expanded(
            flex: 3,
            child: ClockDisplay(),
          ),
          Expanded(
            flex: 4,
            child: MapDisplay(),
          ),
        ],
      );
    } else {
      // Stack layout for smaller tablets or portrait mode
      return Column(
        children: [
          Expanded(
            flex: 3,
            child: ClockDisplay(),
          ),
          Expanded(
            flex: 2,
            child: MapDisplay(),
          ),
        ],
      );
    }
  }
}
```

## Performance Optimization Techniques

### Efficient Clock Updates

```dart
class SolarClockController extends ChangeNotifier {
  DateTime? _solarTime;
  Timer? _timer;
  
  DateTime get solarTime => _solarTime ?? DateTime.now();
  
  void startClock(Duration updateInterval) {
    _timer?.cancel();
    _timer = Timer.periodic(updateInterval, (_) {
      updateSolarTime();
    });
  }
  
  void updateSolarTime() {
    final newSolarTime = calculateSolarTime(
      currentLatitude, 
      currentLongitude, 
      DateTime.now()
    );
    
    if (_solarTime == null || 
        newSolarTime.second != _solarTime!.second ||
        newSolarTime.minute != _solarTime!.minute) {
      _solarTime = newSolarTime;
      notifyListeners();
    }
  }
  
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
```

### Map Rendering Optimizations

```dart
class OptimizedMapView extends StatefulWidget {
  @override
  _OptimizedMapViewState createState() => _OptimizedMapViewState();
}

class _OptimizedMapViewState extends State<OptimizedMapView> {
  final MapController _mapController = MapController();
  bool _isVisible = false;
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkVisibility();
  }
  
  void _checkVisibility() {
    final isVisible = ModalRoute.of(context)?.isCurrent ?? false;
    if (_isVisible != isVisible) {
      setState(() {
        _isVisible = isVisible;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    if (!_isVisible) {
      return const SizedBox(); // Placeholder when map is not visible
    }
    
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        // Map options
      ),
      children: [
        // Map layers
      ],
    );
  }
}
```

## Testing Instructions

### Unit Testing

```dart
void main() {
  group('Solar Time Calculator Tests', () {
    test('Solar time calculation for known location and date', () {
      // Arrange
      final latitude = 40.7128; // New York City
      final longitude = -74.0060;
      final dateTime = DateTime(2025, 1, 15, 12, 0, 0); // Noon on Jan 15, 2025
      
      // Act
      final solarTime = calculateSolarTime(latitude, longitude, dateTime);
      
      // Assert - values would need to be verified with astronomical calculations
      expect(solarTime.difference(dateTime).inMinutes.abs(), lessThan(30));
    });
    
    // Add more tests...
  });
}
```

### Widget Testing

```dart
void main() {
  testWidgets('Digital clock display shows correct time', (WidgetTester tester) async {
    // Arrange
    final testTime = DateTime(2025, 5, 15, 14, 30, 45);
    
    // Act - Build widget
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DigitalClockDisplay(
            solarTime: testTime,
            showSeconds: true,
          ),
        ),
      ),
    );
    
    // Assert
    expect(find.text('Solar Time'), findsOneWidget);
    expect(find.text('14:30:45'), findsOneWidget);
  });
  
  // Add more widget tests...
}
```

### Integration Testing

```dart
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  
  group('End-to-end test', () {
    testWidgets('Verify clock displays and updates', (tester) async {
      // Load app
      app.main();
      await tester.pumpAndSettle();
      
      // Verify initial screen loads
      expect(find.text('Solar Time'), findsOneWidget);
      
      // Open settings
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      
      // Verify settings screen
      expect(find.text('Display Settings'), findsOneWidget);
      
      // More test steps...
    });
  });
}
```

## Deployment Guidelines

### Android Deployment Checklist

1. Configure `android/app/build.gradle` with appropriate versions:

```groovy
android {
    defaultConfig {
        applicationId "com.example.solar_time"
        minSdkVersion 23
        targetSdkVersion 33
        versionCode 1
        versionName "1.0.0"
    }
}
```

2. Generate keystore for signing:

```powershell
keytool -genkey -v -keystore solar-time-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias solar-time
```

3. Configure signing in `android/key.properties` and `android/app/build.gradle`

4. Generate release build:

```powershell
flutter build appbundle
```

### iOS Deployment Checklist

1. Update iOS project settings in Xcode:
   - Bundle Identifier: com.example.solarTime
   - Version: 1.0.0
   - Build: 1

2. Update `ios/Runner/Info.plist` with required permissions

3. Set up App Store Connect listing

4. Generate release build:

```powershell
flutter build ipa
```

## Maintenance Procedures

### App Update Process

1. **Version Update**:
   - Update version in `pubspec.yaml`
   - Update Android `versionCode` and `versionName`
   - Update iOS `CFBundleShortVersionString` and `CFBundleVersion`

2. **Dependency Updates**:
   - Regularly run `flutter pub outdated` to check for updates
   - Run `flutter pub upgrade` to update dependencies
   - Test thoroughly after updating major dependencies

3. **Release Notes Management**:
   - Maintain CHANGELOG.md file
   - Document all significant changes, improvements, and bug fixes

### Performance Monitoring

Implement Firebase Performance Monitoring or similar tool:

```dart
void initPerformanceMonitoring() async {
  await Firebase.initializeApp();
  
  // Set up traces for key operations
  final Trace mapLoadTrace = FirebasePerformance.instance.newTrace('map_load_time');
  final Trace solarCalculationTrace = FirebasePerformance.instance.newTrace('solar_calculation_time');
  
  // Start and stop traces in relevant places in the code
  mapLoadTrace.start();
  // Load map...
  mapLoadTrace.stop();
}
```

## Troubleshooting Guide

### Common Installation Issues

1. **Location Services Not Working**
   - Verify permissions added to manifest/Info.plist
   - Check location services enabled on device
   - Verify Geolocator plugin properly initialized

2. **Map Not Displaying**
   - Check internet connection
   - Verify API keys configured correctly
   - Make sure tile provider URLs are accessible

3. **Solar Time Calculation Errors**
   - Validate input coordinates are in valid range
   - Check for timezone issues affecting base time
   - Log intermediate calculation steps for debugging

### Runtime Error Handling

Implement comprehensive error handling:

```dart
Future<void> safeLocationRequest() async {
  try {
    final position = await getCurrentLocation();
    // Process position
  } on LocationServiceDisabledException {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Location Services Disabled'),
        content: Text('Please enable location services in your device settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  } on LocationPermissionDeniedException {
    // Handle permission denied
  } catch (e) {
    // Handle other errors
    logError('Location error', e);
  }
}
```

## Future Development Roadmap

### Phase 2 Features

1. **Analog Clock Implementation**
   - Custom analog clock face design
   - Smooth animations for hands
   - Solar position overlay option

2. **Offline Maps Support**
   - Map tile caching
   - Offline location lookup
   - Reduced data usage mode

3. **Historical Solar Time**
   - View solar time for past dates
   - Compare historical differences
   - Timeline visualization

### Phase 3 Features

1. **Solar Events Calendar**
   - Sunrise/sunset predictions
   - Solstice/equinox reminders
   - Notable solar events

2. **Advanced Visualizations**
   - Day length graph
   - Seasonal solar path visualization
   - Sun position compass

3. **Widget/Complications**
   - Home screen widget (Android)
   - Apple Watch complications (iOS)
   - Notification center widget

---

*This Implementation Guide is a companion to the UI Design Documentation for the Solar-Time app. Last updated: May 16, 2025.*
