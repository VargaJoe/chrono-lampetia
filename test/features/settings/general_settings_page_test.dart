// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/general_settings_page.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory communityStore;
  setUpAll(() async {
    final root = Directory('build/test-fixtures').absolute;
    root.createSync(recursive: true);
    communityStore = root.createTempSync('general-settings-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProvider,
          (_) async => communityStore.path,
        );
    await ThemeService.loadJsonSkins();
    expect(ThemeService.isCatalogLoaded, isTrue);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    await communityStore.delete(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // These tests own settings and preferences, not the optional community-skin
    // directory consulted by Android's refresh. Keep that I/O deterministic.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async {
          throw PlatformException(code: 'community_store_unavailable_in_test');
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
  });

  Future<void> tapVisible(
    WidgetTester tester,
    Finder finder, {
    bool updatesAndroidWidget = false,
  }) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    if (updatesAndroidWidget) {
      await tester.runAsync(() => tester.tap(finder));
    } else {
      await tester.tap(finder);
    }
    if (updatesAndroidWidget) {
      // Android's refresh includes native file futures. Drive both clocks until
      // the saved page closes, just as the asset harness waits for image codecs.
      for (
        var attempt = 0;
        attempt < 100 && find.byType(GeneralSettingsPage).evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }
    await tester.pumpAndSettle();
  }

  SwitchListTile toggle(WidgetTester tester, String title) =>
      tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title));

  Future<void> open(
    WidgetTester tester,
    Future<void> Function(
      bool,
      DateTime,
      ThemeMode,
      AppSkin,
      DisplayPreferences,
    )
    save, {
    AppSkin initialSkin = AppSkin.classic,
    DisplayPreferences? preferences,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: TextButton(
                  onPressed:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => GeneralSettingsPage(
                                currentThemeMode: ThemeMode.light,
                                setThemeMode: (_) {},
                                selectedSkin: initialSkin,
                                setSelectedSkin: (_) {},
                                isFixedTimeMode: false,
                                simulationDateTime: DateTime(
                                  2026,
                                  10,
                                  22,
                                  12,
                                  30,
                                ),
                                onFixedTimeModeChanged: (_) {},
                                onSimulationDateTimeChanged: (_) {},
                                displayPreferences:
                                    preferences ??
                                    DisplayPreferences.defaults(),
                                onDisplayPreferencesChanged: (_) {},
                                onApplySettings: save,
                              ),
                        ),
                      ),
                  child: const Text('Open'),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  for (final button in ['Apply', 'Save Settings']) {
    testWidgets(
      '$button commits widget drafts with app settings',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          WidgetPrefsKeys.widgetTransparentBackground: false,
          WidgetPrefsKeys.widgetShowAtmosphere: true,
          WidgetPrefsKeys.widgetDigital2x2Layout: WidgetPrefsKeys.layoutStacked,
          WidgetPrefsKeys.widgetLastLatitude: 47.5,
        });
        final prefs = await SharedPreferences.getInstance();
        DisplayPreferences? saved;
        await open(
          tester,
          (_, __, ___, ____, display) async => saved = display,
          initialSkin: AppSkin.helio,
        );
        await tapVisible(tester, find.text('Digital Clock'));
        await tapVisible(tester, find.text('Transparent background'));
        await tapVisible(tester, find.text('Digital 2×2 — inline'));
        expect(saved, isNull);
        expect(
          prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
          isFalse,
        );
        expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isTrue);
        expect(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
          WidgetPrefsKeys.layoutStacked,
        );

        await tapVisible(tester, find.text(button), updatesAndroidWidget: true);
        expect(
          saved,
          isNotNull,
          reason: '$button must invoke the save callback.',
        );
        expect(find.byType(GeneralSettingsPage), findsNothing);
        expect(
          saved!.componentVisibility[ClockComponent.digitalClock],
          isFalse,
        );
        expect(
          prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
          isTrue,
        );
        expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
        expect(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
          WidgetPrefsKeys.layoutInline,
        );
        expect(prefs.getDouble(WidgetPrefsKeys.widgetLastLatitude), 47.5);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      '$button saves display and fixed time through the same callback',
      (tester) async {
        var calls = 0;
        await open(tester, (fixed, date, mode, skin, display) async {
          calls++;
          expect(fixed, isTrue);
          expect(date, DateTime(2026, 10, 22, 12, 30));
          expect(
            display.componentVisibility[ClockComponent.digitalClock],
            isFalse,
          );
          expect(skin, AppSkin.classic);
          expect(mode, ThemeMode.light);
        });
        expect(
          find.widgetWithText(SwitchListTile, 'Readability panels'),
          findsOneWidget,
        );
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Digital Clock'),
            )
            .onChanged!(false);
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Fixed Time Mode (test)'),
            )
            .onChanged!(true);
        await tester.pump();
        await tester.ensureVisible(find.text(button));
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(find.byType(GeneralSettingsPage), findsNothing);
      },
    );
  }

  for (final systemBack in [false, true]) {
    testWidgets(
      '${systemBack ? 'system' : 'toolbar'} Back discards app and widget drafts',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          WidgetPrefsKeys.widgetTransparentBackground: true,
          WidgetPrefsKeys.widgetShowAtmosphere: false,
          WidgetPrefsKeys.widgetDigital2x2Layout: WidgetPrefsKeys.layoutInline,
        });
        final prefs = await SharedPreferences.getInstance();
        var saves = 0;
        await open(
          tester,
          (_, __, ___, ____, _____) async => saves++,
          initialSkin: AppSkin.helio,
        );
        await tapVisible(tester, find.text('Digital Clock'));
        await tapVisible(tester, find.text('Transparent background'));
        await tapVisible(tester, find.text('Digital 2×2 — stacked'));
        expect(toggle(tester, 'Transparent background').value, isFalse);
        expect(
          prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
          isTrue,
        );
        expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
        expect(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
          WidgetPrefsKeys.layoutInline,
        );

        if (systemBack) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await tapVisible(tester, find.byType(BackButton));
        }
        expect(find.byType(GeneralSettingsPage), findsNothing);
        expect(saves, 0);
        expect(
          prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
          isTrue,
        );
        expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
        expect(
          prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
          WidgetPrefsKeys.layoutInline,
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(toggle(tester, 'Digital Clock').value, isTrue);
        expect(toggle(tester, 'Transparent background').value, isTrue);
        expect(
          tester
              .widgetList<RadioListTile<WidgetDigital2x2Layout>>(
                find.byType(RadioListTile<WidgetDigital2x2Layout>),
              )
              .every(
                (tile) => tile.groupValue == WidgetDigital2x2Layout.inline,
              ),
          isTrue,
        );
      },
    );
  }

  testWidgets(
    'saving unchanged widget choices preserves existing preferences',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        WidgetPrefsKeys.widgetShowAtmosphere: false,
        WidgetPrefsKeys.widgetLastLongitude: 19.3,
      });
      final prefs = await SharedPreferences.getInstance();
      await open(tester, (_, __, ___, ____, _____) async {});
      // Returning a draft to its original value must also be a no-op.
      await tapVisible(tester, find.text('Transparent background'));
      await tapVisible(tester, find.text('Transparent background'));
      await tapVisible(tester, find.text('Apply'));
      expect(prefs.getKeys(), {
        WidgetPrefsKeys.widgetShowAtmosphere,
        WidgetPrefsKeys.widgetLastLongitude,
      });
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
      expect(prefs.getDouble(WidgetPrefsKeys.widgetLastLongitude), 19.3);
    },
  );

  testWidgets(
    'layout-only save leaves the atmosphere preference unchanged',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        WidgetPrefsKeys.widgetTransparentBackground: false,
        WidgetPrefsKeys.widgetShowAtmosphere: false,
      });
      final prefs = await SharedPreferences.getInstance();
      await open(tester, (_, __, ___, ____, _____) async {});
      await tapVisible(tester, find.text('Digital 2×2 — inline'));
      await tapVisible(tester, find.text('Apply'), updatesAndroidWidget: true);
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
        isFalse,
      );
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
      expect(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        WidgetPrefsKeys.layoutInline,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Windows explains unavailable Android widgets and preserves their preferences',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        WidgetPrefsKeys.widgetTransparentBackground: true,
        WidgetPrefsKeys.widgetShowAtmosphere: false,
        WidgetPrefsKeys.widgetDigital2x2Layout: WidgetPrefsKeys.layoutInline,
      });
      final prefs = await SharedPreferences.getInstance();
      var saved = false;
      await open(tester, (_, __, ___, ____, _____) async => saved = true);
      expect(find.text('ANDROID HOME SCREEN WIDGET'), findsOneWidget);
      expect(
        find.text('Home screen widgets are available on Android devices.'),
        findsOneWidget,
      );
      final transparent = toggle(tester, 'Transparent background');
      expect(transparent.value, isTrue);
      expect(transparent.onChanged, isNull);
      final layouts = tester.widgetList<RadioListTile<WidgetDigital2x2Layout>>(
        find.byType(RadioListTile<WidgetDigital2x2Layout>),
      );
      expect(layouts, hasLength(2));
      expect(layouts.every((tile) => tile.onChanged == null), isTrue);
      expect(
        layouts.every(
          (tile) => tile.groupValue == WidgetDigital2x2Layout.inline,
        ),
        isTrue,
      );
      await tapVisible(tester, find.text('Apply'));
      expect(saved, isTrue);
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
        isTrue,
      );
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
      expect(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        WidgetPrefsKeys.layoutInline,
      );
      expect(prefs.getKeys(), {
        WidgetPrefsKeys.widgetTransparentBackground,
        WidgetPrefsKeys.widgetShowAtmosphere,
        WidgetPrefsKeys.widgetDigital2x2Layout,
      });
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('pin controls follow visibility without clearing saved choices', (
    tester,
  ) async {
    DisplayPreferences? saved;
    await open(
      tester,
      (_, __, ___, ____, display) async => saved = display,
      initialSkin: AppSkin.helio,
      preferences: DisplayPreferences.defaults().copyWith(pinMap: true),
    );
    await tapVisible(tester, find.text('Analog Clock'));
    expect(toggle(tester, 'Pin clock').onChanged, isNotNull);
    await tapVisible(tester, find.text('Digital Clock'));
    expect(toggle(tester, 'Pin clock').onChanged, isNull);
    expect(toggle(tester, 'Pin clock').value, isTrue);
    expect(
      find.text('Enable Analog Clock or Digital Clock to pin it.'),
      findsOne,
    );
    await tapVisible(tester, find.text('Location Map'));
    expect(toggle(tester, 'Pin map').onChanged, isNull);
    expect(toggle(tester, 'Pin map').value, isTrue);
    expect(toggle(tester, 'Map location settings').onChanged, isNull);
    expect(toggle(tester, 'Map location settings').value, isTrue);
    expect(find.text('Enable Location Map to pin it.'), findsOne);

    await tapVisible(tester, find.text('Digital Clock'));
    expect(toggle(tester, 'Pin clock').onChanged, isNotNull);
    expect(toggle(tester, 'Pin clock').value, isTrue);
    await tapVisible(tester, find.text('Digital Clock'));
    await tapVisible(tester, find.text('Location Map'));
    expect(toggle(tester, 'Pin map').onChanged, isNotNull);
    expect(toggle(tester, 'Pin map').value, isTrue);
    expect(toggle(tester, 'Map location settings').onChanged, isNotNull);
    expect(toggle(tester, 'Map location settings').value, isTrue);
    await tapVisible(tester, find.text('Location Map'));
    await tapVisible(tester, find.text('Apply'));
    expect(saved!.pinClock, isTrue);
    expect(saved!.pinMap, isTrue);
    expect(saved!.componentVisibility[ClockComponent.analogClock], isFalse);
    expect(saved!.componentVisibility[ClockComponent.digitalClock], isFalse);
    expect(saved!.componentVisibility[ClockComponent.locationMap], isFalse);
  });

  testWidgets(
    'Apply saves panel, motion and canonical skin-supported face choices',
    (tester) async {
      DisplayPreferences? saved;
      await open(
        tester,
        (_, __, ___, ____, display) async => saved = display,
        initialSkin: AppSkin.metropolis,
        preferences: DisplayPreferences.defaults().copyWith(
          selectedClockFace: 'Quarter Ticks',
        ),
      );
      final faces = tester.widgetList<RadioListTile<String>>(
        find.byType(RadioListTile<String>),
      );
      expect(
        faces.map((tile) => tile.value),
        ThemeService.getSkinConfiguration(
          AppSkin.metropolis,
        ).availableClockFaces,
      );
      expect(faces.map((tile) => tile.value), isNot(contains('empty')));
      expect(faces.map((tile) => tile.value), isNot(contains('frameOnly')));
      expect(faces.map((tile) => tile.value), isNot(contains('quarterHours')));
      expect(faces.every((tile) => tile.groupValue == 'quarterTicks'), isTrue);
      for (final title in ['Readability panels', 'Smooth second hand']) {
        final tile = tester.widget<SwitchListTile>(
          find.widgetWithText(SwitchListTile, title),
        );
        expect(tile.value, isFalse);
        tile.onChanged!(true);
        await tester.pump();
      }
      tester
          .widget<RadioListTile<String>>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is RadioListTile<String> &&
                  widget.value == 'handsOnly',
            ),
          )
          .onChanged!('handsOnly');
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Pin clock'),
          )
          .onChanged!(false);
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Pin map'),
          )
          .onChanged!(true);
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(saved!.readabilityPanels, isTrue);
      expect(saved!.smoothSecondHand, isTrue);
      expect(saved!.selectedClockFace, 'handsOnly');
      expect(saved!.pinClock, isFalse);
      expect(saved!.pinMap, isTrue);
    },
  );

  testWidgets(
    'save waits for persistence and allows retry after failure',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        WidgetPrefsKeys.widgetTransparentBackground: false,
        WidgetPrefsKeys.widgetShowAtmosphere: true,
        WidgetPrefsKeys.widgetDigital2x2Layout: WidgetPrefsKeys.layoutStacked,
      });
      final prefs = await SharedPreferences.getInstance();
      final pending = Completer<void>();
      var calls = 0;
      await open(tester, (_, __, ___, ____, _____) async {
        if (++calls == 1) await pending.future;
      });
      await tapVisible(tester, find.text('Transparent background'));
      await tapVisible(tester, find.text('Digital 2×2 — inline'));
      await tester.tap(find.text('Apply'));
      await tester.pump();
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
        isFalse,
      );
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isTrue);
      expect(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        WidgetPrefsKeys.layoutStacked,
      );
      expect(find.byType(GeneralSettingsPage), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Apply'))
            .onPressed,
        isNull,
      );
      pending.completeError(StateError('disk full'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save settings. Please try again.'),
        findsOneWidget,
      );
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
        isFalse,
      );
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isTrue);
      expect(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        WidgetPrefsKeys.layoutStacked,
      );
      await tapVisible(tester, find.text('Apply'), updatesAndroidWidget: true);
      expect(calls, 2);
      expect(find.byType(GeneralSettingsPage), findsNothing);
      expect(
        prefs.getBool(WidgetPrefsKeys.widgetTransparentBackground),
        isTrue,
      );
      expect(prefs.getBool(WidgetPrefsKeys.widgetShowAtmosphere), isFalse);
      expect(
        prefs.getString(WidgetPrefsKeys.widgetDigital2x2Layout),
        WidgetPrefsKeys.layoutInline,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
