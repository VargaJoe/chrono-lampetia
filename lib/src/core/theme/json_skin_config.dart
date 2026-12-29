// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'app_skin.dart';
import 'clock_theme.dart';

/// Parse #RRGGBB or #AARRGGBB into a [Color].
Color hexToColor(String hex) {
  hex = hex.replaceFirst('#', '').trim();
  if (hex.length == 6) {
    hex = 'FF$hex';
  }
  return Color(int.parse(hex, radix: 16));
}

/// Map CSS/JSON numeric weight (100–900) onto [FontWeight.w100]–[w900].
/// `FontWeight.values[weight ~/ 100]` is wrong: 600 indexes w700.
FontWeight fontWeightFromNumber(int weight) {
  const mapped = <int, FontWeight>{
    100: FontWeight.w100,
    200: FontWeight.w200,
    300: FontWeight.w300,
    400: FontWeight.w400,
    500: FontWeight.w500,
    600: FontWeight.w600,
    700: FontWeight.w700,
    800: FontWeight.w800,
    900: FontWeight.w900,
  };
  final stepped = ((weight.clamp(100, 900) + 50) ~/ 100) * 100;
  return mapped[stepped] ?? FontWeight.w400;
}

/// Transparent-widget legibility overrides from JSON `effects.widgetTransparent`.
///
/// Applied only when the home widget paints with a clear background (atmosphere
/// off / transparent on). Missing key → dual silhouette ON, glow off, fills from
/// [ClockTheme].
class WidgetTransparentEffects {
  final Color? digitalFill;
  final Color? captionFill;
  final bool dualSilhouette;
  final Color? glowColor;
  final double glowOpacity;
  final double glowBlurDp;
  final bool handOutline;
  final Color? hourHandFill;
  final Color? minuteHandFill;
  final Color? secondHandFill;
  final Color? ringFill;
  final Color? tickFill;

  const WidgetTransparentEffects({
    this.digitalFill,
    this.captionFill,
    this.dualSilhouette = true,
    this.glowColor,
    this.glowOpacity = 0,
    this.glowBlurDp = 0,
    this.handOutline = true,
    this.hourHandFill,
    this.minuteHandFill,
    this.secondHandFill,
    this.ringFill,
    this.tickFill,
  });

  factory WidgetTransparentEffects.fromJson(Map<String, dynamic> json) {
    Color? colorOrNull(dynamic v) {
      if (v is! String) return null;
      final s = v.trim();
      if (s.isEmpty) return null;
      return hexToColor(s);
    }

    return WidgetTransparentEffects(
      digitalFill: colorOrNull(json['digitalFill']),
      captionFill: colorOrNull(json['captionFill']),
      dualSilhouette: json['dualSilhouette'] as bool? ?? true,
      glowColor: colorOrNull(json['glowColor']),
      glowOpacity: (json['glowOpacity'] as num?)?.toDouble() ?? 0,
      glowBlurDp: (json['glowBlurDp'] as num?)?.toDouble() ?? 0,
      handOutline: json['handOutline'] as bool? ?? true,
      hourHandFill: colorOrNull(json['hourHandFill']),
      minuteHandFill: colorOrNull(json['minuteHandFill']),
      secondHandFill: colorOrNull(json['secondHandFill']),
      ringFill: colorOrNull(json['ringFill']),
      tickFill: colorOrNull(json['tickFill']),
    );
  }

  bool get hasGlow => glowColor != null && glowOpacity > 0 && glowBlurDp > 0;
}

/// Generic visual effects from JSON `effects`. Not skin-id-specific.
/// A source-image rectangle; positions and extents never refer to the viewport.
class FixedSceneLight {
  final double x, y, width, height;
  final Color color;
  const FixedSceneLight({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.color,
  });

