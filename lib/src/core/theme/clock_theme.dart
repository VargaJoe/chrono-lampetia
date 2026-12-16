// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'app_skin.dart';
import 'theme_service.dart';

/// Clock-specific theming. The single runtime source is [ThemeService.getClockTheme]
/// (JSON `clockTheme` when present, otherwise built-in palettes).
class ClockTheme {
  final Color analogClockFace;
  final Color analogClockBorder;
  final double analogClockBorderWidth;
  final Color analogHourHand;
  final Color analogMinuteHand;
  final Color analogSecondHand;
  final Color analogClockNumbers;
  final Color analogClockTicks;

  final Color digitalBackground;
  final Color digitalForeground;
  final Color digitalBorder;

  final Color solarTimeBackground;
  final Color solarTimeForeground;
  final Color solarTimeAccent;

  const ClockTheme({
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

  /// Convenience wrapper around the single [ThemeService] clock theme path.
  factory ClockTheme.defaultForSkin(AppSkin skin, bool isDark) {
    return ThemeService.getClockTheme(
      skin,
      isDark ? Brightness.dark : Brightness.light,
    );
  }
}
