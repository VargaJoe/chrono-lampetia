// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_skin.dart';
import '../../../core/theme/theme_service.dart';
import '../domain/display_preferences.dart';

/// The complete display state, resolved before the application's first frame.
class AppSettings {
  static const preferencesKey = 'displaySettings.v1';

  final ThemeMode themeMode;
  final AppSkin skin;
  final DisplayPreferences display;

  const AppSettings({
    required this.themeMode,
    required this.skin,
    required this.display,
  });

  factory AppSettings.defaults() => AppSettings(
    themeMode: ThemeMode.system,
    skin: ThemeService.defaultSkin,
    display: DisplayPreferences.defaults(),
  );

  static Future<SharedPreferences?> _readPreferences() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      // Disk/platform read failures must not block runApp. Do not reset or
      // overwrite the store: a later successful read can recover its settings.
      debugPrint('Could not read saved display settings; using safe defaults.');
      return null;
    }
  }

  static Future<AppSettings> load() async {
    // Start immutable bundled JSON alongside preferences. Community archives
    // wait until we know the saved ID, then validate only that selection.
    final (prefs, _) =
        await (_readPreferences(), ThemeService.loadSelectedSkin(null)).wait;
    if (prefs == null) return AppSettings.defaults();
    Map<String, dynamic> saved = {};
    try {
      final raw = prefs.getString(preferencesKey);
      if (raw != null) saved = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      // Retain migration from the previous individual preference keys.
    }
    final mode = saved['themeMode'] ?? prefs.get('themeMode') ?? 0;
    final skinId = saved['selectedSkin'] ?? prefs.get('selectedSkin');
    await ThemeService.loadSelectedSkin(skinId?.toString());
    var display = DisplayPreferences.defaults();
    try {
      final raw =
          saved['displayPreferences'] ??
          jsonDecode(prefs.getString('displayPreferences') ?? '{}');
      if ((raw as Map).isNotEmpty) {
        display = DisplayPreferences.fromJson(Map<String, dynamic>.from(raw));
      }
    } catch (_) {
      // Damaged display settings must not prevent startup.
    }
    return AppSettings(
      themeMode:
          mode is int && mode >= 0 && mode < ThemeMode.values.length
              ? ThemeMode.values[mode]
              : ThemeMode.system,
      skin:
          ThemeService.skinById(skinId?.toString() ?? '') ??
          ThemeService.defaultSkin,
      display: display,
    );
  }
}
