// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solar_time/src/core/ui/painters/wood_texture_painter.dart';
import 'package:solar_time/src/core/ui/painters/starry_texture_painter.dart';
import 'app_skin.dart';
import 'classic_skin.dart';
import 'clock_theme.dart';
import 'json_skin_config.dart';
import '../skin_packages/skin_package_service.dart';

/// Service for managing and generating themes based on skins
class ThemeService {
  // Used only by the standalone authoring entry point. The normal app never
  // installs a preview; no preferences or package-store state is changed.
  static SkinConfiguration? _authoringPreview;

  static void setAuthoringPreview(SkinConfiguration? configuration) {
    _authoringPreview = configuration;
  }
  // Map to store hardcoded skin configurations
  static final Map<String, SkinConfiguration> _builtinConfigurations = {
    'classic': ClassicSkin.configuration,

    'minimal': SkinConfiguration(
      skin: AppSkin.minimal,
      defaultClockFace: 'framedQuarterTicks',
      availableClockFaces: const [
        'handsOnly',
        'frameAndHands',
        'quarterTicks',
        'allTicks',
        'framedQuarterTicks',
        'framedAllTicks',
        'quarterNumbers',
        'allHours',
      ],
      lightColors: SkinColorPalette(
        primary: Color(0xFF333333), // Charcoal
        secondary: Color(0xFFF2F2F2), // Cool Gray
        background: Color(0xFFFFFFFF), // White
        surface: Color(0xFFF2F2F2),
        onPrimary: Color(0xFFFFFFFF),
        onSecondary: Color(0xFF333333),
        onBackground: Color(0xFF333333),
        onSurface: Color(0xFF333333),
        accent: Color(0xFF2AB7CA),
        error: Color(0xFFD32F2F),
        timeOfDayGradients: {
          'dawn': [Color(0xFFE0E0E0), Color(0xFFF5F5F5)],
          'day': [Color(0xFFFFFFFF), Color(0xFFFAFAFA)],
          'dusk': [Color(0xFFF5F5F5), Color(0xFFE0E0E0)],
          'night': [Color(0xFF9E9E9E), Color(0xFF757575)],
        },
        glassColor: Color(0xFFFFFFFF).withOpacity(0.8),
        glassBorderColor: Colors.black.withOpacity(0.05),
        glowColor: Color(0xFF333333).withOpacity(0.2),
      ),
      darkColors: SkinColorPalette(
        primary: Color(0xFFE0E0E0), // Light gray
        secondary: Color(0xFF424242), // Dark gray
        background: Color(0xFF121212),
        surface: Color(0xFF1E1E1E),
        onPrimary: Color(0xFF000000),
        onSecondary: Color(0xFFE0E0E0),
        onBackground: Color(0xFFE0E0E0),
        onSurface: Color(0xFFE0E0E0),
        accent: Color(0xFF4DD0E1),
        error: Color(0xFFEF5350),
        timeOfDayGradients: {
          'dawn': [Color(0xFF424242), Color(0xFF616161)],
          'day': [Color(0xFF616161), Color(0xFF757575)],
          'dusk': [Color(0xFF616161), Color(0xFF424242)],
          'night': [Color(0xFF212121), Color(0xFF000000)],
        },
        glassColor: Color(0xFF1E1E1E).withOpacity(0.7),
        glassBorderColor: Colors.white.withOpacity(0.1),
        glowColor: Color(0xFFE0E0E0).withOpacity(0.3),
      ),
      typography: SkinTypography(
        fontFamily: 'Roboto',
        displayFontFamily: null,
        headingWeight: FontWeight.w500,
        bodyWeight: FontWeight.w400,
      ),
    ),
    // Pre-JSON helio: same id + palette as assets/skins/helio.json.
    // Empty atmosphere until JSON loads (no classic/minimal ThemeData flash).
    'helio': SkinConfiguration(
      skin: AppSkin.helio,
      defaultClockFace: 'framedQuarterTicks',
      availableClockFaces: const [
        'handsOnly',
        'frameAndHands',
        'quarterTicks',
        'allTicks',
        'framedQuarterTicks',
        'framedAllTicks',
        'quarterNumbers',
        'allHours',
      ],
      lightColors: SkinColorPalette(
        primary: Color(0xFF8A5A22),
        secondary: Color(0xFFD6AC63),
        background: Color(0xFFEEE6D9),
        surface: Color(0xFFF5EDDE),
        onPrimary: Color(0xFFFFF8E7),
        onSecondary: Color(0xFF3E250E),
        onBackground: Color(0xFF4B2C12),
        onSurface: Color(0xFF4B2C12),
        accent: Color(0xFFB78035),
        error: Color(0xFF9B3B2A),
        glassColor: Color(0x48F7F1E3),
        glassBorderColor: Color(0xFFC4A46A).withOpacity(0.45),
      ),
      darkColors: SkinColorPalette(
        primary: Color(0xFFD8B574),
        secondary: Color(0xFFAD7938),
        background: Color(0xFF07162B),
        surface: Color(0xFF102239),
        onPrimary: Color(0xFF142034),
        onSecondary: Color(0xFFF5E5C2),
        onBackground: Color(0xFFF7E8C8),
        onSurface: Color(0xFFF7E8C8),
        accent: Color(0xFFD8B574),
        error: Color(0xFFE07A4A),
        glassColor: Color(0x381A2435),
        glassBorderColor: Color(0xFFC4A46A).withOpacity(0.45),
      ),
      typography: SkinTypography(
        fontFamily: 'Figtree',
        displayFontFamily: 'Fraunces',
        headingWeight: FontWeight.w400,
        bodyWeight: FontWeight.w400,
      ),
      atmosphere: <String, String>{},
      effects: SkinEffects(
        clockFaceTransparent: true,
        glassBlurSigma: 18,
        glassTintLight: Color(0x48F7F1E3),
        glassTintDark: Color(0x381A2435),
        glassRadius: 24,
        handStyle: 'sculpted',
        glowMaxOpacity: 0,
        outlinedReadouts: false,
        offsetBadge: true,
        widgetTransparent: WidgetTransparentEffects(
          digitalFill: Color(0xFFD6B071),
          captionFill: Color(0xFFD6B071),
          dualSilhouette: true,
          handOutline: true,
          hourHandFill: Color(0xFFD6AA5E),
          minuteHandFill: Color(0xFFD9B36C),
          secondHandFill: Color(0xFFD9B573),
          ringFill: Color(0xFFD6AF69),
          tickFill: Color(0xFFC39345),
        ),
      ),
    ),
  };

