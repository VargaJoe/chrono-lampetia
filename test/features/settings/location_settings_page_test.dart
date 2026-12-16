// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';
import 'package:solar_time/src/features/settings/presentation/location_settings_page.dart';

Future<void> _openSettings(
  WidgetTester tester, {
  required Future<void> Function(LocationSourceType, SavedLocation?) onSave,
  LocationSourceType source = LocationSourceType.gps,
  SavedLocation? manualLocation,
  List<SavedLocation> savedLocations = const [],
  Future<void> Function(SavedLocation)? onAdd,
  Future<void> Function(List<SavedLocation>)? onUpdate,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder:
            (context) => Scaffold(
              body: ElevatedButton(
                onPressed:
                    () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder:
                            (_) => LocationSettingsPage(
                              activeLocationSourceType: source,
                              manualLocationDetails: manualLocation,
                              savedLocations: savedLocations,
                              onLocationSourceChanged: onSave,
                              onSavedLocationAdded: onAdd ?? (_) async {},
                              updateSavedLocations: onUpdate ?? (_) async {},
                            ),
                      ),
                    ),
                child: const Text('Open settings'),
              ),
            ),
      ),
    ),
  );
  await tester.tap(find.text('Open settings'));
  await tester.pumpAndSettle();
}

Finder _input(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

String _inputValue(WidgetTester tester, String label) =>
    tester.widget<TextField>(_input(label)).controller!.text;

DropdownButton<String> _savedDropdown(WidgetTester tester) =>
    tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>));

void _manualTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(
    name,
    (tester) => http.runWithClient(
      () async {
        tester.view.physicalSize = const Size(1000, 2200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await body(tester);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async {
        // Exercise the form/map widget without any external requests. This valid
        // one-pixel PNG is the transparent fixture used by Flutter's image tests.
        expect(request.url.host, 'tile.openstreetmap.org');
        return http.Response.bytes(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAABmJLR0QA/wD/AP+gvaeT'
            'AAAACXBIWXMAAAsTAAALEwEAmpwYAAAAB3RJTUUH5gMQFwcdLl4wmwAAAAtJREFU'
            'CNdjYAACAAAFAAHiJgWbAAAAAElFTkSuQmCC',
          ),
          200,
          headers: {'content-type': 'image/png'},
        );
      }),
    ),
  );
}

