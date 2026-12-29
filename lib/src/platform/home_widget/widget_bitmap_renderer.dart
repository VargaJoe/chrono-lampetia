// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/painting.dart' show paintImage, BoxFit;
import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/fixed_scene_lighting.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/neon_display_text.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

/// Renders widget PNGs with dart:ui Canvas.
/// All skins share [ClockPainter] with the app, including component art,
/// typography and face policy.
///
/// Stack: solar-hour atmosphere blend → skin dial and hands → digital time.
///
/// Modes:
/// - Analog 2×2: bezel + hands (no seconds).
/// - Digital 2×2: bezel only + HH/mm stacked or inline inside bezel inset.
/// - 4×2: bezel + hands left, `HH:mm` + `SOLAR` caption right.
///
/// Transparent / atmosphere-off: clear PNG so launcher wallpaper shows through.
/// Digital colors follow the active clock theme and JSON transparent overrides.
class WidgetBitmapRenderer {
  const WidgetBitmapRenderer();

  static bool _fontsLoaded = false;
  static bool _neonFontLoaded = false;

  Future<Uint8List> renderPng({
    required ui.Size logicalSize,
    required DateTime solarTime,
    SolarArc? solarArc,
    required Duration offset,
    required ClockTheme clockTheme,
    ui.Color? backgroundColor,
    required Map<String, String>? atmosphereStills,
    required String? bezelImagePath,
    required bool showAtmosphere,
    required bool transparentBackground,
    required bool showDigital,

    /// Analog hands (2×2 analog / 4×2). Off for digital-in-bezel.
    bool showHands = true,

    /// Paint HH:mm inside the bezel inset, keeping only decorative frame/art.
    /// Functional ticks, numerals, hands and the hub are always omitted here.
    bool digitalInBezel = false,
    WidgetDigital2x2Layout digitalLayout = WidgetDigital2x2Layout.stacked,

    /// Skin id for Iris v2 digital fill/caption table.
    String? skinId,
    SkinEffects? effects,
    SkinComponents? components,
    String clockFace = 'framedQuarterTicks',
    String? clockFaceImagePath,
    String? backgroundImagePath,
    String? handStyle,
    String? displayFontFamily,
    String? fontFamily,
    int? displayFontWeight,
    ClockTheme? sceneryClockTheme,
    double pixelRatio = 3.0,
  }) async {
    await _ensureFonts(
      neonDisplay:
          effects?.neonDisplay == true ||
          displayFontFamily == 'ChronoNeon' ||
          fontFamily == 'ChronoNeon',
    );

    final width = (logicalSize.width * pixelRatio).round().clamp(1, 2048);
    final height = (logicalSize.height * pixelRatio).round().clamp(1, 2048);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final size = ui.Size(width.toDouble(), height.toDouble());

    // 4×2: left ~40% clock (room for HH:mm); 2×2: centered square.
    final besideDigital = showDigital && !digitalInBezel;
    final clockFraction = besideDigital ? 0.40 : 1.0;
    final clockSide =
        besideDigital
            ? math.min(size.height, size.width * clockFraction)
            : math.min(size.width, size.height);
    final clockOrigin =
        besideDigital
            ? ui.Offset(
              (size.width * clockFraction - clockSide) / 2,
              (size.height - clockSide) / 2,
            )
            : ui.Offset(
              (size.width - clockSide) / 2,
              (size.height - clockSide) / 2,
            );
    final clockRect = ui.Rect.fromLTWH(
      clockOrigin.dx,
      clockOrigin.dy,
      clockSide,
      clockSide,
    );

    // Condition order: transparent OR atmosphere-off → skip atmosphere entirely
    // (no still, no fallback gradient). Only then may we paint atmosphere.
    final stills =
        atmosphereStills?.isNotEmpty == true
            ? atmosphereStills
            : (backgroundImagePath == null
                ? null
                : {'dusk': backgroundImagePath});
    final paintAtmosphere =
        !transparentBackground && showAtmosphere && stills != null;

    if (effects?.solidBackground == true &&
        !transparentBackground &&
        showAtmosphere) {
      canvas.drawColor(
        backgroundColor ?? clockTheme.digitalBackground,
        ui.BlendMode.src,
      );
    } else if (paintAtmosphere) {
      await _paintAtmosphere(
        canvas,
        size,
        stills,
        solarTime,
        staticBackground: atmosphereStills?.isNotEmpty != true,
        fixedScene: effects?.fixedScene,
      );
    }

    // An atmosphere-off preference is also a clear launcher background.
    final clearBackground = transparentBackground || !showAtmosphere;
    final wt =
        clearBackground
            ? (effects?.widgetTransparent ??
                const WidgetTransparentEffects(dualSilhouette: true))
            : effects?.widgetTransparent;

    final digitalStyle = _digitalPaintStyle(
      clockTheme:
          clearBackground || effects?.solidBackground == true
              ? clockTheme
              : sceneryClockTheme ?? clockTheme,
      wt: wt,
      transparentBackground: clearBackground,
      outlined: effects?.outlinedReadouts ?? true,
      displayFontWeight: displayFontWeight,
      opticalSize: logicalSize.shortestSide * .24,
      neonDisplay: effects?.neonDisplay ?? false,
    );

    await _paintSkinClock(
      canvas,
      clockRect,
      solarTime,
      clockTheme,
      clockFace: clockFace,
      solarArc: solarArc,
      components: components,
      bezelImagePath: bezelImagePath,
      // A face bitmap may contain baked analog indices. Digital-only clocks
      // retain the independent bezel/overlay, never this analog dial image.
      clockFaceImagePath: digitalInBezel ? null : clockFaceImagePath,
      effects: effects,
      handStyle: handStyle,
      displayFontFamily: displayFontFamily ?? fontFamily,
      showHands: showHands && !digitalInBezel,
      showMarkings: !digitalInBezel,
      pixelRatio: pixelRatio,
      transparentEffects: clearBackground ? wt : null,
    );

    if (digitalInBezel) {
      _paintDigitalInBezel(
        canvas,
        clockRect,
        solarTime,
        digitalStyle,
        digitalLayout,
        digitalFontFamily:
            displayFontFamily ??
            (effects?.neonDisplay == true
                ? 'ChronoNeon'
                : fontFamily ?? 'WidgetPlex'),
        pixelRatio: pixelRatio,
      );
    } else if (showDigital) {
      _paintDigitalBeside(
        canvas,
        size,
        clockRect,
        solarTime,
        offset,
        digitalStyle,
        digitalFontFamily:
            displayFontFamily ??
            (effects?.neonDisplay == true
                ? 'ChronoNeon'
                : fontFamily ?? 'WidgetPlex'),
        captionFontFamily:
            effects?.neonDisplay == true
                ? displayFontFamily ?? 'ChronoNeon'
                : fontFamily ?? 'WidgetFigtree',
        pixelRatio: pixelRatio,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode widget PNG');
    }
    return byteData.buffer.asUint8List();
  }

  Future<void> _paintSkinClock(
    ui.Canvas canvas,
    ui.Rect rect,
    DateTime time,
    ClockTheme theme, {
    required String clockFace,
    SolarArc? solarArc,
    required SkinComponents? components,
    required String? bezelImagePath,
    required String? clockFaceImagePath,
    required SkinEffects? effects,
    required String? handStyle,
    required String? displayFontFamily,
    required bool showHands,
    required bool showMarkings,
    required double pixelRatio,
    WidgetTransparentEffects? transparentEffects,
  }) async {
    final paths = [
      clockFaceImagePath,
      components?.bezelImage ?? bezelImagePath,
      components?.hourHandImage,
      components?.minuteHandImage,
      components?.secondHandImage,
      components?.centerHubImage,
      components?.tickImage,
      components?.overlayImage,
    ];
    final images = await Future.wait([
      for (final path in paths)
        path == null ? Future<ui.Image?>.value() : _loadAssetImage(path),
    ]);
    canvas.save();
    try {
      canvas.translate(rect.left, rect.top);
      canvas.scale(pixelRatio);
      final wt = transparentEffects;
      final painter = ClockPainter(
        minimalStyle: effects?.minimalStyle,
        solarArc: solarArc,
        time: time,
        theme: wt == null ? theme : _transparentClockTheme(theme, wt),
        clockFace: clockFace,
        clockFaceImage: images[0],
        bezelImage: images[1],
        hourHandImage: images[2],
        minuteHandImage: images[3],
        secondHandImage: images[4],
        centerHubImage: images[5],
        tickImage: images[6],
        overlayImage: images[7],
        handStyle: handStyle ?? effects?.handStyle ?? 'instrument',
        numeralStyle: effects?.numeralStyle ?? 'arabic',
        displayFontFamily: displayFontFamily,
        // The app's filled ambient halo must not fill a transparent launcher dial.
        glowMaxOpacity: wt == null ? effects?.glowMaxOpacity : 0,
        markingsRadius: components?.markingsRadius,
        bezelReplacesBorder:
            effects?.bezelReplacesBorder == true || images[1] != null,
        faceMaskTransparent: components?.faceIsTransparent == true,
        hourHandRotationOffsetDegrees:
            components?.resolvedHourHandRotationOffsetDegrees ?? 0,
        minuteHandRotationOffsetDegrees:
            components?.resolvedMinuteHandRotationOffsetDegrees ?? 0,
        secondHandRotationOffsetDegrees:
            components?.resolvedSecondHandRotationOffsetDegrees ?? 0,
        showHands: showHands,
        showMarkings: showMarkings,
        showSecondsHand: false,
      );
      final size = ui.Size(rect.width / pixelRatio, rect.height / pixelRatio);
      if (wt != null && (wt.dualSilhouette || wt.handOutline || wt.hasGlow)) {
        // Work from the same production pixels, including imported image hands.
        // Outlines stay outside the artwork rather than replacing its colors.
        final recorder = ui.PictureRecorder();
        painter.paint(ui.Canvas(recorder)..scale(pixelRatio), size);
        final picture = recorder.endRecording();
        final mask = await picture.toImage(
          rect.width.ceil(),
          rect.height.ceil(),
        );
        picture.dispose();
        void silhouette(ui.Color color, double radius) {
          canvas.saveLayer(
            ui.Offset.zero & size,
            ui.Paint()
              ..colorFilter = ui.ColorFilter.mode(color, ui.BlendMode.srcIn)
              ..imageFilter = ui.ImageFilter.dilate(
                radiusX: radius,
                radiusY: radius,
              ),
          );
          canvas.drawImageRect(
            mask,
            ui.Rect.fromLTWH(
              0,
              0,
              mask.width.toDouble(),
              mask.height.toDouble(),
            ),
            ui.Offset.zero & size,
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
          canvas.restore();
        }

        if (wt.hasGlow) {
          canvas.saveLayer(
            ui.Offset.zero & size,
            ui.Paint()
              ..colorFilter = ui.ColorFilter.mode(
                wt.glowColor!.withValues(alpha: wt.glowOpacity),
                ui.BlendMode.srcIn,
              )
              ..imageFilter = ui.ImageFilter.blur(
                sigmaX: wt.glowBlurDp,
                sigmaY: wt.glowBlurDp,
              ),
          );
          canvas.drawImageRect(
            mask,
            ui.Rect.fromLTWH(
              0,
              0,
              mask.width.toDouble(),
              mask.height.toDouble(),
            ),
            ui.Offset.zero & size,
            ui.Paint()..filterQuality = ui.FilterQuality.medium,
          );
          canvas.restore();
        }
        if (wt.dualSilhouette || wt.handOutline) {
          silhouette(const ui.Color(0xCC000000), 1.1);
          if (wt.dualSilhouette) silhouette(const ui.Color(0x99FFFFFF), .5);
        }
        mask.dispose();
      }
      painter.paint(canvas, size);
    } finally {
      canvas.restore();
      for (final image in images) {
        image?.dispose();
      }
    }
  }

  ClockTheme _transparentClockTheme(
    ClockTheme theme,
    WidgetTransparentEffects wt,
  ) => ClockTheme(
    analogClockFace: const ui.Color(0x00000000),
    analogClockBorder: wt.ringFill ?? theme.analogClockBorder,
    analogClockBorderWidth: theme.analogClockBorderWidth,
    analogHourHand: wt.hourHandFill ?? theme.analogHourHand,
    analogMinuteHand: wt.minuteHandFill ?? theme.analogMinuteHand,
    analogSecondHand: wt.secondHandFill ?? theme.analogSecondHand,
    analogClockNumbers: wt.tickFill ?? theme.analogClockNumbers,
    analogClockTicks: wt.tickFill ?? theme.analogClockTicks,
    digitalBackground: theme.digitalBackground,
    digitalForeground: theme.digitalForeground,
    digitalBorder: theme.digitalBorder,
    solarTimeBackground: theme.solarTimeBackground,
    solarTimeForeground: theme.solarTimeForeground,
    solarTimeAccent: theme.solarTimeAccent,
  );

  Future<void> _ensureFonts({required bool neonDisplay}) async {
    if (neonDisplay && !_neonFontLoaded) {
      // An opted-in display must load its declared vector asset in this isolate;
      // swallowing this failure would silently render an unrelated fallback.
      await (FontLoader('ChronoNeon')
        ..addFont(rootBundle.load('assets/fonts/ChronoNeon.ttf'))).load();
      _neonFontLoaded = true;
    }
    if (_fontsLoaded) return;
    try {
      final fraunces = FontLoader('WidgetFraunces')
        ..addFont(rootBundle.load('assets/fonts/Fraunces-VF.ttf'));
      await fraunces.load();
      final figtree = FontLoader('WidgetFigtree')
        ..addFont(rootBundle.load('assets/fonts/Figtree-Regular.ttf'));
      await figtree.load();
      final plex = FontLoader('WidgetPlex')
        ..addFont(rootBundle.load('assets/fonts/IBMPlexMono-Medium.ttf'));
      await plex.load();
      for (final entry
          in {
            'Fraunces': 'assets/fonts/Fraunces-VF.ttf',
            'Figtree': 'assets/fonts/Figtree-Regular.ttf',
            'IBMPlexMono': 'assets/fonts/IBMPlexMono-Medium.ttf',
          }.entries) {
        await (FontLoader(entry.key)
          ..addFont(rootBundle.load(entry.value))).load();
      }
      _fontsLoaded = true;
    } catch (_) {
      // System fallback fonts if asset load fails in isolate.
    }
  }

  Future<void> _paintAtmosphere(
    ui.Canvas canvas,
    ui.Size size,
    Map<String, String>? stills,
    DateTime time, {
    bool staticBackground = false,
    FixedSceneEffects? fixedScene,
  }) async {
    final blend = AtmosphereMath.blend(
      time.hour + time.minute / 60 + time.second / 3600,
    );
    if (fixedScene != null) {
      final image = await _loadAssetImage(fixedScene.masterPath(stills));
      if (image != null) {
        FixedScenePainter(
          image: image,
          effects: fixedScene,
          lighting: FixedSceneLighting.blend(
            fixedScene.profile,
            blend.fromKey,
            blend.toKey,
            blend.t,
          ),
        ).paint(canvas, size);
        image.dispose();
        return;
      }
    }
    Future<void> paintStop(String key) async {
      final path =
          staticBackground
              ? stills?.values.first
              : AtmosphereMath.resolveStillPath(stills ?? {}, key);
      final image = path == null ? null : await _loadAssetImage(path);

      if (image != null) {
        _drawCover(canvas, image, size);
        image.dispose();
        return;
      }

      final colors =
          AtmosphereMath.fallbackGradients[key] ??
          AtmosphereMath.fallbackGradients[AtmosphereKeys.noon]!;
      final paint =
          ui.Paint()
            ..shader = ui.Gradient.linear(
              ui.Offset(size.width / 2, 0),
              ui.Offset(size.width / 2, size.height),
              colors,
              [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)],
            );
      canvas.drawRect(ui.Offset.zero & size, paint);
    }

    await paintStop(blend.fromKey);
    if (!staticBackground && blend.t > 0) {
      canvas.saveLayer(
        ui.Offset.zero & size,
        ui.Paint()..color = ui.Color.fromRGBO(255, 255, 255, blend.t),
      );
      await paintStop(blend.toKey);
      canvas.restore();
    }
  }

  void _drawCover(ui.Canvas canvas, ui.Image image, ui.Size size) {
    paintImage(
      canvas: canvas,
      rect: ui.Offset.zero & size,
      image: image,
      fit: BoxFit.cover,
    );
  }

  _DigitalPaintStyle _digitalPaintStyle({
    required ClockTheme clockTheme,
    required WidgetTransparentEffects? wt,
    required bool transparentBackground,
    bool outlined = true,
    bool neonDisplay = false,
    int? displayFontWeight,
    required double opticalSize,
  }) {
    // JSON controls the transparent palette; normal widgets use the active
    // light/dark clock theme. Skin IDs must never override configured colors.
    final fill =
        transparentBackground
            ? wt?.digitalFill ?? clockTheme.digitalForeground
            : clockTheme.digitalForeground;
    final caption =
        transparentBackground
            ? wt?.captionFill ?? clockTheme.solarTimeAccent
            : clockTheme.solarTimeAccent;
    final styleWt =
        transparentBackground
            ? wt ?? const WidgetTransparentEffects()
            : WidgetTransparentEffects(dualSilhouette: outlined);
    return _DigitalPaintStyle(
      fill: fill,
      caption: caption,
      wt: styleWt,
      glow: styleWt.hasGlow && !neonDisplay,
      softShadow: !outlined && !transparentBackground && !neonDisplay,
      neonInk: neonDisplay ? NeonDisplayInk(clockTheme) : null,
      displayWeight:
          displayFontWeight == null
              ? neonDisplay
                  ? ui.FontWeight.w400
                  : ui.FontWeight.w600
              : ui
                  .FontWeight
                  .values[(displayFontWeight.clamp(100, 900) ~/ 100) - 1],
      fontVariations:
          displayFontWeight == null
              ? null
              : [
                ui.FontVariation('wght', displayFontWeight.toDouble()),
                ui.FontVariation('opsz', opticalSize.clamp(9, 144)),
              ],
    );
  }

  /// Digital time centered in bezel inset (no hands / no seconds / no SOLAR).
  void _paintDigitalInBezel(
    ui.Canvas canvas,
    ui.Rect clockRect,
    DateTime solarTime,
    _DigitalPaintStyle style,
    WidgetDigital2x2Layout layout, {
    required String digitalFontFamily,
    required double pixelRatio,
  }) {
    final inset = clockRect.width * 0.04;
    final faceRect = clockRect.deflate(inset);
    final c = faceRect.center;
    final r = faceRect.width / 2;
    final hh = solarTime.hour.toString().padLeft(2, '0');
    final mm = solarTime.minute.toString().padLeft(2, '0');

    if (layout == WidgetDigital2x2Layout.inline) {
      final timeStr = '$hh:$mm';
      final nudge = 0.02 * r;
      final center = ui.Offset(c.dx, c.dy - nudge);
      final maxWidth = faceRect.width * 0.78;
      final fontSize = _fitFontSize(
        timeStr,
        maxWidth,
        preferred: r * 0.42,
        min: r * 0.22,
        weight: style.displayWeight,
        fontFamily: digitalFontFamily,
        tabular: true,
        fontVariations: style.fontVariations,
      );
      _drawTextCenteredLegible(
        canvas,
        timeStr,
        center,
        maxWidth,
        style.fill,
        fontSize,
        style.displayWeight,
        digitalFontFamily,
        tabular: true,
        fontVariations: style.fontVariations,
        wt: style.wt,
        softShadow: style.softShadow,
        pixelRatio: pixelRatio,
        glow: style.glow,
        neonInk: style.neonInk,
      );
      return;
    }

    // Stacked HH / mm — middle-anchored block + optical nudge.
    final nudge = 0.035 * r;
    final cPrime = ui.Offset(c.dx, c.dy - nudge);
    final maxWidth = faceRect.width * 0.72;
    final lineH = _fitFontSize(
      hh,
      maxWidth,
      preferred: r * 0.48,
      min: r * 0.26,
      weight: style.displayWeight,
      fontFamily: digitalFontFamily,
      tabular: true,
      fontVariations: style.fontVariations,
    );
    final gap = 0.08 * lineH;
    final yHH = cPrime.dy - (gap / 2 + lineH / 2);
    final yMM = cPrime.dy + (gap / 2 + lineH / 2);

    _drawTextCenteredLegible(
      canvas,
      hh,
      ui.Offset(cPrime.dx, yHH),
      maxWidth,
      style.fill,
      lineH,
      style.displayWeight,
      digitalFontFamily,
      tabular: true,
      fontVariations: style.fontVariations,
      wt: style.wt,
      softShadow: style.softShadow,
      pixelRatio: pixelRatio,
      glow: style.glow,
      neonInk: style.neonInk,
    );
    _drawTextCenteredLegible(
      canvas,
      mm,
      ui.Offset(cPrime.dx, yMM),
      maxWidth,
      style.fill,
      lineH,
      style.displayWeight,
      digitalFontFamily,
      tabular: true,
      fontVariations: style.fontVariations,
      wt: style.wt,
      softShadow: style.softShadow,
      pixelRatio: pixelRatio,
      glow: style.glow,
      neonInk: style.neonInk,
    );
  }

  /// 4×2: `HH:mm` + `SOLAR` caption; whole text block on vertical midline.
  void _paintDigitalBeside(
    ui.Canvas canvas,
    ui.Size size,
    ui.Rect clockRect,
    DateTime solarTime,
    Duration offset,
    _DigitalPaintStyle style, {
    required String digitalFontFamily,
    required String captionFontFamily,
    required double pixelRatio,
  }) {
    final left = clockRect.right + size.width * 0.02;
    final maxWidth = math.max(8.0, size.width - left - size.width * 0.02);
    final timeStr = _formatHms(solarTime);
    final caption = 'SOLAR ${_formatOffset(offset)}';

    final timeSize = _fitFontSize(
      timeStr,
      maxWidth,
      preferred: size.height * 0.22,
      min: size.height * 0.12,
      weight: style.displayWeight,
      fontFamily: digitalFontFamily,
      tabular: true,
      fontVariations: style.fontVariations,
    );
    final captionSize = size.height * 0.10;
    final gap = size.height * 0.04;
    final blockHeight = timeSize + gap + captionSize;
    final blockTop = (size.height - blockHeight) / 2;

    _drawTextLegible(
      canvas,
      timeStr,
      ui.Offset(left, blockTop),
      maxWidth,
      style.fill,
      timeSize,
      style.displayWeight,
      digitalFontFamily,
      tabular: true,
      fontVariations: style.fontVariations,
      wt: style.wt,
      softShadow: style.softShadow,
      pixelRatio: pixelRatio,
      glow: style.glow,
      neonInk: style.neonInk,
    );
    _drawTextLegible(
      canvas,
      caption,
      ui.Offset(left, blockTop + timeSize + gap),
      maxWidth,
      style.caption,
      captionSize,
      style.neonInk == null ? ui.FontWeight.w500 : ui.FontWeight.w400,
      captionFontFamily,
      wt: style.wt,
      softShadow: style.softShadow,
      pixelRatio: pixelRatio,
      glow: style.glow,
      glowOpacityScale: 0.65,
      neonInk: style.neonInk,
    );
  }

  double _fitFontSize(
    String text,
    double maxWidth, {
    required double preferred,
    required double min,
    required ui.FontWeight weight,
    required String fontFamily,
    bool tabular = false,
    List<ui.FontVariation>? fontVariations,
  }) {
    var size = preferred;
    while (size > min) {
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                textAlign: ui.TextAlign.left,
                fontFamily: fontFamily,
                fontSize: size,
                fontWeight: weight,
                maxLines: 1,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: const ui.Color(0xFFFFFFFF),
                fontFamily: fontFamily,
                fontVariations: fontVariations,
                fontFeatures:
                    tabular ? const [ui.FontFeature.tabularFigures()] : null,
              ),
            )
            ..addText(text);
      final paragraph =
          builder.build()..layout(ui.ParagraphConstraints(width: maxWidth * 2));
      if (paragraph.maxIntrinsicWidth <= maxWidth) {
        return size;
      }
      size -= 1.0;
    }
    return min;
  }

  String _formatHms(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    // Widget shows HH:mm only (no seconds) — matches minute-boundary refresh.
    return '${two(t.hour)}:${two(t.minute)}';
  }

  String _formatOffset(Duration offset) {
    final sign = offset.isNegative ? '−' : '+';
    final abs = offset.abs();
    final h = abs.inHours;
    final m = abs.inMinutes % 60;
    final mm = m.toString().padLeft(2, '0');
    return '$sign$h:$mm';
  }

  /// Middle-anchor text: [center] is geometric center of the glyph box.
  void _drawTextCenteredLegible(
    ui.Canvas canvas,
    String text,
    ui.Offset center,
    double maxWidth,
    ui.Color color,
    double fontSize,
    ui.FontWeight weight,
    String fontFamily, {
    bool tabular = false,
    List<ui.FontVariation>? fontVariations,
    WidgetTransparentEffects? wt,
    required double pixelRatio,
    bool glow = false,
    double glowOpacityScale = 1.0,
    bool softShadow = false,
    NeonDisplayInk? neonInk,
  }) {
    final metrics = _measureText(
      text,
      maxWidth,
      fontSize,
      weight,
      fontFamily,
      tabular: tabular,
      fontVariations: fontVariations,
    );
    final origin = ui.Offset(
      center.dx - metrics.width / 2,
      center.dy - metrics.height / 2,
    );
    _drawTextLegible(
      canvas,
      text,
      origin,
      maxWidth,
      color,
      fontSize,
      weight,
      fontFamily,
      tabular: tabular,
      fontVariations: fontVariations,
      wt: wt,
      pixelRatio: pixelRatio,
      glow: glow,
      glowOpacityScale: glowOpacityScale,
      softShadow: softShadow,
      neonInk: neonInk,
    );
  }

  ({double width, double height}) _measureText(
    String text,
    double maxWidth,
    double fontSize,
    ui.FontWeight weight,
    String fontFamily, {
    bool tabular = false,
    List<ui.FontVariation>? fontVariations,
  }) {
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textAlign: ui.TextAlign.left,
              fontFamily: fontFamily,
              fontSize: fontSize,
              fontWeight: weight,
              maxLines: 1,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: const ui.Color(0xFFFFFFFF),
              fontFamily: fontFamily,
              fontVariations: fontVariations,
              fontFeatures:
                  tabular ? const [ui.FontFeature.tabularFigures()] : null,
            ),
          )
          ..addText(text);
    final paragraph =
        builder.build()..layout(ui.ParagraphConstraints(width: maxWidth * 2));
    return (width: paragraph.maxIntrinsicWidth, height: paragraph.height);
  }

  void _drawTextLegible(
    ui.Canvas canvas,
    String text,
    ui.Offset origin,
    double maxWidth,
    ui.Color color,
    double fontSize,
    ui.FontWeight weight,
    String fontFamily, {
    bool tabular = false,
    List<ui.FontVariation>? fontVariations,
    WidgetTransparentEffects? wt,
    required double pixelRatio,
    bool glow = false,
    double glowOpacityScale = 1.0,
    bool softShadow = false,
    NeonDisplayInk? neonInk,
  }) {
    if (softShadow) {
      final blur = 2.0 * pixelRatio;
      canvas.saveLayer(
        ui.Rect.fromLTWH(
          origin.dx - blur * 3,
          origin.dy - blur * 3,
          maxWidth + blur * 6,
          fontSize * 1.8 + blur * 6,
        ),
        ui.Paint()..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, blur),
      );
      _drawText(
        canvas,
        text,
        origin + ui.Offset(0, pixelRatio * .4),
        maxWidth,
        color.computeLuminance() > .4
            ? const ui.Color(0xA0000000)
            : const ui.Color(0x70FFFFFF),
        fontSize,
        weight,
        fontFamily,
        tabular: tabular,
        fontVariations: fontVariations,
      );
      canvas.restore();
    }

    // Optional JSON glow stays local to the glyphs.
    if (glow && wt != null && wt.hasGlow) {
      final blur = wt.glowBlurDp * pixelRatio;
      final glowColor = (wt.glowColor ?? color).withOpacity(
        wt.glowOpacity * glowOpacityScale,
      );
      canvas.saveLayer(
        ui.Rect.fromLTWH(
          origin.dx - blur * 2,
          origin.dy - blur * 2,
          maxWidth + blur * 4,
          fontSize * 1.6 + blur * 4,
        ),
        ui.Paint()..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, blur),
      );
      _drawText(
        canvas,
        text,
        origin,
        maxWidth,
        glowColor,
        fontSize,
        weight,
        fontFamily,
        tabular: tabular,
        fontVariations: fontVariations,
      );
      canvas.restore();
    }

    final dual = wt != null && wt.dualSilhouette;
    if (dual) {
      // Dark understroke ~80% black @ ~2dp; light ~30% white @ ~1dp.
      final darkR = 2.0 * pixelRatio;
      final lightR = 1.0 * pixelRatio;
      const dark = ui.Color(0xCC000000);
      const light = ui.Color(0x4DFFFFFF);
      for (final o in _ringOffsets(darkR)) {
        _drawText(
          canvas,
          text,
          origin + o,
          maxWidth,
          dark,
          fontSize,
          weight,
          fontFamily,
          tabular: tabular,
          fontVariations: fontVariations,
        );
      }
      for (final o in _ringOffsets(lightR)) {
        _drawText(
          canvas,
          text,
          origin + o,
          maxWidth,
          light,
          fontSize,
          weight,
          fontFamily,
          tabular: tabular,
          fontVariations: fontVariations,
        );
      }
    }

    _drawText(
      canvas,
      text,
      origin,
      maxWidth,
      color,
      fontSize,
      weight,
      fontFamily,
      tabular: tabular,
      fontVariations: fontVariations,
      neonInk: neonInk,
    );
  }

  void _drawText(
    ui.Canvas canvas,
    String text,
    ui.Offset origin,
    double maxWidth,
    ui.Color color,
    double fontSize,
    ui.FontWeight weight,
    String fontFamily, {
    bool tabular = false,
    List<ui.FontVariation>? fontVariations,
    NeonDisplayInk? neonInk,
  }) {
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textAlign: ui.TextAlign.left,
              fontFamily: fontFamily,
              fontSize: fontSize,
              fontWeight: weight,
              maxLines: 1,
              // Never ellipsize solar HH:mm — caller must fit font/column.
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: neonInk == null ? color : null,
              foreground:
                  neonInk == null
                      ? null
                      : (ui.Paint()
                        ..shader = neonInk.shader(
                          ui.Rect.fromLTWH(0, 0, maxWidth, fontSize),
                        )),
              shadows: neonInk?.shadows(fontSize),
              fontFamily: fontFamily,
              fontVariations: fontVariations,
              fontFeatures:
                  tabular ? const [ui.FontFeature.tabularFigures()] : null,
            ),
          )
          ..addText(text);
    final paragraph =
        builder.build()..layout(ui.ParagraphConstraints(width: maxWidth));
    if (neonInk == null) {
      canvas.drawParagraph(paragraph, origin);
    } else {
      // Shader coordinates are paragraph-local, independent of the clock's
      // position in the bitmap. Keep measurement and glyph drawing identical.
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.drawParagraph(paragraph, ui.Offset.zero);
      canvas.restore();
    }
  }

  List<ui.Offset> _ringOffsets(double r) {
    if (r <= 0) return const [];
    // 8-neighbor ring for silhouette without a full blur pass.
    return [
      ui.Offset(-r, 0),
      ui.Offset(r, 0),
      ui.Offset(0, -r),
      ui.Offset(0, r),
      ui.Offset(-r * 0.75, -r * 0.75),
      ui.Offset(r * 0.75, -r * 0.75),
      ui.Offset(-r * 0.75, r * 0.75),
      ui.Offset(r * 0.75, r * 0.75),
    ];
  }

  Future<ui.Image?> _loadAssetImage(String assetPath) async {
    try {
      final data = await SkinAssets.load(assetPath);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      try {
        final frame = await codec.getNextFrame();
        return frame.image;
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }
}

class _DigitalPaintStyle {
  final ui.Color fill;
  final ui.Color caption;
  final WidgetTransparentEffects wt;
  final bool glow;
  final bool softShadow;
  final ui.FontWeight displayWeight;
  final List<ui.FontVariation>? fontVariations;
  final NeonDisplayInk? neonInk;

  const _DigitalPaintStyle({
    required this.fill,
    required this.caption,
    required this.wt,
    required this.glow,
    required this.softShadow,
    required this.displayWeight,
    this.fontVariations,
    this.neonInk,
  });
}
