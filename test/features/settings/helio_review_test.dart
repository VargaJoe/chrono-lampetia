// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/clock/presentation/skin_text.dart';
import 'package:solar_time/src/features/settings/application/app_settings.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/general_settings_page.dart';

import '../../helpers/m2_home_fixture.dart';
import '../../helpers/m2_test_harness.dart';

const _componentLabels = {
  ClockComponent.analogClock: 'Analog Clock',
  ClockComponent.digitalClock: 'Digital Clock',
  ClockComponent.solarTimeOffset: 'Solar Time Offset',
  ClockComponent.localTime: 'Local Time',
  ClockComponent.gpsLocation: 'Location coordinates',
  ClockComponent.locationSelector: 'Location Source Selector',
  ClockComponent.locationMap: 'Location Map',
  ClockComponent.locationSettings: 'Map location settings',
};

Finder _skinText(String value) => find.byWidgetPredicate(
  (widget) => widget is SkinText && widget.text == value,
);

Finder _homeComponent(ClockComponent component) => switch (component) {
  ClockComponent.analogClock => find.byType(AnalogClock),
  ClockComponent.digitalClock => find.byType(HelioDigitalSolar),
  ClockComponent.solarTimeOffset => _skinText('+00:34:56'),
  ClockComponent.localTime => _skinText('Local  12:00:00'),
  ClockComponent.gpsLocation => _skinText('47.50°N   19.04°E'),
  ClockComponent.locationSelector => find.byKey(
    const ValueKey('location-selector'),
  ),
  ClockComponent.locationMap => find.byKey(const ValueKey('home-map')),
  ClockComponent.locationSettings => find.byTooltip('Manage locations'),
};

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  // Fixed pumping also works when the live app is transitioning its ten-minute
  // atmosphere blend; navigation need not wait for the scenery to finish.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

Future<DisplayPreferences> _saveComponentChoices(
  WidgetTester tester,
  DisplayPreferences initial,
  List<String> titles,
) async {
  DisplayPreferences? saved;
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: ThemeService.getTheme(AppSkin.helio, Brightness.light),
      home: Builder(
        builder:
            (context) => Scaffold(
              body: TextButton(
                onPressed:
                    () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => GeneralSettingsPage(
                              isFixedTimeMode: false,
                              currentThemeMode: ThemeMode.light,
                              setThemeMode: (_) {},
                              selectedSkin: AppSkin.helio,
                              setSelectedSkin: (_) {},
                              simulationDateTime: DateTime(
                                2026,
                                10,
                                22,
                                12,
                                30,
                              ),
                              onFixedTimeModeChanged: (_) {},
                              onSimulationDateTimeChanged: (_) {},
                              displayPreferences: initial,
                              onDisplayPreferencesChanged: (_) {},
                              onApplySettings: (
                                _,
                                __,
                                ___,
                                ____,
                                display,
                              ) async {
                                saved = display;
                              },
                            ),
                      ),
                    ),
                child: const Text('Open Helio settings'),
              ),
            ),
      ),
    ),
  );
  await _tap(tester, find.text('Open Helio settings'));
  for (final title in titles) {
    await _tap(tester, find.widgetWithText(SwitchListTile, title));
  }
  expect(saved, isNull, reason: 'Component changes remain drafts before Save.');
  await _tap(tester, find.text('Save Settings'));
  expect(find.byType(GeneralSettingsPage), findsNothing);
  expect(saved, isNotNull);
  return saved!;
}