  factory FixedSceneLight.fromJson(Map<String, dynamic> json) {
    double number(String key, double max) {
      final value = json[key];
      if (value is! num ||
          !value.isFinite ||
          value < 0 ||
          value > max ||
          ((key == 'width' || key == 'height') && value == 0)) {
        throw FormatException('Invalid fixedScene light $key.');
      }
      return value.toDouble();
    }

    final x = number('x', 1), y = number('y', 1);
    final width = number('width', .2), height = number('height', .2);
    final color = json['color'];
    if (x + width > 1 ||
        y + height > 1 ||
        color is! String ||
        !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(color) ||
        json.keys.any(
          (key) => !{'x', 'y', 'width', 'height', 'color'}.contains(key),
        )) {
      throw const FormatException(
        'Invalid fixedScene light rectangle or color.',
      );
    }
    return FixedSceneLight(
      x: x,
      y: y,
      width: width,
      height: height,
      color: hexToColor(color),
    );
  }
}

class FixedSceneEffects {
  final String profile;
  final List<FixedSceneLight> lights;
  const FixedSceneEffects({required this.profile, this.lights = const []});

  factory FixedSceneEffects.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'];
    final lights = json.containsKey('lights') ? json['lights'] : const [];
    if (!{'woodland', 'city'}.contains(profile) ||
        lights is! List ||
        lights.length > 256 ||
        json.keys.any((key) => !{'profile', 'lights'}.contains(key))) {
      throw const FormatException('Invalid fixedScene profile or lights.');
    }
    return FixedSceneEffects(
      profile: profile as String,
      lights: List.unmodifiable(
        lights.map((light) {
          if (light is! Map) {
            throw const FormatException('Invalid fixedScene light.');
          }
          return FixedSceneLight.fromJson(Map<String, dynamic>.from(light));
        }),
      ),
    );
  }

  /// Reject geometry-changing time-of-day sources, including the noon/day alias.
  String masterPath(Map<String, String>? atmosphere) {
    if (atmosphere == null ||
        !atmosphere.containsKey('dawn') ||
        !(atmosphere.containsKey('noon') || atmosphere.containsKey('day')) ||
        !atmosphere.containsKey('dusk') ||
        !atmosphere.containsKey('night') ||
        atmosphere.values.toSet().length != 1 ||
        atmosphere.values.first.isEmpty) {
      throw const FormatException(
        'fixedScene requires all solar stops and one master image.',
      );
    }
    return atmosphere.values.first;
  }
}

class SkinEffects {
  final bool clockFaceTransparent;
  final double glassBlurSigma;
  final Color? glassTintLight;
  final Color? glassTintDark;
  final double glassRadius;
  final String handStyle;

  /// Numbered clock faces retain their selected preset, using this script.
  final String numeralStyle;

  /// Paint the skin palette's background rather than an atmospheric gradient.
  final bool solidBackground;
  final bool bezelReplacesBorder;
  final double? glowMaxOpacity;
  final WidgetTransparentEffects? widgetTransparent;

  /// Preserve the legacy outlined scenery readouts unless a skin opts out.
  final bool outlinedReadouts;
  final bool offsetBadge;

  /// Opt in to slatted display lettering and local neon ink on scenery.
  final bool neonDisplay;
  final String? minimalStyle;
  final FixedSceneEffects? fixedScene;

  const SkinEffects({
    this.clockFaceTransparent = false,
    this.glassBlurSigma = 0,
    this.glassTintLight,
    this.glassTintDark,
    this.glassRadius = 20,
    this.handStyle = 'standard',
    this.numeralStyle = 'arabic',
    this.solidBackground = false,
    this.bezelReplacesBorder = false,
    this.glowMaxOpacity,
    this.widgetTransparent,
    this.outlinedReadouts = true,
    this.offsetBadge = false,
    this.neonDisplay = false,
    this.minimalStyle,
    this.fixedScene,
  });

