// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/atmosphere.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/solar_day/domain/solar_arc.dart';
import 'clock_readability.dart';
import 'helio_home.dart';
import 'minimal_readouts.dart';

/// The atmosphere home renderer, shared by the live clock and isolated preview.
/// State, persistence and location acquisition remain the caller's responsibility.
class ClockHomeView extends StatelessWidget {
  final AppSkin skin;
  final DisplayPreferences preferences;
  final DateTime? solarTime;
  final SolarArc? solarArc;
  final DateTime localTime;
  final String? coords;
  final String? offset;
  final String? error;
  final String locationTitle;
  final String sourceLabel;
  final List<DropdownMenuItem<String>> dropdownItems;
  final String? dropdownValue;
  final ValueChanged<String?> onLocationChanged;
  final VoidCallback onSettings;
  final VoidCallback? onToday;
  final VoidCallback onLocationSettings;
  final VoidCallback onRefresh;
  final Widget? map;
  final bool loading;
  final bool fixedTime;
  final bool running;
  final ValueNotifier<DateTime>? syncedTime;
  final bool showAppBar;

  const ClockHomeView({
    super.key,
    required this.skin,
    required this.preferences,
    required this.solarTime,
    this.solarArc,
    required this.localTime,
    required this.locationTitle,
    required this.sourceLabel,
    required this.dropdownItems,
    required this.dropdownValue,
    required this.onLocationChanged,
    required this.onSettings,
    this.onToday,
    required this.onLocationSettings,
    required this.onRefresh,
    this.coords,
    this.offset,
    this.error,
    this.map,
    this.loading = false,
    this.fixedTime = false,
    this.running = true,
    this.syncedTime,
    this.showAppBar = true,
  });

  bool _visible(ClockComponent component) =>
      preferences.componentVisibility[component] ?? true;

  static const _manageLocations = ValueKey('manage-locations-action');

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final config = ThemeService.getSkinConfiguration(skin);
    final clockTheme = ThemeService.getClockTheme(skin, brightness);
    final panels = preferences.readabilityPanels;
    final style = config.effects?.minimalStyle;
    final minimal =
        style == null
            ? null
            : MinimalReadouts(
              style,
              config.getColors(brightness),
              clockTheme.analogClockBorder,
              panels,
            );
    final outlinedReadouts = config.effects?.outlinedReadouts ?? true;
    final hour =
        solarTime == null
            ? null
            : solarTime!.hour +
                solarTime!.minute / 60 +
                solarTime!.second / 3600;
    final readoutBrightness =
        !panels &&
                !outlinedReadouts &&
                config.effects?.solidBackground != true &&
                (config.atmosphere?.isNotEmpty ?? false)
            ? ClockReadability.sceneBrightness(hour, brightness)
            : brightness;
    final readoutTheme =
        readoutBrightness == brightness
            ? clockTheme
            : ThemeService.getClockTheme(skin, readoutBrightness);
    final palette = ClockReadability(
      readoutBrightness == brightness
          ? Theme.of(context).colorScheme
          : ThemeService.getTheme(skin, readoutBrightness).colorScheme,
      panels: panels,
      atmosphereForeground: readoutTheme.digitalForeground,
      atmosphereAccent: readoutTheme.solarTimeAccent,
    );
    final mapActionInk = ClockReadability.readable(
      palette.foreground,
      palette.panelSurface,
    );
    final showAnalog =
        solarTime != null && _visible(ClockComponent.analogClock);
    final analogFace =
        ClockFaceStyle.resolve(
          preferences.selectedClockFace,
          supported: config.availableClockFaces,
          defaultFace: config.defaultClockFace,
        ).name;
    final analogImage =
        showAnalog ? ThemeService.getClockFaceImage(skin) : null;
    final analogTexture =
        showAnalog ? ThemeService.getClockFaceTexture(skin, brightness) : null;
    final analogComponents =
        showAnalog ? ThemeService.getComponents(skin) : null;
    final showDigital = _visible(ClockComponent.digitalClock);
    final selector = _visible(ClockComponent.locationSelector);
    final coordinates = _visible(ClockComponent.gpsLocation) ? coords : null;
    final footerCoords = minimal != null && selector ? coordinates : null;
    final readoutCoords = footerCoords == null ? coordinates : null;
    final visibleOffset =
        _visible(ClockComponent.solarTimeOffset) ? offset : null;
    final showLocal = _visible(ClockComponent.localTime);
    final showMap = _visible(ClockComponent.locationMap);
    final pinnedMap = showMap && preferences.pinMap;
    final pinAnalog = preferences.pinClock && showAnalog;
    final pinDigital = preferences.pinClock && !showAnalog && showDigital;
    final hasPinnedClock = pinAnalog || pinDigital;

