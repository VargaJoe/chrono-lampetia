// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert'; // Import for jsonDecode
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/scheduler.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/features/clock/application/clock_display_time.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';
import 'package:solar_time/src/features/location/presentation/solar_location_map.dart';
export 'package:solar_time/src/features/location/domain/location_state.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart'; // Import Analog Clock widget
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/settings/index.dart'; // Import Settings Pages
import 'package:intl/intl.dart'; // For date/time formatting in the dialog
import 'package:shared_preferences/shared_preferences.dart'; // Import for saving locations
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/platform/home_widget/solar_home_widget_service.dart';
import 'package:solar_time/src/features/solar_day/presentation/today_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Chrono Lampetia code'],
      await rootBundle.loadString('LICENSE'),
    );
    yield LicenseEntryWithLineBreaks(
      const ['Chrono Lampetia artwork'],
      await rootBundle.loadString('licenses/Lampetia-artwork.txt'),
    );
  });
  final widgetInitialization = SolarHomeWidgetService.init();
  final settings = await AppSettings.load();
  await widgetInitialization;
  runApp(MyApp(initialSettings: settings));
}

// At the top of your main.dart or where you define constants
const String _defaultNominatimEmail = 'user@example.com';
const String nominatimEmail = String.fromEnvironment(
  'NOMINATIM_EMAIL',
  defaultValue: _defaultNominatimEmail,
);

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late ThemeMode _themeMode;
  late AppSkin _selectedSkin;
  late DisplayPreferences _displayPreferences;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialSettings.themeMode;
    _selectedSkin = widget.initialSettings.skin;
    _displayPreferences = widget.initialSettings.display;
  }

  Future<void> _savePreferences(
    ThemeMode mode,
    AppSkin skin,
    DisplayPreferences display,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      AppSettings.preferencesKey,
      jsonEncode({
        'themeMode': mode.index,
        'selectedSkin': skin.id,
        'displayPreferences': display.toJson(),
      }),
    );
    if (!saved)
      throw StateError('Could not save display settings. Please try again.');
    if (!mounted) return;
    setState(() {
      _themeMode = mode;
      _selectedSkin = skin;
      _displayPreferences = display;
    });
    unawaited(SolarHomeWidgetService.update());
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _savePreferences(mode, _selectedSkin, _displayPreferences);
  Future<void> setSelectedSkin(AppSkin skin) =>
      _savePreferences(_themeMode, skin, _displayPreferences);
  Future<void> _saveDisplayPreferences(DisplayPreferences display) =>
      _savePreferences(_themeMode, _selectedSkin, display);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppBrand.name,
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      theme: ThemeService.getTheme(_selectedSkin, Brightness.light),
      darkTheme: ThemeService.getTheme(_selectedSkin, Brightness.dark),
      themeMode: _themeMode,
      home: MyHomePage(
        title: AppBrand.name,
        setThemeMode: setThemeMode,
        currentThemeMode: _themeMode,
        selectedSkin: _selectedSkin,
        setSelectedSkin: setSelectedSkin,
        displayPreferences: _displayPreferences,
        onDisplayPreferencesChanged: _saveDisplayPreferences,
        onSavePreferences: _savePreferences,
      ),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({
    super.key,
    required this.title,
    required this.setThemeMode,
    required this.currentThemeMode,
    required this.selectedSkin,
    required this.setSelectedSkin,
    required this.displayPreferences,
    required this.onDisplayPreferencesChanged,
    this.onSavePreferences,
    this.clockController,
  });
  final String title;
  final Function(ThemeMode) setThemeMode;
  final ThemeMode currentThemeMode;
  final AppSkin selectedSkin;
  final Function(AppSkin) setSelectedSkin;
  final DisplayPreferences displayPreferences;
  final Function(DisplayPreferences) onDisplayPreferencesChanged;
  final Future<void> Function(ThemeMode, AppSkin, DisplayPreferences)?
  onSavePreferences;
  final ClockController? clockController;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final ClockController _clock;
  int _mapRetryRevision = 0;
  late final ClockDisplayTime _syncedSolarTime;
  late final Ticker _displayTicker;
  bool get _isLoading => _clock.loading;
  bool get _hasLocation => _clock.activeLocation != null;
  bool get _isFixedTimeMode => _clock.isFixedTimeMode;
  LocationSourceType get _activeLocationSourceType => _clock.locationSource;
  SavedLocation? get _manualLocationDetails =>
      _clock.activeLocation ?? _clock.manualLocation;
  List<SavedLocation> get _savedLocations => _clock.savedLocations;
  DateTime get _currentClockTime => _clock.solarTime ?? DateTime.utc(1970);
  bool get _hasRunningAnalog =>
      _clock.running &&
      _hasLocation &&
      (widget.displayPreferences.componentVisibility[ClockComponent
              .analogClock] ??
          true);
  DateTime get _currentLocalTime => _clock.civilTime;
  DateTime get _simulationDateTime => _clock.fixedDateTime;
  String? get _displayError => _clock.notice;
  String? get _displayLocationInfo {
    final location = _clock.activeLocation;
    if (location == null) return null;
    final name =
        _activeLocationSourceType == LocationSourceType.gps
            ? (_clock.usingCachedGps ? 'Cached GPS location' : 'GPS')
            : location.toString();
    return '$name (Lat: ${location.latitude.toStringAsFixed(4)}, Lon: ${location.longitude.toStringAsFixed(4)})';
  }

  String? get _displayOffset {
    final offset = _clock.offset;
    if (offset == null) return null;
    final seconds = offset.inSeconds.abs();
    String part(int value) => value.toString().padLeft(2, '0');
    return "Offset: ${offset.isNegative ? '-' : '+'}${part(seconds ~/ 3600)}:${part(seconds ~/ 60 % 60)}:${part(seconds % 60)}";
  }

  List<SavedLocation> get _locationChoices {
    final active = _clock.activeLocation;
    return {
      ..._savedLocations,
      if (_clock.manualLocation case final manual?) manual,
      if (_activeLocationSourceType == LocationSourceType.manual &&
          active != null)
        active,
    }.toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock =
        widget.clockController ??
        ClockController(onLocationCommitted: SolarHomeWidgetService.update);
    _syncedSolarTime = ClockDisplayTime(_currentClockTime);
    _displayTicker = createTicker((_) => _syncedSolarTime.advance());
    _synchronizeDisplay();
    _clock.addListener(_onClockChanged);
    unawaited(_clock.initialize());
  }

  void _onClockChanged() {
    if (!mounted) return;
    _synchronizeDisplay();
    setState(() {});
  }

  void _synchronizeDisplay() {
    _syncedSolarTime.synchronize(
      _currentClockTime,
      running: _clock.running,
      smooth: widget.displayPreferences.smoothSecondHand,
    );
    if (_hasRunningAnalog) {
      if (!_displayTicker.isActive) _displayTicker.start();
    } else {
      _displayTicker.stop();
    }
  }

  @override
  void didUpdateWidget(MyHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _synchronizeDisplay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.removeListener(_onClockChanged);
    _displayTicker.dispose();
    if (widget.clockController == null) _clock.dispose();
    _syncedSolarTime.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed)
      _clock.resume();
    else
      _clock.suspend();
  }

  Future<void> _updateSolarTimeDisplay({bool showLoading = false}) async {
    // Retry map tiles independently of GPS success, including unchanged coords.
    setState(() => _mapRetryRevision++);
    if (_activeLocationSourceType == LocationSourceType.gps)
      await _clock.refreshLocation();
    else
      _clock.tick();
  }

  Future<void> _selectLocationFromDropdown(String? value) async {
    if (value == null) return;
    try {
      await _clock.selectLocation(
        value == 'gps' ? LocationSourceType.gps : LocationSourceType.manual,
        value == 'gps'
            ? null
            : _locationChoices.firstWhere(
              (location) => location.selectionKey == value,
            ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save the location. Please try again.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;

    // Dynamic gradient based on time of day
    final hour = _currentClockTime.hour;
    final gradientColors = _getTimeOfDayGradient(hour, isDark);
    final backgroundTexture = ThemeService.getBackgroundTexture(
      widget.selectedSkin,
      Theme.of(context).brightness,
    );
    final backgroundImage = ThemeService.getBackgroundImage(
      widget.selectedSkin,
    );
    debugPrint(
      'Background image for ${widget.selectedSkin.id}: $backgroundImage',
    );
    final clockFaceImage = ThemeService.getClockFaceImage(widget.selectedSkin);
    debugPrint(
      'Clock face image for ${widget.selectedSkin.id}: $clockFaceImage',
    );
    final clockFaceTexture = ThemeService.getClockFaceTexture(
      widget.selectedSkin,
      Theme.of(context).brightness,
    );

    if (_usesHelioLayout) {
      return _buildHelioScaffold(context);
    }

    final analogSize = screenWidth * 0.8 > 340 ? 340.0 : screenWidth * 0.8;
    final clockTheme = _currentClockTheme;
    final skinConfig = ThemeService.getSkinConfiguration(widget.selectedSkin);
    final clockFace =
        ClockFaceStyle.resolve(
          widget.displayPreferences.selectedClockFace,
          supported: skinConfig.availableClockFaces,
          defaultFace: skinConfig.defaultClockFace,
        ).name;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        centerTitle: true,
        title: const Text(
          AppBrand.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Row(
              key: const ValueKey('home-actions'),
              mainAxisSize: MainAxisSize.min,
              children: [
                HelioGlassFab(
                  icon: Icons.wb_sunny_outlined,
                  tooltip: 'Today',
                  onPressed: _openToday,
                  borderColor: Theme.of(context).colorScheme.primary,
                  iconColor: Theme.of(context).colorScheme.onSurface,
                  fill: Theme.of(context).colorScheme.surface.withAlpha(245),
                ),
                const SizedBox(width: 8),
                HelioGlassFab(
                  key: const ValueKey('home-settings'),
                  icon: Icons.settings_outlined,
                  tooltip: 'Settings',
                  onPressed: () => _navigateToGeneralSettingsPage(context),
                  borderColor: Theme.of(context).colorScheme.primary,
                  iconColor: Theme.of(context).colorScheme.onSurface,
                  fill: Theme.of(context).colorScheme.surface.withAlpha(245),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
            ),
          ),
          if (backgroundImage != null)
            Positioned.fill(
              child: Image(
                image: SkinAssets.imageProvider(backgroundImage),
                fit: BoxFit.cover,
                errorBuilder:
                    (context, error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
          if (backgroundTexture != null)
            Positioned.fill(child: CustomPaint(painter: backgroundTexture)),
          Positioned.fill(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          kToolbarHeight + 16,
                          20,
                          16,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 12),
                            // Upper content section
                            if (_hasLocation &&
                                (widget
                                        .displayPreferences
                                        .componentVisibility[ClockComponent
                                        .analogClock] ??
                                    true))
                              // Analog Clock with enhanced styling
                              TweenAnimationBuilder(
                                duration: const Duration(milliseconds: 800),
                                tween: Tween<double>(begin: 0, end: 1),
                                builder: (context, double value, child) {
                                  return Transform.scale(
                                    scale: value,
                                    child: Opacity(
                                      opacity: value,
                                      child: child,
                                    ),
                                  );
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 32.0),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary.withOpacity(0.3),
                                        blurRadius: 40,
                                        spreadRadius: 10,
                                      ),
                                      BoxShadow(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .secondary
                                            .withOpacity(0.2),
                                        blurRadius: 80,
                                        spreadRadius: 20,
                                      ),
                                    ],
                                  ),
                                  child: SizedBox(
                                    width: analogSize,
                                    height: analogSize,
                                    child: ValueListenableBuilder<DateTime>(
                                      valueListenable: _syncedSolarTime,
                                      builder:
                                          (context, time, _) => AnalogClock(
                                            time: time,
                                            running: false,
                                            size: analogSize,
                                            clockTheme: clockTheme,
                                            clockFace: clockFace,
                                            backgroundPainter: clockFaceTexture,
                                            clockFaceImage: clockFaceImage,
                                            smoothSeconds:
                                                widget
                                                    .displayPreferences
                                                    .smoothSecondHand,
                                          ),
                                    ),
                                  ),
                                ),
                              ),

                            // Digital Time Display Section with Glassmorphism
                            if (widget
                                    .displayPreferences
                                    .componentVisibility[ClockComponent
                                    .digitalClock] ??
                                true)
                              _buildGlassmorphicCard(
                                context,
                                child: Column(
                                  children: [
                                    Text(
                                      'Solar Time',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelLarge?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withOpacity(0.7),
                                        letterSpacing: 2,
                                        fontWeight: FontWeight.w300,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ValueListenableBuilder<DateTime>(
                                      valueListenable: _syncedSolarTime,
                                      builder: (context, synced, _) {
                                        final shown = synced;
                                        return ShaderMask(
                                          shaderCallback:
                                              (bounds) => LinearGradient(
                                                colors: [
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.secondary,
                                                ],
                                              ).createShader(bounds),
                                          child: Text(
                                            _hasLocation
                                                ? DateFormat(
                                                  'HH:mm:ss',
                                                ).format(shown)
                                                : '——:——:——',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.displayLarge?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              fontSize: 48,
                                              letterSpacing: 4,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 16),

                            // Solar Time Offset Card
                            if ((widget
                                        .displayPreferences
                                        .componentVisibility[ClockComponent
                                        .solarTimeOffset] ??
                                    true) &&
                                _displayOffset != null)
                              _buildGlassmorphicCard(
                                context,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.schedule,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Solar Offset',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withOpacity(0.6),
                                              letterSpacing: 1,
                                            ),
                                          ),
                                          Text(
                                            _displayOffset ?? '',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 16),

                            // Local Time Card
                            if (widget
                                    .displayPreferences
                                    .componentVisibility[ClockComponent
                                    .localTime] ??
                                true)
                              _buildGlassmorphicCard(
                                context,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      color:
                                          Theme.of(
                                            context,
                                          ).colorScheme.secondary,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Local Time',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withOpacity(0.6),
                                              letterSpacing: 1,
                                            ),
                                          ),
                                          Text(
                                            DateFormat(
                                              'HH:mm:ss',
                                            ).format(_currentLocalTime),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.secondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 16),

                            // Location Info Card
                            if ((widget
                                        .displayPreferences
                                        .componentVisibility[ClockComponent
                                        .gpsLocation] ??
                                    true) &&
                                _displayLocationInfo != null)
                              _buildGlassmorphicCard(
                                context,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _activeLocationSourceType ==
                                              LocationSourceType.gps
                                          ? Icons.my_location
                                          : Icons.place,
                                      color:
                                          Theme.of(
                                            context,
                                          ).colorScheme.tertiary,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Location',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withOpacity(0.6),
                                              letterSpacing: 1,
                                            ),
                                          ),
                                          Text(
                                            _displayLocationInfo!,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w500,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 16),

                            // Error Display
                            if (_displayError != null)
                              _buildGlassmorphicCard(
                                context,
                                color: Theme.of(
                                  context,
                                ).colorScheme.errorContainer.withOpacity(0.3),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color:
                                          Theme.of(context).colorScheme.error,
                                      size: 28,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        _displayError!,
                                        style: TextStyle(
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.error,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        textAlign: TextAlign.left,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Location Controls Section at bottom
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Theme.of(context).colorScheme.surface.withOpacity(0.3),
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Center(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Location Selector Dropdown
                              if (widget
                                      .displayPreferences
                                      .componentVisibility[ClockComponent
                                      .locationSelector] ??
                                  true)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 16.0),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surface.withOpacity(0.5),
                                    border: Border.all(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.outline.withOpacity(0.3),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.shadow.withOpacity(0.1),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    itemHeight: null,
                                    decoration: InputDecoration(
                                      labelText: 'Location Source',
                                      prefixIcon: Icon(
                                        Icons.location_on,
                                        color:
                                            Theme.of(
                                              context,
                                            ).colorScheme.primary,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none,
                                      ),
                                      filled: true,
                                      fillColor: Colors.transparent,
                                    ),
                                    value:
                                        _activeLocationSourceType ==
                                                LocationSourceType.gps
                                            ? 'gps'
                                            : _manualLocationDetails
                                                ?.selectionKey,
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'gps',
                                        child: Text(
                                          'Current Location (GPS)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      ..._locationChoices
                                          .map<DropdownMenuItem<String>>((
                                            location,
                                          ) {
                                            return DropdownMenuItem<String>(
                                              value: location.selectionKey,
                                              child: Text(
                                                location.name ??
                                                    location.toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          })
                                          .toList(),
                                    ],
                                    onChanged: _selectLocationFromDropdown,
                                  ),
                                ),

                              // Location Map with enhanced styling
                              if (widget
                                      .displayPreferences
                                      .componentVisibility[ClockComponent
                                      .locationMap] ??
                                  true)
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .shadow
                                                .withOpacity(0.2),
                                            blurRadius: 20,
                                            offset: const Offset(0, 10),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(20),
                                        child: SizedBox(
                                          height: 220,
                                          child: Stack(
                                            children: [
                                              _buildMapWidget(),
                                              PositionedDirectional(
                                                top: 8,
                                                end: 8,
                                                child: _buildMapActions(),
                                              ),
                                              solarMapAttribution(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.only(
                                        top: 8.0,
                                        left: 8.0,
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'Map data © OpenStreetMap contributors',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withOpacity(0.5),
                                        ),
                                        textAlign: TextAlign.left,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ), // Close Column, Positioned, Stack (body)
    );
  }

  Widget _buildMapActions() {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      key: const ValueKey('location-actions'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.displayPreferences.componentVisibility[ClockComponent
                .locationSettings] ??
            true) ...[
          HelioGlassFab(
            icon: Icons.location_on,
            tooltip: 'Manage locations',
            onPressed: () => _navigateToLocationSettingsPage(context),
            borderColor: scheme.primary,
            iconColor: scheme.onSurface,
            fill: scheme.surface.withAlpha(245),
          ),
          const SizedBox(width: 8),
        ],
        HelioGlassFab(
          icon: _isFixedTimeMode ? Icons.calculate_outlined : Icons.refresh,
          tooltip: _isFixedTimeMode ? 'Recalculate' : 'Refresh',
          onPressed:
              _isLoading
                  ? null
                  : () => _updateSolarTimeDisplay(showLoading: true),
          borderColor: scheme.primary,
          iconColor: scheme.onSurface,
          fill: scheme.surface.withAlpha(245),
          child:
              _isLoading
                  ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onSurface,
                    ),
                  )
                  : null,
        ),
      ],
    );
  }

  Widget _buildMapWidget() {
    if (!_hasLocation) return const Center(child: Text('Choose a location'));
    final (latitude, longitude) = _mapLatLon();
    return SolarLocationMap(
      latitude: latitude,
      longitude: longitude,
      retryRevision: _mapRetryRevision,
    );
  }

  // Method to navigate to location settings page
  void _navigateToLocationSettingsPage(BuildContext context) {
    if (!_clock.initialized) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => LocationSettingsPage(
              activeLocationSourceType: _activeLocationSourceType,
              manualLocationDetails:
                  _clock.manualLocation ?? _clock.activeLocation,
              savedLocations: _savedLocations,
              onLocationSourceChanged: _clock.selectLocation,
              onSavedLocationAdded: _clock.addSavedLocation,
              updateSavedLocations: _clock.replaceSavedLocations,
            ),
      ),
    );
  }

  Future<void> _applySettings(
    bool fixed,
    DateTime date,
    ThemeMode mode,
    AppSkin skin,
    DisplayPreferences display,
  ) async {
    await _clock.setTimeSettings(fixed, date);
    if (widget.onSavePreferences != null) {
      await widget.onSavePreferences!(mode, skin, display);
    } else {
      await widget.setThemeMode(mode);
      await widget.setSelectedSkin(skin);
      await widget.onDisplayPreferencesChanged(display);
    }
  }

  void _navigateToGeneralSettingsPage(BuildContext context) {
    if (!_clock.initialized) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => GeneralSettingsPage(
              currentThemeMode: widget.currentThemeMode,
              setThemeMode: widget.setThemeMode,
              selectedSkin: widget.selectedSkin,
              setSelectedSkin: widget.setSelectedSkin,
              isFixedTimeMode: _isFixedTimeMode,
              simulationDateTime: _simulationDateTime,
              displayPreferences: widget.displayPreferences,
              onDisplayPreferencesChanged: widget.onDisplayPreferencesChanged,
              onFixedTimeModeChanged: (_) {},
              onSimulationDateTimeChanged: (_) {},
              onApplySettings: _applySettings,
            ),
      ),
    );
  }

  bool get _usesHelioLayout {
    return ThemeService.usesOverlayHome(widget.selectedSkin);
  }

  String? _helioCoordsLine() {
    final location = _clock.activeLocation;
    if (location == null) return null;
    final lat = location.latitude;
    final lon = location.longitude;
    return "${lat.abs().toStringAsFixed(2)}°${lat >= 0 ? 'N' : 'S'}   ${lon.abs().toStringAsFixed(2)}°${lon >= 0 ? 'E' : 'W'}";
  }

  (double, double) _mapLatLon() => (
    _clock.activeLocation?.latitude ?? 0,
    _clock.activeLocation?.longitude ?? 0,
  );

  void _openToday() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => TodayPage(
              clock: _clock,
              skin: widget.selectedSkin,
              readabilityPanels: widget.displayPreferences.readabilityPanels,
            ),
      ),
    );
  }

  Widget _buildHelioScaffold(BuildContext context) {
    final sourceLabel =
        _activeLocationSourceType == LocationSourceType.gps
            ? 'GPS'
            : 'LOCATION';
    final locationTitle =
        !_hasLocation
            ? (_isLoading ? 'Locating…' : 'Choose a location')
            : (_manualLocationDetails?.name ?? sourceLabel);
    final latlon = _mapLatLon();
    return ClockHomeView(
      skin: widget.selectedSkin,
      preferences: widget.displayPreferences,
      solarTime: _hasLocation ? _currentClockTime : null,
      solarArc:
          _hasLocation &&
                  ThemeService.getEffects(widget.selectedSkin)?.minimalStyle ==
                      'sunArc'
              ? SolarDayCalculator.arcAt(
                _currentLocalTime,
                latitude: latlon.$1,
                longitude: latlon.$2,
              )
              : null,
      localTime: _currentLocalTime,
      coords: _helioCoordsLine(),
      offset: _displayOffset?.replaceFirst('Offset: ', ''),
      error: _displayError,
      fixedTime: _isFixedTimeMode,
      running: _clock.running,
      loading: _isLoading,
      syncedTime: _syncedSolarTime,
      locationTitle: locationTitle,
      sourceLabel: sourceLabel,
      dropdownValue:
          _activeLocationSourceType == LocationSourceType.gps
              ? 'gps'
              : _manualLocationDetails?.selectionKey,
      dropdownItems: [
        const DropdownMenuItem(value: 'gps', child: Text('GPS')),
        ..._locationChoices.map(
          (location) => DropdownMenuItem<String>(
            value: location.selectionKey,
            child: Text(location.name ?? location.toString()),
          ),
        ),
      ],
      onLocationChanged: _selectLocationFromDropdown,
      onSettings: () => _navigateToGeneralSettingsPage(context),
      onToday: _openToday,
      onLocationSettings: () => _navigateToLocationSettingsPage(context),
      onRefresh: () => _updateSolarTimeDisplay(showLoading: true),
      map:
          _hasLocation
              ? helioMap(
                latitude: latlon.$1,
                longitude: latlon.$2,
                retryRevision: _mapRetryRevision,
              )
              : null,
    );
  }

  // Get the current clock theme based on selected skin and brightness
  ClockTheme get _currentClockTheme {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClockTheme.defaultForSkin(widget.selectedSkin, isDark);
  }

  // Helper method to build glassmorphic cards
  Widget _buildGlassmorphicCard(
    BuildContext context, {
    required Widget child,
    Color? color,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassColor =
        color ?? ThemeService.getGlassColor(widget.selectedSkin, isDark);
    final borderColor = ThemeService.getGlassBorderColor(
      widget.selectedSkin,
      isDark,
    );

    return TweenAnimationBuilder(
      duration: const Duration(milliseconds: 600),
      tween: Tween<double>(begin: 0, end: 1),
      builder: (context, double value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        decoration: BoxDecoration(
          color: glassColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  // Helper method to get time-of-day gradient colors
  List<Color> _getTimeOfDayGradient(int hour, bool isDark) {
    return ThemeService.getGradients(widget.selectedSkin, hour, isDark);
  }
}
