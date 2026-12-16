// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'app_skin.dart';
import 'clock_theme.dart';
import 'json_skin_config.dart';

/// Portable built-in fallback: the approved Cobalt Porcelain direction.
class ClassicSkin {
  static const configuration = SkinConfiguration(
    skin: AppSkin.classic,
    defaultClockFace: 'allHours',
    availableClockFaces: [
      'handsOnly',
      'frameAndHands',
      'quarterTicks',
      'allTicks',
      'framedQuarterTicks',
      'framedAllTicks',
      'quarterNumbers',
      'allHours',
      'branded',
    ],
    lightColors: SkinColorPalette(
      primary: Color(0xFF2D5E89),
      secondary: Color(0xFF63839C),
      background: Color(0xFFF3F6F8),
      surface: Color(0xFFFFFEFB),
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onBackground: Color(0xFF243D58),
      onSurface: Color(0xFF243D58),
      accent: Color(0xFF2D5E89),
      error: Color(0xFFB3261E),
    ),
    darkColors: SkinColorPalette(
      primary: Color(0xFF91B7D8),
      secondary: Color(0xFFA2C6DE),
      background: Color(0xFF101C2B),
      surface: Color(0xFF192B3D),
      onPrimary: Color(0xFF101C2B),
      onSecondary: Color(0xFF101C2B),
      onBackground: Color(0xFFF0EADD),
      onSurface: Color(0xFFF0EADD),
      accent: Color(0xFF91B7D8),
      error: Color(0xFFFFB4AB),
    ),
    typography: SkinTypography(
      fontFamily: 'Figtree',
      displayFontFamily: 'Fraunces',
      headingWeight: FontWeight.w400,
      bodyWeight: FontWeight.w400,
    ),
    effects: SkinEffects(
      handStyle: 'lancet',
      solidBackground: true,
      outlinedReadouts: false,
      offsetBadge: true,
      glowMaxOpacity: 0,
      glassRadius: 13,
      widgetTransparent: WidgetTransparentEffects(
        digitalFill: Color(0xFFA2C6DE),
        captionFill: Color(0xFF91B7D8),
        dualSilhouette: true,
        handOutline: true,
        hourHandFill: Color(0xFFA2C6DE),
        minuteHandFill: Color(0xFFA2C6DE),
        secondHandFill: Color(0xFF91B7D8),
        tickFill: Color(0xFFA2C6DE),
      ),
    ),
    components: SkinComponents(markingsRadius: .91),
  );

  static const lightClock = ClockTheme(
    analogClockFace: Color(0xFFFFFEFB),
    analogClockBorder: Color(0xFF63839C),
    analogClockBorderWidth: 1.3,
    analogHourHand: Color(0xFF28557B),
    analogMinuteHand: Color(0xFF28557B),
    analogSecondHand: Color(0xFF63839C),
    analogClockNumbers: Color(0xFF2D465E),
    analogClockTicks: Color(0xFF2D465E),
    digitalBackground: Color(0xFFF3F6F8),
    digitalForeground: Color(0xFF243D58),
    digitalBorder: Color(0x0063839C),
    solarTimeBackground: Color(0xFFF3F6F8),
    solarTimeForeground: Color(0xFF243D58),
    solarTimeAccent: Color(0xFF2D5E89),
  );
  static const darkClock = ClockTheme(
    analogClockFace: Color(0xFF192B3D),
    analogClockBorder: Color(0xFF63839C),
    analogClockBorderWidth: 1.3,
    analogHourHand: Color(0xFFA2C6DE),
    analogMinuteHand: Color(0xFFA2C6DE),
    analogSecondHand: Color(0xFF63839C),
    analogClockNumbers: Color(0xFFE2E4DD),
    analogClockTicks: Color(0xFFE2E4DD),
    digitalBackground: Color(0xFF101C2B),
    digitalForeground: Color(0xFFF0EADD),
    digitalBorder: Color(0x0063839C),
    solarTimeBackground: Color(0xFF101C2B),
    solarTimeForeground: Color(0xFFF0EADD),
    solarTimeAccent: Color(0xFF91B7D8),
  );
}
