// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';

/// Palette for scenic contours or optional opaque information panels.
/// Panel mode retains accent hues when they meet the body-text contrast target.
class ClockReadability {
  final Color surface;
  final Color foreground;
  final Color accent;
  final Color error;
  final Color panelSurface;

  ClockReadability(
    ColorScheme scheme, {
    bool panels = true,
    Color? atmosphereForeground,
    Color? atmosphereAccent,
  }) : panelSurface = scheme.surface.withAlpha(255),
       surface = panels ? scheme.surface.withAlpha(255) : Colors.transparent,
       foreground =
           panels
               ? readable(scheme.onSurface, scheme.surface.withAlpha(255))
               : (atmosphereForeground ?? scheme.onSurface).withAlpha(255),
       accent =
           panels
               ? readable(scheme.primary, scheme.surface.withAlpha(255))
               : (atmosphereAccent ?? scheme.primary).withAlpha(255),
       error =
           panels
               ? readable(scheme.error, scheme.surface.withAlpha(255))
               : scheme.error.withAlpha(255);

  static double contrast(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    return (first > second ? first + .05 : second + .05) /
        (first > second ? second + .05 : first + .05);
  }

  static Color readable(Color preferred, Color background) {
    final opaque = preferred.withAlpha(255);
    if (contrast(opaque, background) >= 4.5) return opaque;
    return contrast(Colors.white, background) >
            contrast(Colors.black, background)
        ? Colors.white
        : Colors.black;
  }

  /// Solid text follows the sky when no opaque panel separates it from scenery.
  static Brightness sceneBrightness(double? solarHour, Brightness fallback) {
    if (solarHour == null || !solarHour.isFinite) return fallback;
    final hour = solarHour % 24;
    return hour >= 6 && hour < 18.5 ? Brightness.light : Brightness.dark;
  }

  /// A soft local lift preserves filled glyphs without drawing a stroke contour.
  static List<Shadow> softTextShadows(Color foreground) => [
    Shadow(
      color:
          foreground.computeLuminance() < .4
              ? Colors.white.withAlpha(110)
              : Colors.black.withAlpha(170),
      blurRadius: 6,
      offset: const Offset(0, 1),
    ),
  ];
}
