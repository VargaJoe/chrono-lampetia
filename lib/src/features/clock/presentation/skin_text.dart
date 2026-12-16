// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';

/// Skin-coloured text with a contrasting edge, without covering the atmosphere.
/// The outline is excluded from semantics so each value is read exactly once.
class SkinText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final bool outlined;
  final TextAlign textAlign;

  const SkinText(
    this.text, {
    super.key,
    required this.style,
    this.outlined = false,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    if (!outlined) return Text(text, style: style, textAlign: textAlign);
    final foreground = style.color ?? Theme.of(context).colorScheme.onSurface;
    final edge =
        foreground.computeLuminance() < .4
            ? const Color(0xFFF7F5EF)
            : const Color(0xFF0A111C);
    final alignment =
        textAlign == TextAlign.start || textAlign == TextAlign.left
            ? AlignmentDirectional.centerStart
            : Alignment.center;
    return Stack(
      alignment: alignment,
      children: [
        ExcludeSemantics(
          child: Text(
            text,
            textAlign: textAlign,
            style: style.copyWith(
              color: null,
              foreground:
                  Paint()
                    ..color = edge
                    ..style = PaintingStyle.stroke
                    ..strokeJoin = StrokeJoin.round
                    ..strokeWidth = MediaQuery.textScalerOf(
                      context,
                    ).scale((style.fontSize ?? 16) >= 32 ? 2.5 : 1.8),
            ),
          ),
        ),
        Text(
          text,
          textAlign: textAlign,
          style: style.copyWith(
            shadows: [
              Shadow(
                color: edge.withAlpha(210),
                blurRadius: 5,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
