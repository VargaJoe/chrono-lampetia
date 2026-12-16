// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:solar_time/src/core/brand/app_brand.dart';

enum ClockFaceStyle {
  handsOnly('Hands Only', 'Hands without a frame or markings'),
  frameAndHands('Frame and Hands', 'A frame and hands without markings'),
  quarterTicks(
    'Quarter Ticks',
    'Four quarter marks and hands, without a frame',
  ),
  allTicks('All Ticks', 'Sixty graduated marks and hands, without a frame'),
  framedQuarterTicks(
    'Framed Quarter Ticks',
    'A frame, four quarter marks, and hands',
  ),
  framedAllTicks(
    'Framed All Ticks',
    'A frame, sixty graduated marks, and hands',
  ),
  quarterNumbers(
    'Quarter Numbers',
    'A frame, four numbers, four quarter marks, and hands',
  ),
  allHours('All Hours', 'A frame, twelve numbers, sixty marks, and hands'),
  branded(
    'Branded',
    'A full numbered dial, hands, and the ${AppBrand.name} name',
  );

  /// Human-readable text; [name] remains the canonical enum persistence ID.
  final String label;
  final String description;

  const ClockFaceStyle(this.label, this.description);

  static String _key(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');

  static ClockFaceStyle? parse(String? value) {
    if (value == null) return null;
    final key = _key(value.trim());
    // Previously persisted decorative-only choices become functioning clocks.
    final legacy = switch (key) {
      'empty' => handsOnly,
      'frameonly' => frameAndHands,
      'quarterhours' => quarterNumbers,
      _ => null,
    };
    if (legacy != null) return legacy;
    for (final style in values) {
      if (_key(style.name) == key || _key(style.label) == key) return style;
    }
    return null;
  }

  /// Resolve legacy names and unsupported choices against the active skin.
  static ClockFaceStyle resolve(
    String? requested, {
    required Iterable<String> supported,
    required String defaultFace,
  }) {
    final available = <ClockFaceStyle>{
      for (final id in supported)
        if (parse(id) case final style?) style,
    };
    final parsed = parse(requested);
    if (available.contains(parsed)) return parsed!;
    final fallback = parse(defaultFace);
    if (available.contains(fallback)) return fallback!;
    return available.isEmpty ? framedQuarterTicks : available.first;
  }

  /// Shared mark policy for procedural, instrument and image-backed clocks.
  bool get showsFrame => switch (this) {
    handsOnly || quarterTicks || allTicks => false,
    _ => true,
  };

  int get tickCount => switch (this) {
    quarterTicks || framedQuarterTicks || quarterNumbers => 4,
    allTicks || framedAllTicks || allHours || branded => 60,
    _ => 0,
  };

  int get numberCount => switch (this) {
    quarterNumbers => 4,
    allHours || branded => 12,
    _ => 0,
  };

  @override
  String toString() => label;
}
