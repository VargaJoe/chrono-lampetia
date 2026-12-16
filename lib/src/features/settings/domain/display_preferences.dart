// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';

enum ClockComponent {
  analogClock,
  digitalClock,
  solarTimeOffset,
  localTime,
  gpsLocation,
  locationSelector, // Controls dropdown visibility
  locationSettings, // Controls the location action on a visible map.
  locationMap,
}

class DisplayPreferences {
  final Map<ClockComponent, bool> componentVisibility;
  final String? selectedClockFace; // Stores the selected clock face style
  /// When true, analog second hand slides continuously.
  /// When false, it jumps once per whole second — matching digital HH:mm:ss.
  final bool smoothSecondHand;

  /// Optional opaque information panels. Atmosphere with outlined text is default.
  final bool readabilityPanels;

  /// Keep the analog clock, or digital fallback, outside the information scroll.
  final bool pinClock;

  /// Keep a visible map at the bottom of the home viewport.
  final bool pinMap;

  const DisplayPreferences({
    required this.componentVisibility,
    this.selectedClockFace,
    this.smoothSecondHand = false,
    this.readabilityPanels = false,
    this.pinClock = true,
    this.pinMap = false,
  });

  factory DisplayPreferences.defaults() {
    return DisplayPreferences(
      componentVisibility: {
        ClockComponent.analogClock: true,
        ClockComponent.digitalClock: true,
        ClockComponent.solarTimeOffset: true,
        ClockComponent.localTime: true,
        ClockComponent.gpsLocation: true,
        ClockComponent.locationSelector: true,
        ClockComponent.locationSettings: true,
        ClockComponent.locationMap: true,
      },
      smoothSecondHand: false,
    );
  }

  DisplayPreferences copyWith({
    Map<ClockComponent, bool>? componentVisibility,
    String? selectedClockFace,
    bool? smoothSecondHand,
    bool? readabilityPanels,
    bool? pinClock,
    bool? pinMap,
  }) {
    return DisplayPreferences(
      componentVisibility: componentVisibility ?? this.componentVisibility,
      selectedClockFace: selectedClockFace ?? this.selectedClockFace,
      smoothSecondHand: smoothSecondHand ?? this.smoothSecondHand,
      readabilityPanels: readabilityPanels ?? this.readabilityPanels,
      pinClock: pinClock ?? this.pinClock,
      pinMap: pinMap ?? this.pinMap,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'componentVisibility': componentVisibility.map(
        (key, value) => MapEntry(key.toString().split('.').last, value),
      ),
      'selectedClockFace': selectedClockFace,
      'smoothSecondHand': smoothSecondHand,
      'readabilityPanels': readabilityPanels,
      'pinClock': pinClock,
      'pinMap': pinMap,
    };
  }

  factory DisplayPreferences.fromJson(Map<String, dynamic> json) {
    return DisplayPreferences(
      componentVisibility: (json['componentVisibility'] as Map<String, dynamic>)
          .map(
            (key, value) => MapEntry(
              ClockComponent.values.firstWhere(
                (e) => e.toString().split('.').last == key,
              ),
              value as bool,
            ),
          ),
      selectedClockFace:
          ClockFaceStyle.parse(json['selectedClockFace'] as String?)?.name,
      smoothSecondHand: json['smoothSecondHand'] as bool? ?? false,
      readabilityPanels: json['readabilityPanels'] as bool? ?? false,
      pinClock: json['pinClock'] as bool? ?? true,
      pinMap: json['pinMap'] as bool? ?? false,
    );
  }
}