  factory SkinEffects.fromJson(Map<String, dynamic> json) {
    WidgetTransparentEffects? widgetTransparent;
    final rawWt = json['widgetTransparent'];
    if (rawWt is Map<String, dynamic>) {
      widgetTransparent = WidgetTransparentEffects.fromJson(rawWt);
    } else if (rawWt is Map) {
      widgetTransparent = WidgetTransparentEffects.fromJson(
        Map<String, dynamic>.from(rawWt),
      );
    }

    return SkinEffects(
      clockFaceTransparent: json['clockFaceTransparent'] as bool? ?? false,
      glassBlurSigma: (json['glassBlurSigma'] as num?)?.toDouble() ?? 0,
      glassTintLight:
          json['glassTintLight'] is String
              ? hexToColor(json['glassTintLight'] as String)
              : null,
      glassTintDark:
          json['glassTintDark'] is String
              ? hexToColor(json['glassTintDark'] as String)
              : null,
      glassRadius: (json['glassRadius'] as num?)?.toDouble() ?? 20,
      handStyle: json['handStyle'] as String? ?? 'standard',
      numeralStyle: json['numeralStyle'] as String? ?? 'arabic',
      solidBackground: json['solidBackground'] as bool? ?? false,
      bezelReplacesBorder: json['bezelReplacesBorder'] as bool? ?? false,
      glowMaxOpacity: (json['glowMaxOpacity'] as num?)?.toDouble(),
      widgetTransparent: widgetTransparent,
      outlinedReadouts: json['outlinedReadouts'] as bool? ?? true,
      offsetBadge: json['offsetBadge'] as bool? ?? false,
      minimalStyle: json['minimalStyle'] as String?,
      neonDisplay: json['neonDisplay'] as bool? ?? false,
      fixedScene:
          json['fixedScene'] == null
              ? null
              : FixedSceneEffects.fromJson(
                Map<String, dynamic>.from(json['fixedScene'] as Map),
              ),
    );
  }

  bool get isInstrumentHands => const {
    'instrument',
    'sculpted',
    'botanical',
    'architectural',
    'lancet',
    'eyelet',
  }.contains(handStyle);
  bool get isImageHands => handStyle == 'image';
}

/// Generic component image paths from JSON `components`. Not skin-id-specific.
class SkinComponents {
  final String? bezelImage;

  /// Outer radius of the functional marks, relative to the clock radius.
  /// The bezel is permanent skin artwork; marks can sit inside its decoration.
  final double? markingsRadius;
  final String? overlayImage;
  final String? hourHandImage;
  final String? minuteHandImage;
  final String? secondHandImage;
  final String? centerHubImage;
  final String? tickImage;
  final String? faceMask;

  /// Shared art-angle correction (degrees) applied to all image hands.
  /// Hand PNGs must point to 12 with pivot at bottom-center; this offset is
  /// for community skins with crooked art — NOT a time sync hack.
  final double handRotationOffsetDegrees;
  final double? hourHandRotationOffsetDegrees;
  final double? minuteHandRotationOffsetDegrees;
  final double? secondHandRotationOffsetDegrees;

  const SkinComponents({
    this.bezelImage,
    this.markingsRadius,
    this.overlayImage,
    this.hourHandImage,
    this.minuteHandImage,
    this.secondHandImage,
    this.centerHubImage,
    this.tickImage,
    this.faceMask,
    this.handRotationOffsetDegrees = 0,
    this.hourHandRotationOffsetDegrees,
    this.minuteHandRotationOffsetDegrees,
    this.secondHandRotationOffsetDegrees,
  });

