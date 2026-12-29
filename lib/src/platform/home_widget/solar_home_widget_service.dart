// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/core/solar_time_calculator.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

/// Android home-screen widget MVP via [home_widget] + classic RemoteViews.
///
/// **Approach:** Dart [WidgetBitmapRenderer] paints the active skin to PNG;
/// Android `SolarTimeWidget*Provider`
/// displays those bitmaps. Glance was skipped to avoid Compose setup and
/// because Canvas bitmaps fit atmosphere/bezel/stroke-hands best on Flutter
/// 3.7+/this project.
class SolarHomeWidgetService {
  SolarHomeWidgetService._();

  static const androidSmallProvider = 'SolarTimeWidgetSmallProvider';
  static const androidDigitalSmallProvider =
      'SolarTimeWidgetDigitalSmallProvider';
  static const androidWideProvider = 'SolarTimeWidgetWideProvider';
  static const qualifiedSmall =
      'com.example.solar_time.SolarTimeWidgetSmallProvider';
  static const qualifiedDigitalSmall =
      'com.example.solar_time.SolarTimeWidgetDigitalSmallProvider';
  static const qualifiedWide =
      'com.example.solar_time.SolarTimeWidgetWideProvider';

  static final _calculator = SolarTimeCalculator();
  static final _renderer = WidgetBitmapRenderer();
  static bool _updating = false;
  static bool _updateQueued = false;

