// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

/// A local comparison sandbox: it owns no preferences or live clock controller.
class SkinPreviewPage extends StatefulWidget {
  final AppSkin initialSkin;
  final Brightness initialBrightness;
  final DisplayPreferences? initialPreferences;
  final bool allowSelection;

  const SkinPreviewPage({
    super.key,
    this.initialSkin = AppSkin.helio,
    this.initialBrightness = Brightness.light,
    this.initialPreferences,
    this.allowSelection = false,
  });

  @override
  State<SkinPreviewPage> createState() => _SkinPreviewPageState();
}

class _SkinPreviewPageState extends State<SkinPreviewPage> {
  late AppSkin _selectedSkin;
  late bool _isDarkMode;
  late DisplayPreferences _preferences;
  double _hour = 12;
  int _mapRetryRevision = 0;

  @override
  void initState() {
    super.initState();
    _selectedSkin = widget.initialSkin;
    _isDarkMode = widget.initialBrightness == Brightness.dark;
    _preferences = widget.initialPreferences ?? DisplayPreferences.defaults();
  }

  void _showComparisonSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder:
          (context) => StatefulBuilder(
            builder: (context, updateSheet) {
              void update(VoidCallback change) {
                setState(change);
                updateSheet(() {});
              }

              return SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Preview settings',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('These choices apply only to the preview.'),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            ThemeService.availableSkins
                                .where(ThemeService.usesOverlayHome)
                                .map(
                                  (skin) => ChoiceChip(
                                    label: Text(skin.name),
                                    selected: skin == _selectedSkin,
                                    onSelected:
                                        (_) =>
                                            update(() => _selectedSkin = skin),
                                  ),
                                )
                                .toList(),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final entry
                              in const {
                                'Dawn': 6.0,
                                'Noon': 12.0,
                                'Dusk': 18.5,
                                'Night': 0.0,
                              }.entries)
                            ChoiceChip(
                              label: Text(entry.key),
                              selected: _hour == entry.value,
                              onSelected:
                                  (_) => update(() => _hour = entry.value),
                            ),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Dark mode'),
                        value: _isDarkMode,
                        onChanged: (value) => update(() => _isDarkMode = value),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Readability panels'),
                        value: _preferences.readabilityPanels,
                        onChanged:
                            (value) => update(() {
                              _preferences = _preferences.copyWith(
                                readabilityPanels: value,
                              );
                            }),
                      ),
                      const Text('Clock face'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final face
                              in ThemeService.getSkinConfiguration(
                                    _selectedSkin,
                                  ).availableClockFaces
                                  .map(ClockFaceStyle.parse)
                                  .whereType<ClockFaceStyle>())
                            ChoiceChip(
                              label: Text(face.label),
                              selected:
                                  face ==
                                  ClockFaceStyle.resolve(
                                    _preferences.selectedClockFace,
                                    supported:
                                        ThemeService.getSkinConfiguration(
                                          _selectedSkin,
                                        ).availableClockFaces,
                                    defaultFace:
                                        ThemeService.getSkinConfiguration(
                                          _selectedSkin,
                                        ).defaultClockFace,
                                  ),
                              onSelected:
                                  (_) => update(() {
                                    _preferences = _preferences.copyWith(
                                      selectedClockFace: face.name,
                                    );
                                  }),
                            ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('View preview'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = _isDarkMode ? Brightness.dark : Brightness.light;
    final time = DateTime.utc(
      2026,
      10,
      23,
      _hour.floor(),
      ((_hour % 1) * 60).round(),
    );
    return Theme(
      data: ThemeService.getTheme(_selectedSkin, brightness),
      child: Builder(
        builder:
            (context) => Scaffold(
              appBar: AppBar(
                title: const Text('Skin preview'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.tune),
                    tooltip: 'Preview settings',
                    onPressed: _showComparisonSettings,
                  ),
                ],
              ),
              bottomNavigationBar:
                  widget.allowSelection
                      ? SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FilledButton.icon(
                            onPressed:
                                () => Navigator.pop(context, _selectedSkin),
                            icon: const Icon(Icons.check),
                            label: const Text('Use this skin'),
                          ),
                        ),
                      )
                      : null,
              body: ClockHomeView(
                key: ValueKey('${_selectedSkin.id}_${_hour}_$_isDarkMode'),
                skin: _selectedSkin,
                showAppBar: false,
                preferences: _preferences,
                solarTime: time,
                solarArc: SolarDayCalculator.previewArc(time),
                localTime: time.add(const Duration(minutes: 44)),
                coords: '47.5000° N · 19.0400° E',
                offset: '−44 min from local time',
                locationTitle: 'Budapest · sample',
                sourceLabel: 'PREVIEW',
                dropdownItems: const [
                  DropdownMenuItem(
                    value: 'sample',
                    child: Text('Budapest · sample'),
                  ),
                ],
                dropdownValue: 'sample',
                onLocationChanged: (_) {},
                onSettings: _showComparisonSettings,
                onLocationSettings: _showComparisonSettings,
                onRefresh: () => setState(() => _mapRetryRevision++),
                fixedTime: true,
                running: false,
                map: helioMap(
                  latitude: 47.5,
                  longitude: 19.04,
                  retryRevision: _mapRetryRevision,
                ),
              ),
            ),
      ),
    );
  }
}
