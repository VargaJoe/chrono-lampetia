// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'unreadable preferences allow startup and a later read can recover',
    () async {
      const channel = MethodChannel('plugins.flutter.io/shared_preferences');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var unreadable = true;
      var writes = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'getAll') {
          writes++;
          throw StateError('Startup must not rewrite unreadable preferences');
        }
        if (unreadable) {
          throw PlatformException(code: 'read_failed');
        }
        return {
          'flutter.displaySettings.v1': jsonEncode({
            'themeMode': ThemeMode.dark.index,
            'selectedSkin': 'cyberpunk',
            'displayPreferences': DisplayPreferences.defaults().toJson(),
          }),
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final fallback = await AppSettings.load();
      expect(fallback.themeMode, ThemeMode.system);
      expect(fallback.skin, ThemeService.defaultSkin);
      expect(fallback.display.toJson(), DisplayPreferences.defaults().toJson());
      expect(writes, 0);

      unreadable = false;
      final recovered = await AppSettings.load();
      expect(recovered.themeMode, ThemeMode.dark);
      expect(recovered.skin.id, 'cyberpunk');
      expect(writes, 0);
    },
  );
}
