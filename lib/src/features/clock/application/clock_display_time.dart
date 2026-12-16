// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/foundation.dart';

/// The single display time consumed by both hands and digits. Controller
/// samples correct the anchor; frame updates never create a second time source.
class ClockDisplayTime extends ValueNotifier<DateTime> {
  final DateTime Function() now;
  DateTime _sample;
  DateTime _anchor;
  late DateTime _wallAnchor;
  bool _running = false;
  bool _smooth = false;

  ClockDisplayTime(super.initial, {DateTime Function()? now})
    : now = now ?? DateTime.now,
      _sample = initial,
      _anchor = initial {
    _wallAnchor = this.now();
  }

  DateTime get _current =>
      _running ? _anchor.add(now().difference(_wallAnchor)) : _anchor;

  void synchronize(
    DateTime sample, {
    required bool running,
    required bool smooth,
  }) {
    final current = _current;
    // A small sampling delay near a second boundary must not make the shared
    // display jump backwards. A real correction, pause or resume resets it.
    if (!_running ||
        !running ||
        (sample != _sample &&
            sample.difference(current).inMicroseconds.abs() > 500000)) {
      _anchor = sample;
      _wallAnchor = now();
    }
    _sample = sample;
    _running = running;
    _smooth = smooth;
    advance();
  }

  void advance() {
    final time = _current;
    value =
        _smooth
            ? time
            : time.isUtc
            ? DateTime.utc(
              time.year,
              time.month,
              time.day,
              time.hour,
              time.minute,
              time.second,
            )
            : DateTime(
              time.year,
              time.month,
              time.day,
              time.hour,
              time.minute,
              time.second,
            );
  }
}
