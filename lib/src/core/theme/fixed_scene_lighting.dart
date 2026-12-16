// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'json_skin_config.dart';
import 'skin_assets.dart';

/// Pointwise lighting only: no source pixels or architectural/woodland edges move.
class FixedSceneLighting {
  final List<double> matrix;
  final double lightIntensity;
  const FixedSceneLighting(this.matrix, this.lightIntensity);

  static FixedSceneLighting _tone(
    double r,
    double g,
    double b,
    double redLift,
    double greenLift,
    double blueLift,
    double lights,
  ) => FixedSceneLighting([
    r,
    0,
    0,
    0,
    redLift,
    0,
    g,
    0,
    0,
    greenLift,
    0,
    0,
    b,
    0,
    blueLift,
    0,
    0,
    0,
    1,
    0,
  ], lights);

  static FixedSceneLighting stop(String profile, String key) {
    if (key == 'noon' || key == 'day') return _tone(1, 1, 1, 0, 0, 0, 0);
    if (profile == 'woodland') {
      return switch (key) {
        'dawn' => _tone(.78, .82, .88, 22, 20, 20, .12),
        'dusk' => _tone(.73, .59, .48, 14, 8, 8, .60),
        _ => _tone(.16, .29, .31, 2, 5, 9, .85),
      };
    }
    return switch (key) {
      'dawn' => _tone(.80, .81, .87, 21, 16, 21, 0),
      'dusk' => _tone(.88, .64, .51, 13, 7, 8, .95 / 3),
      _ => _tone(.20, .26, .38, 0, 1, 7, .95),
    };
  }

  static FixedSceneLighting lerp(
    FixedSceneLighting a,
    FixedSceneLighting b,
    double t,
  ) => FixedSceneLighting(
    List.generate(20, (i) => ui.lerpDouble(a.matrix[i], b.matrix[i], t)!),
    ui.lerpDouble(a.lightIntensity, b.lightIntensity, t)!,
  );

  static FixedSceneLighting blend(
    String profile,
    String from,
    String to,
    double t,
  ) {
    final tone = lerp(stop(profile, from), stop(profile, to), t);
    if (profile != 'city') return tone;
    const hours = {
      'night': 0.0,
      'dawn': 6.0,
      'noon': 12.0,
      'day': 12.0,
      'dusk': 18.5,
    };
    final start = hours[from] ?? 0.0;
    final end = to == 'night' && start > 0 ? 24.0 : hours[to] ?? start;
    final hour = (start + (end - start) * t) % 24;
    // Lamp switching is independent of the slowly changing ambient colour.
    final power =
        hour < 5
            ? .95
            : hour < 6
            ? .95 * (6 - hour)
            : hour < 18
            ? 0.0
            : hour < 19.5
            ? .95 * (hour - 18) / 1.5
            : .95;
    return FixedSceneLighting(tone.matrix, power);
  }
}

/// The very same center-cover source crop maps the bitmap and every light.
class FixedSceneGeometry {
  final Size sourceSize;
  final Rect source;
  final Rect destination;
  FixedSceneGeometry(this.sourceSize, Size targetSize)
    : source = Alignment.center.inscribe(
        applyBoxFit(BoxFit.cover, sourceSize, targetSize).source,
        Offset.zero & sourceSize,
      ),
      destination = Alignment.center.inscribe(
        applyBoxFit(BoxFit.cover, sourceSize, targetSize).destination,
        Offset.zero & targetSize,
      );

  Rect lightRect(FixedSceneLight light) {
    final sx = destination.width / source.width;
    final sy = destination.height / source.height;
    return Rect.fromLTWH(
      destination.left + (light.x * sourceSize.width - source.left) * sx,
      destination.top + (light.y * sourceSize.height - source.top) * sy,
      light.width * sourceSize.width * sx,
      light.height * sourceSize.height * sy,
    );
  }
}

/// Shared by the app's CustomPaint and the widget's offscreen Canvas.
class FixedScenePainter extends CustomPainter {
  final ui.Image image;
  final FixedSceneEffects effects;
  final FixedSceneLighting lighting;
  const FixedScenePainter({
    required this.image,
    required this.effects,
    required this.lighting,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = FixedSceneGeometry(
      Size(image.width.toDouble(), image.height.toDouble()),
      size,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawImageRect(
      image,
      geometry.source,
      geometry.destination,
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.matrix(lighting.matrix),
    );
    for (final light in effects.lights) {
      if (lighting.lightIntensity <= 0) break;
      final rect = geometry.lightRect(light);
      if (effects.profile == 'city') {
        // The daylight master has unlit, cool sky-reflecting glass. Illuminate
        // those source panes at dusk/night, preserving neutral stone/mullions.
        // At noon lightIntensity is zero: the sunny, unlit source stays intact.
        const gain = 5.5;
        const threshold = 12.0;
        final strength = gain * lighting.lightIntensity * .9;
        canvas.save();
        canvas.clipRect(rect);
        canvas.drawImageRect(
          image,
          geometry.source,
          geometry.destination,
          Paint()
            ..filterQuality = FilterQuality.low
            ..blendMode = BlendMode.srcOver
            ..colorFilter = ColorFilter.matrix([
              0,
              0,
              0,
              0,
              light.color.r * 255,
              0,
              0,
              0,
              0,
              light.color.g * 255,
              0,
              0,
              0,
              0,
              light.color.b * 255,
              -strength,
              -strength,
              2 * strength,
              0,
              -threshold * strength,
            ]),
        );
        canvas.restore();
        continue;
      }
      final blur = math.min(rect.shortestSide * .6, size.shortestSide * .015);
      // Small source-anchored emissions, never a viewport wash or opaque halo.
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.screen
          ..color = light.color.withValues(alpha: lighting.lightIntensity * .18)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.screen
          ..color = light.color.withValues(
            alpha: lighting.lightIntensity * .75,
          ),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FixedScenePainter oldDelegate) =>
      image != oldDelegate.image ||
      effects != oldDelegate.effects ||
      lighting != oldDelegate.lighting;
}

/// Resolves through the same bundled/imported image cache as ordinary scenery.
class FixedSceneBackdrop extends StatefulWidget {
  final String path;
  final FixedSceneEffects effects;
  final FixedSceneLighting lighting;
  final Widget fallback;
  const FixedSceneBackdrop({
    super.key,
    required this.path,
    required this.effects,
    required this.lighting,
    required this.fallback,
  });
  @override
  State<FixedSceneBackdrop> createState() => _FixedSceneBackdropState();
}

class _FixedSceneBackdropState extends State<FixedSceneBackdrop> {
  ImageStream? _stream;
  ImageInfo? _image;
  late final ImageStreamListener _listener;
  @override
  void initState() {
    super.initState();
    _listener = ImageStreamListener(
      (image, synchronous) {
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() {
          _image?.dispose();
          _image = image;
        });
      },
      onError: (Object error, StackTrace? stack) {
        if (mounted) {
          setState(() {
            _image?.dispose();
            _image = null;
          });
        }
      },
    );
  }

  void _resolve() {
    final next = SkinAssets.imageProvider(
      widget.path,
    ).resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _image?.dispose();
    _image = null;
    _stream = next..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(FixedSceneBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) _resolve();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _image == null
          ? widget.fallback
          : CustomPaint(
            painter: FixedScenePainter(
              image: _image!.image,
              effects: widget.effects,
              lighting: widget.lighting,
            ),
            size: Size.infinite,
          );
}