    Widget digital({bool compact = false}) {
      Widget value(DateTime? time) =>
          minimal?.digital(solarTime == null ? null : time, compact: compact) ??
          HelioDigitalSolar(
            solarTime: time,
            loading: solarTime == null,
            clockTheme: clockTheme,
            typography: config.typography,
            readabilityPanels: panels,
            compact: compact,
            outlinedReadouts: outlinedReadouts,
            neonDisplay: config.effects?.neonDisplay ?? false,
            readability: palette,
          );
      return syncedTime == null
          ? value(solarTime)
          : ValueListenableBuilder<DateTime>(
            valueListenable: syncedTime!,
            builder: (context, synced, _) => value(synced),
          );
    }

    Widget analog(double size) {
      Widget value(DateTime time) => HelioAnalog(
        time: time,
        solarArc: solarArc,
        size: size,
        theme: clockTheme,
        clockFace: analogFace,
        clockFaceImage: analogImage,
        backgroundPainter: analogTexture,
        effects: config.effects,
        components: analogComponents,
        displayFontFamily:
            config.typography.displayFontFamily ?? config.typography.fontFamily,
        smoothSeconds: preferences.smoothSecondHand,
        running: syncedTime == null && running,
      );
      return syncedTime == null
          ? value(solarTime!)
          : ValueListenableBuilder<DateTime>(
            valueListenable: syncedTime!,
            builder: (context, time, _) => value(time),
          );
    }