  factory SkinComponents.fromJson(Map<String, dynamic> json) {
    String? pathOrNull(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      if (s.isEmpty || s == 'null') return null;
      return s;
    }

    double? doubleOrNull(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    final markingsRadius = doubleOrNull(json['markingsRadius']);
    return SkinComponents(
      bezelImage: pathOrNull(json['bezelImage']),
      markingsRadius:
          markingsRadius != null &&
                  markingsRadius.isFinite &&
                  markingsRadius > 0 &&
                  markingsRadius <= 1
              ? markingsRadius
              : null,
      overlayImage: pathOrNull(json['overlayImage']),
      hourHandImage: pathOrNull(json['hourHandImage']),
      minuteHandImage: pathOrNull(json['minuteHandImage']),
      secondHandImage: pathOrNull(json['secondHandImage']),
      centerHubImage: pathOrNull(json['centerHubImage']),
      tickImage: pathOrNull(json['tickImage']),
      faceMask: pathOrNull(json['faceMask']),
      handRotationOffsetDegrees:
          doubleOrNull(json['handRotationOffsetDegrees']) ?? 0,
      hourHandRotationOffsetDegrees: doubleOrNull(
        json['hourHandRotationOffsetDegrees'],
      ),
      minuteHandRotationOffsetDegrees: doubleOrNull(
        json['minuteHandRotationOffsetDegrees'],
      ),
      secondHandRotationOffsetDegrees: doubleOrNull(
        json['secondHandRotationOffsetDegrees'],
      ),
    );
  }

  double get resolvedHourHandRotationOffsetDegrees =>
      hourHandRotationOffsetDegrees ?? handRotationOffsetDegrees;
  double get resolvedMinuteHandRotationOffsetDegrees =>
      minuteHandRotationOffsetDegrees ?? handRotationOffsetDegrees;
  double get resolvedSecondHandRotationOffsetDegrees =>
      secondHandRotationOffsetDegrees ?? handRotationOffsetDegrees;

  bool get hasHandImages =>
      hourHandImage != null ||
      minuteHandImage != null ||
      secondHandImage != null;

  bool get faceIsTransparent => faceMask == 'transparent';
}

/// Represents color configuration from JSON
class JsonSkinColors {
  final String primary;
  final String secondary;
  final String background;
  final String surface;
  final String onPrimary;
  final String onSecondary;
  final String onBackground;
  final String onSurface;
  final String accent;
  final String error;

  const JsonSkinColors({
    required this.primary,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.onPrimary,
    required this.onSecondary,
    required this.onBackground,
    required this.onSurface,
    required this.accent,
    required this.error,
  });

  factory JsonSkinColors.fromJson(Map<String, dynamic> json) {
    return JsonSkinColors(
      primary: json['primary'] as String,
      secondary: json['secondary'] as String,
      background: json['background'] as String,
      surface: json['surface'] as String,
      onPrimary: json['onPrimary'] as String,
      onSecondary: json['onSecondary'] as String,
      onBackground: json['onBackground'] as String,
      onSurface: json['onSurface'] as String,
      accent: json['accent'] as String,
      error: json['error'] as String,
    );
  }

  /// Creates a SkinColorPalette from JSON colors
  SkinColorPalette toSkinColorPalette({
    Color? glassColor,
    Color? glassBorderColor,
    Color? glowColor,
  }) {
    return SkinColorPalette(
      primary: hexToColor(primary),
      secondary: hexToColor(secondary),
      background: hexToColor(background),
      surface: hexToColor(surface),
      onPrimary: hexToColor(onPrimary),
      onSecondary: hexToColor(onSecondary),
      onBackground: hexToColor(onBackground),
      onSurface: hexToColor(onSurface),
      accent: hexToColor(accent),
      error: hexToColor(error),
      glassColor: glassColor,
      glassBorderColor: glassBorderColor,
      glowColor: glowColor,
    );
  }
}

/// Represents typography configuration from JSON
class JsonSkinTypography {
  final String fontFamily;
  final String? displayFontFamily;
  final int headingWeight;
  final int bodyWeight;

  const JsonSkinTypography({
    required this.fontFamily,
    this.displayFontFamily,
    required this.headingWeight,
    required this.bodyWeight,
  });

  factory JsonSkinTypography.fromJson(Map<String, dynamic> json) {
    return JsonSkinTypography(
      fontFamily: json['fontFamily'] as String,
      displayFontFamily: json['displayFontFamily'] as String?,
      headingWeight: json['headingWeight'] as int,
      bodyWeight: json['bodyWeight'] as int,
    );
  }

