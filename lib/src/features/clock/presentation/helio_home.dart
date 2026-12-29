// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/location/presentation/solar_location_map.dart';
import 'clock_readability.dart';
import 'neon_display_text.dart';
import 'skin_text.dart';

PreferredSizeWidget helioOverlayAppBar({
  required BuildContext context,
  required VoidCallback onSettings,
  VoidCallback? onRefresh,
  bool isLoading = false,
  bool readabilityPanels = true,
}) {
  final palette = ClockReadability(Theme.of(context).colorScheme);
  final onBg = palette.foreground;
  return AppBar(
    elevation: 0,
    backgroundColor: readabilityPanels ? palette.surface : Colors.transparent,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    foregroundColor: onBg,
    automaticallyImplyLeading: false,
    titleSpacing: 16,
    title:
        onRefresh == null
            ? null
            : Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon:
                    isLoading
                        ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: onBg,
                          ),
                        )
                        : Icon(Icons.refresh, size: 24, color: onBg),
                onPressed: isLoading ? null : onRefresh,
                tooltip: 'Refresh',
              ),
            ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: IconButton(
          style:
              readabilityPanels
                  ? null
                  : IconButton.styleFrom(
                    backgroundColor: palette.surface.withAlpha(205),
                    foregroundColor: onBg,
                  ),
          icon: Icon(Icons.settings_outlined, size: 24, color: onBg),
          onPressed: onSettings,
          tooltip: 'Settings',
        ),
      ),
    ],
  );
}

class HelioAnalog extends StatelessWidget {
  final DateTime time;
  final double size;
  final ClockTheme theme;
  final String clockFace;
  final String? clockFaceImage;
  final CustomPainter? backgroundPainter;
  final SkinEffects? effects;
  final SkinComponents? components;
  final String? displayFontFamily;
  final bool smoothSeconds;
  final bool running;
  final ValueNotifier<DateTime>? syncedTime;

  final SolarArc? solarArc;

  const HelioAnalog({
    this.solarArc,
    super.key,
    required this.time,
    required this.size,
    required this.theme,
    required this.clockFace,
    this.clockFaceImage,
    this.backgroundPainter,
    this.effects,
    this.components,
    this.displayFontFamily,
    this.smoothSeconds = false,
    this.running = true,
    this.syncedTime,
  });

  @override
  Widget build(BuildContext context) {
    const curve = Cubic(0.16, 1.0, 0.3, 1.0);
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 480),
      curve: curve,
      tween: Tween(begin: 0, end: 1),
      builder: (context, value, child) {
        final scale = 0.94 + 0.06 * value;
        return Transform.scale(
          scale: scale,
          child: Opacity(opacity: value, child: child),
        );
      },
      child: AnalogClock(
        solarArc: solarArc,
        minimalStyle: effects?.minimalStyle,
        time: time,
        size: size,
        clockTheme: theme,
        clockFace: clockFace,
        backgroundPainter: backgroundPainter,
        clockFaceImage: clockFaceImage,
        handStyle: effects?.handStyle ?? 'instrument',
        numeralStyle: effects?.numeralStyle ?? 'arabic',
        glowMaxOpacity: effects?.glowMaxOpacity ?? 0.15,
        displayFontFamily: displayFontFamily,
        components: components,
        bezelReplacesBorder: effects?.bezelReplacesBorder ?? false,
        smoothSeconds: smoothSeconds,
        running: running,
        syncedTime: syncedTime,
      ),
    );
  }
}

class HelioDigitalSolar extends StatelessWidget {
  final DateTime? solarTime;
  final bool loading;
  final ClockTheme clockTheme;
  final SkinTypography typography;
  final bool readabilityPanels;
  final bool compact;
  final bool outlinedReadouts;
  final bool neonDisplay;
  final ClockReadability? readability;

  const HelioDigitalSolar({
    super.key,
    required this.solarTime,
    required this.loading,
    required this.clockTheme,
    required this.typography,
    this.readabilityPanels = true,
    this.compact = false,
    this.outlinedReadouts = true,
    this.neonDisplay = false,
    this.readability,
  });

