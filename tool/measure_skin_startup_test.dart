// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';

/// Host-engine measurement with a real external package and isolated storage.
/// Run: flutter test tool/measure_skin_startup_test.dart --reporter expanded
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('measure cold and repeated skin loading with Copper Dunes', () async {
    final directory = await Directory.systemTemp.createTemp('solar-startup-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => directory.path,
    );
    addTearDown(() async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        null,
      );
      await directory.delete(recursive: true);
    });
    final archive = Archive();
    final root = Directory('examples/community_skin/copper_dunes');
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      final name = file.path
          .substring(root.path.length + 1)
          .replaceAll('\\', '/');
      final bytes = file.readAsBytesSync();
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }
    // A different service installs the file, so the application singleton has
    // no validated package or image state at the start of the measurement.
    final installer = SkinPackageService();
    final packagePath = Platform.environment['SOLAR_STARTUP_PACKAGE'];
    final installed = await installer.importBytes(
      packagePath == null
          ? Uint8List.fromList(ZipEncoder().encode(archive)!)
          : await File(packagePath).readAsBytes(),
    );
    final samples = <int>[];
    for (var i = 0; i < 3; i++) {
      final watch = Stopwatch()..start();
      await ThemeService.loadJsonSkins();
      samples.add(watch.elapsedMicroseconds);
      expect(ThemeService.skinById(installed.id), isNotNull);
    }
    // Keep machine-specific timings informational; the regression suite checks
    // eliminated I/O and first-frame identity without flaky duration limits.
    debugPrint('SKIN_STARTUP ${jsonEncode({'microseconds': samples})}');
  });
}
