// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_storage.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/skin_packages_page.dart';

class _Storage implements SkinPackageStorage {
  int writes = 0;
  @override
  bool get supported => true;
  @override
  Future<Map<String, String>> readIndex() async => {};
  @override
  Future<Uint8List> readPackage(String revision) async =>
      throw StateError('No packages');
  @override
  Future<void> commit(
    Map<String, String> index, {
    String? revision,
    Uint8List? bytes,
  }) async {
    writes++;
  }
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets(
      '$platform sends usable package filters to the native picker',
      (tester) async {
        Map<Object?, Object?>? request;
        const channel = MethodChannel('plugins.flutter.io/file_selector');
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'openFile');
              request = Map<Object?, Object?>.from(call.arguments as Map);
              return null; // System picker cancelled: no package or preferences change.
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final storage = _Storage();
        await tester.pumpWidget(
          MaterialApp(
            home: SkinPackagesPage(
              selectedSkin: AppSkin.helio,
              preferences: DisplayPreferences.defaults(),
              brightness: Brightness.light,
              service: SkinPackageService(storage: storage),
            ),
          ),
        );
        final button = find.byKey(const ValueKey('import-skin'));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(request, isNotNull);
        final groups = request!['acceptedTypeGroups'] as List;
        if (platform == TargetPlatform.android) {
          expect(
            groups,
            isEmpty,
            reason:
                'Unknown extension must remain selectable in Android document providers.',
          );
        } else {
          expect((groups.first as Map)['extensions'], ['solar-skin', 'zip']);
          expect(groups, hasLength(2));
        }
        expect(storage.writes, 0);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant({platform}),
    );
  }
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'cancel and invalid UI import preserve settings at $size / 200%',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final storage = _Storage();
        final service = SkinPackageService(storage: storage);
        var attempts = 0;
        final preferences = DisplayPreferences.defaults().copyWith(
          pinMap: true,
          smoothSecondHand: true,
        );
        final before = preferences.toJson();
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
              preferences: preferences,
              brightness: Brightness.dark,
              service: service,
              pickPackage:
                  () async =>
                      ++attempts == 1 ? null : Uint8List.fromList([1, 2, 3]),
            ),
          ),
        );
        final button = find.byKey(const ValueKey('import-skin'));
        await tester.scrollUntilVisible(
          button,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.textContaining('Skin was not imported.'), findsNothing);
        await tester.scrollUntilVisible(
          button,
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.textContaining('Skin was not imported.'), findsOneWidget);
        expect(storage.writes, 0);
        expect(service.installed, isEmpty);
        expect(preferences.toJson(), before);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
