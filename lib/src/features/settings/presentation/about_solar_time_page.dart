// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/clock_readability.dart';

/// Plain-language context shared by Settings and Today.
class AboutSolarTimePage extends StatelessWidget {
  final AppSkin skin;

  const AboutSolarTimePage({super.key, this.skin = AppSkin.helio});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clockTheme = ThemeService.getClockTheme(
      skin,
      Theme.of(context).brightness,
    );
    final surface =
        Color.lerp(scheme.surface, clockTheme.solarTimeAccent, .04)!;
    final foreground = ClockReadability.readable(scheme.onSurface, surface);
    final accent = ClockReadability.readable(
      clockTheme.solarTimeAccent,
      surface,
    );
    Widget section(String title, String body) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: TextStyle(fontSize: 16, height: 1.45, color: foreground),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: (MediaQuery.textScalerOf(context).scale(20) * 2.4).clamp(
          56.0,
          104.0,
        ),
        title: const Text(
          AppBrand.name,
          maxLines: 2,
          style: TextStyle(fontSize: 20, height: 1.2),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            key: const ValueKey('about-solar-time-scroll'),
            padding: const EdgeInsets.all(16),
            children: [
              const _LampetiaIntroduction(),
              section(
                'A clock that follows the Sun',
                'Solar time describes the Sun’s daily progress at your chosen location. '
                    'Around 12:00 solar time, the Sun crosses the local meridian: this is solar noon. '
                    'The main solar clock shows this local solar time. It can differ from the clock on your phone.',
              ),
              section(
                'Solar time and civil time',
                'Civil time is the shared clock used for work, travel and daily appointments. '
                    'It follows a time zone chosen by governments, often shared across a large region. '
                    'Solar time changes with longitude: moving one degree east advances it by about four minutes. '
                    'Places in the same civil time zone can therefore have different solar times.',
              ),
              section(
                'Why the difference changes through the year',
                'Earth’s orbit is slightly elliptical and its axis is tilted. Together these make the Sun '
                    'run a little ahead of or behind a perfectly even clock during the year. '
                    'This seasonal difference is called the equation of time; it is roughly a quarter of an hour '
                    'in either direction. The app combines it with longitude to calculate solar time. '
                    'Latitude and season also affect the Sun’s path and how long daylight lasts.',
              ),
              section(
                'Your device’s time zone and daylight saving',
                'The device clock and Today’s event times use your device’s current local time zone. '
                    'This includes the device’s rules for daylight saving time. Selecting a remote location '
                    'does not switch the device time zone: its sunrise may be shown during your afternoon or night. '
                    'Solar time itself does not jump forward or backward for daylight saving. '
                    'Fixed time mode lets you explore a chosen date and time without waiting for the live clock.',
              ),
              section(
                'Sunrise, solar noon and sunset',
                'Sunrise and sunset are estimated moments when the Sun reaches a conventional horizon threshold. '
                    'Solar noon is when it crosses the local meridian, usually near its highest daily position. '
                    'It need not be 12:00 on your device clock, nor exactly halfway between sunrise and sunset. '
                    'Today groups events between two consecutive midnights in the device time zone. '
                    'On a daylight saving change, that civil day can be shorter or longer than 24 hours.',
              ),
              section(
                'Daylight and the polar regions',
                'Daylight is the total time above the sunrise threshold within that device day. '
                    'Near the poles, the Sun can remain above it for the entire day (polar day), '
                    'or below it for the entire day (polar night). A missing sunrise or sunset is then expected. '
                    'Near transitions, only some events may fall inside the selected day. '
                    'Polar night does not always mean complete darkness: twilight can still brighten the sky.',
              ),
              section(
                'Useful estimates, with real-world limits',
                'These calculations use an astronomical approximation for the selected coordinates and date. '
                    'They assume a standard horizon and typical atmospheric refraction. Hills, buildings, '
                    'elevation, weather and unusual atmospheric conditions can change what you actually see. '
                    'Location accuracy and the device’s date, time and time zone matter too. '
                    'Use the results to understand the Sun’s daily rhythm; allow a margin when planning an observation.',
              ),
              section(
                'Source code and licences',
                'Version ${AppBrand.version} · Chrono Lampetia Code License 1.0\n'
                    'Use and modify the code freely. Share it only at no charge '
                    'and include the matching source with your changes under '
                    'the same licence. Sharing the artwork requires permission.\n'
                    'Download Chrono-Lampetia-source.zip alongside this version '
                    'on the release page. Select the address below to copy it.',
              ),
              const SelectableText(AppBrand.sourceUrl),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: AppBrand.name,
                  applicationVersion: AppBrand.version,
                ),
                child: const Text('View licences'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The identity stays legible even when the selected skin has vivid scenery.
class _LampetiaIntroduction extends StatelessWidget {
  const _LampetiaIntroduction();

  static const _graphite = Color(0xFF121212);
  static const _brass = Color(0xFFD5B47B);
  static const _ivory = Color(0xFFF5EEDC);
  static const _bodyStyle = TextStyle(
    fontFamily: 'Figtree',
    fontSize: 16,
    height: 1.5,
    color: _ivory,
  );

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _graphite,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _brass),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Image.asset(
              AppBrand.wordmarkAsset,
              width: double.infinity,
              fit: BoxFit.contain,
              semanticLabel: '${AppBrand.name}, ornate solar clock wordmark',
            ),
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder:
              (context, constraints) => Semantics(
                header: true,
                child: Text(
                  'Lampetia’s watch',
                  style: TextStyle(
                    fontFamily: 'Fraunces',
                fontSize: constraints.maxWidth < 280 ? 20 : 28,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: _brass,
                  ),
                ),
              ),
        ),
        const SizedBox(height: 12),
        const Text(
          'A solar timepiece, shaped by the Sun.',
          style: TextStyle(
            fontFamily: 'Figtree',
            fontSize: 18,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: _ivory,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Beyond the realm of borrowed hours, a golden orbit keeps watch. '
          'Follow the Sun across the sky, mark the turning of the day, '
          'and give your timepiece a face of your own.',
          style: _bodyStyle,
        ),
        const SizedBox(height: 20),
        const Text(
          '${AppBrand.name} pairs a local solar clock with Today’s sunrise, '
          'solar noon and sunset. Choose a built-in face or import a community '
          'skin to make the timepiece your own.',
          style: _bodyStyle,
        ),
      ],
    ),
  );
}
