// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/skin_packages/package_platform_native.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/skin_packages_page.dart';
import 'package:solar_time/src/features/settings/presentation/skin_preview_page.dart';

import '../../helpers/m2_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  late Uint8List bytes;
  final service = SkinPackageService.instance;

  // Keep file I/O and the singleton's initial Future queue in the real async
  // zone. Initializing its queue in testWidgets and awaiting it in runAsync
  // would leave its first microtask parked in the fake zone indefinitely.
  setUpAll(() async {
    temporary = await Directory.systemTemp.createTemp('solar-skin-ui-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => temporary.path,
        );
    SharedPreferences.setMockInitialValues({
      'displaySettings.v1': 'saved-settings-sentinel',
    });
    await service.initialize();
    await loadM2Fonts();
    final archive = Archive();
    final root = Directory('examples/community_skin/copper_dunes');
    for (final file in root.listSync(recursive: true).whereType<File>()) {
      final name = file.path
          .substring(root.path.length + 1)
          .replaceAll('\\', '/');
      final content = file.readAsBytesSync();
      archive.addFile(ArchiveFile(name, content.length, content));
    }
    bytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    await ThemeService.loadJsonSkins();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    await temporary.delete(recursive: true);
  });

  testWidgets(
    'real package UI import, preview, choice and independent disk reload',
    (tester) async {
      AppSkin? chosen;
      final preferences = DisplayPreferences.defaults().copyWith(
        componentVisibility: {
          ...DisplayPreferences.defaults().componentVisibility,
          ClockComponent.locationMap: false,
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      chosen = await Navigator.push<AppSkin>(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => SkinPackagesPage(
                                selectedSkin: AppSkin.helio,
                                preferences: preferences,
                                brightness: Brightness.dark,
                                pickPackage: () async => bytes,
                              ),
                        ),
                      );
                    },
                    child: const Text('Open packages'),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('Open packages'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-skin')));
      for (
        var i = 0;
        i < 100 && find.byType(SkinPreviewPage).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(find.byType(SkinPreviewPage), findsOneWidget);
      final view = tester.widget<ClockHomeView>(find.byType(ClockHomeView));
      expect(view.skin.id, 'community.copper_dunes');
      await waitForM2ClockAssets(tester);
      final analog = tester.widget<AnalogClock>(find.byType(AnalogClock));
      expect(
        analog.components!.hourHandImage,
        startsWith('solar-skin:community.copper_dunes:'),
      );
      expect(
        ThemeService.getSkinConfiguration(view.skin).availableClockFaces,
        hasLength(5),
      );
      await tester.tap(find.text('Use this skin'));
      await tester.pumpAndSettle();
      expect(chosen!.id, 'community.copper_dunes');
      expect(find.byType(SkinPackagesPage), findsNothing);
      // Drain the preview's asynchronous theme reload while the fake zone can
      // still be pumped. pumpAndSettle alone cannot wait for filesystem I/O.
      var themesReady = false;
      Object? reloadError;
      ThemeService.loadJsonSkins().then(
        (_) => themesReady = true,
        onError: (Object error) {
          reloadError = error;
          themesReady = true;
        },
      );
      for (var i = 0; i < 100 && !themesReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(themesReady, isTrue, reason: 'Theme storage reload must finish');
      expect(reloadError, isNull);
      await tester.runAsync(() async {
        // Fresh service has no UI state or original import file to consult.
        final restarted = SkinPackageService(
          storage: FileSkinPackageStorage(
            directoryPath: '${temporary.path}/skin_packages_v1',
          ),
        );
        await restarted.initialize();
        expect(restarted.installed.single.id, chosen!.id);
        expect(
          restarted.configurations[chosen!.id]!.components!.hourHandImage,
          analog.components!.hourHandImage,
        );
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString('displaySettings.v1'),
          'saved-settings-sentinel',
        );
      });
      expect(tester.takeException(), isNull);
      await _verifyUnavailableRecovery(tester, service, bytes, temporary);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}

Future<void> _verifyUnavailableRecovery(
  WidgetTester tester,
  SkinPackageService service,
  Uint8List bytes,
  Directory temporary,
) async {
  var prepared = false;
  Object? preparationError;
  Future<void> prepareUnavailable() async {
    await service.importBytes(bytes, replace: true);
    final revision = service.installed.single.revision;
    await File(
      '${temporary.path}/skin_packages_v1/$revision.solar-skin',
    ).delete();
    await service.reload();
    await ThemeService.loadJsonSkins();
  }

  prepareUnavailable().then(
    (_) => prepared = true,
    onError: (Object error) {
      preparationError = error;
      prepared = true;
    },
  );
  for (var i = 0; i < 100 && !prepared; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(prepared, isTrue, reason: 'Native package preparation must finish');
  expect(preparationError, isNull);
  expect(service.installed, isEmpty);
  expect(service.unavailablePackageIds, ['community.copper_dunes']);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
      home: SkinPackagesPage(
        selectedSkin: AppSkin.helio,
        preferences: DisplayPreferences.defaults(),
        brightness: Brightness.light,
        service: service,
        pickPackage: () async => null,
      ),
    ),
  );
  final remove = find.byKey(
    const ValueKey('remove-unavailable-community.copper_dunes'),
  );
  await tester.scrollUntilVisible(remove, 180);
  await tester.ensureVisible(remove);
  await tester.pumpAndSettle();
  expect(remove.hitTestable(), findsOneWidget);
  await tester.tap(remove);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();
  expect(service.unavailablePackageIds, hasLength(1));
  await tester.ensureVisible(remove);
  await tester.pumpAndSettle();
  await tester.tap(remove);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
  await tester.pump();
  final entry = find.byKey(
    const ValueKey('unavailable-skin-community.copper_dunes'),
  );
  for (var i = 0; i < 100 && entry.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(service.unavailablePackageIds, isEmpty);
  expect(entry, findsNothing);
  expect(find.textContaining('Skin could not be removed'), findsNothing);
  await tester.runAsync(() async {
    final stored = FileSkinPackageStorage(
      directoryPath: '${temporary.path}/skin_packages_v1',
    );
    expect(await stored.readIndex(), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('displaySettings.v1'), 'saved-settings-sentinel');
  });
  expect(tester.takeException(), isNull);
}