  // Map to store loaded JSON skin configurations
  static Map<String, SkinConfiguration> _jsonConfigurations = {};

  // Combined map of all skin configurations (builtins + JSON loaded)
  static Map<String, SkinConfiguration> get _allConfigurations {
    return {..._builtinConfigurations, ..._jsonConfigurations};
  }

  // Get all available skins (both builtin and custom)
  static List<AppSkin> get availableSkins {
    // Built-ins stay as fallback. JSON skins (enabled ones loaded below) join the picker.
    final skins = <AppSkin>[AppSkin.classic, AppSkin.minimal, AppSkin.helio];
    for (final config in _jsonConfigurations.values) {
      if (!skins.any((s) => s.id == config.skin.id)) {
        skins.add(config.skin);
      }
    }
    debugPrint(
      'Available skins: ${skins.map((s) => '${s.id} (builtin: ${s.isBuiltIn})')}',
    );
    return skins;
  }

  /// Default user-facing skin. Helio even before JSON skins load.
  static AppSkin get defaultSkin => AppSkin.helio;

  static AppSkin? skinById(String id) {
    for (final skin in availableSkins) {
      if (skin.id == id) return skin;
    }
    return null;
  }

  static Map<String, String>? getAtmosphere(AppSkin skin) {
    return getSkinConfiguration(skin).atmosphere;
  }

  static SkinEffects? getEffects(AppSkin skin) {
    return getSkinConfiguration(skin).effects;
  }

  static SkinComponents? getComponents(AppSkin skin) {
    return getSkinConfiguration(skin).components;
  }

  /// Overlay home (atmosphere + Fraunces digital + glass map).
  /// Opt-in: non-empty atmosphere, components, or transparent clock face
  /// (Helio pre-JSON). JSON atmosphere skins (Nature, Metropolis, Cyberpunk)
  /// use this path via atmosphere/effects/components — not the legacy card layout.
  /// Bundled classic/minimal and other bundled non-atmosphere skins keep their
  /// legacy card layout. Community packages always use the shared overlay home.
  static bool usesOverlayHome(AppSkin skin) {
    if (skin.id.startsWith('community.')) return true;
    final config = getSkinConfiguration(skin);
    if (config.atmosphere != null && config.atmosphere!.isNotEmpty) {
      return true;
    }
    if (config.components != null) return true;
    if (config.effects?.solidBackground == true ||
        config.effects?.numeralStyle == 'roman' ||
        const {'lancet', 'eyelet'}.contains(config.effects?.handStyle))
      return true;
    if (config.effects?.clockFaceTransparent == true) return true;
    return false;
  }