    Widget readout({bool compact = false}) {
      final hasDigital = showDigital && !pinDigital;
      final hasMetadata =
          fixedTime ||
          error != null ||
          visibleOffset != null ||
          showLocal ||
          readoutCoords != null;
      if (!hasDigital && !hasMetadata) {
        return const SizedBox.shrink(key: ValueKey('clock-readout'));
      }
      return Container(
        key: const ValueKey('clock-readout'),
        width: double.infinity,
        padding:
            minimal == null
                ? EdgeInsets.all(compact ? 8 : 16)
                : EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: compact ? 8 : 24,
                ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(
            ThemeService.getGlassRadius(skin),
          ),
          border: panels ? Border.all(color: palette.accent) : null,
        ),
        child: Column(
          children: [
            if (hasDigital) ...[
              digital(compact: compact),
              if (minimal == null || hasMetadata)
                SizedBox(height: minimal != null && !compact ? 32 : 12),
            ],
            if (minimal != null)
              minimal.metadata(
                localTime: showLocal ? localTime : null,
                offset: visibleOffset,
                coords: readoutCoords,
                error: error,
                fixedTime: fixedTime,
              )
            else
              HelioMetaLines(
                offset: visibleOffset,
                showLocal: showLocal,
                localTime: localTime,
                coords: readoutCoords,
                error: error,
                fixedTime: fixedTime,
                clockTheme: clockTheme,
                typography: config.typography,
                readabilityPanels: panels,
                outlinedReadouts: outlinedReadouts,
                offsetBadge: config.effects?.offsetBadge ?? false,
                readability: palette,
              ),
          ],
        ),
      );
    }

    Widget mapView(double height) => SizedBox(
      key: const ValueKey('home-map'),
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ThemeService.getGlassRadius(skin)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            map ??
                const ColoredBox(
                  color: Color(0xFF15252A),
                  child: Center(
                    child: Text(
                      'Choose a location',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
            PositionedDirectional(
              top: 8,
              end: 8,
              child: Wrap(
                key: const ValueKey('location-actions'),
                spacing: 8,
                children: [
                  if (_visible(ClockComponent.locationSettings))
                    HelioGlassFab(
                      icon: Icons.location_on,
                      tooltip: 'Manage locations',
                      onPressed: onLocationSettings,
                      borderColor: palette.accent,
                      iconColor: mapActionInk,
                      fill: palette.panelSurface.withAlpha(230),
                    ),
                  HelioGlassFab(
                    icon: fixedTime ? Icons.calculate_outlined : Icons.refresh,
                    tooltip: fixedTime ? 'Recalculate' : 'Refresh',
                    onPressed: loading ? null : onRefresh,
                    borderColor: palette.accent,
                    iconColor: mapActionInk,
                    fill: palette.panelSurface.withAlpha(230),
                    child:
                        loading
                            ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: mapActionInk,
                              ),
                            )
                            : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    Widget location(double mapHeight) {
      if (!selector && !showMap) {
        return const SizedBox.shrink(key: ValueKey('location-panel'));
      }
      return Container(
        key: const ValueKey('location-panel'),
        decoration: BoxDecoration(
          color:
              pinnedMap ? palette.panelSurface.withAlpha(248) : palette.surface,
          borderRadius: BorderRadius.circular(
            ThemeService.getGlassRadius(skin),
          ),
          border: panels ? Border.all(color: palette.accent) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (selector)
              Padding(
                padding:
                    minimal == null
                        ? const EdgeInsets.all(8)
                        : const EdgeInsets.symmetric(horizontal: 13),
                child: _locationSelector(
                  context,
                  palette,
                  minimal,
                  footerCoords,
                ),
              ),
            if (showMap) mapView(mapHeight),
          ],
        ),
      );
    }

    Widget action(
      IconData icon,
      String tooltip,
      VoidCallback onPressed, {
      Key? key,
    }) => HelioGlassFab(
      key: key,
      icon: icon,
      tooltip: tooltip,
      onPressed: onPressed,
      borderColor: minimal == null ? palette.accent : Colors.transparent,
      iconColor:
          minimal?.ink ??
          ClockReadability.readable(palette.foreground, palette.panelSurface),
      fill:
          minimal == null
              ? palette.panelSurface.withAlpha(245)
              : Colors.transparent,
    );

    return Scaffold(
      backgroundColor: palette.panelSurface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (config.effects?.solidBackground == true)
            ColoredBox(
              key: const ValueKey('home-backdrop'),
              color: config.getColors(brightness).background,
            )
          else
            AtmosphereBackdrop(
              key: const ValueKey('home-backdrop'),
              stills: config.atmosphere ?? const {},
              backgroundImage: config.backgroundImage,
              fixedScene: config.effects?.fixedScene,
              solarHour: hour,
              isDark: brightness == Brightness.dark,
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    children: [
                      if (showAppBar || onToday != null) ...[
                        Row(
                          key: const ValueKey('home-actions'),
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (onToday != null)
                              action(
                                Icons.wb_sunny_outlined,
                                'Today',
                                onToday!,
                              ),
                            if (showAppBar && onToday != null)
                              const SizedBox(width: 8),
                            if (showAppBar)
                              action(
                                Icons.settings_outlined,
                                'Settings',
                                onSettings,
                                key: const ValueKey('home-settings'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final wide =
                                constraints.maxWidth >= 528 &&
                                constraints.maxWidth > constraints.maxHeight;
                            // At large text sizes a stacked digital clock can
                            // consume the entire short viewport. Let both
                            // requested pins scroll together in that case.
                            final scrollStackedPins =
                                pinDigital &&
                                pinnedMap &&
                                !wide &&
                                constraints.maxHeight <
                                    MediaQuery.textScalerOf(context).scale(160);
                            final compact =
                                constraints.maxHeight < 450 ||
                                wide ||
                                (minimal != null && showMap);
                            final clockWidth =
                                wide && hasPinnedClock
                                    ? (constraints.maxWidth - 20) * .44
                                    : constraints.maxWidth;
                            final analogSize = math.min(
                              minimal == null ? 320.0 : 304.0,
                              math.min(
                                clockWidth * .88,
                                hasPinnedClock
                                    ? constraints.maxHeight * (wide ? .94 : .40)
                                    : 320.0,
                              ),
                            );

                            Widget information(Widget upper) => LayoutBuilder(
                              builder: (context, area) {
                                final mapHeight =
                                    pinnedMap
                                        ? (area.maxHeight * .32).clamp(
                                          80.0,
                                          180.0,
                                        )
                                        : (wide
                                            ? (area.maxHeight * .55).clamp(
                                              80.0,
                                              220.0,
                                            )
                                            : 180.0);
                                final selectorHeight =
                                    selector && pinnedMap
                                        ? minimal?.selectorHeight(
                                              context,
                                              footerCoords,
                                            ) ??
                                            _pinnedSelectorHeight(
                                              context,
                                              palette,
                                              area.maxWidth,
                                            )
                                        : 0.0;
                                final clearance =
                                    mapHeight + selectorHeight + 16;
                                // A pinned clock can leave less room than the
                                // map and selector need in a short viewport.
                                // Keep that block scrollable instead of clipping
                                // its controls above the information area.
                                final canPinMap =
                                    pinnedMap &&
                                    !scrollStackedPins &&
                                    clearance <= area.maxHeight;
                                final scroll = Scrollbar(
                                  thumbVisibility: true,
                                  thickness: 3,
                                  child: CustomScrollView(
                                    key: const ValueKey('home-scroll'),
                                    primary: true,
                                    slivers: [
                                      SliverToBoxAdapter(child: upper),
                                      if (canPinMap)
                                        SliverToBoxAdapter(
                                          child: SizedBox(height: clearance),
                                        )
                                      else
                                        SliverFillRemaining(
                                          hasScrollBody: false,
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: 12,
                                            ),
                                            child: Align(
                                              alignment: Alignment.bottomCenter,
                                              child: location(mapHeight),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                                return Stack(
                                  clipBehavior: Clip.hardEdge,
                                  children: [
                                    Positioned.fill(child: scroll),
                                    if (canPinMap)
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: KeyedSubtree(
                                          key: const ValueKey('pinned-map'),
                                          child: location(mapHeight),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            );

                            Widget primary({
                              Key? key = const ValueKey('clock-column'),
                            }) => SizedBox(
                              key: key,
                              width: clockWidth,
                              child: KeyedSubtree(
                                key: const ValueKey('primary-clock'),
                                child:
                                    pinAnalog
                                        ? Center(child: analog(analogSize))
                                        : Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: palette.surface,
                                            borderRadius: BorderRadius.circular(
                                              ThemeService.getGlassRadius(skin),
                                            ),
                                            border:
                                                panels
                                                    ? Border.all(
                                                      color: palette.accent,
                                                    )
                                                    : null,
                                          ),
                                          child: digital(compact: true),
                                        ),
                              ),
                            );
                            if (hasPinnedClock && !scrollStackedPins) {
                              if (wide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    primary(),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      child: information(
                                        readout(compact: compact),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  primary(),
                                  const SizedBox(height: 12),
                                  Expanded(
                                    child: information(
                                      readout(compact: compact),
                                    ),
                                  ),
                                ],
                              );
                            }
                            return information(
                              SizedBox(
                                key: const ValueKey('clock-column'),
                                child: Column(
                                  children: [
                                    if (scrollStackedPins) ...[
                                      primary(key: null),
                                      const SizedBox(height: 16),
                                    ],
                                    if (showAnalog) ...[
                                      analog(analogSize),
                                      const SizedBox(height: 16),
                                    ],
                                    readout(compact: compact),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _selectedLocationLabel {
    final matches = dropdownItems.where((item) => item.value == dropdownValue);
    if (matches.isEmpty) return locationTitle;
    final child = matches.first.child;
    return child is Text ? child.data ?? locationTitle : locationTitle;
  }

  TextStyle _selectorStyle(ClockReadability palette) =>
      TextStyle(color: palette.foreground, fontSize: 16, height: 1.2);

  // Match the pinned selector's single-line label at the current text scale.
  double _pinnedSelectorHeight(
    BuildContext context,
    ClockReadability palette,
    double width,
  ) {
    final label = TextPainter(
      text: TextSpan(
        text: _selectedLocationLabel,
        style: _selectorStyle(palette),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(1, width - 72));
    final height = math.max(48.0, label.height + 24) + 16;
    label.dispose();
    return height;
  }

  Widget _locationSelector(
    BuildContext context,
    ClockReadability palette,
    MinimalReadouts? minimal,
    String? footerCoords,
  ) {
    final outlinedReadouts =
        ThemeService.getEffects(skin)?.outlinedReadouts ?? true;
    final popupSurface =
        Color.lerp(const Color(0xFF10151D), palette.accent, .16)!;
    final activeColor = ClockReadability.readable(palette.accent, popupSurface);
    String label(DropdownMenuItem<String> item) =>
        item.child is Text
            ? ((item.child as Text).data ?? locationTitle)
            : locationTitle;
    final selected = _selectedLocationLabel;
    return PopupMenuButton<Object>(
      key: const ValueKey('location-selector'),
      tooltip: 'Choose location',
      position: PopupMenuPosition.under,
      initialValue: dropdownValue,
      color: popupSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: activeColor.withAlpha(160)),
      ),
      constraints: BoxConstraints(
        minWidth: math.min(240, MediaQuery.sizeOf(context).width - 32),
        maxWidth: math.min(440, MediaQuery.sizeOf(context).width - 32),
      ),
      onSelected: (value) {
        if (value == _manageLocations) {
          onLocationSettings();
        } else if (value is String) {
          onLocationChanged(value);
        }
      },
      itemBuilder:
          (context) => [
            for (final item in dropdownItems)
              PopupMenuItem<Object>(
                value: item.value,
                enabled: item.enabled,
                child: Row(
                  children: [
                    Icon(
                      item.value == dropdownValue
                          ? Icons.check
                          : Icons.place_outlined,
                      size: 20,
                      color:
                          item.value == dropdownValue
                              ? activeColor
                              : Colors.white70,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label(item),
                        style: TextStyle(
                          color: item.enabled ? Colors.white : Colors.white38,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            const PopupMenuItem<Object>(
              value: _manageLocations,
              child: Row(
                children: [
                  Icon(
                    Icons.edit_location_alt_outlined,
                    size: 20,
                    color: Colors.white,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Manage locations…',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ],
      child: Semantics(
        label:
            footerCoords == null
                ? 'Choose location: $selected'
                : 'Choose location: $selected, $footerCoords',
        button: true,
        excludeSemantics: true,
        child:
            minimal?.selector(
              selected,
              footerCoords,
              pinned:
                  preferences.pinMap && _visible(ClockComponent.locationMap),
            ) ??
            Container(
              constraints: const BoxConstraints(minHeight: 48),
              decoration: BoxDecoration(
                color:
                    preferences.readabilityPanels
                        ? Colors.transparent
                        : palette.panelSurface.withAlpha(40),
                border: Border.all(color: palette.accent.withAlpha(180)),
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      selected,
                      maxLines:
                          preferences.pinMap &&
                                  _visible(ClockComponent.locationMap)
                              ? 1
                              : 2,
                      overflow: TextOverflow.ellipsis,
                      style: _selectorStyle(palette).copyWith(
                        shadows:
                            preferences.readabilityPanels
                                ? null
                                : !outlinedReadouts
                                ? ClockReadability.softTextShadows(
                                  palette.foreground,
                                )
                                : [
                                  for (final offset in const [
                                    Offset(-1, -1),
                                    Offset(1, -1),
                                    Offset(-1, 1),
                                    Offset(1, 1),
                                  ])
                                    Shadow(
                                      color:
                                          palette.foreground
                                                      .computeLuminance() <
                                                  .4
                                              ? Colors.white
                                              : Colors.black,
                                      offset:
                                          offset *
                                          MediaQuery.textScalerOf(
                                            context,
                                          ).scale(1),
                                      blurRadius: 2,
                                    ),
                                ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.expand_more, color: palette.foreground),
                ],
              ),
            ),
      ),
    );
  }
}
