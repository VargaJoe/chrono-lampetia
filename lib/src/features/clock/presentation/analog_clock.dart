// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math';
import 'dart:ui' as ui;
import 'classic_clock_art.dart';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';

part 'minimal_dial.dart';

Future<ui.Image?> loadImage(String path) async {
  if (path.isEmpty) return null;
  try {
    final data = await SkinAssets.load(path);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  } catch (_) {
    // Missing/invalid asset: analog clock falls back to painted face.
    return null;
  }
}

class AnalogClock extends StatefulWidget {
  final DateTime time;
  final double size;
  final ClockTheme? clockTheme;
  final String clockFace;
  final CustomPainter? backgroundPainter;
  final String? clockFaceImage;
  final String? minimalStyle;
  final SolarArc? solarArc;
  final String handStyle;
  final String numeralStyle;
  final double? glowMaxOpacity;
  final String? displayFontFamily;
  final SkinComponents? components;
  final bool bezelReplacesBorder;

  /// Opt-in continuous motion; the default advances all hands by whole seconds.
  final bool smoothSeconds;

  /// False freezes both hands and the shared digital clock at [time].
  final bool running;

  /// Optional shared sync: updated each paint tick so digital can match analog.
  final ValueNotifier<DateTime>? syncedTime;

  const AnalogClock({
    Key? key,
    required this.time,
    this.size = 300.0,
    this.clockTheme,
    this.clockFace = 'framedQuarterTicks',
    this.backgroundPainter,
    this.clockFaceImage,
    this.minimalStyle,
    this.solarArc,
    this.handStyle = 'standard',
    this.numeralStyle = 'arabic',
    this.glowMaxOpacity,
    this.displayFontFamily,
    this.components,
    this.bezelReplacesBorder = false,
    this.smoothSeconds = false,
    this.running = true,
    this.syncedTime,
  }) : super(key: key);

  @override
  State<AnalogClock> createState() => _AnalogClockState();
}

class _AnalogClockState extends State<AnalogClock>
    with SingleTickerProviderStateMixin {
  ui.Image? _clockFaceImage;
  ui.Image? _bezelImage;
  ui.Image? _hourHandImage;
  ui.Image? _minuteHandImage;
  ui.Image? _secondHandImage;
  ui.Image? _centerHubImage;
  ui.Image? _tickImage;
  ui.Image? _overlayImage;
  int _faceLoadGeneration = 0;
  int _componentLoadGeneration = 0;
  late final Ticker _ticker;
  late DateTime _anchorSolar;
  late DateTime _anchorWall;
  late DateTime _paintTime;

  DateTime _quantize(DateTime t) {
    if (widget.smoothSeconds) return t;
    return t.isUtc
        ? DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second)
        : DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  void _publishSynced(DateTime t) {
    final n = widget.syncedTime;
    if (n != null && n.value != t) {
      n.value = t;
    }
  }

  @override
  void initState() {
    super.initState();
    _anchorSolar = widget.time;
    _anchorWall = DateTime.now();
    _paintTime = _quantize(widget.time);
    _publishSynced(_paintTime);
    _ticker = createTicker((_) {
      if (!mounted) return;
      final continuous = _anchorSolar.add(
        DateTime.now().difference(_anchorWall),
      );
      final next = widget.smoothSeconds ? continuous : _quantize(continuous);
      if (next == _paintTime) return;
      setState(() => _paintTime = next);
      _publishSynced(next);
    });
    if (widget.running) _ticker.start();
    _tryLoadClockFaceImage(widget.clockFaceImage);
    _tryLoadComponentImages(widget.components);
  }

  @override
  void didUpdateWidget(AnalogClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clockFaceImage != widget.clockFaceImage) {
      _tryLoadClockFaceImage(widget.clockFaceImage);
    }
    if (oldWidget.components != widget.components) {
      _tryLoadComponentImages(widget.components);
    }
    if (!widget.running || !oldWidget.running) {
      _ticker.stop();
      _anchorSolar = widget.time;
      _anchorWall = DateTime.now();
      _paintTime = _quantize(widget.time);
      _publishSynced(_paintTime);
      if (widget.running) _ticker.start();
      return;
    }
    if (oldWidget.smoothSeconds != widget.smoothSeconds) {
      _paintTime = _quantize(
        _anchorSolar.add(DateTime.now().difference(_anchorWall)),
      );
      _publishSynced(_paintTime);
    }
    // Discrete: re-anchor on every parent second update so analog matches digital.
    // Smooth: re-anchor on large jumps or >500ms drift vs parent solar time.
    final continuous = _anchorSolar.add(DateTime.now().difference(_anchorWall));
    final driftMs = widget.time.difference(continuous).inMilliseconds.abs();
    final jump = widget.time.difference(_anchorSolar).inMinutes.abs() >= 1;
    if (!widget.smoothSeconds || jump || driftMs > 500) {
      _anchorSolar = widget.time;
      _anchorWall = DateTime.now();
      _paintTime = _quantize(widget.time);
      _publishSynced(_paintTime);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _faceLoadGeneration++;
    _componentLoadGeneration++;
    _clockFaceImage?.dispose();
    _disposeImages(_componentImages);
    super.dispose();
  }

  Future<void> _tryLoadClockFaceImage(String? path) async {
    final generation = ++_faceLoadGeneration;
    final previous = _clockFaceImage;
    if (previous != null) {
      setState(() => _clockFaceImage = null);
      previous.dispose();
    }
    if (path == null || path.isEmpty) return;
    final image = await loadImage(path);
    if (!mounted || generation != _faceLoadGeneration) {
      image?.dispose();
      return;
    }
    setState(() {
      _clockFaceImage = image;
    });
  }

  List<ui.Image?> get _componentImages => [
    _bezelImage,
    _hourHandImage,
    _minuteHandImage,
    _secondHandImage,
    _centerHubImage,
    _tickImage,
    _overlayImage,
  ];

  static void _disposeImages(Iterable<ui.Image?> images) {
    for (final image in images) {
      image?.dispose();
    }
  }

  Future<void> _tryLoadComponentImages(SkinComponents? components) async {
    final generation = ++_componentLoadGeneration;
    final previous = _componentImages;
    if (previous.any((image) => image != null)) {
      setState(() {
        _bezelImage = null;
        _hourHandImage = null;
        _minuteHandImage = null;
        _secondHandImage = null;
        _centerHubImage = null;
        _tickImage = null;
        _overlayImage = null;
      });
      _disposeImages(previous);
    }
    if (components == null) return;
    final results = await Future.wait([
      loadImage(components.bezelImage ?? ''),
      loadImage(components.hourHandImage ?? ''),
      loadImage(components.minuteHandImage ?? ''),
      loadImage(components.secondHandImage ?? ''),
      loadImage(components.centerHubImage ?? ''),
      loadImage(components.tickImage ?? ''),
      loadImage(components.overlayImage ?? ''),
    ]);
    if (!mounted || generation != _componentLoadGeneration) {
      _disposeImages(results);
      return;
    }
    setState(() {
      _bezelImage = results[0];
      _hourHandImage = results[1];
      _minuteHandImage = results[2];
      _secondHandImage = results[3];
      _centerHubImage = results[4];
      _tickImage = results[5];
      _overlayImage = results[6];
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ClockTheme effectiveTheme =
        widget.clockTheme ??
        ThemeService.getClockTheme(
          AppSkin.minimal,
          isDark ? Brightness.dark : Brightness.light,
        );

    final size = widget.size;

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: ClockPainter(
          time: _paintTime,
          theme: effectiveTheme,
          clockFace: widget.clockFace,
          backgroundPainter: widget.backgroundPainter,
          drawFaceBackground: true,
          clockFaceImage: _clockFaceImage,
          minimalStyle: widget.minimalStyle,
          solarArc: widget.solarArc,
          handStyle: widget.handStyle,
          numeralStyle: widget.numeralStyle,
          glowMaxOpacity: widget.glowMaxOpacity,
          displayFontFamily: widget.displayFontFamily,
          bezelImage: _bezelImage,
          markingsRadius: widget.components?.markingsRadius,
          hourHandImage: _hourHandImage,
          minuteHandImage: _minuteHandImage,
          secondHandImage: _secondHandImage,
          centerHubImage: _centerHubImage,
          tickImage: _tickImage,
          overlayImage: _overlayImage,
          bezelReplacesBorder:
              widget.bezelReplacesBorder ||
              (widget.components?.bezelImage != null),
          faceMaskTransparent: widget.components?.faceIsTransparent == true,
          hourHandRotationOffsetDegrees:
              widget.components?.resolvedHourHandRotationOffsetDegrees ?? 0,
          minuteHandRotationOffsetDegrees:
              widget.components?.resolvedMinuteHandRotationOffsetDegrees ?? 0,
          secondHandRotationOffsetDegrees:
              widget.components?.resolvedSecondHandRotationOffsetDegrees ?? 0,
          smoothSeconds: widget.smoothSeconds,
        ),
      ),
    );
  }
}

