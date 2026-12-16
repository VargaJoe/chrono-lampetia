// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Actual unchanged app/widget rendering of an existing-schema photo package.
// flutter test --no-pub tool/capture_cody_supported_skin_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

import '../test/helpers/m2_home_fixture.dart';
import '../test/helpers/m2_test_harness.dart';

const _archive =
    'artifacts/community-examples/cody-walk-preview/cody-walk-0.1.0-review.solar-skin';
final _out = Directory('docs/design/cody/current-logic');
final _time = DateTime.utc(2026, 11, 17, 10, 10, 37);
late AppSkin _skin;

void _text(Canvas c, String value, Offset at, double size) {
  final p = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: value,
      style: TextStyle(
        fontFamily: 'Figtree',
        fontSize: size,
        color: const Color(0xFF29473D),
      ),
    ),
  )..layout();
  p.paint(c, at);
  p.dispose();
}

Future<void> _sheet() async {
  final r = ui.PictureRecorder();
  final c = Canvas(r)..drawColor(const Color(0xFFF3EEE4), BlendMode.src);
  _text(c, 'Egy közös séta', const Offset(24, 16), 30);
  _text(
    c,
    'Valós alkalmazás-előnézet · változatlan skinformátum',
    const Offset(25, 56),
    14,
  );
  for (var i = 0; i < 2; i++) {
    final name = i == 0 ? 'analog' : 'digital';
    final codec = await ui.instantiateImageCodec(
      await File('${_out.path}/$name.png').readAsBytes(),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    _text(
      c,
      i == 0 ? 'ANALÓG + DIGITÁLIS' : 'CSAK DIGITÁLIS',
      Offset(25 + i * 414.0, 92),
      12,
    );
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(24 + i * 414.0, 116, 390, 844),
      Paint(),
    );
    image.dispose();
  }
  final picture = r.endRecording();
  final image = await picture.toImage(852, 982);
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(
    '${_out.path}/supported-layout-preview.png',
  ).writeAsBytes(bytes!.buffer.asUint8List());
  image.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const provider = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    await _out.create(recursive: true);
    final parent = Directory(
      '${Directory.current.path}/build/cody-current-logic-20261117',
    );
    await parent.create(recursive: true);
    final base = await parent.createTemp('isolated-store-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(provider, (_) async => base.path);
    // This executable test harness intentionally lives under tool/.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await loadM2Fonts();
    // Verify the new example can coexist with the previous collection.
    final catalogRoot = Directory('artifacts/community-examples/1.0.0');
    final catalog =
        jsonDecode(
              await File('${catalogRoot.path}/catalog.json').readAsString(),
            )
            as Map;
    for (final p in catalog['packages'] as List) {
      await SkinPackageService.instance.importBytes(
        await File('${catalogRoot.path}/${p['archive']}').readAsBytes(),
      );
    }
    final installed = await SkinPackageService.instance.importBytes(
      await File(_archive).readAsBytes(),
    );
    expect(installed.id, 'community.cody_walk');
    await SkinPackageService.instance.reload();
    expect(SkinPackageService.instance.installed, hasLength(14));
    expect(SkinPackageService.instance.unavailablePackageIds, isEmpty);
    await ThemeService.loadJsonSkins();
    _skin = ThemeService.skinById(installed.id)!;
    final config = ThemeService.getSkinConfiguration(_skin);
    final photo = await SkinAssets.load(config.backgroundImage!);
    expect(
      sha256.convert(photo.buffer.asUint8List()).toString(),
      '48ce5477087e68cb569790512109e25de85067a9446d0457d8efe7b99b83866a',
    );
    await File('${parent.path}/import-proof.json').writeAsString(
      jsonEncode({
        'id': installed.id,
        'revision': installed.revision,
        'packageCount': 14,
        'sourcePhotoSha256':
            sha256.convert(photo.buffer.asUint8List()).toString(),
        'isolatedStore': base.path,
        'existingSchemaOnly': true,
      }),
    );
  });
  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(provider, null);
  });

  for (final analog in [true, false]) {
    testWidgets('capture unchanged ClockHomeView analog=$analog', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.runAsync(
        () => precacheImage(
          SkinAssets.imageProvider(ThemeService.getBackgroundImage(_skin)!),
          tester.element(find.byType(MaterialApp)),
        ),
      );
      final prefs = DisplayPreferences.defaults().copyWith(
        selectedClockFace: 'frameAndHands',
        readabilityPanels: false,
        pinClock: true,
        pinMap: false,
        componentVisibility: {
          for (final component in ClockComponent.values)
            component:
                component == ClockComponent.digitalClock ||
                (analog && component == ClockComponent.analogClock),
        },
      );
      await pumpM2Home(
        tester,
        skin: _skin,
        preferences: prefs,
        solarTime: _time,
        fixedTime: false,
        locationTitle: 'Budapest · sample',
      );
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('m2-capture')),
        );
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '${_out.path}/${analog ? 'analog' : 'digital'}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  test('capture existing widget modes and comparison', () async {
    final config = ThemeService.getSkinConfiguration(_skin);
    for (final mode in ['analog', 'inline', 'stacked', 'wide']) {
      final png = await const WidgetBitmapRenderer().renderPng(
        logicalSize:
            mode == 'wide' ? const Size(320, 140) : const Size(140, 140),
        solarTime: _time,
        offset: Duration.zero,
        clockTheme: ThemeService.getClockTheme(_skin, Brightness.light),
        backgroundColor: config.getColors(Brightness.light).background,
        atmosphereStills: null,
        bezelImagePath: null,
        showAtmosphere: true,
        transparentBackground: false,
        showDigital: mode != 'analog',
        showHands: mode == 'analog' || mode == 'wide',
        digitalInBezel: mode == 'inline' || mode == 'stacked',
        digitalLayout:
            mode == 'inline'
                ? WidgetDigital2x2Layout.inline
                : WidgetDigital2x2Layout.stacked,
        components: config.components,
        effects: config.effects,
        handStyle: config.effects?.handStyle,
        clockFace: 'frameAndHands',
        backgroundImagePath: config.backgroundImage,
        displayFontFamily: config.typography.displayFontFamily,
        fontFamily: config.typography.fontFamily,
        pixelRatio: 2,
      );
      await File('${_out.path}/widget-$mode.png').writeAsBytes(png);
    }
    await _sheet();
  });
}