Future<void> _startPersistedApp(
  WidgetTester tester, {
  ThemeMode initialMode = ThemeMode.light,
  bool fixed = true,
}) async {
  await ClockSessionStore().save(
    ClockSession(
      source: LocationSourceType.manual,
      fixedTimeMode: fixed,
      fixedDateTime: DateTime(2026, 10, 22, 12, 30),
      savedLocations: const [
        SavedLocation(name: 'Budapest', latitude: 47.5, longitude: 19.04),
      ],
    ),
  );
  // No active coordinates or visible map: this exercises the real app's save
  // path without GPS, tile servers or a replacement persistence implementation.
  await tester.pumpWidget(
    MyApp(
      key: UniqueKey(),
      initialSettings: AppSettings(
        themeMode: initialMode,
        skin: AppSkin.helio,
        display: m2Preferences(showMap: false),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
  await _tap(tester, find.byKey(const ValueKey('home-settings')));
  expect(find.byType(GeneralSettingsPage), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory communityStore;
  setUpAll(() async {
    final root = Directory('build/test-fixtures').absolute;
    root.createSync(recursive: true);
    communityStore = root.createTempSync('helio-review-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProvider,
          (_) async => communityStore.path,
        );
    await loadM2Fonts();
    await ThemeService.loadJsonSkins();
    expect(ThemeService.isCatalogLoaded, isTrue);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    await communityStore.delete(recursive: true);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    final binding = TestWidgetsFlutterBinding.instance;
    binding.platformDispatcher.views.first.resetPhysicalSize();
    binding.platformDispatcher.views.first.resetDevicePixelRatio();
    binding.platformDispatcher.clearPlatformBrightnessTestValue();
    binding.platformDispatcher.clearAlwaysUse24HourTestValue();
  });

  for (final entry in _componentLabels.entries) {
    testWidgets(
      '${entry.value} changes the saved Helio home in both directions',
      (tester) async {
        var preferences = DisplayPreferences.defaults();
        await pumpM2Home(tester, preferences: preferences, fixedTime: false);
        expect(_homeComponent(entry.key), findsOneWidget);

        preferences = await _saveComponentChoices(tester, preferences, [
          entry.value,
        ]);
        expect(preferences.componentVisibility[entry.key], isFalse);
        await pumpM2Home(tester, preferences: preferences, fixedTime: false);
        expect(_homeComponent(entry.key), findsNothing);
        if (entry.key == ClockComponent.locationMap) {
          expect(_homeComponent(ClockComponent.locationSettings), findsNothing);
          expect(
            _homeComponent(ClockComponent.locationSelector),
            findsOneWidget,
          );
        }
        if (entry.key == ClockComponent.analogClock) {
          expect(_homeComponent(ClockComponent.digitalClock), findsOneWidget);
        }

        preferences = await _saveComponentChoices(tester, preferences, [
          entry.value,
        ]);
        expect(preferences.componentVisibility[entry.key], isTrue);
        await pumpM2Home(tester, preferences: preferences, fixedTime: false);
        expect(_homeComponent(entry.key), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'saving both clocks hidden keeps metadata, locations and settings',
    (tester) async {
      final saved = await _saveComponentChoices(
        tester,
        DisplayPreferences.defaults(),
        ['Analog Clock', 'Digital Clock'],
      );
      await pumpM2Home(tester, preferences: saved, fixedTime: false);
      expect(find.byType(AnalogClock), findsNothing);
      expect(find.byType(HelioDigitalSolar), findsNothing);
      for (final component in [
        ClockComponent.solarTimeOffset,
        ClockComponent.localTime,
        ClockComponent.gpsLocation,
        ClockComponent.locationSelector,
        ClockComponent.locationMap,
        ClockComponent.locationSettings,
      ]) {
        expect(_homeComponent(component), findsOneWidget);
      }
      expect(
        find.byKey(const ValueKey('home-settings')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final entry
      in {
        ThemeMode.system: 'System Default',
        ThemeMode.light: 'Light Mode',
        ThemeMode.dark: 'Dark Mode',
      }.entries) {
    testWidgets(
      '${entry.value} saves through MyApp and survives settings reload',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await _startPersistedApp(
          tester,
          initialMode:
              entry.key == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
        );
        await _tap(tester, find.text(entry.value));
        await _tap(tester, find.text('Apply'));
        expect(find.byType(GeneralSettingsPage), findsNothing);
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          entry.key,
        );
        Brightness homeBrightness() =>
            Theme.of(tester.element(find.byType(ClockHomeView))).brightness;
        expect(
          homeBrightness(),
          entry.key == ThemeMode.light ? Brightness.light : Brightness.dark,
        );
        final restored = (await tester.runAsync(AppSettings.load))!;
        expect(restored.themeMode, entry.key);
        expect(restored.skin, AppSkin.helio);
        expect(
          restored.display.componentVisibility[ClockComponent.locationMap],
          false,
        );

        if (entry.key == ThemeMode.system) {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.light;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(homeBrightness(), Brightness.light);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets(
    'date and time pickers persist fixed time through the real Apply',
    (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = false;
      await _startPersistedApp(tester, fixed: false);
      const fixedTimeNotice =
          'Fixed Time Mode affects this app. Android home screen widgets keep showing live solar time.';
      expect(find.text(fixedTimeNotice), findsOneWidget);
      await _tap(tester, find.text('Fixed Time Mode (test)'));
      expect(find.text(fixedTimeNotice), findsOneWidget);
      await _tap(tester, find.text('Select Date'));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await _tap(tester, find.text('24'));
      await _tap(tester, find.text('OK'));
      expect(find.text('Date: 2026-10-24'), findsOneWidget);

      await _tap(tester, find.text('Select Time'));
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await _tap(tester, find.byTooltip('Switch to text input mode'));
      final timeInputs = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextFormField),
      );
      expect(timeInputs, findsNWidgets(2));
      await tester.enterText(timeInputs.at(0), '6');
      await tester.enterText(timeInputs.at(1), '45');
      await _tap(tester, find.text('OK'));
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(find.textContaining(RegExp(r'^Time: .*45')), findsOneWidget);

      final before = await ClockSessionStore().load(DateTime(2026, 11, 5));
      expect(before.fixedTimeMode, isFalse);
      expect(before.fixedDateTime, DateTime(2026, 10, 22, 12, 30));
      await _tap(tester, find.text('Apply'));
      expect(find.byType(GeneralSettingsPage), findsNothing);
      final restored = await ClockSessionStore().load(DateTime(2027));
      expect(restored.fixedTimeMode, isTrue);
      expect(restored.fixedDateTime, DateTime(2026, 10, 24, 18, 45));
      expect(restored.source, LocationSourceType.manual);
      expect(restored.savedLocations.single.name, 'Budapest');
      final home = tester.widget<ClockHomeView>(find.byType(ClockHomeView));
      expect(home.fixedTime, isTrue);
      expect(home.localTime, restored.fixedDateTime);
      expect(_skinText('FIXED TIME'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