  static double getGlassBlurSigma(AppSkin skin) {
    return getSkinConfiguration(skin).effects?.glassBlurSigma ?? 0;
  }

  static double getGlassRadius(AppSkin skin) {
    return getSkinConfiguration(skin).effects?.glassRadius ?? 20;
  }

  /// Known skin JSON paths — used when AssetManifest.json is missing/unreadable
  /// (background isolate / newer Flutter AssetManifest.bin-only builds).
  static const List<String> _fallbackSkinJsonPaths = [
    'assets/skins/helio.json',
    'assets/skins/nature_retreat.json',
    'assets/skins/metropolis.json',
    'assets/skins/cyberpunk.json',
    'assets/skins/wooden_workshop.json',
    'assets/skins/starry_observatory.json',
  ];

  static Future<void>? _loading;
  static Future<void>? _bundledLoading;
  static bool _catalogLoaded = false;
  static bool get isCatalogLoaded => _catalogLoaded;
  static final Map<String, SkinConfiguration> _bundledConfigurations = {};

  /// The first home frame and background widget need only the saved skin.
  /// Full catalog loading belongs to Settings, not the startup critical path.
  static Future<void> loadSelectedSkin(String? id) async {
    final catalogLoad = _loading;
    if (catalogLoad != null) await catalogLoad;
    await (_bundledLoading ??= _loadBundledSkins());
    try {
      await SkinPackageService.instance.loadSelected(id);
      if (id?.startsWith('community.') == true &&
          !SkinPackageService.instance.catalogInitialized) {
        _catalogLoaded = false;
      }
    } catch (e) {
      debugPrint('Selected community skin unavailable: $e');
    }
    _jsonConfigurations = {
      ..._bundledConfigurations,
      ...SkinPackageService.instance.configurations,
    };
  }

  static Future<void> loadJsonSkins() {
    // Startup, settings and widget updates can request skins concurrently.
    // Share that work instead of queueing complete passes through the store.
    return _loading ??= _loadJsonSkins().whenComplete(() => _loading = null);
  }

  /// Refresh community revisions; bundled JSON is immutable for this process.
  static Future<void> _loadJsonSkins() async {
    await (_bundledLoading ??= _loadBundledSkins());
    final nextConfigurations = {..._bundledConfigurations};
    var catalogLoaded = false;
    try {
      await SkinPackageService.instance.refresh();
      catalogLoaded = true;
    } catch (e) {
      debugPrint('Community skin store unavailable: $e');
    }
    // A failed read preserves the service's validated cache and must allow a
    // later Settings visit to retry. A successful refresh drops removed IDs.
    nextConfigurations.addAll(SkinPackageService.instance.configurations);
    _jsonConfigurations = nextConfigurations;
    _catalogLoaded = catalogLoaded;
  }

