// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solar_time/src/core/theme/app_skin.dart';

import 'clock_readability.dart';

/// Shared typography and layout for the three solid Minimal faces.
class MinimalReadouts {
  final String style;
  final SkinColorPalette colors;
  final Color rule;
  final bool panels;

  const MinimalReadouts(this.style, this.colors, this.rule, this.panels);

  Color _text(Color color) =>
      panels ? ClockReadability.readable(color, colors.surface) : color;

  Color get ink => _text(colors.onBackground);

  TextStyle _type(
    double size, {
    String family = 'Figtree',
    Color? color,
    double spacing = 0,
    FontWeight weight = FontWeight.w500,
    double height = 1.2,
  }) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: family == 'Roboto' ? const ['Figtree'] : null,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color ?? ink,
    letterSpacing: spacing,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  Widget digital(DateTime? time, {required bool compact}) {
    final value =
        time == null ? '——:——:——' : DateFormat('HH:mm:ss').format(time);
    final line = style == 'line';
    final mono = style == 'disc';
    final size = compact ? 56.0 : 72.0;
    final digits = switch (style) {
      'line' => _type(
        size,
        family: 'Roboto',
        weight: FontWeight.w300,
        spacing: -2.9,
        height: 1,
      ),
      'disc' => _type(
        size * 52 / 72,
        family: 'IBMPlexMono',
        weight: FontWeight.w400,
        spacing: -2.6,
        height: 1,
      ),
      _ => _type(size * 66 / 72, spacing: -2.2, height: 1),
    };
    final display =
        mono
            ? Text(value, style: digits)
            : Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value.substring(0, 5), style: digits),
                const SizedBox(width: 14),
                Text(
                  value.substring(6),
                  style: digits.copyWith(
                    fontSize: line ? 27 : 26,
                    fontWeight: line ? FontWeight.w300 : FontWeight.w400,
                    color: _text(colors.accent),
                    letterSpacing: line ? -.5 : 0,
                  ),
                ),
              ],
            );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'SOLAR TIME',
          textAlign: TextAlign.center,
          style: _type(11.2, spacing: 2.45, color: _text(colors.primary)),
        ),
        SizedBox(height: compact ? 4 : 8),
        Semantics(
          label:
              time == null
                  ? 'Solar time: waiting for location'
                  : 'Solar time $value',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: size),
              child: Center(child: display),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, String value) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        textAlign: TextAlign.center,
        style: _type(11.3, color: _text(colors.secondary), spacing: 1.45),
      ),
      const SizedBox(height: 8),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          textDirection: TextDirection.ltr,
          style: _type(
            19,
            family: style == 'disc' ? 'IBMPlexMono' : 'Figtree',
            spacing: -.2,
          ),
        ),
      ),
    ],
  );

  Widget metadata({
    required DateTime? localTime,
    required String? offset,
    required String? coords,
    required String? error,
    required bool fixedTime,
  }) {
    final metrics = [
      if (localTime != null)
        _metric('LOCAL TIME', DateFormat('HH:mm:ss').format(localTime)),
      if (offset != null) _metric('OFFSET', offset),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        if (metrics.length == 1) metrics.single,
        if (metrics.length == 2)
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth <
                  MediaQuery.textScalerOf(context).scale(232)) {
                return Column(spacing: 16, children: metrics);
              }
              return Row(
                children: [
                  Expanded(child: metrics.first),
                  SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(41),
                    child: VerticalDivider(width: 1, thickness: 1, color: rule),
                  ),
                  Expanded(child: metrics.last),
                ],
              );
            },
          ),
        if (fixedTime)
          Text(
            'FIXED TIME',
            textAlign: TextAlign.center,
            style: _type(14, color: _text(colors.primary), spacing: 1),
          ),
        if (coords != null)
          Text(coords, textAlign: TextAlign.center, style: _coordinateStyle),
        if (error != null)
          Text(
            error,
            textAlign: TextAlign.center,
            style: _type(16, color: _text(colors.error)),
          ),
      ],
    );
  }

  TextStyle get _coordinateStyle => _type(
    13.5,
    color: _text(colors.secondary),
    weight: FontWeight.w400,
    spacing: .3,
  );

  // The pinned selector limits the name to one line. Reserve the coordinates
  // as well, including a possible wrap at large text scales.
  double selectorHeight(BuildContext context, String? coords) {
    final scaler = MediaQuery.textScalerOf(context);
    return math.max(
      66,
      25 +
          scaler.scale(18) * 1.2 +
          (coords == null ? 0 : 2 + scaler.scale(13.5) * 2.4),
    );
  }

  Widget selector(String name, String? coords, {required bool pinned}) =>
      Container(
        constraints: BoxConstraints(minHeight: pinned ? 66 : 90),
        padding: EdgeInsets.symmetric(vertical: pinned ? 12 : 21),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: rule, width: .85)),
        ),
        child: Row(
          children: [
            Icon(Icons.location_on_outlined, size: 22, color: colors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    name,
                    maxLines: pinned ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: _type(18, spacing: -.35),
                  ),
                  if (coords != null)
                    Text(
                      coords,
                      maxLines: pinned ? 2 : null,
                      overflow: pinned ? TextOverflow.ellipsis : null,
                      style: _coordinateStyle,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.expand_more, size: 24, color: ink),
          ],
        ),
      );
}
