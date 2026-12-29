// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;

/// Instantaneous diurnal circle. Angles are in radians, relative to transit.
/// The guide uses the current declination; the live point is recomputed at
/// each clock update, including on days with only one horizon crossing.
class SolarArc {
  SolarArc({
    required double latitude,
    required double declination,
    required this.hourAngle,
  }) : _center = math.sin(latitude) * math.sin(declination),
       _amplitude = math.cos(latitude) * math.cos(declination);

  static final horizonSine = math.sin(-0.833 * math.pi / 180);
  final double _center;
  final double _amplitude;
  final double hourAngle;

  double altitudeSine(double angle) => _center + _amplitude * math.cos(angle);

  bool get visible => altitudeSine(hourAngle) >= horizonSine;

  /// Half-width of the daylight arc, zero during polar night.
  double get limit {
    if (_center + _amplitude <= horizonSine) return 0;
    if (_center - _amplitude >= horizonSine) return math.pi;
    return math.acos(((horizonSine - _center) / _amplitude).clamp(-1, 1));
  }
}
