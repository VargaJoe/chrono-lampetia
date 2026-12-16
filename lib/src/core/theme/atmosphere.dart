// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'fixed_scene_lighting.dart';
import 'json_skin_config.dart';

/// Named TOD still keys used by JSON `atmosphere` maps.
///
/// Midday canonical key is [noon] (Helio JSON / [AtmosphereMath.stops]).
/// Nature assets may use the synonym [day] (e.g. `atmosphere_day.png` or a
/// JSON key `"day"`). Both mean the same midday stop — see
/// [AtmosphereMath.normalizeKey] / [AtmosphereMath.resolveStillPath].
class AtmosphereKeys {
  static const dawn = 'dawn';
  static const noon = 'noon';

  /// Alias for [noon]; accepted in JSON still maps and asset naming.
  static const day = 'day';
  static const dusk = 'dusk';
  static const night = 'night';
}

class AtmosphereBlend {
  final String fromKey;
  final String toKey;
  final double t;

  const AtmosphereBlend({
    required this.fromKey,
    required this.toKey,
    required this.t,
  });
}

/// Solar-hour stops: 0 night, 6 dawn, 12 noon, 18.5 dusk, 24 night.
///
/// Midday stop key is always [AtmosphereKeys.noon] in [stops]. JSON may still
/// label that still as `day` (Nature) or `noon` (Helio); [normalizeKey] and
/// [resolveStillPath] accept both as the same midday alias.
class AtmosphereMath {
  static const List<(double hour, String key)> stops = [
    (0.0, AtmosphereKeys.night),
    (6.0, AtmosphereKeys.dawn),
    (12.0, AtmosphereKeys.noon),
    (18.5, AtmosphereKeys.dusk),
    (24.0, AtmosphereKeys.night),
  ];

  /// Map JSON/asset synonyms onto canonical stop keys. `day` == `noon`.
  static String normalizeKey(String key) {
    if (key == AtmosphereKeys.day) return AtmosphereKeys.noon;
    return key;
  }

  /// Look up a still path for a stop key, accepting `day`/`noon` interchangeably.
  static String? resolveStillPath(Map<String, String> stills, String key) {
    final canonical = normalizeKey(key);
    return stills[key] ??
        stills[canonical] ??
        (canonical == AtmosphereKeys.noon ? stills[AtmosphereKeys.day] : null);
  }

  static const Map<String, List<Color>> fallbackGradients = {
    AtmosphereKeys.dawn: [
      Color(0xFF3D2B5A),
      Color(0xFFE8A090),
      Color(0xFFF4C9A8),
    ],
    AtmosphereKeys.noon: [Color(0xFFD7E6F0), Color(0xFFA9C7DE)],
    AtmosphereKeys.dusk: [
      Color(0xFF6B4A6A),
      Color(0xFFE07A4A),
      Color(0xFFF4C14A),
    ],
    AtmosphereKeys.night: [
      Color(0xFF0B1524),
      Color(0xFF1A2435),
      Color(0xFF3D2B16),
    ],
  };

  static AtmosphereBlend blend(double solarHour) {
    var hour = solarHour % 24.0;
    if (hour < 0) hour += 24.0;
    for (var i = 0; i < stops.length - 1; i++) {
      final a = stops[i];
      final b = stops[i + 1];
      if (hour >= a.$1 && hour <= b.$1) {
        final span = b.$1 - a.$1;
        final t = span == 0 ? 0.0 : ((hour - a.$1) / span).clamp(0.0, 1.0);
        return AtmosphereBlend(fromKey: a.$2, toKey: b.$2, t: t);
      }
    }
    return const AtmosphereBlend(
      fromKey: AtmosphereKeys.night,
      toKey: AtmosphereKeys.night,
      t: 0,
    );
  }
}

/// Full-bleed TOD stills. Adjacent stops mix linearly from solar hour.
/// Large jumps catch up over 10 minutes (ease-in-out), not per-second.
class AtmosphereBackdrop extends StatefulWidget {
  final Map<String, String> stills;

  /// Static artwork for skins without a time-of-day atmosphere.
  final String? backgroundImage;
  final double? solarHour;
  final bool isDark;
  final FixedSceneEffects? fixedScene;

  const AtmosphereBackdrop({
    super.key,
    required this.stills,
    this.backgroundImage,
    required this.solarHour,
    required this.isDark,
    this.fixedScene,
  });