  /// Creates a SkinTypography from JSON configuration
  SkinTypography toSkinTypography() {
    return SkinTypography(
      fontFamily: fontFamily,
      displayFontFamily: displayFontFamily,
      headingWeight: fontWeightFromNumber(headingWeight),
      bodyWeight: fontWeightFromNumber(bodyWeight),
    );
  }
}

class JsonClockTheme {
  final JsonClockColors light;
  final JsonClockColors dark;

  const JsonClockTheme({required this.light, required this.dark});

  factory JsonClockTheme.fromJson(Map<String, dynamic> json) {
    return JsonClockTheme(
      light: JsonClockColors.fromJson(json['light'] as Map<String, dynamic>),
      dark: JsonClockColors.fromJson(json['dark'] as Map<String, dynamic>),
    );
  }
}

class JsonClockColors {
  final String analogClockFace;
  final String analogClockBorder;
  final double analogClockBorderWidth;
  final String analogHourHand;
  final String analogMinuteHand;
  final String analogSecondHand;
  final String analogClockNumbers;
  final String analogClockTicks;
  final String digitalBackground;
  final String digitalForeground;
  final String digitalBorder;
  final String solarTimeBackground;
  final String solarTimeForeground;
  final String solarTimeAccent;

  const JsonClockColors({
    required this.analogClockFace,
    required this.analogClockBorder,
    required this.analogClockBorderWidth,
    required this.analogHourHand,
    required this.analogMinuteHand,
    required this.analogSecondHand,
    required this.analogClockNumbers,
    required this.analogClockTicks,
    required this.digitalBackground,
    required this.digitalForeground,
    required this.digitalBorder,
    required this.solarTimeBackground,
    required this.solarTimeForeground,
    required this.solarTimeAccent,
  });

  factory JsonClockColors.fromJson(Map<String, dynamic> json) {
    return JsonClockColors(
      analogClockFace: json['analogClockFace'] as String,
      analogClockBorder: json['analogClockBorder'] as String,
      analogClockBorderWidth:
          (json['analogClockBorderWidth'] as num).toDouble(),
      analogHourHand: json['analogHourHand'] as String,
      analogMinuteHand: json['analogMinuteHand'] as String,
      analogSecondHand: json['analogSecondHand'] as String,
      analogClockNumbers: json['analogClockNumbers'] as String,
      analogClockTicks: json['analogClockTicks'] as String,
      digitalBackground: json['digitalBackground'] as String,
      digitalForeground: json['digitalForeground'] as String,
      digitalBorder: json['digitalBorder'] as String,
      solarTimeBackground: json['solarTimeBackground'] as String,
      solarTimeForeground: json['solarTimeForeground'] as String,
      solarTimeAccent: json['solarTimeAccent'] as String,
    );
  }

  ClockTheme toClockTheme() {
    return ClockTheme(
      analogClockFace: hexToColor(analogClockFace),
      analogClockBorder: hexToColor(analogClockBorder),
      analogClockBorderWidth: analogClockBorderWidth,
      analogHourHand: hexToColor(analogHourHand),
      analogMinuteHand: hexToColor(analogMinuteHand),
      analogSecondHand: hexToColor(analogSecondHand),
      analogClockNumbers: hexToColor(analogClockNumbers),
      analogClockTicks: hexToColor(analogClockTicks),
      digitalBackground: hexToColor(digitalBackground),
      digitalForeground: hexToColor(digitalForeground),
      digitalBorder: hexToColor(digitalBorder),
      solarTimeBackground: hexToColor(solarTimeBackground),
      solarTimeForeground: hexToColor(solarTimeForeground),
      solarTimeAccent: hexToColor(solarTimeAccent),
    );
  }
}

/// Represents a JSON skin configuration loaded from file
class JsonSkinConfig {
  final String id;
  final String name;
  final String description;
  final String author;
  final String version;
  final bool enabled;
  final String defaultClockFace;
  final List<String> availableClockFaces;
  final JsonSkinColors lightColors;
  final JsonSkinColors darkColors;
  final JsonSkinTypography typography;
  final JsonClockTheme clockTheme;
  final String? backgroundImage;
  final String? clockFaceImage;
  final Map<String, String>? atmosphere;
  final SkinEffects? effects;
  final SkinComponents? components;

