// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';

import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/presentation/skin_preview_page.dart';
import 'package:solar_time/src/features/clock/domain/clock_face_style.dart';
import 'package:solar_time/src/platform/home_widget/solar_home_widget_service.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';
import 'about_solar_time_page.dart';
import 'skin_packages_page.dart';

class GeneralSettingsPage extends StatefulWidget {
  final bool isFixedTimeMode;
  final ThemeMode currentThemeMode;
  final Function(ThemeMode) setThemeMode;
  final AppSkin selectedSkin;
  final Function(AppSkin) setSelectedSkin;
  final DateTime simulationDateTime;
  final Function(bool) onFixedTimeModeChanged;
  final Function(DateTime) onSimulationDateTimeChanged;
  final DisplayPreferences displayPreferences;
  final Function(DisplayPreferences) onDisplayPreferencesChanged;
  final Future<void> Function(
    bool,
    DateTime,
    ThemeMode,
    AppSkin,
    DisplayPreferences,
  )?
  onApplySettings;

  const GeneralSettingsPage({
    Key? key,
    required this.isFixedTimeMode,
    required this.currentThemeMode,
    required this.setThemeMode,
    required this.selectedSkin,
    required this.setSelectedSkin,
    required this.simulationDateTime,
    required this.onFixedTimeModeChanged,
    required this.onSimulationDateTimeChanged,
    required this.displayPreferences,
    required this.onDisplayPreferencesChanged,
    this.onApplySettings,
  }) : super(key: key);

  @override
  State<GeneralSettingsPage> createState() => _GeneralSettingsPageState();
}

class _GeneralSettingsPageState extends State<GeneralSettingsPage> {
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  bool _isFixedTimeMode = false;
  ThemeMode _currentThemeMode = ThemeMode.system;
  AppSkin _selectedSkin = AppSkin.classic;
  late DisplayPreferences _displayPreferences;
  bool _saving = false;
  bool _loadingSkins = true;
  bool _widgetTransparentBackground = false;
  bool? _savedWidgetTransparentBackground;
  WidgetDigital2x2Layout _widgetDigital2x2Layout =
      WidgetDigital2x2Layout.stacked;
  WidgetDigital2x2Layout? _savedWidgetDigital2x2Layout;

