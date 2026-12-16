// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
import 'package:solar_time/src/features/settings/presentation/about_solar_time_page.dart';
import '../application/solar_day_calculator.dart';
import '../domain/solar_day.dart';

/// A local civil day uses consecutive calendar midnights, not a fixed 24 hours.
({DateTime startUtc, DateTime endUtc}) deviceDayBounds(DateTime instant) {
  final local = instant.toLocal();
  return (
    startUtc: DateTime(local.year, local.month, local.day).toUtc(),
    endUtc: DateTime(local.year, local.month, local.day + 1).toUtc(),
  );
}

class TodayPage extends StatefulWidget {
  final ClockController clock;
  final AppSkin skin;

  /// Navigation compatibility: Today always uses its own readable surfaces.
  final bool readabilityPanels;
  final SolarDayCalculator? calculator;

  const TodayPage({
    super.key,
    required this.clock,
    required this.skin,
    this.readabilityPanels = false,
    this.calculator,
  });

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late SolarDayCalculator _calculator;
  SolarDayResult? _day;
  String? _failure;

  @override
  void initState() {
    super.initState();
    _calculator = widget.calculator ?? SolarDayCalculator();
    _updateDay();
    widget.clock.addListener(_onClockChanged);
  }

  @override
  void didUpdateWidget(covariant TodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) {
      oldWidget.clock.removeListener(_onClockChanged);
      widget.clock.addListener(_onClockChanged);
      _day = null;
      _updateDay();
    }
  }

  void _onClockChanged() => setState(_updateDay);

  void _updateDay() {
    final location = widget.clock.activeLocation;
    if (location == null) {
      _day = null;
      _failure = null;
      return;
    }
    final bounds = deviceDayBounds(widget.clock.civilTime);
    final previous = _day?.input;
    if (previous != null &&
        previous.latitude == location.latitude &&
        previous.longitude == location.longitude &&
        previous.dayStartUtc == bounds.startUtc &&
        previous.dayEndUtc == bounds.endUtc) {
      return;
    }
    try {
      _day = _calculator.calculate(
        SolarDayInput(
          latitude: location.latitude,
          longitude: location.longitude,
          dayStartUtc: bounds.startUtc,
          dayEndUtc: bounds.endUtc,
        ),
      );
      _failure = null;
    } on ArgumentError {
      _day = null;
      _failure = 'Sun events are unavailable for this location or date.';
    }
  }

  @override
  void dispose() {
    widget.clock.removeListener(_onClockChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ThemeService.getSkinConfiguration(widget.skin);
    final theme = ThemeService.getClockTheme(
      widget.skin,
      Theme.of(context).brightness,
    );
    final palette = ClockReadability(
      Theme.of(context).colorScheme,
      panels: true,
      atmosphereForeground: theme.digitalForeground,
      atmosphereAccent: theme.solarTimeAccent,
    );
    final civil = widget.clock.civilTime.toLocal();
    final solar = widget.clock.solarTime;
    final location = widget.clock.activeLocation;
    final day = _day;
    Widget text(String value, {double size = 16, bool accent = false}) =>
        SkinText(
          value,
          outlined: false,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontFamily: config.typography.fontFamily,
            fontSize: size,
            color: accent ? palette.accent : palette.foreground,
          ),
        );
    Widget panel(Widget child) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Color.lerp(
          palette.panelSurface,
          theme.solarTimeAccent,
          .04,
        )!.withAlpha(248),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.accent.withAlpha(100)),
      ),
      child: child,
    );
    Widget event(String label, List<DateTime> events) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        text(label, accent: true),
        const SizedBox(height: 8),
        if (events.isEmpty) text('No event in this day', size: 18),
        for (final event in events) ...[
          text(_time(event.toLocal()), size: 30),
          text(_zone(event.toLocal()), size: 14),
        ],
      ],
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: palette.panelSurface,
      appBar: AppBar(
        title: text('Today', size: 20),
        leading: BackButton(
          style: IconButton.styleFrom(
            backgroundColor: palette.panelSurface.withAlpha(230),
            foregroundColor: ClockReadability.readable(
              palette.foreground,
              palette.panelSurface,
            ),
          ),
        ),
        backgroundColor: palette.panelSurface.withAlpha(248),
        foregroundColor: palette.foreground,
        elevation: 0,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (config.effects?.solidBackground == true)
            ColoredBox(
              color: config.getColors(Theme.of(context).brightness).background,
            )
          else
            AtmosphereBackdrop(
              stills: config.atmosphere ?? const {},
              backgroundImage: config.backgroundImage,
              fixedScene: config.effects?.fixedScene,
              solarHour: solar == null ? null : solar.hour + solar.minute / 60,
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  key: const ValueKey('today-scroll'),
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    kToolbarHeight + 16,
                    16,
                    24,
                  ),
                  children: [
                    panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          text(
                            MaterialLocalizations.of(
                              context,
                            ).formatFullDate(civil),
                            size: 24,
                          ),
                          const SizedBox(height: 8),
                          text('Device time · ${_zone(civil)}', size: 14),
                          if (widget.clock.isFixedTimeMode)
                            text('Fixed time', accent: true),
                          const SizedBox(height: 16),
                          text(
                            location?.name ??
                                (location == null
                                    ? 'No location selected'
                                    : 'Selected location'),
                            size: 20,
                          ),
                          if (location != null)
                            text(
                              '${location.latitude.toStringAsFixed(4)}°, ${location.longitude.toStringAsFixed(4)}°',
                              size: 14,
                            ),
                          if (widget.clock.notice != null)
                            text(widget.clock.notice!, size: 14),
                        ],
                      ),
                    ),
                    if (location == null)
                      panel(
                        text(
                          widget.clock.loading
                              ? 'Waiting for location…'
                              : 'Choose a location in the clock to see today’s sun events.',
                        ),
                      ),
                    if (location != null) ...[
                      if (_failure != null) panel(text(_failure!)),
                      if (day != null) ...[
                        panel(
                          Wrap(
                            spacing: 40,
                            runSpacing: 16,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  text('Device clock', accent: true),
                                  text(_time(civil, seconds: true), size: 28),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  text('Solar clock', accent: true),
                                  text(
                                    solar == null
                                        ? '—'
                                        : _time(solar, seconds: true),
                                    size: 28,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        panel(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              text('Today’s timeline · device time', size: 20),
                              const SizedBox(height: 8),
                              Semantics(
                                label:
                                    'Daylight timeline. ${_condition(day.condition)}. '
                                    'Daylight ${_duration(day.daylightDuration)}.',
                                child: SizedBox(
                                  height: 76,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    key: const ValueKey('solar-day-timeline'),
                                    painter: SolarDayTimelinePainter(
                                      day: day,
                                      nowUtc: civil.toUtc(),
                                      accent: palette.accent,
                                      foreground: palette.foreground,
                                    ),
                                  ),
                                ),
                              ),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  for (final entry in const [
                                    (Icons.arrow_drop_up, 'Sunrise'),
                                    (Icons.circle, 'Solar noon'),
                                    (Icons.arrow_drop_down, 'Sunset'),
                                    (Icons.vertical_align_center, 'Now'),
                                  ])
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          entry.$1,
                                          size: 14,
                                          color: palette.foreground,
                                        ),
                                        const SizedBox(width: 3),
                                        Flexible(
                                          child: Text(
                                            entry.$2,
                                            style: TextStyle(
                                              fontFamily:
                                                  config.typography.fontFamily,
                                              fontSize: 14,
                                              color: palette.foreground,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              text('00:00 → 00:00 next day', size: 14),
                              text(
                                'Daylight · ${_duration(day.daylightDuration)}',
                                size: 22,
                                accent: true,
                              ),
                              text(_condition(day.condition), size: 14),
                              if (day.input.dayEndUtc.difference(
                                    day.input.dayStartUtc,
                                  ) !=
                                  const Duration(hours: 24))
                                text(
                                  'This device day spans ${_duration(day.input.dayEndUtc.difference(day.input.dayStartUtc))} across an offset change.',
                                  size: 14,
                                ),
                            ],
                          ),
                        ),
                        panel(
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final scale =
                                  MediaQuery.textScalerOf(context).scale(16) /
                                  16;
                              final columns =
                                  constraints.maxWidth >= 650 && scale <= 1.5
                                      ? 3
                                      : 1;
                              final width =
                                  (constraints.maxWidth - 24 * (columns - 1)) /
                                  columns;
                              return Wrap(
                                spacing: 24,
                                runSpacing: 24,
                                children: [
                                  SizedBox(
                                    width: width,
                                    child: event('Sunrise', day.sunrisesUtc),
                                  ),
                                  SizedBox(
                                    width: width,
                                    child: event(
                                      'Solar noon',
                                      day.solarNoonsUtc,
                                    ),
                                  ),
                                  SizedBox(
                                    width: width,
                                    child: event('Sunset', day.sunsetsUtc),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        panel(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              text(
                                'Times shown in your device time zone',
                                size: 18,
                              ),
                              const SizedBox(height: 8),
                              text(
                                'This applies to remote locations too. Sunrise and sunset are approximate.',
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    panel(
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: palette.accent,
                        ),
                        onPressed:
                            () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder:
                                    (_) =>
                                        AboutSolarTimePage(skin: widget.skin),
                              ),
                            ),
                        icon: const Icon(Icons.info_outline),
                        label: const Text(AppBrand.aboutTitle),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _time(DateTime value, {bool seconds = false}) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}'
    '${seconds ? ':${value.second.toString().padLeft(2, '0')}' : ''}';

String _zone(DateTime local) {
  final offset = local.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  return '${local.timeZoneName} · UTC${offset.isNegative ? '−' : '+'}'
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';
}

String _duration(Duration value) =>
    '${value.inHours} h ${value.inMinutes.remainder(60)} min';
String _condition(SolarDayCondition condition) => switch (condition) {
  SolarDayCondition.normal => 'Sunrise to sunset within this device day.',
  SolarDayCondition.polarDay =>
    'Polar day · the Sun stays above the sunrise threshold.',
  SolarDayCondition.polarNight =>
    'Polar night · the Sun stays below the sunrise threshold.',
  SolarDayCondition.partial => 'Some sun events fall outside this device day.',
};

class SolarDayTimelinePainter extends CustomPainter {
  final SolarDayResult day;
  final DateTime nowUtc;
  final Color accent;
  final Color foreground;
  SolarDayTimelinePainter({
    required this.day,
    required this.nowUtc,
    required this.accent,
    required this.foreground,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final edge =
        foreground.computeLuminance() < .4
            ? const Color(0xFFF7F5EF)
            : const Color(0xFF0A111C);
    final total =
        day.input.dayEndUtc.difference(day.input.dayStartUtc).inMicroseconds;
    double x(DateTime time) =>
        6 +
        (size.width - 12) *
            (time.difference(day.input.dayStartUtc).inMicroseconds / total)
                .clamp(0, 1);
    final rect = Rect.fromLTWH(
      6,
      32,
      (size.width - 12).clamp(0, double.infinity),
      12,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = foreground.withAlpha(80),
    );
    for (final interval in day.daylightIntervals) {
      canvas.drawRect(
        Rect.fromLTRB(x(interval.startUtc), 32, x(interval.endUtc), 44),
        Paint()..color = accent,
      );
    }
    for (final event in [
      ...day.sunrisesUtc,
      ...day.solarNoonsUtc,
      ...day.sunsetsUtc,
    ]) {
      canvas.drawLine(
        Offset(x(event), 25),
        Offset(x(event), 51),
        Paint()
          ..color = edge
          ..strokeWidth = 4,
      );
      canvas.drawLine(
        Offset(x(event), 25),
        Offset(x(event), 51),
        Paint()
          ..color = foreground
          ..strokeWidth = 2,
      );
    }
    for (final event in day.sunrisesUtc) {
      canvas.drawCircle(Offset(x(event), 21), 6, Paint()..color = edge);
      canvas.drawPath(
        Path()
          ..moveTo(x(event), 17)
          ..lineTo(x(event) - 4, 24)
          ..lineTo(x(event) + 4, 24)
          ..close(),
        Paint()..color = foreground,
      );
    }
    for (final event in day.solarNoonsUtc) {
      canvas.drawCircle(Offset(x(event), 20), 5.5, Paint()..color = edge);
      canvas.drawCircle(Offset(x(event), 20), 4, Paint()..color = foreground);
    }
    for (final event in day.sunsetsUtc) {
      canvas.drawCircle(Offset(x(event), 20), 6, Paint()..color = edge);
      canvas.drawPath(
        Path()
          ..moveTo(x(event), 24)
          ..lineTo(x(event) - 4, 17)
          ..lineTo(x(event) + 4, 17)
          ..close(),
        Paint()..color = foreground,
      );
    }
    final now = x(nowUtc);
    canvas.drawLine(
      Offset(now, 14),
      Offset(now, 62),
      Paint()
        ..color = edge
        ..strokeWidth = 5,
    );
    canvas.drawLine(
      Offset(now, 14),
      Offset(now, 62),
      Paint()
        ..color = foreground
        ..strokeWidth = 3,
    );
    canvas.drawCircle(Offset(now, 14), 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant SolarDayTimelinePainter oldDelegate) =>
      oldDelegate.day != day ||
      oldDelegate.nowUtc != nowUtc ||
      oldDelegate.accent != accent ||
      oldDelegate.foreground != foreground;
}