class ClockPainter extends CustomPainter {
  final DateTime time;
  final ClockTheme theme;
  final String clockFace;
  final CustomPainter? backgroundPainter;
  final bool drawFaceBackground;
  final ui.Image? clockFaceImage;
  final String? minimalStyle;
  final SolarArc? solarArc;
  final String handStyle;
  final String numeralStyle;
  final double? glowMaxOpacity;
  final String? displayFontFamily;
  final ui.Image? bezelImage;
  final double? markingsRadius;
  final ui.Image? hourHandImage;
  final ui.Image? minuteHandImage;
  final ui.Image? secondHandImage;
  final ui.Image? centerHubImage;
  final ui.Image? tickImage;
  final ui.Image? overlayImage;
  final bool bezelReplacesBorder;
  final bool faceMaskTransparent;

  /// Art-angle corrections (degrees). See SkinComponents — not a time sync hack.
  final double hourHandRotationOffsetDegrees;
  final double minuteHandRotationOffsetDegrees;
  final double secondHandRotationOffsetDegrees;
  final bool smoothSeconds;
  final bool showHands;

  /// Digital-only widgets keep the decorative frame, without functional ticks,
  /// numerals or the branded dial label. Other callers keep their selected marks.
  final bool showMarkings;

  /// Static home widgets refresh by the minute, so they omit the seconds hand.
  final bool showSecondsHand;

  ClockPainter({
    required this.time,
    required this.theme,
    this.clockFace = 'framedQuarterTicks',
    this.backgroundPainter,
    this.drawFaceBackground = true,
    this.clockFaceImage,
    this.minimalStyle,
    this.solarArc,
    this.handStyle = 'standard',
    this.numeralStyle = 'arabic',
    this.glowMaxOpacity,
    this.displayFontFamily,
    this.bezelImage,
    this.markingsRadius,
    this.hourHandImage,
    this.minuteHandImage,
    this.secondHandImage,
    this.centerHubImage,
    this.tickImage,
    this.overlayImage,
    this.bezelReplacesBorder = false,
    this.faceMaskTransparent = false,
    this.hourHandRotationOffsetDegrees = 0,
    this.minuteHandRotationOffsetDegrees = 0,
    this.secondHandRotationOffsetDegrees = 0,
    this.smoothSeconds = false,
    this.showHands = true,
    this.showMarkings = true,
    this.showSecondsHand = true,
  });

  bool get _sculpted => handStyle == 'sculpted';
  bool get _botanical => handStyle == 'botanical';
  bool get _architectural => handStyle == 'architectural';
  bool get _cybernetic => handStyle == 'cybernetic';
  bool get _horological => handStyle == 'lancet' || handStyle == 'eyelet';
  bool get _refined =>
      _sculpted || _botanical || _architectural || _cybernetic || _horological;
  bool get _instrument => handStyle == 'instrument' || _refined;
  bool get _imageHands =>
      handStyle == 'image' ||
      hourHandImage != null ||
      minuteHandImage != null ||
      secondHandImage != null;

