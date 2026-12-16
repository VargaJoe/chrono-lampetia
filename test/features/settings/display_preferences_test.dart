// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

void main() {
  test('defaults use atmosphere, ticking, and the skin default face', () {
    final prefs = DisplayPreferences.defaults();
    expect(prefs.smoothSecondHand, isFalse);
    expect(prefs.readabilityPanels, isFalse);
    expect(prefs.selectedClockFace, isNull);
    expect(prefs.pinClock, isTrue);
    expect(prefs.pinMap, isFalse);
  });

  test('round-trip json preserves smoothSecondHand', () {
    final prefs = DisplayPreferences.defaults().copyWith(
      smoothSecondHand: true,
      readabilityPanels: true,
      selectedClockFace: 'handsOnly',
      pinClock: false,
      pinMap: true,
    );
    final restored = DisplayPreferences.fromJson(prefs.toJson());
    expect(restored.smoothSecondHand, isTrue);
    expect(restored.readabilityPanels, isTrue);
    expect(restored.selectedClockFace, 'handsOnly');
    expect(restored.pinClock, isFalse);
    expect(restored.pinMap, isTrue);
    expect(restored.copyWith().toJson(), restored.toJson());
  });

  test('missing mode fields use the new defaults', () {
    final json = DisplayPreferences.defaults().toJson();
    json.remove('smoothSecondHand');
    json.remove('readabilityPanels');
    json.remove('pinClock');
    json.remove('pinMap');
    expect(DisplayPreferences.fromJson(json).smoothSecondHand, isFalse);
    expect(DisplayPreferences.fromJson(json).readabilityPanels, isFalse);
    expect(DisplayPreferences.fromJson(json).pinClock, isTrue);
    expect(DisplayPreferences.fromJson(json).pinMap, isFalse);
  });

  test('legacy human labels migrate to canonical face IDs', () {
    final json = DisplayPreferences.defaults().toJson();
    for (final legacy in ['Quarter Ticks', 'quarter ticks', 'quarter_ticks']) {
      expect(
        DisplayPreferences.fromJson({
          ...json,
          'selectedClockFace': legacy,
        }).selectedClockFace,
        'quarterTicks',
      );
    }
    expect(
      DisplayPreferences.fromJson({
        ...json,
        'selectedClockFace': 'unknown',
      }).selectedClockFace,
      isNull,
    );
  });
}