  @override
  State<AtmosphereBackdrop> createState() => _AtmosphereBackdropState();
}

class _AtmosphereBackdropState extends State<AtmosphereBackdrop>
    with SingleTickerProviderStateMixin {
  static const Duration _catchUp = Duration(minutes: 10);

  late final AnimationController _controller;
  late AtmosphereBlend _outgoing;
  late AtmosphereBlend _incoming;
  FixedSceneLighting? _fixedOutgoing;

  FixedSceneLighting _fixedLighting(AtmosphereBlend blend) =>
      FixedSceneLighting.blend(
        widget.fixedScene!.profile,
        blend.fromKey,
        blend.toKey,
        blend.t,
      );

  AtmosphereBlend get _target {
    if (widget.solarHour == null) {
      final key = widget.isDark ? AtmosphereKeys.night : AtmosphereKeys.noon;
      return AtmosphereBlend(fromKey: key, toKey: key, t: 0);
    }
    return AtmosphereMath.blend(widget.solarHour!);
  }

  @override
  void initState() {
    super.initState();
    _incoming = _target;
    _outgoing = _incoming;
    _controller = AnimationController(
      vsync: this,
      duration: _catchUp,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(AtmosphereBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.fixedScene != null || widget.fixedScene != null) &&
        oldWidget.fixedScene != widget.fixedScene) {
      _incoming = _target;
      _outgoing = _incoming;
      _fixedOutgoing = null;
      _controller.value = 1;
      return;
    }
    final next = _target;
    final pairChanged =
        _incoming.fromKey != next.fromKey || _incoming.toKey != next.toKey;
    final hourJump =
        oldWidget.solarHour != null &&
        widget.solarHour != null &&
        (widget.solarHour! - oldWidget.solarHour!).abs() > 0.25;
    if (pairChanged || hourJump) {
      final t = Curves.easeInOut.transform(_controller.value);
      if (widget.fixedScene != null) {
        _fixedOutgoing = FixedSceneLighting.lerp(
          _fixedOutgoing ?? _fixedLighting(_outgoing),
          _fixedLighting(_incoming),
          t,
        );
      }
      _outgoing = AtmosphereBlend(
        fromKey: _outgoing.fromKey,
        toKey: _incoming.toKey,
        t: lerpDouble(_outgoing.t, _incoming.t, t) ?? _incoming.t,
      );
      // Visual at interrupt: mix outgoing/incoming. Capture incoming as outgoing
      // if catch-up already finished.
      if (_controller.value >= 1) {
        _outgoing = _incoming;
      }
      _incoming = next;
      _controller.forward(from: 0);
    } else {
      _incoming = next;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _stillOrGradient(String key) {
    // Midday: accept both `noon` (Helio) and `day` (Nature) via AtmosphereMath.
    final path =
        widget.stills.isEmpty
            ? widget.backgroundImage
            : AtmosphereMath.resolveStillPath(widget.stills, key);
    final colors =
        AtmosphereMath.fallbackGradients[AtmosphereMath.normalizeKey(key)] ??
        AtmosphereMath.fallbackGradients[AtmosphereKeys.noon]!;
    final gradient = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
      ),
    );
    if (path == null || path.isEmpty || SkinAssets.isMissingImported(path)) {
      return SizedBox.expand(child: gradient);
    }
    return Image(
      image: SkinAssets.imageProvider(path),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => gradient,
    );
  }

  Widget _pair(AtmosphereBlend blend) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _stillOrGradient(blend.fromKey),
        Opacity(
          opacity: blend.t.clamp(0.0, 1.0),
          child: _stillOrGradient(blend.toKey),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        final fixed = widget.fixedScene;
        if (fixed != null) {
          return FixedSceneBackdrop(
            path: fixed.masterPath(widget.stills),
            effects: fixed,
            lighting: FixedSceneLighting.lerp(
              _fixedOutgoing ?? _fixedLighting(_outgoing),
              _fixedLighting(_incoming),
              t,
            ),
            fallback: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: AtmosphereMath.fallbackGradients[_incoming.fromKey]!,
                ),
              ),
            ),
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            _pair(_incoming),
            if (t < 1) Opacity(opacity: 1 - t, child: _pair(_outgoing)),
          ],
        );
      },
    );
  }
}