  bool get _homeWidgetsAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Initialize state
  @override
  void initState() {
    super.initState();
    _selectedDate = widget.simulationDateTime;
    _selectedTime = TimeOfDay.fromDateTime(widget.simulationDateTime);
    _isFixedTimeMode = widget.isFixedTimeMode;
    _currentThemeMode = widget.currentThemeMode;
    _selectedSkin = widget.selectedSkin;
    _displayPreferences = widget.displayPreferences;
    _loadingSkins = !ThemeService.isCatalogLoaded;
    if (_loadingSkins) {
      ThemeService.loadJsonSkins().whenComplete(() {
        if (mounted) setState(() => _loadingSkins = false);
      });
    }
    SolarHomeWidgetService.isTransparentBackground().then((v) {
      if (mounted) {
        setState(() {
          _widgetTransparentBackground = v;
          _savedWidgetTransparentBackground = v;
        });
      }
    });
    SolarHomeWidgetService.digital2x2Layout().then((v) {
      if (mounted) {
        setState(() {
          _widgetDigital2x2Layout = v;
          _savedWidgetDigital2x2Layout = v;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final canPinClock =
        (_displayPreferences.componentVisibility[ClockComponent.analogClock] ??
            true) ||
        (_displayPreferences.componentVisibility[ClockComponent.digitalClock] ??
            true);
    final canPinMap =
        _displayPreferences.componentVisibility[ClockComponent.locationMap] ??
        true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _saveSettings,
            child: const Text('Apply'),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _saving,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Display Settings Section
              _buildSectionTitle('DISPLAY SETTINGS'),
              _buildComponentVisibilitySettings(),
              if (ThemeService.usesOverlayHome(_selectedSkin)) ...[
                SwitchListTile(
                  title: const Text('Pin clock'),
                  subtitle: Text(
                    canPinClock
                        ? 'Keep the analog clock visible, or the digital clock when analog is hidden.'
                        : 'Enable Analog Clock or Digital Clock to pin it.',
                  ),
                  value: _displayPreferences.pinClock,
                  onChanged:
                      canPinClock
                          ? (value) => setState(() {
                            _displayPreferences = _displayPreferences.copyWith(
                              pinClock: value,
                            );
                          })
                          : null,
                ),
                SwitchListTile(
                  title: const Text('Pin map'),
                  subtitle: Text(
                    canPinMap
                        ? 'Keep the map and its location selector together at the bottom. Other information scrolls behind them.'
                        : 'Enable Location Map to pin it.',
                  ),
                  value: _displayPreferences.pinMap,
                  onChanged:
                      canPinMap
                          ? (value) => setState(() {
                            _displayPreferences = _displayPreferences.copyWith(
                              pinMap: value,
                            );
                          })
                          : null,
                ),
                SwitchListTile(
                  title: const Text('Readability panels'),
                  subtitle: const Text(
                    'Opaque backgrounds behind time and location. Off: outlined text over the skin scenery.',
                  ),
                  value: _displayPreferences.readabilityPanels,
                  onChanged:
                      (value) => setState(() {
                        _displayPreferences = _displayPreferences.copyWith(
                          readabilityPanels: value,
                        );
                      }),
                ),
              ],

              // Only show Analog Clock Settings if analog clock is enabled
              if (_displayPreferences.componentVisibility[ClockComponent
                      .analogClock] ??
                  true) ...[
                const Divider(height: 32),
                _buildSectionTitle('ANALOG CLOCK SETTINGS'),
                _buildClockFaceSettings(),
                SwitchListTile(
                  title: const Text('Smooth second hand'),
                  subtitle: Text(
                    _displayPreferences.smoothSecondHand
                        ? 'Second hand slides continuously'
                        : 'Traditional whole-second ticks (default)',
                  ),
                  value: _displayPreferences.smoothSecondHand,
                  onChanged: (bool value) {
                    setState(() {
                      _displayPreferences = _displayPreferences.copyWith(
                        smoothSecondHand: value,
                      );
                    });
                  },
                ),
              ],

              const Divider(height: 32),
              _buildThemeSettings(),

              const Divider(height: 32),
              _buildSectionTitle('ANDROID HOME SCREEN WIDGET'),
              if (!_homeWidgetsAvailable)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Home screen widgets are available on Android devices.',
                  ),
                ),
              SwitchListTile(
                title: const Text('Transparent background'),
                subtitle: const Text(
                  'Show the clock over the launcher wallpaper, without sky scenery.',
                ),
                value: _widgetTransparentBackground,
                onChanged:
                    !_homeWidgetsAvailable ||
                            _savedWidgetTransparentBackground == null
                        ? null
                        : (value) => setState(
                          () => _widgetTransparentBackground = value,
                        ),
              ),
              RadioListTile<WidgetDigital2x2Layout>(
                title: const Text('Digital 2×2 — stacked'),
                subtitle: const Text('HH over mm inside the bezel'),
                value: WidgetDigital2x2Layout.stacked,
                groupValue: _widgetDigital2x2Layout,
                onChanged:
                    !_homeWidgetsAvailable ||
                            _savedWidgetDigital2x2Layout == null
                        ? null
                        : (value) {
                          if (value == null) return;
                          setState(() => _widgetDigital2x2Layout = value);
                        },
              ),
              RadioListTile<WidgetDigital2x2Layout>(
                title: const Text('Digital 2×2 — inline'),
                subtitle: const Text('HH:mm inside the bezel'),
                value: WidgetDigital2x2Layout.inline,
                groupValue: _widgetDigital2x2Layout,
                onChanged:
                    !_homeWidgetsAvailable ||
                            _savedWidgetDigital2x2Layout == null
                        ? null
                        : (value) {
                          if (value == null) return;
                          setState(() => _widgetDigital2x2Layout = value);
                        },
              ),

              const Divider(height: 32),

              // Time Settings Section - Moved down to lower prominence
              _buildSectionTitle('TEST SETTINGS'),
              _buildTimeSourceSettings(),

              const Divider(height: 32),
              // About Section
              _buildSectionTitle('ABOUT'),
              ListTile(
                leading: const Icon(Icons.palette),
                title: const Text('Preview UI Skins'),
                subtitle: const Text('See all available themes in action'),
                onTap:
                    _loadingSkins
                        ? null
                        : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (context) => SkinPreviewPage(
                                    initialPreferences: _displayPreferences,
                                    initialSkin:
                                        ThemeService.usesOverlayHome(
                                              _selectedSkin,
                                            )
                                            ? _selectedSkin
                                            : AppSkin.helio,
                                    initialBrightness:
                                        _currentThemeMode == ThemeMode.system
                                            ? MediaQuery.platformBrightnessOf(
                                              context,
                                            )
                                            : _currentThemeMode ==
                                                ThemeMode.dark
                                            ? Brightness.dark
                                            : Brightness.light,
                                  ),
                            ),
                          );
                        },
              ),
              ListTile(
                leading: const Icon(Icons.info),
                title: const Text(AppBrand.aboutTitle),
                onTap: () {
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AboutSolarTimePage(skin: _selectedSkin),
                    ),
                  );
                },
              ),

              const SizedBox(height: 24),

              // Save Button
              Center(
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _saveSettings,
                  icon: const Icon(Icons.save),
                  label: const Text('Save Settings'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildTimeSourceSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: const Text('Fixed Time Mode (test)'),
          subtitle: Text(
            _isFixedTimeMode
                ? 'Using fixed date/time for testing'
                : 'Using real-time (auto-updates)',
          ),
          value: _isFixedTimeMode,
          activeColor: Theme.of(context).colorScheme.primary,
          onChanged: (bool value) {
            setState(() {
              _isFixedTimeMode = value;
            });
          },
        ),

        // Add a note explaining the test mode
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
          child: Text(
            'Fixed Time Mode affects this app. Android home screen widgets keep showing live solar time.',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: Colors.grey,
            ),
          ),
        ),

        if (_isFixedTimeMode) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  "Date: ${DateFormat('yyyy-MM-dd').format(_selectedDate)}",
                ),
              ),
              ElevatedButton(
                onPressed: _pickDate,
                child: const Text('Select Date'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text("Time: ${_selectedTime.format(context)}")),
              ElevatedButton(
                onPressed: _pickTime,
                child: const Text('Select Time'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildThemeSettings() {
    if (_loadingSkins) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 16),
          Text('UI Skin:', style: TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 12),
          LinearProgressIndicator(),
          Text('Loading skins…'),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),

        // UI Skin Selection
        const Text('UI Skin:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.folder_zip_outlined),
          title: const Text('Community skin packages'),
          subtitle: const Text(
            'Import, preview, replace or remove your own skins',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _openSkinPackages,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children:
                  ThemeService.availableSkins.map((skin) {
                    return RadioListTile<AppSkin>(
                      title: Row(
                        children: [
                          Icon(skin.icon, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  skin.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  skin.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      value: skin,
                      groupValue: _selectedSkin,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedSkin = value;
                            final config = ThemeService.getSkinConfiguration(
                              value,
                            );
                            _displayPreferences = _displayPreferences.copyWith(
                              selectedClockFace:
                                  ClockFaceStyle.resolve(
                                    _displayPreferences.selectedClockFace,
                                    supported: config.availableClockFaces,
                                    defaultFace: config.defaultClockFace,
                                  ).name,
                            );
                          });
                        }
                      },
                    );
                  }).toList(),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Theme Mode Selection
        const Text(
          'Theme Mode:',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        RadioListTile<ThemeMode>(
          title: const Text('System Default'),
          value: ThemeMode.system,
          groupValue: _currentThemeMode,
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _currentThemeMode = value;
              });
            }
          },
        ),
        RadioListTile<ThemeMode>(
          title: const Text('Light Mode'),
          value: ThemeMode.light,
          groupValue: _currentThemeMode,
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _currentThemeMode = value;
              });
            }
          },
        ),
        RadioListTile<ThemeMode>(
          title: const Text('Dark Mode'),
          value: ThemeMode.dark,
          groupValue: _currentThemeMode,
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _currentThemeMode = value;
              });
            }
          },
        ),
      ],
    );
  }

  Future<void> _openSkinPackages() async {
    final chosen = await Navigator.push<AppSkin>(
      context,
      MaterialPageRoute(
        builder:
            (_) => SkinPackagesPage(
              selectedSkin: _selectedSkin,
              preferences: _displayPreferences,
              brightness:
                  _currentThemeMode == ThemeMode.system
                      ? MediaQuery.platformBrightnessOf(context)
                      : _currentThemeMode == ThemeMode.dark
                      ? Brightness.dark
                      : Brightness.light,
            ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _selectedSkin =
          chosen ??
          ThemeService.skinById(_selectedSkin.id) ??
          ThemeService.defaultSkin;
      final config = ThemeService.getSkinConfiguration(_selectedSkin);
      _displayPreferences = _displayPreferences.copyWith(
        selectedClockFace:
            ClockFaceStyle.resolve(
              _displayPreferences.selectedClockFace,
              supported: config.availableClockFaces,
              defaultFace: config.defaultClockFace,
            ).name,
      );
    });
  }

  Widget _buildComponentVisibilitySettings() {
    final showMap =
        _displayPreferences.componentVisibility[ClockComponent.locationMap] ??
        true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Show/Hide Components:'),
        const SizedBox(height: 8),
        // Analog Clock
        SwitchListTile(
          title: const Text('Analog Clock'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .analogClock] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.analogClock: value,
                },
              );
            });
          },
        ),
        // Digital Clock
        SwitchListTile(
          title: const Text('Digital Clock'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .digitalClock] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.digitalClock: value,
                },
              );
            });
          },
        ),
        // Solar Time Offset
        SwitchListTile(
          title: const Text('Solar Time Offset'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .solarTimeOffset] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.solarTimeOffset: value,
                },
              );
            });
          },
        ),
        // Local Time
        SwitchListTile(
          title: const Text('Local Time'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .localTime] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.localTime: value,
                },
              );
            });
          },
        ),
        // Location coordinates (GPS or manual)
        SwitchListTile(
          title: const Text('Location coordinates'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .gpsLocation] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.gpsLocation: value,
                },
              );
            });
          },
        ),
        // Location Selector
        SwitchListTile(
          title: const Text('Location Source Selector'),
          subtitle: const Text(
            'Shows dropdown to choose between GPS and saved locations',
          ),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .locationSelector] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.locationSelector: value,
                },
              );
            });
          },
        ),
        // Location Map
        SwitchListTile(
          title: const Text('Location Map'),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .locationMap] ??
              true,
          onChanged: (bool value) {
            setState(() {
              _displayPreferences = _displayPreferences.copyWith(
                componentVisibility: {
                  ..._displayPreferences.componentVisibility,
                  ClockComponent.locationMap: value,
                },
              );
            });
          },
        ),
        SwitchListTile(
          title: const Text('Map location settings'),
          subtitle: Text(
            showMap
                ? 'Show the Manage locations button on the map.'
                : 'Enable Location Map to show its Manage locations button.',
          ),
          value:
              _displayPreferences.componentVisibility[ClockComponent
                  .locationSettings] ??
              true,
          onChanged:
              showMap
                  ? (value) => setState(() {
                    _displayPreferences = _displayPreferences.copyWith(
                      componentVisibility: {
                        ..._displayPreferences.componentVisibility,
                        ClockComponent.locationSettings: value,
                      },
                    );
                  })
                  : null,
        ),
      ],
    );
  }

  Widget _buildClockFaceSettings() {
    final config = ThemeService.getSkinConfiguration(_selectedSkin);
    final faces =
        config.availableClockFaces
            .map(ClockFaceStyle.parse)
            .whereType<ClockFaceStyle>()
            .toSet();
    final selected = ClockFaceStyle.resolve(
      _displayPreferences.selectedClockFace,
      supported: config.availableClockFaces,
      defaultFace: config.defaultClockFace,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select a clock face style for the analog clock:',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            for (final style in faces)
              RadioListTile<String>(
                title: Text(style.label),
                subtitle: Text(style.description),
                value: style.name,
                groupValue: selected.name,
                onChanged:
                    (value) => setState(() {
                      _displayPreferences = _displayPreferences.copyWith(
                        selectedClockFace: value,
                      );
                    }),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (_saving) return;
    setState(() => _saving = true);
    // Create the new simulation date time
    final DateTime newSimulationDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    // Ensure display preferences have all required components
    final updatedPreferences = _displayPreferences.copyWith(
      componentVisibility: {
        ..._displayPreferences.componentVisibility,
        // Ensure defaults for crucial components
        ClockComponent.analogClock:
            _displayPreferences.componentVisibility[ClockComponent
                .analogClock] ??
            true,
        ClockComponent.digitalClock:
            _displayPreferences.componentVisibility[ClockComponent
                .digitalClock] ??
            true,
        ClockComponent.solarTimeOffset:
            _displayPreferences.componentVisibility[ClockComponent
                .solarTimeOffset] ??
            true,
        ClockComponent.localTime:
            _displayPreferences.componentVisibility[ClockComponent.localTime] ??
            true,
        ClockComponent.gpsLocation:
            _displayPreferences.componentVisibility[ClockComponent
                .gpsLocation] ??
            true,
        ClockComponent.locationSelector:
            _displayPreferences.componentVisibility[ClockComponent
                .locationSelector] ??
            true,
        ClockComponent.locationMap:
            _displayPreferences.componentVisibility[ClockComponent
                .locationMap] ??
            true,
      },
    );
    // Call the callbacks to update the parent state
    try {
      if (widget.onApplySettings != null) {
        await widget.onApplySettings!(
          _isFixedTimeMode,
          newSimulationDateTime,
          _currentThemeMode,
          _selectedSkin,
          updatedPreferences,
        );
      } else {
        await widget.onSimulationDateTimeChanged(newSimulationDateTime);
        await widget.onFixedTimeModeChanged(_isFixedTimeMode);
        await widget.setThemeMode(_currentThemeMode);
        await widget.setSelectedSkin(_selectedSkin);
        await widget.onDisplayPreferencesChanged(updatedPreferences);
      }
      // Widget choices share the same draft/save boundary as app settings.
      // Only write changed choices so unrelated existing widget data survives.
      var updateWidget = false;
      if (_homeWidgetsAvailable &&
          _savedWidgetTransparentBackground != null &&
          _widgetTransparentBackground != _savedWidgetTransparentBackground) {
        await SolarHomeWidgetService.setTransparentBackground(
          _widgetTransparentBackground,
        );
        await SolarHomeWidgetService.setShowAtmosphere(
          !_widgetTransparentBackground,
        );
        updateWidget = true;
      }
      if (_homeWidgetsAvailable &&
          _savedWidgetDigital2x2Layout != null &&
          _widgetDigital2x2Layout != _savedWidgetDigital2x2Layout) {
        await SolarHomeWidgetService.setDigital2x2Layout(
          _widgetDigital2x2Layout,
        );
        updateWidget = true;
      }
      if (updateWidget) await SolarHomeWidgetService.update();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save settings. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
