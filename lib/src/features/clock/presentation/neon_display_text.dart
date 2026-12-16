// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';

import '../../../core/theme/clock_theme.dart';

/// Palette-only display treatment, shared by app text and launcher paragraphs.
/// The shader changes ink, never font metrics or the accessible clock string.
class NeonDisplayInk {
  final ClockTheme theme;

  const NeonDisplayInk(this.theme);

  Shader shader(Rect bounds) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      theme.digitalForeground,
      theme.solarTimeForeground,
      theme.digitalForeground,
      theme.solarTimeAccent,
    ],
    stops: const [0, .38, .72, 1],
  ).createShader(bounds);

  List<Shadow> shadows(double fontSize) => [
    Shadow(
      color: theme.digitalForeground.withAlpha(125),
      blurRadius: fontSize * .085,
    ),
    Shadow(
      color: theme.solarTimeAccent.withAlpha(100),
      offset: Offset(fontSize * .018, fontSize * .008),
      blurRadius: fontSize * .035,
    ),
  ];
}

/// A real Text with the same style/measurement/scaler used by the parent layout.
/// Opaque information panels keep their already contrast-checked solid ink.
class NeonDisplayText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final ClockTheme clockTheme;
  final bool scenic;
  final TextAlign textAlign;

  const NeonDisplayText(
    this.text, {
    super.key,
    required this.style,
    required this.clockTheme,
    required this.scenic,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    if (!scenic) return Text(text, style: style, textAlign: textAlign);
    final ink = NeonDisplayInk(clockTheme);
    // RenderShaderMask anchors the gradient to the actual paragraph box even
    // when its parent paints at a nonzero screen offset. It does not relayout.
    return ShaderMask(
      shaderCallback: ink.shader,
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        textAlign: textAlign,
        style: style.copyWith(
          color: Colors.white,
          shadows: ink.shadows(style.fontSize ?? 14),
        ),
      ),
    );
  }
}