  static Future<void> _loadBundledSkins() async {
    try {
      debugPrint('Loading JSON skins...');
      Iterable<String> skinFiles = const [];
      try {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        skinFiles = manifest.listAssets().where(
          (String key) =>
              key.startsWith('assets/skins/') && key.endsWith('.json'),
        );
      } catch (e) {
        debugPrint(
          'Asset manifest unavailable ($e) — using fallback skin list',
        );
        skinFiles = _fallbackSkinJsonPaths;
      }

      if (skinFiles.isEmpty) {
        debugPrint('No skin files in manifest — using fallback skin list');
        skinFiles = _fallbackSkinJsonPaths;
      }

      debugPrint('Found skin files: $skinFiles');

      for (final skinFile in skinFiles) {
        try {
          debugPrint('Loading skin file: $skinFile');
          final jsonContent = await rootBundle.loadString(skinFile);
          final Map<String, dynamic> jsonData = json.decode(jsonContent);
          final skinConfig = JsonSkinConfig.fromJson(jsonData);

          debugPrint(
            'Loaded skin: ${skinConfig.id} with faces: ${skinConfig.availableClockFaces}',
          );

          if (!skinConfig.enabled) {
            debugPrint('Skipping disabled skin ${skinConfig.id}');
            continue;
          }

          final skinConfiguration = skinConfig.toSkinConfiguration();
          if (_builtinConfigurations.containsKey(skinConfig.id)) {
            debugPrint('Overriding built-in skin: ${skinConfig.id}');
            _builtinConfigurations[skinConfig.id] = skinConfiguration;
          } else {
            debugPrint('Adding custom skin: ${skinConfig.id}');
            _bundledConfigurations[skinConfig.id] = skinConfiguration;
          }
        } catch (e) {
          debugPrint('Error loading skin file $skinFile: $e');
        }
      }

      // Ensure showcase skins always attempt a direct load if missing.
      for (final required in const [
        'assets/skins/nature_retreat.json',
        'assets/skins/helio.json',
      ]) {
        final id = required.split('/').last.replaceAll('.json', '');
        final have =
            _bundledConfigurations.containsKey(id) ||
            (_builtinConfigurations[id]?.components != null) ||
            (_builtinConfigurations[id]?.atmosphere?.isNotEmpty ?? false);
        if (!have) {
          try {
            final jsonContent = await rootBundle.loadString(required);
            final skinConfig = JsonSkinConfig.fromJson(
              json.decode(jsonContent),
            );
            if (!skinConfig.enabled) continue;
            final cfg = skinConfig.toSkinConfiguration();
            if (_builtinConfigurations.containsKey(skinConfig.id)) {
              _builtinConfigurations[skinConfig.id] = cfg;
            } else {
              _bundledConfigurations[skinConfig.id] = cfg;
            }
            debugPrint('Direct-loaded missing skin: ${skinConfig.id}');
          } catch (e) {
            debugPrint('Direct load failed for $required: $e');
          }
        }
      }

      debugPrint(
        'Final loaded skins: Built-in: ${_builtinConfigurations.keys}, Custom: ${_bundledConfigurations.keys}',
      );
    } catch (e) {
      debugPrint('Error loading skin manifest: $e');
    }
  }

  /// Get the configuration for a specific skin
  static SkinConfiguration getSkinConfiguration(AppSkin skin) {
    if (_authoringPreview?.skin.id == skin.id) return _authoringPreview!;
    debugPrint(
      'Getting configuration for skin: ${skin.id} (builtin: ${skin.isBuiltIn})',
    );
    if (skin.isBuiltIn) {
      final config = _builtinConfigurations[skin.id];
      debugPrint('Found builtin config: ${config != null}');
      return config!;
    }
    // Prefer matching builtin (e.g. pre-JSON helio) over flashing minimal.
    final config =
        _jsonConfigurations[skin.id] ??
        _builtinConfigurations[skin.id] ??
        _builtinConfigurations[AppSkin.helio.id] ??
        _builtinConfigurations[AppSkin.minimal.id]!;
    debugPrint(
      'Found JSON config, faces: ${config.availableClockFaces}',
    );
    return config;
  }

  /// Get all skin configurations (both builtin and custom)
  static Map<String, SkinConfiguration> getAllConfigurations() {
    return _allConfigurations;
  }

  /// Generate a ThemeData for the specified skin and brightness
  static ThemeData getTheme(AppSkin skin, Brightness brightness) {
    final config = getSkinConfiguration(skin);
    final colors = config.getColors(brightness);
    final typography = config.typography;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      tertiary: colors.accent,
      onTertiary: brightness == Brightness.light ? Colors.black : Colors.white,
      error: colors.error,
      onError: Colors.white,
      background: colors.background,
      onBackground: colors.onBackground,
      surface: colors.surface,
      onSurface: colors.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: typography.fontFamily,
      textTheme: _buildTextTheme(typography, colorScheme),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: skin.id == 'minimal' ? 0 : 2,
        titleTextStyle: TextStyle(
          fontFamily: typography.fontFamily,
          fontWeight: typography.headingWeight,
          fontSize: 20,
          color: colorScheme.onSurface,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          shape: _getButtonShape(skin),
          elevation: skin.id == 'minimal' ? 1 : 3,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: skin == AppSkin.minimal ? 1 : 4,
        shape: _getCardShape(skin),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: _getInputBorder(skin),
        focusedBorder: _getFocusedInputBorder(skin, colorScheme),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
    );
  }