void main() {
  testWidgets('settings stay open until persistence completes', (tester) async {
    final persisted = Completer<void>();
    var calls = 0;
    await _openSettings(
      tester,
      onSave: (source, location) {
        calls++;
        expect(source, LocationSourceType.gps);
        expect(location, isNull);
        return persisted.future;
      },
    );
    await tester.tap(find.text('Save Settings'));
    await tester.pump();
    expect(find.byType(LocationSettingsPage), findsOneWidget);
    expect(find.text('Saving…'), findsOneWidget);
    expect(calls, 1);
    persisted.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LocationSettingsPage), findsNothing);
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('failed persistence keeps settings open and allows retry', (
    tester,
  ) async {
    var calls = 0;
    await _openSettings(
      tester,
      onSave: (_, __) async {
        if (++calls == 1) throw StateError('test persistence failure');
      },
    );
    await tester.tap(find.text('Save Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(LocationSettingsPage), findsOneWidget);
    expect(
      find.text('Could not save settings. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Save Settings'), findsOneWidget);
    await tester.tap(find.text('Save Settings'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(LocationSettingsPage), findsNothing);
  });

  testWidgets('closing the route during a failed save is safe', (tester) async {
    final persisted = Completer<void>();
    await _openSettings(tester, onSave: (_, __) => persisted.future);
    await tester.tap(find.text('Save Settings'));
    await tester.pump();
    Navigator.of(tester.element(find.byType(LocationSettingsPage))).pop();
    await tester.pumpAndSettle();
    persisted.completeError(StateError('test persistence failure'));
    await tester.pump();
    expect(find.byType(LocationSettingsPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  _manualTest(
    'manual add retries a failed write and selects only after persistence',
    (tester) async {
      var attempts = 0;
      final persisted = Completer<void>();
      final stored = <SavedLocation>[];
      SavedLocation? applied;
      await _openSettings(
        tester,
        source: LocationSourceType.manual,
        onAdd: (location) async {
          if (++attempts == 1) throw StateError('test write failure');
          await persisted.future;
          stored.add(location);
        },
        onSave: (source, location) async {
          expect(source, LocationSourceType.manual);
          applied = location;
        },
      );
      await tester.enterText(_input('Latitude (-90 to 90)'), '12.25');
      await tester.enterText(_input('Longitude (-180 to 180)'), '-45.5');
      await tester.enterText(_input('Location Name (Optional)'), 'Test Harbor');
      await tester.tap(find.text('Save Current Lat/Lon'));
      await tester.pumpAndSettle();
      expect(stored, isEmpty);
      expect(find.byType(ListTile), findsNothing);
      expect(
        find.text('Could not save location. Please try again.'),
        findsOneWidget,
      );
      expect(_inputValue(tester, 'Latitude (-90 to 90)'), '12.25');
      expect(_inputValue(tester, 'Longitude (-180 to 180)'), '-45.5');

      await tester.tap(find.text('Save Current Lat/Lon'));
      await tester.pump();
      expect(attempts, 2);
      expect(stored, isEmpty);
      expect(find.byType(ListTile), findsNothing);
      persisted.complete();
      await tester.pumpAndSettle();
      const expected = SavedLocation(
        name: 'Test Harbor',
        latitude: 12.25,
        longitude: -45.5,
      );
      expect(stored, [expected]);
      expect(find.byType(ListTile), findsOneWidget);
      expect(_savedDropdown(tester).value, expected.selectionKey);
      final marker =
          tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single;
      expect(marker.point.latitude, expected.latitude);
      expect(marker.point.longitude, expected.longitude);
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(applied, expected);
      expect(find.byType(LocationSettingsPage), findsNothing);
    },
  );

  _manualTest(
    'same-name places keep distinct selections and manual coordinates',
    (tester) async {
      const first = SavedLocation(
        name: 'Test Place',
        latitude: 10,
        longitude: 20,
      );
      const second = SavedLocation(
        name: 'Test Place',
        latitude: -10,
        longitude: -20,
      );
      SavedLocation? applied;
      await _openSettings(
        tester,
        source: LocationSourceType.manual,
        manualLocation: first,
        savedLocations: [first, second],
        onSave: (_, location) async => applied = location,
      );
      expect(_savedDropdown(tester).value, first.selectionKey);
      expect(_savedDropdown(tester).items!.map((item) => item.value), [
        first.selectionKey,
        second.selectionKey,
      ]);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      // The popup copies menu children into its route rather than retaining the
      // DropdownMenuItem widgets. Its last matching label is the second place.
      await tester.tap(find.text('Test Place').last);
      await tester.pumpAndSettle();
      expect(_savedDropdown(tester).value, second.selectionKey);
      expect(_inputValue(tester, 'Latitude (-90 to 90)'), '-10.0');
      expect(_inputValue(tester, 'Longitude (-180 to 180)'), '-20.0');
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(applied, second);
    },
  );

  _manualTest(
    'editing the selected place preserves its sibling and retries failed persistence',
    (tester) async {
      const first = SavedLocation(
        name: 'Test Place',
        latitude: 10,
        longitude: 20,
      );
      const sibling = SavedLocation(
        name: 'Test Place',
        latitude: -10,
        longitude: -20,
      );
      final stored = <SavedLocation>[first, sibling];
      final persisted = Completer<void>();
      var attempts = 0;
      SavedLocation? applied;
      await _openSettings(
        tester,
        source: LocationSourceType.manual,
        manualLocation: first,
        savedLocations: List.of(stored),
        onUpdate: (locations) async {
          if (++attempts == 1) throw StateError('test write failure');
          await persisted.future;
          stored
            ..clear()
            ..addAll(locations);
        },
        onSave: (_, location) async => applied = location,
      );
      await tester.tap(find.byTooltip('Edit Location').first);
      await tester.pumpAndSettle();
      await tester.enterText(_input('Location Name'), 'Edited Test Place');
      await tester.enterText(_input('Latitude'), '11.5');
      await tester.enterText(_input('Longitude'), '21.75');
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not update location. Please try again.'),
        findsOneWidget,
      );
      expect(stored, [first, sibling]);
      expect(_savedDropdown(tester).value, first.selectionKey);
      expect(_inputValue(tester, 'Location Name'), 'Edited Test Place');
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(stored, [first, sibling]);
      persisted.complete();
      await tester.pumpAndSettle();
      const edited = SavedLocation(
        name: 'Edited Test Place',
        latitude: 11.5,
        longitude: 21.75,
      );
      expect(stored, [edited, sibling]);
      expect(find.byType(AlertDialog), findsNothing);
      expect(_savedDropdown(tester).value, edited.selectionKey);
      expect(_inputValue(tester, 'Latitude (-90 to 90)'), '11.5');
      expect(_inputValue(tester, 'Longitude (-180 to 180)'), '21.75');
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(applied, edited);
    },
  );

  _manualTest(
    'deleting a selected same-name place retries without losing manual coordinates',
    (tester) async {
      const selected = SavedLocation(
        name: 'Test Place',
        latitude: 10,
        longitude: 20,
      );
      const sibling = SavedLocation(
        name: 'Test Place',
        latitude: -10,
        longitude: -20,
      );
      final stored = <SavedLocation>[selected, sibling];
      final persisted = Completer<void>();
      var attempts = 0;
      SavedLocation? applied;
      await _openSettings(
        tester,
        source: LocationSourceType.manual,
        manualLocation: selected,
        savedLocations: List.of(stored),
        onUpdate: (locations) async {
          if (++attempts == 1) throw StateError('test write failure');
          await persisted.future;
          stored
            ..clear()
            ..addAll(locations);
        },
        onSave: (_, location) async => applied = location,
      );
      await tester.tap(find.byTooltip('Delete Location').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not delete location. Please try again.'),
        findsOneWidget,
      );
      expect(stored, [selected, sibling]);
      expect(_savedDropdown(tester).value, selected.selectionKey);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pump();
      expect(find.text('Deleting…'), findsOneWidget);
      expect(stored, [selected, sibling]);
      persisted.complete();
      await tester.pumpAndSettle();
      expect(stored, [sibling]);
      expect(find.byType(ListTile), findsOneWidget);
      expect(_savedDropdown(tester).value, isNull);
      expect(_savedDropdown(tester).items!.single.value, sibling.selectionKey);
      expect(_inputValue(tester, 'Latitude (-90 to 90)'), '10.0');
      expect(_inputValue(tester, 'Longitude (-180 to 180)'), '20.0');
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(applied, selected);
      expect(find.byType(LocationSettingsPage), findsNothing);
    },
  );

  _manualTest('nonfinite and out-of-range manual coordinates cannot be saved', (
    tester,
  ) async {
    var adds = 0;
    var saves = 0;
    await _openSettings(
      tester,
      source: LocationSourceType.manual,
      onAdd: (_) async {
        adds++;
      },
      onSave: (_, __) async {
        saves++;
      },
    );
    for (final input in [
      ('NaN', '20'),
      ('10', 'Infinity'),
      ('91', '20'),
      ('10', '-181'),
    ]) {
      await tester.enterText(_input('Latitude (-90 to 90)'), input.$1);
      await tester.enterText(_input('Longitude (-180 to 180)'), input.$2);
      await tester.tap(find.text('Save Current Lat/Lon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(adds, 0);
      expect(saves, 0);
      expect(find.byType(LocationSettingsPage), findsOneWidget);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        isEmpty,
      );
    }
  });
}