  @override
  Widget build(BuildContext context) {
    // Iris QA: loading alone must show em-dash even when caller passes a non-null clock.
    final text =
        loading
            ? '——:——:——'
            : DateFormat('HH:mm:ss').format(solarTime ?? DateTime.now());
    final palette =
        readability ??
        ClockReadability(
          Theme.of(context).colorScheme,
          panels: readabilityPanels,
          atmosphereForeground: clockTheme.digitalForeground,
        );
    final fg = palette.foreground;
    final outlined = !readabilityPanels && outlinedReadouts;
    final shadows =
        !readabilityPanels && !outlinedReadouts
            ? ClockReadability.softTextShadows(fg)
            : null;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final fontSize =
                compact
                    ? (constraints.maxWidth < 200
                        ? 28.0
                        : constraints.maxWidth < 300
                        ? 32.0
                        : 40.0)
                    : (constraints.maxWidth < 300 ? 40.0 : 52.0);
            final style = TextStyle(
              fontFamily:
                  typography.displayFontFamily ??
                  (neonDisplay ? 'ChronoNeon' : null) ??
                  (outlinedReadouts ? 'Fraunces' : typography.fontFamily),
              fontWeight:
                  outlinedReadouts && !neonDisplay
                      ? FontWeight.w600
                      : typography.headingWeight,
              // A variable face may declare Black as its default instance.
              // Request the configured weight and display optical size directly.
              fontVariations:
                  outlinedReadouts || neonDisplay
                      ? null
                      : [
                        FontVariation(
                          'wght',
                          typography.headingWeight.value.toDouble(),
                        ),
                        FontVariation('opsz', fontSize),
                      ],
              fontSize: fontSize,
              height: 1.05,
              letterSpacing: 0,
              color: fg,
              shadows: shadows,
              fontFeatures: const [
                FontFeature.tabularFigures(),
                FontFeature.liningFigures(),
              ],
            );
            final measure = TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            final fits = measure.width <= constraints.maxWidth;
            measure.dispose();
            Widget digits(String value, TextStyle digitStyle) =>
                neonDisplay
                    ? NeonDisplayText(
                      value,
                      style: digitStyle,
                      clockTheme: clockTheme,
                      scenic: !readabilityPanels,
                    )
                    : SkinText(value, outlined: outlined, style: digitStyle);
            return Semantics(
              label:
                  loading
                      ? 'Solar time: waiting for location'
                      : 'Solar time $text',
              excludeSemantics: true,
              child:
                  fits
                      ? digits(text, style)
                      : Column(
                        children: [
                          digits(loading ? '—:—' : text.substring(0, 5), style),
                          digits(
                            loading ? '——' : '${text.substring(6)} s',
                            style.copyWith(fontSize: 24),
                          ),
                        ],
                      ),
            );
          },
        ),
        const SizedBox(height: 8),
        if (neonDisplay)
          NeonDisplayText(
            'SOLAR TIME',
            clockTheme: clockTheme,
            scenic: !readabilityPanels,
            style: TextStyle(
              fontFamily: typography.displayFontFamily ?? 'ChronoNeon',
              fontWeight: typography.headingWeight,
              fontSize: 14,
              letterSpacing: 2.6,
              color: fg,
            ),
          )
        else
          SkinText(
            'SOLAR TIME',
            outlined: outlined,
            style: TextStyle(
              fontFamily: typography.fontFamily,
              fontWeight:
                  outlinedReadouts ? FontWeight.w500 : typography.bodyWeight,
              fontSize: 14,
              letterSpacing: outlinedReadouts ? 2 : 2.6,
              color: fg,
              shadows: shadows,
            ),
          ),
      ],
    );
  }
}

class HelioMetaLines extends StatelessWidget {
  final String? offset;
  final bool showLocal;
  final DateTime localTime;
  final String? coords;
  final String? error;
  final bool fixedTime;
  final ClockTheme clockTheme;
  final SkinTypography typography;
  final bool readabilityPanels;
  final bool outlinedReadouts;
  final bool offsetBadge;
  final ClockReadability? readability;

  const HelioMetaLines({
    super.key,
    required this.offset,
    required this.showLocal,
    required this.localTime,
    required this.coords,
    required this.error,
    required this.fixedTime,
    required this.clockTheme,
    required this.typography,
    this.readabilityPanels = true,
    this.outlinedReadouts = true,
    this.offsetBadge = false,
    this.readability,
  });