  /// Generate a ClockTheme for the specified skin and brightness.
  /// Single runtime path: JSON `clockTheme` when present, else built-in palettes
  /// for classic/minimal, else colors derived from the skin palette.
  static ClockTheme getClockTheme(AppSkin skin, Brightness brightness) {
    final config = getSkinConfiguration(skin);
    final isDark = brightness == Brightness.dark;

    if (config.clockTheme != null) {
      return isDark
          ? config.clockTheme!.dark.toClockTheme()
          : config.clockTheme!.light.toClockTheme();
    }

    if (skin.id == 'classic' || skin.id == 'minimal') {
      return _builtinClockTheme(skin, isDark);
    }

    final colors = config.getColors(brightness);
    return ClockTheme(
      analogHourHand: colors.onSurface,
      analogMinuteHand: colors.onSurface,
      analogSecondHand: colors.accent,
      analogClockBorder: colors.onSurface,
      analogClockFace: colors.surface,
      analogClockTicks: colors.onSurface.withOpacity(0.6),
      analogClockBorderWidth: 2.0,
      analogClockNumbers: colors.onSurface,
      digitalBackground: colors.surface,
      digitalForeground: colors.onSurface,
      digitalBorder: colors.onSurface.withOpacity(0.2),
      solarTimeBackground: colors.accent,
      solarTimeForeground: Colors.white,
      solarTimeAccent: colors.accent.withOpacity(0.7),
    );
  }

  /// Built-in clock palettes: approved Classic and unchanged Minimal.
  static ClockTheme _builtinClockTheme(AppSkin skin, bool isDark) {
    if (skin == AppSkin.classic) {
      return isDark ? ClassicSkin.darkClock : ClassicSkin.lightClock;
    }

    if (isDark) {
      return const ClockTheme(
        analogClockFace: Color(0xFF1E1E1E),
        analogClockBorder: Color(0xFF666666),
        analogClockBorderWidth: 2.0,
        analogHourHand: Color(0xFFE0E0E0),
        analogMinuteHand: Color(0xFFE0E0E0),
        analogSecondHand: Color(0xFF4DD0E1),
        analogClockNumbers: Color(0xFFE0E0E0),
        analogClockTicks: Color(0xFF666666),
        digitalBackground: Color(0xFF2D2D2D),
        digitalForeground: Color(0xFFE0E0E0),
        digitalBorder: Color(0xFF666666),
        solarTimeBackground: Color(0xFF4DD0E1),
        solarTimeForeground: Color(0xFFFFFFFF),
        solarTimeAccent: Color(0xFFE0E0E0),
      );
    }
    return const ClockTheme(
      analogClockFace: Color(0xFFFFFFFF),
      analogClockBorder: Color(0xFF333333),
      analogClockBorderWidth: 2.0,
      analogHourHand: Color(0xFF333333),
      analogMinuteHand: Color(0xFF333333),
      analogSecondHand: Color(0xFF2AB7CA),
      analogClockNumbers: Color(0xFF333333),
      analogClockTicks: Color(0xFF666666),
      digitalBackground: Color(0xFFF5F5F5),
      digitalForeground: Color(0xFF333333),
      digitalBorder: Color(0xFF666666),
      solarTimeBackground: Color(0xFF2AB7CA),
      solarTimeForeground: Color(0xFFFFFFFF),
      solarTimeAccent: Color(0xFF333333),
    );
  }

  /// Returns a CustomPainter for the clock face texture if the skin supports it
  static CustomPainter? getClockFaceTexture(
    AppSkin skin,
    Brightness brightness,
  ) {
    switch (skin.id) {
      case 'wooden_workshop':
        final isDark = brightness == Brightness.dark;
        // Lighter wood for the clock face
        return WoodTexturePainter(
          baseColor: isDark ? Color(0xFF5D4037) : Color(0xFFD7CCC8),
          grainColor: isDark ? Color(0xFF3E2723) : Color(0xFF8D6E63),
        );
      case 'starry_observatory':
        // Just a dark void for the clock face, maybe with fewer stars
        return StarryTexturePainter(
          baseColor: Color(0xFF000000),
          starColor: Colors.white.withOpacity(0.5),
        );
      default:
        return null;
    }
  }

