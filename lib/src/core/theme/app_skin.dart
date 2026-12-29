// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';

import 'json_skin_config.dart';

/// Class representing the UI skins in the app
class AppSkin {
  final String id;
  final String name;
  final String description;
  final bool isBuiltIn;
  final bool isCustom;

  // Static instances for built-in skins
  static const classic = AppSkin._builtin(
    id: 'classic',
    name: 'Classic',
    description: 'Porcelain dial, blued lancet hands and fine cobalt detailing.',
  );

  static const minimal = AppSkin._builtin(
    id: 'minimal',
    name: 'Minimal',
    description: 'Fine lines, an open dial and turquoise seconds.',
  );

  static const helio = AppSkin._builtin(
    id: 'helio',
    name: 'Helio',
    description:
        'A golden solar crown dedicated to Helios, with luminous skies and sculpted hands.',
  );

  // Custom skin instances - these will be loaded from JSON
  static final woodenWorkshop = AppSkin._custom(
    id: 'wooden_workshop',
    name: 'Wooden Workshop',
    description: 'Warm wooden textures with crafted details',
  );

  static final cyberpunk = AppSkin._custom(
    id: 'cyberpunk',
    name: 'Cyberpunk',
    description:
        'Slim modular cyberware and striped neon type above a cyan/magenta city.',
  );

  static final natureRetreat = AppSkin._custom(
    id: 'nature_retreat',
    name: 'Nature Retreat',
    description:
        'Storybook forest light, an ivy wreath, and pale wooden leaf hands.',
  );

  static final metropolis = AppSkin._custom(
    id: 'metropolis',
    name: 'Metropolis',
    description: 'An Art Deco city clock with graphite and champagne metal.',
  );

  static final starryObservatory = AppSkin._custom(
    id: 'starry_observatory',
    name: 'Starry Observatory',
    description: 'Space-themed design with celestial elements',
  );

  // Constructor for custom (JSON-loaded) skins
  const AppSkin._custom({
    required this.id,
    required this.name,
    required this.description,
  }) : isBuiltIn = false,
       isCustom = true;

  // Constructor for built-in skins
  const AppSkin._builtin({
    required this.id,
    required this.name,
    required this.description,
  }) : isBuiltIn = true,
       isCustom = false;

  // Factory to create a skin from JSON configuration
  factory AppSkin.fromJson(JsonSkinConfig config) {
    // For already defined skins, return the static instance
    switch (config.id) {
      case 'helio':
        return helio;
      case 'wooden_workshop':
        return woodenWorkshop;
      case 'cyberpunk':
        return cyberpunk;
      case 'metropolis':
        return metropolis;
      case 'nature_retreat':
        return natureRetreat;
      case 'starry_observatory':
        return starryObservatory;
      default:
        return AppSkin._custom(
          id: config.id,
          name: config.name,
          description: config.description,
        );
    }
  }

  // Returns icon data based on the skin ID
  IconData get icon {
    switch (id) {
      case 'classic':
        return Icons.watch;
      case 'minimal':
        return Icons.minimize;
      case 'helio':
        return Icons.wb_twilight_outlined;
      case 'wooden_workshop':
        return Icons.carpenter;
      case 'cyberpunk':
        return Icons.computer;
      case 'metropolis':
        return Icons.location_city;
      case 'nature_retreat':
        return Icons.nature;
      case 'starry_observatory':
        return Icons.star;
      default:
        return Icons.palette;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSkin && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

/// Color palette for a specific skin
class SkinColorPalette {
  final Color primary;
  final Color secondary;
  final Color background;
  final Color surface;
  final Color onPrimary;
  final Color onSecondary;
  final Color onBackground;
  final Color onSurface;
  final Color accent;
  final Color error;

  // New WOW properties
  final Map<String, List<Color>>? timeOfDayGradients;
  final Color? glassColor;
  final Color? glassBorderColor;
  final Color? glowColor;

  const SkinColorPalette({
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
    this.timeOfDayGradients,
    this.glassColor,
    this.glassBorderColor,
    this.glowColor,
  });
}

/// Typography configuration for a skin
class SkinTypography {
  final String fontFamily;
  final String? displayFontFamily;
  final FontWeight headingWeight;
  final FontWeight bodyWeight;

  const SkinTypography({
    required this.fontFamily,
    this.displayFontFamily,
    required this.headingWeight,
    required this.bodyWeight,
  });
}

/// Complete skin configuration
class SkinConfiguration {
  final AppSkin skin;
  final SkinColorPalette lightColors;
  final SkinColorPalette darkColors;
  final SkinTypography typography;
  final JsonClockTheme? clockTheme;
  final String defaultClockFace;
  final List<String> availableClockFaces;
  final String? backgroundImage;
  final String? clockFaceImage;
  final Map<String, String>? atmosphere;
  final SkinEffects? effects;
  final SkinComponents? components;

  const SkinConfiguration({
    required this.skin,
    required this.lightColors,
    required this.darkColors,
    required this.typography,
    this.clockTheme,
    this.defaultClockFace = 'quarterTicks',
    this.availableClockFaces = const ['quarterTicks'],
    this.backgroundImage,
    this.clockFaceImage,
    this.atmosphere,
    this.effects,
    this.components,
  });

  /// Get color palette for the specified brightness
  SkinColorPalette getColors(Brightness brightness) {
    return brightness == Brightness.light ? lightColors : darkColors;
  }
}