  @override
  Widget build(BuildContext context) {
    final palette =
        readability ??
        ClockReadability(
          Theme.of(context).colorScheme,
          panels: readabilityPanels,
          atmosphereForeground: clockTheme.digitalForeground,
          atmosphereAccent: clockTheme.solarTimeAccent,
        );
    final onBg = palette.foreground;
    final outlined = !readabilityPanels && outlinedReadouts;
    List<Shadow>? shadows(Color color) =>
        !readabilityPanels && !outlinedReadouts
            ? ClockReadability.softTextShadows(color)
            : null;
    final children = <Widget>[];

    if (offset != null) {
      final offsetText = SkinText(
        offset!,
        outlined: outlined,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: typography.fontFamily,
          fontWeight: FontWeight.w500,
          fontSize: 16,
          letterSpacing: 0,
          color: palette.accent,
          shadows: shadows(palette.accent),
          fontFeatures: const [
            FontFeature.tabularFigures(),
            FontFeature.liningFigures(),
          ],
        ),
      );
      children.add(
        offsetBadge
            ? Container(
              key: const ValueKey('solar-offset-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color:
                    readabilityPanels
                        ? palette.surface
                        : palette.panelSurface.withAlpha(46),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: palette.accent, width: .8),
              ),
              child: offsetText,
            )
            : offsetText,
      );
    }

    if (fixedTime) {
      children.add(const SizedBox(height: 8));
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.accent, width: 1),
          ),
          child: SkinText(
            'FIXED TIME',
            outlined: outlined,
            style: TextStyle(
              fontFamily: typography.fontFamily,
              fontWeight: FontWeight.w500,
              fontSize: 14,
              letterSpacing: 1,
              color: palette.accent,
              shadows: shadows(palette.accent),
            ),
          ),
        ),
      );
    }

    if (showLocal) {
      children.add(const SizedBox(height: 8));
      children.add(
        SkinText(
          'Local  ${DateFormat('HH:mm:ss').format(localTime)}',
          outlined: outlined,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: typography.fontFamily,
            fontWeight:
                outlinedReadouts ? FontWeight.w400 : typography.bodyWeight,
            fontSize: outlinedReadouts ? 16 : 15,
            letterSpacing: 0,
            color: onBg,
            shadows: shadows(onBg),
            fontFeatures: const [
              FontFeature.tabularFigures(),
              FontFeature.liningFigures(),
            ],
          ),
        ),
      );
    }

    if (coords != null) {
      children.add(const SizedBox(height: 8));
      children.add(
        SkinText(
          coords!,
          outlined: outlined,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: typography.fontFamily,
            fontWeight:
                outlinedReadouts ? FontWeight.w400 : typography.bodyWeight,
            fontSize: outlinedReadouts ? 16 : 13,
            letterSpacing: 0,
            color: onBg,
            shadows: shadows(onBg),
          ),
        ),
      );
    }

    if (error != null) {
      children.add(const SizedBox(height: 8));
      children.add(
        SkinText(
          error!,
          outlined: outlined,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: typography.fontFamily,
            fontWeight: FontWeight.w500,
            fontSize: 16,
            color: palette.error,
            shadows: shadows(palette.error),
          ),
        ),
      );
    }

    return Column(children: children);
  }
}

class HelioGlassFab extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color borderColor;
  final Color iconColor;
  final Color fill;
  final Widget? child;
  final String? tooltip;

  const HelioGlassFab({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.borderColor,
    required this.iconColor,
    required this.fill,
    this.child,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: iconColor,
          side: BorderSide(color: borderColor),
        ),
        icon: child ?? Icon(icon, size: 22),
      ),
    );
  }
}

Widget helioMap({
  required double latitude,
  required double longitude,
  int retryRevision = 0,
}) => SolarLocationMap(
  latitude: latitude,
  longitude: longitude,
  retryRevision: retryRevision,
  attribution: solarMapAttribution(),
);

/// Credits open outside the clipped map, including on a short pinned map.
Widget solarMapAttribution() => Align(
  alignment: Alignment.bottomLeft,
  child: Builder(
    builder:
        (context) => Padding(
          padding: const EdgeInsets.all(4),
          child: IconButton(
            tooltip: 'Map credits',
            style: IconButton.styleFrom(
              minimumSize: const Size(48, 48),
              maximumSize: const Size(48, 48),
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surface.withAlpha(248),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            icon: const Icon(Icons.info_outline),
            onPressed:
                () => showDialog<void>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        scrollable: true,
                        title: const Text('Map credits'),
                        content: const SelectableText(
                          '© OpenStreetMap contributors\n'
                          'openstreetmap.org/copyright\n\n'
                          'Map display: flutter_map',
                        ),
                        actions: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                ),
          ),
        ),
  ),
);