  /// Register the background isolate callback (call once from [main]).
  static Future<void> init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await HomeWidget.registerInteractivityCallback(
        solarHomeWidgetBackgroundCallback,
      );
      debugPrint('SolarHomeWidget: interactivity callback registered');
    } catch (e) {
      debugPrint('SolarHomeWidgetService.init: $e');
    }
  }

  /// Persist last-known coords for widget ticks (no GPS in the widget path).
  static Future<void> persistLocation(double latitude, double longitude) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(WidgetPrefsKeys.widgetLastLatitude, latitude);
    await prefs.setDouble(WidgetPrefsKeys.widgetLastLongitude, longitude);
  }

  static Future<void> setTransparentBackground(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(WidgetPrefsKeys.widgetTransparentBackground, value);
  }

  static Future<bool> isTransparentBackground() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground) ?? false;
  }

  static Future<void> setDigital2x2Layout(WidgetDigital2x2Layout layout) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      WidgetPrefsKeys.widgetDigital2x2Layout,
      layout.prefsValue,
    );
  }

  static Future<WidgetDigital2x2Layout> digital2x2Layout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return WidgetDigital2x2Layout.fromPrefs(
      prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
    );
  }

  static Future<void> setShowAtmosphere(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(WidgetPrefsKeys.widgetShowAtmosphere, value);
  }

  /// Recompute solar time from cached location, render bitmaps, notify providers.
  static Future<void> update() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (_updating) {
      _updateQueued = true;
      return;
    }
    _updating = true;
    try {
      do {
        _updateQueued = false;
        await _updateOnce();
      } while (_updateQueued);
    } finally {
      _updating = false;
    }
  }

  static Future<void> _updateOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Background isolate / concurrent writers: always re-read disk.
      await prefs.reload();

      final coords = _resolveLocation(prefs);
      if (coords == null) return;
      await ThemeService.loadSelectedSkin(_savedSkinId(prefs));
      final now = DateTime.now();
      final solar = _calculator.calculateSolarTime(
        latitude: coords.$1,
        longitude: coords.$2,
        date: now,
      );
      final offset = _calculator.calculateOffset(
        solarTime: solar,
        localTime: now,
      );

      final skin = _resolveSkin(prefs);
      final brightness = resolveBrightness(
        prefs,
        PlatformDispatcher.instance.platformBrightness,
      );
      final clockTheme = ThemeService.getClockTheme(skin, brightness);
      final components = ThemeService.getComponents(skin);
      final bezel = components?.bezelImage;
      final effects = ThemeService.getEffects(skin);
      final solarArc =
          effects?.minimalStyle == 'sunArc'
              ? SolarDayCalculator.arcAt(
                now,
                latitude: coords.$1,
                longitude: coords.$2,
              )
              : null;
      final config = ThemeService.getSkinConfiguration(skin);
      final solidReadouts = effects?.outlinedReadouts == false;
      final sceneryClockTheme =
          solidReadouts && (config.atmosphere?.isNotEmpty ?? false)
              ? ThemeService.getClockTheme(
                skin,
                ClockReadability.sceneBrightness(
                  solar.hour + solar.minute / 60 + solar.second / 3600,
                  brightness,
                ),
              )
              : clockTheme;
      final clockFace = resolveClockFace(prefs, skin).name;
      final displayFontFamily = config.typography.displayFontFamily;
      final fontFamily = config.typography.fontFamily;
      final clockFaceImage = ThemeService.getClockFaceImage(skin);
      final backgroundImage = ThemeService.getBackgroundImage(skin);

      final transparent =
          prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground) ?? false;
      final wantAtmosphere =
          prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere) ?? true;
      // Transparent wins: never hand atmosphere stills to the renderer.
      final showAtmosphere = wantAtmosphere && !transparent;
      final atmosphere =
          showAtmosphere ? ThemeService.getAtmosphere(skin) : null;

      final hh = solar.hour.toString().padLeft(2, '0');
      final mm = solar.minute.toString().padLeft(2, '0');
      debugPrint(
        'SolarHomeWidget: update start solar=$hh:$mm skin=${skin.id} '
        'bezel=$bezel atmKeys=${atmosphere?.keys.toList()} '
        'transparent=$transparent showAtmosphere=$showAtmosphere '
        'wt=${effects?.widgetTransparent != null}',
      );

      final digitalLayout = WidgetDigital2x2Layout.fromPrefs(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
      );

      final smallBytes = await _renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: solar,
        solarArc: solarArc,
        offset: offset,
        clockTheme: clockTheme,
        backgroundColor: config.getColors(brightness).background,
        sceneryClockTheme: sceneryClockTheme,
        displayFontWeight:
            solidReadouts ? config.typography.headingWeight.value : null,
        atmosphereStills: atmosphere,
        bezelImagePath: bezel,
        showAtmosphere: showAtmosphere,
        transparentBackground: transparent,
        showDigital: false,
        showHands: true,
        skinId: skin.id,
        effects: effects,
        components: components,
        clockFace: clockFace,
        clockFaceImagePath: clockFaceImage,
        backgroundImagePath: backgroundImage,
        displayFontFamily: displayFontFamily,
        fontFamily: fontFamily,
      );
      final digitalSmallBytes = await _renderer.renderPng(
        logicalSize: const Size(140, 140),
        solarTime: solar,
        solarArc: solarArc,
        offset: offset,
        clockTheme: clockTheme,
        backgroundColor: config.getColors(brightness).background,
        sceneryClockTheme: sceneryClockTheme,
        displayFontWeight:
            solidReadouts ? config.typography.headingWeight.value : null,
        atmosphereStills: atmosphere,
        bezelImagePath: bezel,
        showAtmosphere: showAtmosphere,
        transparentBackground: transparent,
        showDigital: true,
        showHands: false,
        digitalInBezel: true,
        digitalLayout: digitalLayout,
        skinId: skin.id,
        effects: effects,
        components: components,
        clockFace: clockFace,
        clockFaceImagePath: clockFaceImage,
        backgroundImagePath: backgroundImage,
        displayFontFamily: displayFontFamily,
        fontFamily: fontFamily,
      );
      final wideBytes = await _renderer.renderPng(
        logicalSize: const Size(320, 140),
        solarTime: solar,
        solarArc: solarArc,
        offset: offset,
        clockTheme: clockTheme,
        backgroundColor: config.getColors(brightness).background,
        sceneryClockTheme: sceneryClockTheme,
        displayFontWeight:
            solidReadouts ? config.typography.headingWeight.value : null,
        atmosphereStills: atmosphere,
        bezelImagePath: bezel,
        showAtmosphere: showAtmosphere,
        transparentBackground: transparent,
        showDigital: true,
        showHands: true,
        skinId: skin.id,
        effects: effects,
        components: components,
        clockFace: clockFace,
        clockFaceImagePath: clockFaceImage,
        backgroundImagePath: backgroundImage,
        displayFontFamily: displayFontFamily,
        fontFamily: fontFamily,
      );

      // Write to a new file each tick so the live PNG path is never truncated
      // mid-read by AppWidget onUpdate (avoids placeholder flash).
      await _savePngAtomic(WidgetPrefsKeys.imageKey2x2, smallBytes);
      await _savePngAtomic(
        WidgetPrefsKeys.imageKey2x2Digital,
        digitalSmallBytes,
      );
      await _savePngAtomic(WidgetPrefsKeys.imageKey4x2, wideBytes);

      // Notify EACH provider — a single updateWidget name leaves the others stale.
      await HomeWidget.updateWidget(
        name: androidSmallProvider,
        androidName: androidSmallProvider,
        qualifiedAndroidName: qualifiedSmall,
      );
      await HomeWidget.updateWidget(
        name: androidDigitalSmallProvider,
        androidName: androidDigitalSmallProvider,
        qualifiedAndroidName: qualifiedDigitalSmall,
      );
      await HomeWidget.updateWidget(
        name: androidWideProvider,
        androidName: androidWideProvider,
        qualifiedAndroidName: qualifiedWide,
      );
      debugPrint(
        'SolarHomeWidget: update done solar=$hh:$mm '
        'providers=Small,DigitalSmall,Wide',
      );
    } catch (e, st) {
      debugPrint('SolarHomeWidgetService.update failed: $e\n$st');
    }
  }

  /// Saves [bytes] under a unique path, points [key] at it, then deletes the
  /// previous file. Never truncates the file currently referenced by [key].
  static Future<void> _savePngAtomic(String key, Uint8List bytes) async {
    final previous = await HomeWidget.getWidgetData<String>(key);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final stagingKey = '${key}_$stamp';
    final newPath = await HomeWidget.saveFile(
      stagingKey,
      bytes,
      extension: 'png',
    );
    await HomeWidget.saveWidgetData<String>(key, newPath);
    // Drop staging prefs entry without deleting the new file.
    await HomeWidget.saveWidgetData<String>(
      stagingKey,
      null,
      deleteFile: false,
    );
    if (previous != null && previous != newPath) {
      try {
        final old = File(previous);
        if (await old.exists()) {
          await old.delete();
        }
      } catch (e) {
        debugPrint('SolarHomeWidgetService: old png cleanup: $e');
      }
    }
  }

  static (double, double)? _resolveLocation(SharedPreferences prefs) {
    final session = ClockSessionStore.readSession(prefs, DateTime.now());
    if (session != null) {
      final location = session.activeLocation;
      return location == null ? null : (location.latitude, location.longitude);
    }
    final lat = prefs.getDouble(WidgetPrefsKeys.widgetLastLatitude);
    final lon = prefs.getDouble(WidgetPrefsKeys.widgetLastLongitude);
    if (lat != null && lon != null) {
      return (lat, lon);
    }

    final list = prefs.getStringList(WidgetPrefsKeys.savedLocations);
    if (list != null && list.isNotEmpty) {
      try {
        final map = jsonDecode(list.first) as Map<String, dynamic>;
        final savedLat = (map['latitude'] as num?)?.toDouble();
        final savedLon = (map['longitude'] as num?)?.toDouble();
        if (savedLat != null && savedLon != null) {
          return (savedLat, savedLon);
        }
      } catch (_) {
        // fall through to defaults
      }
    }

    return null;
  }

  /// Uses the same persisted selection and supported-face policy as the app.
  @visibleForTesting
  static ClockFaceStyle resolveClockFace(
    SharedPreferences prefs,
    AppSkin skin,
  ) {
    String? requested;
    try {
      final saved = jsonDecode(prefs.getString('displaySettings.v1') ?? '{}');
      final display = saved is Map ? saved['displayPreferences'] : null;
      final legacy =
          display ?? jsonDecode(prefs.getString('displayPreferences') ?? '{}');
      if (legacy is Map && legacy['selectedClockFace'] is String) {
        requested = legacy['selectedClockFace'] as String;
      }
    } catch (_) {
      // Damaged settings still render the skin's functioning default face.
    }
    final config = ThemeService.getSkinConfiguration(skin);
    return ClockFaceStyle.resolve(
      requested,
      supported: config.availableClockFaces,
      defaultFace: config.defaultClockFace,
    );
  }

  /// The launcher uses the same saved System/Light/Dark choice as the app.
  @visibleForTesting
  static Brightness resolveBrightness(
    SharedPreferences prefs,
    Brightness platform,
  ) {
    dynamic mode;
    try {
      final saved = jsonDecode(prefs.getString('displaySettings.v1') ?? '{}');
      if (saved is Map) mode = saved['themeMode'];
    } catch (_) {
      // Fall back to the previous preference without rewriting damaged data.
    }
    mode ??= prefs.get('themeMode');
    return switch (mode) {
      1 => Brightness.light,
      2 => Brightness.dark,
      _ => platform,
    };
  }

  static String? _savedSkinId(SharedPreferences prefs) {
    String? id;
    try {
      final saved =
          jsonDecode(prefs.getString('displaySettings.v1') ?? '{}')
              as Map<String, dynamic>;
      id = saved['selectedSkin'] as String?;
    } catch (_) {
      /* use the previous preference */
    }
    id ??= prefs.getString(WidgetPrefsKeys.selectedSkin);
    return id;
  }

  static AppSkin _resolveSkin(SharedPreferences prefs) {
    final id = _savedSkinId(prefs);
    if (id == null || id.isEmpty) {
      return ThemeService.defaultSkin;
    }
    // Prefer ThemeService catalog (JSON-loaded). Fall back to known statics
    // so nature_retreat still resolves if availableSkins raced loadJsonSkins.
    return ThemeService.skinById(id) ??
        _knownCustomSkin(id) ??
        ThemeService.defaultSkin;
  }

  static AppSkin? _knownCustomSkin(String id) {
    switch (id) {
      case 'nature_retreat':
        return AppSkin.natureRetreat;
      case 'cyberpunk':
        return AppSkin.cyberpunk;
      case 'metropolis':
        return AppSkin.metropolis;
      case 'helio':
        return AppSkin.helio;
      case 'wooden_workshop':
        return AppSkin.woodenWorkshop;
      case 'starry_observatory':
        return AppSkin.starryObservatory;
      case 'classic':
        return AppSkin.classic;
      case 'minimal':
        return AppSkin.minimal;
      default:
        return null;
    }
  }
}

/// Top-level entry for AlarmManager / interactivity background updates.
@pragma('vm:entry-point')
Future<void> solarHomeWidgetBackgroundCallback(Uri? uri) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  debugPrint('SolarHomeWidget: background callback uri=$uri');
  await SolarHomeWidgetService.update();
}