  /// Compatibility helper for callers that previously normalized display labels.
  String normalizeStyleName(String name) =>
      ClockFaceStyle.parse(name)?.label ?? name.trim();
  double get _second =>
      smoothSeconds
          ? time.second + time.millisecond / 1000.0
          : time.second.toDouble();
  double get _minute => time.minute + _second / 60.0;
  double get _hour => (time.hour % 12) + _minute / 60.0;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    final center = Offset(centerX, centerY);
    final radius = min(centerX, centerY);
    if (_imageHands) {
      _paintImageComponents(canvas, size, center, radius);
      return;
    }
    if (minimalStyle != null) {
      _paintMinimal(canvas, center, radius);
      return;
    }
    if (_instrument) {
      _paintInstrument(canvas, size, center, radius);
      return;
    }

    _paintStandard(canvas, size, center, radius);
  }

  void _paintFrame(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    ClockFaceStyle style, {
    bool instrument = false,
    bool component = false,
  }) {
    if (!style.showsFrame) return;

    final color =
        theme.analogClockBorder.a > 0
            ? theme.analogClockBorder
            : component
            ? theme.analogSecondHand.withAlpha(255)
            : theme.analogClockTicks.withAlpha(255);
    final glow = (glowMaxOpacity ?? (instrument ? .15 : .08)).clamp(0.0, .15);
    if (glow > 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color.withValues(alpha: glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    if (_horological && drawFaceBackground) {
      canvas.drawShadow(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
        const Color(0x20000000),
        6,
        false,
      );
    }
    // Skin artwork is a stable layer; changing functional marks never swaps it.
    if (drawFaceBackground &&
        !(component && faceMaskTransparent) &&
        (clockFaceImage != null || theme.analogClockFace.a > 0)) {
      _drawFaceFill(canvas, size, center, radius);
    }

    if (_horological && bezelImage == null) {
      ClassicClockArt.rim(canvas, center, radius, color);
      return;
    }
    if (component && bezelImage != null && bezelReplacesBorder) {
      final image = bezelImage!;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCircle(center: center, radius: radius),
        Paint()
          ..filterQuality =
              _refined ? FilterQuality.medium : FilterQuality.none,
      );
      return;
    }

    final width = max(component ? 2.0 : 1.5, theme.analogClockBorderWidth);
    final ringRadius = max(0.0, radius - (width + 2) / 2);
    final edge =
        color.computeLuminance() < .4
            ? const Color(0xFFF7F5EF)
            : const Color(0xFF0A111C);
    if (component) {
      canvas.drawCircle(
        center,
        ringRadius,
        Paint()
          ..color = edge.withValues(alpha: .8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 2,
      );
    }
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    if (instrument) {
      canvas.drawCircle(
        center,
        radius * .92,
        Paint()
          ..color = color.withValues(alpha: .4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .6,
      );
    }
  }

  void _paintImageComponents(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
  ) {
    final style = _resolveStyle();
    _paintFrame(canvas, size, center, radius, style, component: true);

    _drawComponentMarks(canvas, center, radius, style);

    if (!showHands) {
      _drawOverlay(canvas, center, radius, style);
      return;
    }

    final hourAngle = _hour * (2 * pi / 12) - pi / 2;
    final minuteAngle = _minute * (2 * pi / 60) - pi / 2;
    final secondAngle = _second * (2 * pi / 60) - pi / 2;

    if (hourHandImage != null) {
      _drawImageHand(
        canvas,
        center,
        hourAngle,
        hourHandImage!,
        radius * 0.48,
        hourHandRotationOffsetDegrees,
      );
    } else {
      _drawTaperedHour(canvas, center, hourAngle, radius, theme.analogHourHand);
    }
    if (minuteHandImage != null) {
      _drawImageHand(
        canvas,
        center,
        minuteAngle,
        minuteHandImage!,
        radius * 0.70,
        minuteHandRotationOffsetDegrees,
      );
    } else {
      _drawLineHand(
        canvas,
        center,
        minuteAngle,
        radius * 0.68,
        2.2,
        theme.analogMinuteHand,
      );
    }
    if (showSecondsHand && secondHandImage != null) {
      _drawImageHand(
        canvas,
        center,
        secondAngle,
        secondHandImage!,
        radius * 0.82,
        secondHandRotationOffsetDegrees,
      );
    } else if (showSecondsHand) {
      _drawSeconds(canvas, center, secondAngle, radius, theme.analogSecondHand);
    }

    if (!_drawHubImage(canvas, center, radius)) {
      canvas.drawCircle(center, 5, Paint()..color = theme.analogSecondHand);
      canvas.drawCircle(
        center,
        2,
        Paint()..color = theme.analogClockNumbers.withOpacity(0.9),
      );
    }

    _drawOverlay(canvas, center, radius, style);
  }

  bool _drawHubImage(Canvas canvas, Offset center, double radius) {
    final hub = centerHubImage;
    if (hub == null) return false;
    final hubSize = radius * 0.12;
    canvas.drawImageRect(
      hub,
      Rect.fromLTWH(0, 0, hub.width.toDouble(), hub.height.toDouble()),
      Rect.fromCenter(center: center, width: hubSize, height: hubSize),
      Paint(),
    );
    return true;
  }

  void _drawOverlay(
    Canvas canvas,
    Offset center,
    double radius,
    ClockFaceStyle style,
  ) {
    if (overlayImage != null && style.showsFrame) {
      final srcRect = Rect.fromLTWH(
        0,
        0,
        overlayImage!.width.toDouble(),
        overlayImage!.height.toDouble(),
      );
      final dstRect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawImageRect(overlayImage!, srcRect, dstRect, Paint());
    }
  }

  /// PNG hands pivot at bottom-center (gold hub). Image points to 12 (-Y).
  /// [offsetDegrees] corrects crooked community art — NOT a time sync hack.
  void _drawImageHand(
    Canvas canvas,
    Offset center,
    double angle,
    ui.Image image,
    double length,
    double offsetDegrees,
  ) {
    final aspect = image.width / image.height;
    final h = length;
    final w = h * aspect;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    // Hand art points up (-Y); clock 12 is angle -pi/2 → rotate(angle + pi/2).
    // Then apply optional art-angle offset (degrees → radians).
    canvas.rotate(angle + pi / 2 + offsetDegrees * pi / 180);
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Rect.fromLTWH(-w / 2, -h, w, h);
    canvas.drawImageRect(image, src, dst, Paint());
    canvas.restore();
  }

  void _drawComponentMarks(
    Canvas canvas,
    Offset center,
    double radius,
    ClockFaceStyle style,
  ) => _drawMarks(canvas, center, radius, style, component: true);
  void _paintInstrument(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
  ) {
    final style = _resolveStyle();

    _paintFrame(
      canvas,
      size,
      center,
      radius,
      style,
      instrument: true,
      component: bezelImage != null || faceMaskTransparent,
    );

    _drawInstrumentMarks(canvas, center, radius, style);

    if (!showHands) {
      _drawOverlay(canvas, center, radius, style);
      return;
    }

    final hourAngle = _hour * (2 * pi / 12) - pi / 2;
    final minuteAngle = _minute * (2 * pi / 60) - pi / 2;
    final secondAngle = _second * (2 * pi / 60) - pi / 2;

    if (_horological) {
      ClassicClockArt.hand(
        canvas,
        center,
        hourAngle,
        radius,
        theme.analogHourHand,
        hour: true,
        eyelet: handStyle == 'eyelet',
      );
      ClassicClockArt.hand(
        canvas,
        center,
        minuteAngle,
        radius,
        theme.analogMinuteHand,
        hour: false,
        eyelet: handStyle == 'eyelet',
      );
    } else if (_cybernetic) {
      _drawCyberneticHand(canvas, center, hourAngle, radius, hour: true);
      _drawCyberneticHand(canvas, center, minuteAngle, radius, hour: false);
    } else if (_architectural) {
      _drawSculptedHand(
        canvas,
        center,
        hourAngle,
        radius * .52,
        radius * .038,
        theme.analogHourHand,
        shoulderFraction: .46,
      );
      _drawSculptedHand(
        canvas,
        center,
        minuteAngle,
        radius * .75,
        radius * .013,
        theme.analogMinuteHand,
      );
    } else if (_botanical) {
      _drawBotanicalHand(
        canvas,
        center,
        hourAngle,
        radius * .55,
        radius * .018,
        theme.analogHourHand,
        leafTip: true,
      );
      _drawBotanicalHand(
        canvas,
        center,
        minuteAngle,
        radius * .75,
        radius * .011,
        theme.analogMinuteHand,
      );
    } else if (_sculpted) {
      _drawSculptedHand(
        canvas,
        center,
        hourAngle,
        radius * .50,
        radius * .035,
        theme.analogHourHand,
      );
      _drawSculptedHand(
        canvas,
        center,
        minuteAngle,
        radius * .73,
        radius * .018,
        theme.analogMinuteHand,
      );
    } else {
      _drawTaperedHour(canvas, center, hourAngle, radius, theme.analogHourHand);
      _drawLineHand(
        canvas,
        center,
        minuteAngle,
        radius * 0.68,
        2.2,
        theme.analogMinuteHand,
      );
    }
    if (showSecondsHand) {
      if (_horological) {
        ClassicClockArt.seconds(
          canvas,
          center,
          secondAngle,
          radius,
          theme.analogSecondHand,
        );
      } else {
        _drawSeconds(
          canvas,
          center,
          secondAngle,
          _cybernetic ? radius * .90 : radius,
          theme.analogSecondHand,
        );
      }
    }

    if (!_drawHubImage(canvas, center, radius)) {
      if (_horological) {
        ClassicClockArt.hub(
          canvas,
          center,
          radius,
          theme.analogClockBorder,
          theme.analogHourHand,
        );
      } else if (_cybernetic) {
        _drawCyberneticHub(canvas, center, radius * .055);
      } else if (_architectural) {
        _drawArchitecturalHub(canvas, center, radius * .048);
      } else if (_botanical) {
        _drawWoodenHub(canvas, center, radius * .045);
      } else if (_sculpted) {
        _drawSculptedHub(canvas, center, radius * .08, theme.analogSecondHand);
      } else {
        // Center: 5 dp copper disc + 2 dp inner.
        canvas.drawCircle(center, 5, Paint()..color = theme.analogSecondHand);
        canvas.drawCircle(
          center,
          2,
          Paint()..color = theme.analogClockNumbers.withOpacity(0.9),
        );
      }
    }
    _drawOverlay(canvas, center, radius, style);
  }

  /// Armoured hands are independent live layers, not part of the bezel bitmap.
  void _drawCyberneticHand(
    Canvas canvas,
    Offset center,
    double angle,
    double radius, {
    required bool hour,
  }) {
    final length = radius * (hour ? .48 : .70);
    final width = radius * (hour ? .031 : .019);
    _drawSculptedHand(
      canvas,
      center,
      angle,
      length,
      width,
      hour ? theme.analogHourHand : const Color(0xFF8299AA),
      shoulderFraction: hour ? .55 : .16,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    if (hour) {
      final joint = length * .36;
      canvas.drawLine(
        Offset(joint - width * .25, -width * .8),
        Offset(joint + width * .25, width * .8),
        Paint()
          ..color = const Color(0xFF263340)
          ..strokeWidth = .9,
      );
      canvas.drawCircle(
        Offset(joint, 0),
        width * .40,
        Paint()..color = const Color(0xFF263340),
      );
      canvas.drawCircle(
        Offset(joint, 0),
        width * .21,
        Paint()..color = const Color(0xFFC6D3DE),
      );
      final start = Offset(length * .57, -width * .28);
      final end = Offset(length * .81, -width * .14);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = const Color(0xFF263340)
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = theme.analogMinuteHand
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.square,
      );
    } else {
      final start = Offset(length * .15, 0);
      final end = Offset(length * .96, 0);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = theme.analogMinuteHand.withValues(alpha: .45)
          ..strokeWidth = width * 1.9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
      );
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = theme.analogMinuteHand
          ..strokeWidth = width * 1.1
          ..strokeCap = StrokeCap.square,
      );
      canvas.drawLine(
        Offset(start.dx, -width * .24),
        Offset(end.dx, -width * .12),
        Paint()
          ..color = const Color(0xFFD7FFFD)
          ..strokeWidth = .55,
      );
    }
    canvas.restore();
  }

  void _drawCyberneticHub(Canvas canvas, Offset center, double radius) {
    canvas.drawShadow(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      const Color(0xB0000815),
      1.5,
      true,
    );
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF172333));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF9FAFBE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    canvas.drawCircle(
      center,
      radius * .63,
      Paint()
        ..color = theme.analogMinuteHand
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9,
    );
    canvas.drawCircle(
      center,
      radius * .39,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.45),
          colors: [Color(0xFF8595A5), Color(0xFF202A3A)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * .89),
      pi * .1,
      pi * .55,
      false,
      Paint()
        ..color = theme.analogSecondHand
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );
  }

  /// Native wood silhouettes share the ordinary time angles and exact pivot.
  void _drawBotanicalHand(
    Canvas canvas,
    Offset center,
    double angle,
    double length,
    double halfWidth,
    Color color, {
    bool leafTip = false,
  }) {
    final light = Color.lerp(color, const Color(0xFFFFF6DC), .6)!;
    final grain = Color.lerp(color, const Color(0xFF60452B), .55)!;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final stem =
        Path()
          ..moveTo(-halfWidth, -halfWidth * .65)
          ..cubicTo(
            length * .3,
            -halfWidth,
            length * .65,
            -halfWidth * .6,
            length,
            0,
          )
          ..cubicTo(
            length * .65,
            halfWidth * .25,
            length * .3,
            halfWidth * .8,
            -halfWidth,
            halfWidth * .65,
          )
          ..close();
    canvas.drawShadow(stem, const Color(0x900B201A), 1.2, true);
    canvas.drawPath(
      stem,
      Paint()
        ..shader = LinearGradient(
          colors: [light, color, grain],
          stops: const [0, .55, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(0, -halfWidth, length, halfWidth)),
    );
    canvas.drawPath(
      stem,
      Paint()
        ..color = grain
        ..style = PaintingStyle.stroke
        ..strokeWidth = .55,
    );
    canvas.drawLine(
      const Offset(0, -.25),
      Offset(length * .95, -.25),
      Paint()
        ..color = light
        ..strokeWidth = .55,
    );
    if (leafTip) {
      canvas.translate(length * .58, 0);
      _drawBotanicalLeaf(canvas, length * .42, length * .095, color);
    }
    canvas.restore();
  }

  /// The same small leaf geometry serves the hour tip and functional indices.
  void _drawBotanicalLeaf(
    Canvas canvas,
    double length,
    double halfWidth,
    Color color,
  ) {
    final light = Color.lerp(color, const Color(0xFFFFF5D3), .65)!;
    final grain = Color.lerp(color, const Color(0xFF57472A), .6)!;
    final leaf =
        Path()
          ..moveTo(0, 0)
          ..cubicTo(
            length * .25,
            -halfWidth,
            length * .6,
            -halfWidth,
            length,
            0,
          )
          ..cubicTo(length * .6, halfWidth, length * .25, halfWidth, 0, 0)
          ..close();
    canvas.drawShadow(leaf, const Color(0x950B201A), 1, true);
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = LinearGradient(
          colors: [light, color, grain],
          stops: const [0, .5, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(0, -halfWidth, length, halfWidth)),
    );
    canvas.drawPath(
      leaf,
      Paint()
        ..color = grain
        ..style = PaintingStyle.stroke
        ..strokeWidth = .55,
    );
    final veinPaint =
        Paint()
          ..color = grain
          ..strokeWidth = .45;
    canvas.drawLine(Offset.zero, Offset(length * .95, 0), veinPaint);
    for (final t in [.3, .47, .64]) {
      final start = Offset(length * t, 0);
      for (final side in [-1, 1]) {
        canvas.drawLine(
          start,
          Offset(length * (t + .17), halfWidth * .55 * side),
          veinPaint,
        );
      }
    }
  }

  void _drawWoodenHub(Canvas canvas, Offset center, double radius) {
    final color = theme.analogHourHand;
    final grain = Color.lerp(color, const Color(0xFF60452B), .5)!;
    canvas.drawCircle(
      center + const Offset(0, 1),
      radius + .5,
      Paint()
        ..color = const Color(0x850A1D18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
    );
    canvas.drawCircle(center, radius, Paint()..color = color);
    for (final fraction in [.48, .78, 1.0]) {
      canvas.drawCircle(
        center,
        radius * fraction,
        Paint()
          ..color = grain.withValues(alpha: fraction == 1 ? .8 : .45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .55,
      );
    }
  }

  /// Beveled procedural metal remains sharp at phone and launcher sizes.
  /// Every hand shares the exact clock center and the normal time-angle math.
  void _drawSculptedHand(
    Canvas canvas,
    Offset center,
    double angle,
    double length,
    double halfWidth,
    Color color, {
    double shoulderFraction = .16,
  }) {
    final light = Color.lerp(color, const Color(0xFFFFF5D9), .72)!;
    final dark = Color.lerp(color, const Color(0xFF1F160B), .65)!;
    final shoulder = length * shoulderFraction;
    final tail = -halfWidth * .9;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final outline =
        Path()
          ..moveTo(tail, 0)
          ..lineTo(shoulder, -halfWidth)
          ..lineTo(length, 0)
          ..lineTo(shoulder, halfWidth)
          ..close();
    canvas.drawShadow(outline, const Color(0x650D1017), 1.5, true);
    canvas.drawPath(outline, Paint()..color = color);
    canvas.drawPath(
      Path()
        ..moveTo(tail, 0)
        ..lineTo(shoulder, -halfWidth)
        ..lineTo(length, 0)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          colors: [light, color],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(tail, -halfWidth, length, halfWidth)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(tail, 0)
        ..lineTo(length, 0)
        ..lineTo(shoulder, halfWidth)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          colors: [color, dark],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTRB(tail, -halfWidth, length, halfWidth)),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..color = dark.withValues(alpha: .85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .65,
    );
    canvas.drawLine(
      Offset(tail, 0),
      Offset(length, 0),
      Paint()
        ..color = light.withValues(alpha: .85)
        ..strokeWidth = .65,
    );
    canvas.restore();
  }

  void _drawArchitecturalHub(Canvas canvas, Offset center, double radius) {
    final color = theme.analogHourHand;
    final dark = Color.lerp(color, const Color(0xFF33302B), .65)!;
    canvas.drawCircle(
      center + const Offset(0, 1),
      radius + .5,
      Paint()
        ..color = const Color(0x700E1720)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.45, -.5),
          radius: 1.4,
          colors: [const Color(0xFFFFF5DF), color, dark],
          stops: const [0, .52, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6,
    );
    canvas.drawLine(
      center + Offset(-radius * .65, radius * .3),
      center + Offset(radius * .65, -radius * .3),
      Paint()
        ..color = dark.withValues(alpha: .35)
        ..strokeWidth = .5,
    );
  }

  void _drawSculptedHub(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center + const Offset(0, 1),
      radius + .5,
      Paint()
        ..color = const Color(0x500B101B)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.45),
          radius: 1.15,
          colors: [const Color(0xFFFFF2CE), color, const Color(0xFF92591C)],
          stops: const [0, .48, 1],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF8A551E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    canvas.drawCircle(
      center,
      radius * .86,
      Paint()
        ..color = const Color(0xA8FFE4A4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .65,
    );
  }

  void _drawTaperedHour(
    Canvas canvas,
    Offset center,
    double angle,
    double radius,
    Color color,
  ) {
    final length = radius * 0.42;
    final counter = radius * 0.12;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final path =
        Path()
          ..moveTo(0, -2.75)
          ..lineTo(length, -1.5)
          ..lineTo(length, 1.5)
          ..lineTo(0, 2.75)
          ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawLine(
      Offset.zero,
      Offset(-counter, 0),
      Paint()
        ..color = color
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.butt,
    );
    canvas.restore();
  }

  void _drawLineHand(
    Canvas canvas,
    Offset center,
    double angle,
    double length,
    double stroke,
    Color color,
  ) {
    final end = Offset(
      center.dx + length * cos(angle),
      center.dy + length * sin(angle),
    );
    canvas.drawLine(
      center,
      end,
      Paint()
        ..color = color
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  void _drawSeconds(
    Canvas canvas,
    Offset center,
    double angle,
    double radius,
    Color color,
  ) {
    final length = radius * 0.78;
    final end = Offset(
      center.dx + length * cos(angle),
      center.dy + length * sin(angle),
    );
    final tail = Offset(center.dx - 8 * cos(angle), center.dy - 8 * sin(angle));
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.butt;
    canvas.drawLine(center, end, paint);
    canvas.drawLine(center, tail, paint);
  }

  void _drawInstrumentMarks(
    Canvas canvas,
    Offset center,
    double radius,
    ClockFaceStyle style,
  ) => _drawMarks(
    canvas,
    center,
    radius,
    style,
    instrument: true,
    component: tickImage != null,
  );
  void _paintStandard(Canvas canvas, Size size, Offset center, double radius) {
    final style = _resolveStyle();
    _paintFrame(
      canvas,
      size,
      center,
      radius,
      style,
      component: bezelImage != null || faceMaskTransparent,
    );

    _drawHourMarks(canvas, center, radius, style);

    if (!showHands) {
      _drawOverlay(canvas, center, radius, style);
      return;
    }

    final hourAngle = _hour * (2 * pi / 12) - pi / 2;
    final hourHandLength = radius * 0.5;
    final hourHandEndPoint = Offset(
      center.dx + hourHandLength * cos(hourAngle),
      center.dy + hourHandLength * sin(hourAngle),
    );

    final hourHandShadow =
        Paint()
          ..color = Colors.black.withOpacity(0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawLine(center, hourHandEndPoint, hourHandShadow);

    final hourHandBrush =
        Paint()
          ..shader = LinearGradient(
            colors: [
              theme.analogHourHand,
              theme.analogHourHand.withOpacity(0.8),
            ],
          ).createShader(Rect.fromPoints(center, hourHandEndPoint))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, hourHandEndPoint, hourHandBrush);

    final minuteAngle = _minute * (2 * pi / 60) - pi / 2;
    final minuteHandLength = radius * 0.7;
    final minuteHandEndPoint = Offset(
      center.dx + minuteHandLength * cos(minuteAngle),
      center.dy + minuteHandLength * sin(minuteAngle),
    );

    final minuteHandShadow =
        Paint()
          ..color = Colors.black.withOpacity(0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawLine(center, minuteHandEndPoint, minuteHandShadow);

    final minuteHandBrush =
        Paint()
          ..shader = LinearGradient(
            colors: [
              theme.analogMinuteHand,
              theme.analogMinuteHand.withOpacity(0.8),
            ],
          ).createShader(Rect.fromPoints(center, minuteHandEndPoint))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, minuteHandEndPoint, minuteHandBrush);

    if (showSecondsHand) {
      final secondAngle = _second * (2 * pi / 60) - pi / 2;
      final secondHandLength = radius * 0.8;
      final secondHandEndPoint = Offset(
        center.dx + secondHandLength * cos(secondAngle),
        center.dy + secondHandLength * sin(secondAngle),
      );

      final secondHandGlow =
          Paint()
            ..color = theme.analogSecondHand.withOpacity(0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawLine(center, secondHandEndPoint, secondHandGlow);

      final secondHandBrush =
          Paint()
            ..color = theme.analogSecondHand
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round;
      canvas.drawLine(center, secondHandEndPoint, secondHandBrush);
    }

    if (!_drawHubImage(canvas, center, radius)) {
      final centerDotGlow =
          Paint()
            ..color = theme.analogSecondHand.withOpacity(0.5)
            ..style = PaintingStyle.fill
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(center, radius * 0.04, centerDotGlow);

      final centerDotBrush =
          Paint()
            ..shader = RadialGradient(
              colors: [
                theme.analogSecondHand,
                theme.analogSecondHand.withOpacity(0.7),
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: radius * 0.03),
            )
            ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius * 0.03, centerDotBrush);
    }
    _drawOverlay(canvas, center, radius, style);
  }

  void _drawFaceFill(Canvas canvas, Size size, Offset center, double radius) {
    if (_horological && clockFaceImage == null && backgroundPainter == null) {
      canvas.drawCircle(center, radius, Paint()..color = theme.analogClockFace);
      return;
    }
    if (clockFaceImage != null) {
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      );
      final srcRect = Rect.fromLTWH(
        0,
        0,
        clockFaceImage!.width.toDouble(),
        clockFaceImage!.height.toDouble(),
      );
      final dstRect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawImageRect(clockFaceImage!, srcRect, dstRect, Paint());
      canvas.restore();
    } else if (backgroundPainter != null) {
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      );
      canvas.drawCircle(center, radius, Paint()..color = theme.analogClockFace);
      backgroundPainter!.paint(canvas, size);
      canvas.restore();
    } else {
      final fillBrush =
          Paint()
            ..shader = RadialGradient(
              colors: [
                theme.analogClockFace,
                theme.analogClockFace.withOpacity(0.95),
              ],
              stops: const [0.7, 1.0],
            ).createShader(Rect.fromCircle(center: center, radius: radius))
            ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, fillBrush);
    }
  }

  String _hourLabel(int i) =>
      numeralStyle == 'roman'
          ? const [
            'XII',
            'I',
            'II',
            'III',
            'IV',
            'V',
            'VI',
            'VII',
            'VIII',
            'IX',
            'X',
            'XI',
          ][i]
          : (i == 0 ? 12 : i).toString();

  ClockFaceStyle _resolveStyle() =>
      ClockFaceStyle.parse(clockFace) ?? ClockFaceStyle.framedQuarterTicks;

  void _drawHourMarks(
    Canvas canvas,
    Offset center,
    double radius,
    ClockFaceStyle style,
  ) => _drawMarks(canvas, center, radius, style, component: tickImage != null);

  void _drawMarks(
    Canvas canvas,
    Offset center,
    double radius,
    ClockFaceStyle style, {
    bool instrument = false,
    bool component = false,
  }) {
    if (!showMarkings) return;
    final markRadius = markingsRadius ?? (component ? .78 : .90);
    final tickPaint =
        Paint()
          ..color = theme.analogClockTicks
          ..style = PaintingStyle.stroke
          ..strokeCap = instrument ? StrokeCap.butt : StrokeCap.round;
    for (var i = 0; i < 60; i++) {
      final quarter = i % 15 == 0;
      final hour = i % 5 == 0;
      if (style.tickCount == 0 || (style.tickCount == 4 && !quarter)) {
        continue;
      }
      final angle = i * 2 * pi / 60 - pi / 2;
      final outerRadius = radius * markRadius;
      final position = center + Offset(cos(angle), sin(angle)) * outerRadius;
      if (_horological) {
        final start =
            center +
            Offset(cos(angle), sin(angle)) *
                (outerRadius - radius * (hour ? .07 : .03));
        canvas.drawLine(
          start,
          position,
          Paint()
            ..color = theme.analogClockTicks.withValues(alpha: hour ? .85 : .45)
            ..strokeWidth = max(.4, radius * (hour ? .010 : .0042)),
        );
      } else if (_cybernetic) {
        final length =
            radius *
            (quarter
                ? .09
                : hour
                ? .055
                : .024);
        final width =
            quarter
                ? 2.1
                : hour
                ? 1.4
                : .8;
        final start =
            center + Offset(cos(angle), sin(angle)) * (outerRadius - length);
        canvas.drawLine(
          start,
          position,
          Paint()
            ..color = const Color(0xFF091018)
            ..strokeWidth = width + 1.4,
        );
        if (hour) {
          canvas.drawLine(
            start,
            position,
            Paint()
              ..color = theme.analogClockTicks.withValues(alpha: .35)
              ..strokeWidth = width + .7
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
          );
        }
        canvas.drawLine(
          start,
          position,
          Paint()
            ..color = theme.analogClockTicks
            ..strokeWidth = width,
        );
      } else if (_architectural && hour) {
        final length = radius * (quarter ? .085 : .05);
        final width = radius * (quarter ? .023 : .012);
        final color = theme.analogClockTicks;
        final edge = Color.lerp(color, const Color(0xFF3B352A), .65)!;
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(angle);
        for (final side in quarter ? [-1, 0, 1] : [0]) {
          final extent = side == 0 ? length : length * .65;
          final rect = Rect.fromLTWH(
            outerRadius - length,
            side * width - width / 2,
            extent,
            width,
          );
          canvas.drawShadow(
            Path()..addRect(rect),
            const Color(0x900B1520),
            1,
            true,
          );
          canvas.drawRect(rect, Paint()..color = color);
          canvas.drawRect(
            rect,
            Paint()
              ..color = edge
              ..style = PaintingStyle.stroke
              ..strokeWidth = .5,
          );
        }
        canvas.restore();
      } else if (_botanical && hour) {
        final length = radius * (quarter ? .10 : .065);
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(angle);
        canvas.translate(outerRadius - length, 0);
        _drawBotanicalLeaf(
          canvas,
          length,
          radius * (quarter ? .025 : .017),
          theme.analogClockTicks,
        );
        canvas.restore();
      } else if (component && tickImage != null) {
        final image = tickImage!;
        final extent =
            radius *
            (quarter
                ? .08
                : hour
                ? .05
                : .025);
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromCenter(center: position, width: extent, height: extent),
          Paint(),
        );
      } else {
        final length =
            radius *
            (quarter
                ? (instrument ? .08 : .10)
                : hour
                ? .06
                : .025);
        tickPaint.strokeWidth =
            quarter
                ? (component
                    ? 2.4
                    : instrument
                    ? 1.5
                    : 2)
                : hour
                ? (component ? 1.5 : 1)
                : (component ? 1 : .8);
        final start =
            center + Offset(cos(angle), sin(angle)) * (outerRadius - length);
        if (component) {
          // Keep the 4/12/60 hierarchy visible over detailed bezel artwork.
          final edge =
              theme.analogClockTicks.computeLuminance() < .4
                  ? const Color(0xFFF7F5EF)
                  : const Color(0xFF0A111C);
          canvas.drawLine(
            start,
            position,
            Paint()
              ..color = edge
              ..style = PaintingStyle.stroke
              ..strokeCap = tickPaint.strokeCap
              ..strokeWidth = tickPaint.strokeWidth + 1.5,
          );
        }
        canvas.drawLine(start, position, tickPaint);
      }
    }
    final text = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    for (var i = 0; i < 12; i++) {
      if (style.numberCount == 0 || (style.numberCount == 4 && i % 3 != 0)) {
        continue;
      }
      final angle = i * 2 * pi / 12 - pi / 2;
      text.text = TextSpan(
        text: _hourLabel(i),
        style: TextStyle(
          color: theme.analogClockNumbers,
          fontSize:
              radius *
              (_horological
                  ? (numeralStyle == 'roman' ? .12 : .14)
                  : instrument || component
                  ? .13
                  : .15),
          fontWeight:
              _cybernetic || _horological
                  ? FontWeight.w400
                  : instrument || component
                  ? FontWeight.w500
                  : FontWeight.bold,
          fontFamily: displayFontFamily,
          fontVariations:
              _horological
                  ? const [
                    FontVariation('wght', 400),
                    FontVariation('opsz', 22),
                  ]
                  : _refined && !_cybernetic
                  ? [
                    FontVariation('wght', 500),
                    FontVariation('opsz', (radius * .13).clamp(9, 144)),
                  ]
                  : null,
        ),
      );
      text.layout();
      final position =
          center +
          Offset(cos(angle), sin(angle)) *
              radius *
              (_horological
                  ? .73
                  : max(.1, markRadius - (component ? .16 : .20)));
      final fill = text.text! as TextSpan;
      if (!_horological || !drawFaceBackground) {
        final edge =
            theme.analogClockNumbers.computeLuminance() < .4
                ? const Color(0xFFF7F5EF)
                : const Color(0xFF0A111C);
        text.text = TextSpan(
          text: fill.text,
          style: fill.style!.copyWith(
            color: null,
            foreground:
                Paint()
                  ..color = edge
                  ..style = PaintingStyle.stroke
                  ..strokeJoin = StrokeJoin.round
                  ..strokeWidth = (radius * .012).clamp(1.0, 2.0),
          ),
        );
        text.layout();
        text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
      }
      text.text = fill;
      text.layout();
      text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
    }
    if (style == ClockFaceStyle.branded) {
      text.text = TextSpan(
        text: AppBrand.name,
        style: TextStyle(
          color: theme.analogClockNumbers,
          fontSize: radius * .10,
          fontWeight: FontWeight.w500,
          fontFamily: displayFontFamily,
          fontVariations:
              _refined
                  ? [
                    FontVariation('wght', 500),
                    FontVariation('opsz', (radius * .13).clamp(9, 144)),
                  ]
                  : null,
        ),
      );
      text.layout();
      text.paint(
        canvas,
        Offset(center.dx - text.width / 2, center.dy + radius * .3),
      );
    }
    text.dispose();
  }

  @override
  bool shouldRepaint(covariant ClockPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.theme != theme ||
        oldDelegate.drawFaceBackground != drawFaceBackground ||
        oldDelegate.backgroundPainter != backgroundPainter ||
        oldDelegate.displayFontFamily != displayFontFamily ||
        oldDelegate.clockFace != clockFace ||
        oldDelegate.solarArc != solarArc ||
        oldDelegate.minimalStyle != minimalStyle ||
        oldDelegate.handStyle != handStyle ||
        oldDelegate.numeralStyle != numeralStyle ||
        oldDelegate.clockFaceImage != clockFaceImage ||
        oldDelegate.glowMaxOpacity != glowMaxOpacity ||
        oldDelegate.bezelImage != bezelImage ||
        oldDelegate.markingsRadius != markingsRadius ||
        oldDelegate.hourHandImage != hourHandImage ||
        oldDelegate.minuteHandImage != minuteHandImage ||
        oldDelegate.secondHandImage != secondHandImage ||
        oldDelegate.centerHubImage != centerHubImage ||
        oldDelegate.tickImage != tickImage ||
        oldDelegate.overlayImage != overlayImage ||
        oldDelegate.bezelReplacesBorder != bezelReplacesBorder ||
        oldDelegate.faceMaskTransparent != faceMaskTransparent ||
        oldDelegate.hourHandRotationOffsetDegrees !=
            hourHandRotationOffsetDegrees ||
        oldDelegate.minuteHandRotationOffsetDegrees !=
            minuteHandRotationOffsetDegrees ||
        oldDelegate.secondHandRotationOffsetDegrees !=
            secondHandRotationOffsetDegrees ||
        oldDelegate.smoothSeconds != smoothSeconds ||
        oldDelegate.showHands != showHands ||
        oldDelegate.showMarkings != showMarkings ||
        oldDelegate.showSecondsHand != showSecondsHand;
  }
}
