// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../solar_day/application/solar_day_calculator.dart';
import '../../../core/skin_packages/skin_package_validator.dart';
import '../../../core/theme/theme_service.dart';
import '../../../platform/home_widget/widget_bitmap_renderer.dart';

/// Uses the actual Android widget bitmap renderer, without launcher scheduling.
class CreatorWidgetPreview extends StatefulWidget {
  final ValidatedSkinPackage package;
  final DateTime time;
  final Brightness brightness;
  final String face;
  final bool transparent;
  const CreatorWidgetPreview({
    super.key,
    required this.package,
    required this.time,
    required this.brightness,
    required this.face,
    required this.transparent,
  });
  @override
  State<CreatorWidgetPreview> createState() => _CreatorWidgetPreviewState();
}

class _CreatorWidgetPreviewState extends State<CreatorWidgetPreview> {
  late final Future<List<Uint8List>> _images = _render();

  Future<List<Uint8List>> _render() async {
    final config = widget.package.config.toSkinConfiguration();
    final theme = ThemeService.getClockTheme(config.skin, widget.brightness);
    return Future.wait([
      for (final mode in ['analog', 'digital', 'wide'])
        const WidgetBitmapRenderer().renderPng(
          logicalSize:
              mode == 'wide'
                  ? const ui.Size(360, 180)
                  : const ui.Size(180, 180),
          solarTime: widget.time,
          solarArc: SolarDayCalculator.previewArc(widget.time),
          offset: const Duration(minutes: -44),
          clockTheme: theme,
          atmosphereStills: config.atmosphere,
          bezelImagePath: config.components?.bezelImage,
          showAtmosphere: true,
          transparentBackground: widget.transparent,
          backgroundColor: config.getColors(widget.brightness).background,
          showDigital: mode != 'analog',
          showHands: mode != 'digital',
          digitalInBezel: mode == 'digital',
          skinId: config.skin.id,
          effects: config.effects,
          components: config.components,
          clockFace: widget.face,
          clockFaceImagePath: config.clockFaceImage,
          backgroundImagePath: config.backgroundImage,
          handStyle: config.effects?.handStyle,
          fontFamily: config.typography.fontFamily,
          displayFontFamily: config.typography.displayFontFamily,
          displayFontWeight: (config.typography.headingWeight.index + 1) * 100,
          pixelRatio: 1.5,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Uint8List>>(
    future: _images,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Text('Widget preview: ${snapshot.error}');
      final images = snapshot.data;
      if (images == null) {
        return const SizedBox(
          height: 300,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 2; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: ColoredBox(
                      color: const Color(0xFF586777),
                      child: Image.memory(
                        images[i],
                        semanticLabel:
                            i == 0
                                ? 'Analog widget preview'
                                : 'Digital widget preview',
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(6),
            child: ColoredBox(
              color: const Color(0xFF586777),
              child: Image.memory(
                images[2],
                semanticLabel: 'Wide widget preview',
              ),
            ),
          ),
        ],
      );
    },
  );
}