  static TextTheme _buildTextTheme(
    SkinTypography typography,
    ColorScheme colorScheme,
  ) {
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: typography.displayFontFamily ?? typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      displayMedium: TextStyle(
        fontFamily: typography.displayFontFamily ?? typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      displaySmall: TextStyle(
        fontFamily: typography.displayFontFamily ?? typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      headlineLarge: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      headlineMedium: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      headlineSmall: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onBackground,
      ),
      titleLarge: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.headingWeight,
        color: colorScheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.bodyWeight,
        color: colorScheme.onSurface,
      ),
      titleSmall: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.bodyWeight,
        color: colorScheme.onSurface,
      ),
      bodyLarge: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.bodyWeight,
        color: colorScheme.onSurface,
      ),
      bodyMedium: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.bodyWeight,
        color: colorScheme.onSurface,
      ),
      bodySmall: TextStyle(
        fontFamily: typography.fontFamily,
        fontWeight: typography.bodyWeight,
        color: colorScheme.onSurface,
      ),
    );
  }

  static OutlineInputBorder _getInputBorder(AppSkin skin) {
    switch (skin.id) {
      case 'minimal':
        return OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Color(0xFFE0E0E0), width: 1),
        );
      default:
        return OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Color(0xFFE0E0E0), width: 1),
        );
    }
  }

  static OutlineInputBorder _getFocusedInputBorder(
    AppSkin skin,
    ColorScheme colorScheme,
  ) {
    switch (skin.id) {
      case 'minimal':
        return OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: colorScheme.tertiary, width: 2),
        );
      default:
        return OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        );
    }
  }

  static RoundedRectangleBorder _getButtonShape(AppSkin skin) {
    switch (skin.id) {
      case 'minimal':
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));
      default:
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));
    }
  }

  static RoundedRectangleBorder _getCardShape(AppSkin skin) {
    switch (skin.id) {
      case 'minimal':
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
      default:
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
    }
  }

  /// Get time of day gradients for the specified skin
  static List<Color> getGradients(AppSkin skin, int hour, bool isDark) {
    final config = getSkinConfiguration(skin);
    final colors = config.getColors(
      isDark ? Brightness.dark : Brightness.light,
    );

    // 1. Try to get from config (for built-in skins)
    if (colors.timeOfDayGradients != null) {
      if (hour >= 0 && hour < 6)
        return colors.timeOfDayGradients!['night'] ??
            _getDefaultGradient(hour, isDark);
      if (hour >= 6 && hour < 12)
        return colors.timeOfDayGradients!['dawn'] ??
            _getDefaultGradient(hour, isDark);
      if (hour >= 12 && hour < 18)
        return colors.timeOfDayGradients!['day'] ??
            _getDefaultGradient(hour, isDark);
      return colors.timeOfDayGradients!['dusk'] ??
          _getDefaultGradient(hour, isDark);
    }

    // 2. Try hardcoded known skins
    switch (skin.id) {
      case 'wooden_workshop':
        return _getWoodenGradients(hour, isDark);
      case 'starry_observatory':
        return _getStarryGradients(hour, isDark);
    }

    // 3. Fallback to default WOW gradients
    return _getDefaultGradient(hour, isDark);
  }

  /// Get glass color for the specified skin
  static Color getGlassColor(AppSkin skin, bool isDark) {
    final config = getSkinConfiguration(skin);
    final effects = config.effects;
    if (effects != null) {
      final tint = isDark ? effects.glassTintDark : effects.glassTintLight;
      if (tint != null) return tint;
    }
    final colors = config.getColors(
      isDark ? Brightness.dark : Brightness.light,
    );

    if (colors.glassColor != null) return colors.glassColor!;

    // Fallback based on skin
    switch (skin.id) {
      case 'wooden_workshop':
        return isDark
            ? Color(0xFF3E2723).withOpacity(0.7)
            : Color(0xFFD7CCC8).withOpacity(0.7);
      case 'starry_observatory':
        return isDark
            ? Color(0xFF1A237E).withOpacity(0.6)
            : Color(0xFF3949AB).withOpacity(0.6);
    }

    return isDark
        ? Color(0xFF1E1E1E).withOpacity(0.6)
        : Color(0xFFFFFFFF).withOpacity(0.7);
  }

  /// Get glass border color for the specified skin
  static Color getGlassBorderColor(AppSkin skin, bool isDark) {
    final config = getSkinConfiguration(skin);
    final colors = config.getColors(
      isDark ? Brightness.dark : Brightness.light,
    );

    if (colors.glassBorderColor != null) return colors.glassBorderColor!;

    // Fallback based on skin
    switch (skin.id) {
      case 'wooden_workshop':
        return Color(0xFF8D6E63).withOpacity(0.5);
      case 'starry_observatory':
        return Color(0xFF7986CB).withOpacity(0.4);
    }

    return isDark
        ? Colors.white.withOpacity(0.1)
        : Colors.white.withOpacity(0.5);
  }

  /// Returns a CustomPainter for the background texture if the skin supports it
  static CustomPainter? getBackgroundTexture(
    AppSkin skin,
    Brightness brightness,
  ) {
    switch (skin.id) {
      case 'wooden_workshop':
        final isDark = brightness == Brightness.dark;
        return WoodTexturePainter(
          baseColor:
              isDark
                  ? Color(0xFF3E2723)
                  : Color(0xFF8D6E63), // Darker brown for dark mode
          grainColor: isDark ? Color(0xFF211410) : Color(0xFF5D4037),
        );
      case 'starry_observatory':
        return StarryTexturePainter(
          baseColor:
              brightness == Brightness.dark
                  ? Color(0xFF050A14)
                  : Color(0xFF0D1B2A),
          starColor: Colors.white,
        );
      default:
        return null;
    }
  }

  /// Returns the background image path for the skin if specified
  static String? getBackgroundImage(AppSkin skin) {
    final config = getSkinConfiguration(skin);
    return config.backgroundImage;
  }

  /// Returns the clock face image path for the skin if specified
  static String? getClockFaceImage(AppSkin skin) {
    final config = getSkinConfiguration(skin);
    if (config.effects?.clockFaceTransparent == true) return null;
    return config.clockFaceImage;
  }

  static List<Color> _getDefaultGradient(int hour, bool isDark) {
    if (isDark) {
      if (hour >= 0 && hour < 6)
        return [
          const Color(0xFF0A0E27),
          const Color(0xFF1A1347),
          const Color(0xFF2D1B69),
        ];
      if (hour >= 6 && hour < 12)
        return [
          const Color(0xFF1A1347),
          const Color(0xFF2E2157),
          const Color(0xFF1E3A5F),
        ];
      if (hour >= 12 && hour < 18)
        return [
          const Color(0xFF1E3A5F),
          const Color(0xFF1F4068),
          const Color(0xFF1B3B5A),
        ];
      return [
        const Color(0xFF2D1B69),
        const Color(0xFF1A1347),
        const Color(0xFF0A0E27),
      ];
    } else {
      if (hour >= 0 && hour < 6)
        return [
          const Color(0xFF4A148C),
          const Color(0xFF7B1FA2),
          const Color(0xFFE91E63),
        ];
      if (hour >= 6 && hour < 12)
        return [
          const Color(0xFF42A5F5),
          const Color(0xFF29B6F6),
          const Color(0xFF26C6DA),
        ];
      if (hour >= 12 && hour < 18)
        return [
          const Color(0xFFFFA726),
          const Color(0xFFFF9800),
          const Color(0xFFFF6F00),
        ];
      return [
        const Color(0xFFFF6F00),
        const Color(0xFFE91E63),
        const Color(0xFF9C27B0),
      ];
    }
  }

  static List<Color> _getWoodenGradients(int hour, bool isDark) {
    if (isDark) {
      // Dark Wood / Night
      return [Color(0xFF3E2723), Color(0xFF4E342E), Color(0xFF5D4037)];
    } else {
      // Light Wood / Day
      if (hour >= 6 && hour < 18)
        return [Color(0xFFD7CCC8), Color(0xFFBCAAA4), Color(0xFFA1887F)];
      return [Color(0xFF8D6E63), Color(0xFF795548), Color(0xFF6D4C41)];
    }
  }

  static List<Color> _getStarryGradients(int hour, bool isDark) {
    // Always space themed
    if (hour >= 0 && hour < 6)
      return [
        Color(0xFF000000),
        Color(0xFF0D47A1),
        Color(0xFF1A237E),
      ]; // Deep Space
    if (hour >= 6 && hour < 12)
      return [
        Color(0xFF1A237E),
        Color(0xFF283593),
        Color(0xFF303F9F),
      ]; // Morning Space
    if (hour >= 12 && hour < 18)
      return [
        Color(0xFF311B92),
        Color(0xFF4527A0),
        Color(0xFF512DA8),
      ]; // Afternoon Space
    return [
      Color(0xFF000051),
      Color(0xFF1A237E),
      Color(0xFF283593),
    ]; // Evening Space
  }
}