  const JsonSkinConfig({
    required this.id,
    required this.name,
    required this.description,
    required this.author,
    required this.version,
    required this.enabled,
    required this.defaultClockFace,
    required this.availableClockFaces,
    required this.lightColors,
    required this.darkColors,
    required this.typography,
    required this.clockTheme,
    this.backgroundImage,
    this.clockFaceImage,
    this.atmosphere,
    this.effects,
    this.components,
  });

  factory JsonSkinConfig.fromJson(Map<String, dynamic> json) {
    Map<String, String>? atmosphere;
    // Atmosphere still map: midday may be keyed `noon` (Helio) or `day`
    // (Nature). AtmosphereMath.resolveStillPath accepts both.
    final rawAtmosphere = json['atmosphere'];
    if (rawAtmosphere is Map) {
      atmosphere = rawAtmosphere.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    }

    SkinEffects? effects;
    final rawEffects = json['effects'];
    if (rawEffects is Map<String, dynamic>) {
      effects = SkinEffects.fromJson(rawEffects);
    } else if (rawEffects is Map) {
      effects = SkinEffects.fromJson(Map<String, dynamic>.from(rawEffects));
    }

    effects?.fixedScene?.masterPath(atmosphere);

    SkinComponents? components;
    final rawComponents = json['components'];
    if (rawComponents is Map<String, dynamic>) {
      components = SkinComponents.fromJson(rawComponents);
    } else if (rawComponents is Map) {
      components = SkinComponents.fromJson(
        Map<String, dynamic>.from(rawComponents),
      );
    }

    return JsonSkinConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      author: json['author'] as String,
      version: json['version'] as String,
      enabled: json['enabled'] as bool,
      defaultClockFace: json['defaultClockFace'] as String? ?? 'quarterTicks',
      availableClockFaces:
          (json['availableClockFaces'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          ['quarterTicks', 'allHours', 'branded'],
      lightColors: JsonSkinColors.fromJson(
        json['lightColors'] as Map<String, dynamic>,
      ),
      darkColors: JsonSkinColors.fromJson(
        json['darkColors'] as Map<String, dynamic>,
      ),
      typography: JsonSkinTypography.fromJson(
        json['typography'] as Map<String, dynamic>,
      ),
      clockTheme: JsonClockTheme.fromJson(
        json['clockTheme'] as Map<String, dynamic>,
      ),
      backgroundImage: json['backgroundImage'] as String?,
      clockFaceImage: json['clockFaceImage'] as String?,
      atmosphere: atmosphere,
      effects: effects,
      components: components,
    );
  }

  /// Creates a SkinConfiguration from this JSON configuration
  SkinConfiguration toSkinConfiguration() {
    final lightGlass = effects?.glassTintLight;
    final darkGlass = effects?.glassTintDark;
    final border = hexToColor(
      clockTheme.light.analogClockBorder,
    ).withOpacity(0.45);
    final darkBorder = hexToColor(
      clockTheme.dark.analogClockBorder,
    ).withOpacity(0.45);
    return SkinConfiguration(
      skin: AppSkin.fromJson(this),
      lightColors: lightColors.toSkinColorPalette(
        glassColor: lightGlass,
        glassBorderColor: effects != null ? border : null,
      ),
      darkColors: darkColors.toSkinColorPalette(
        glassColor: darkGlass,
        glassBorderColor: effects != null ? darkBorder : null,
      ),
      typography: typography.toSkinTypography(),
      clockTheme: clockTheme,
      defaultClockFace: defaultClockFace,
      availableClockFaces: availableClockFaces,
      backgroundImage: backgroundImage,
      clockFaceImage: clockFaceImage,
      atmosphere: atmosphere,
      effects: effects,
      components: components,
    );
  }
}
