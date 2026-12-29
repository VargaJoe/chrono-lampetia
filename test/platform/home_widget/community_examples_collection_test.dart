// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_zip.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/clock_home_view.dart';
import 'package:solar_time/src/features/solar_day/application/solar_day_calculator.dart';
import 'package:solar_time/src/platform/home_widget/widget_bitmap_renderer.dart';
import 'package:solar_time/src/platform/home_widget/widget_prefs.dart';

import '../../helpers/m2_home_fixture.dart';
import '../../helpers/m2_test_harness.dart';

const _export = bool.fromEnvironment('EXPORT_COMMUNITY_COLLECTION');
const _archiveRoot = String.fromEnvironment(
  'COMMUNITY_COLLECTION_ARCHIVES',
  defaultValue: 'artifacts/community-examples/1.3.0',
);
const _output = 'build/skin-review/community-examples-collection-1.3.0';
const _ids = [
  'community.classic_blue_legacy',
  'community.cody_walk',
  'community.cody_workshop',
  'community.copper_dunes',
  'community.cyberpunk_legacy',
  'community.cyberpunk_smooth',
  'community.cyberware_heavy_neon',
  'community.cyberware_stencil',
  'community.disc',
  'community.helio_legacy',
  'community.helio_sunburst',
  'community.ivory_brass',
  'community.metropolis_legacy',
  'community.nature_legacy',
  'community.nature_naturalist',
  'community.sun_arc',
  'community.urban_precision',
];
const _faces = [
  'handsOnly',
  'frameAndHands',
  'quarterTicks',
  'allTicks',
  'framedQuarterTicks',
  'framedAllTicks',
  'quarterNumbers',
  'allHours',
];
final _time = DateTime.utc(2026, 11, 11, 10, 10, 37);
DateTime _captureTime(SkinConfiguration config, Brightness mode) =>
    config.skin.id == 'community.cody_workshop' && mode == Brightness.dark
        ? DateTime.utc(2026, 11, 18, 22, 10, 37)
        : _time;
final _configurations = <String, SkinConfiguration>{};
final _archiveEvidence = <String, Map<String, Object?>>{};
final _bundledFonts = <String>{};
final _captureEvidence = <String, String>{};
final _fontEvidence = <String, Object>{};
var _archiveBytes = 0;
var _activeEncodedImageBytes = 0;
var _packagedFontBytes = 0;
var _decodedRgbaEstimate = 0;
var _rasterCount = 0;

Iterable<String> _imagePaths(SkinConfiguration config) sync* {
  final components = config.components;
  yield* <String?>[
    config.backgroundImage,
    config.clockFaceImage,
    ...?config.atmosphere?.values,
    components?.bezelImage,
    components?.overlayImage,
    components?.hourHandImage,
    components?.minuteHandImage,
    components?.secondHandImage,
    components?.centerHubImage,
    components?.tickImage,
    if (components?.faceMask != 'transparent') components?.faceMask,
  ].whereType<String>();
}

Future<void> _loadBundledFonts() async {
  // Load exactly the application FontManifest, including newly bundled display
  // families. Packaged/namespaced fonts are loaded by the real import validator.
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final dynamic family in manifest) {
    final name = family['family'] as String;
    final loader = FontLoader(name);
    for (final dynamic font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
    _bundledFonts.add(name);
  }
}

Future<({int width, int height})> _imageDimensions(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    return (width: descriptor.width, height: descriptor.height);
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
}

Future<Uint8List> _rgba(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

Future<void> _save(String name, Uint8List png) async {
  if (!_export) return;
  final file = File('$_output/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(png);
  _captureEvidence['$name.png'] = sha256.convert(png).toString();
}

Future<Uint8List> _sheet(
  List<({String label, Uint8List png})> tiles, {
  int columns = 4,
}) async {
  const cell = Size(200, 190);
  final width = columns * cell.width;
  final height = (tiles.length / columns).ceil() * cell.height;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFF182332), BlendMode.src);
  for (var index = 0; index < tiles.length; index++) {
    final tile = tiles[index];
    final origin = Offset(
      (index % columns) * cell.width,
      (index ~/ columns) * cell.height,
    );
    final bounds = Rect.fromLTWH(
      origin.dx + 6,
      origin.dy + 25,
      cell.width - 12,
      cell.height - 31,
    );
    for (var y = 0.0; y < bounds.height; y += 12) {
      for (var x = 0.0; x < bounds.width; x += 12) {
        canvas.drawRect(
          Rect.fromLTWH(
            bounds.left + x,
            bounds.top + y,
            math.min(12, bounds.width - x),
            math.min(12, bounds.height - y),
          ),
          Paint()
            ..color =
                ((x / 12 + y / 12).round().isEven
                    ? const Color(0xFFCAD0D6)
                    : const Color(0xFF8E99A6)),
        );
      }
    }
    final codec = await ui.instantiateImageCodec(tile.png);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final fitted = applyBoxFit(
      BoxFit.contain,
      Size(image.width.toDouble(), image.height.toDouble()),
      bounds.size,
    );
    final target = Alignment.center.inscribe(fitted.destination, bounds);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      target,
      Paint()..filterQuality = FilterQuality.medium,
    );
    image.dispose();
    final caption = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: tile.label,
        style: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 12,
          color: Colors.white,
        ),
      ),
    )..layout(maxWidth: cell.width - 12);
    caption.paint(canvas, origin + const Offset(6, 5));
    caption.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width.ceil(), height.ceil());
  picture.dispose();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

Future<Uint8List> _widget(
  SkinConfiguration config,
  Brightness mode, {
  String? face,
  bool clear = false,
  String layout = 'analog',
  bool atmosphere = true,
  DateTime? arcTime,
}) {
  final digital = layout == 'stacked' || layout == 'inline';
  final wide = layout == 'wide';
  final theme = ThemeService.getClockTheme(config.skin, mode);
  return const WidgetBitmapRenderer().renderPng(
    logicalSize: wide ? const Size(320, 140) : const Size(160, 160),
    solarTime: _captureTime(config, mode),
    solarArc: SolarDayCalculator.previewArc(
      arcTime ?? _captureTime(config, mode),
    ),
    offset: const Duration(minutes: 34, seconds: 56),
    clockTheme: theme,
    backgroundColor: config.getColors(mode).background,
    atmosphereStills: config.atmosphere,
    bezelImagePath: config.components?.bezelImage,
    backgroundImagePath: config.backgroundImage,
    clockFaceImagePath: config.clockFaceImage,
    showAtmosphere: atmosphere,
    transparentBackground: clear,
    showDigital: digital || wide,
    showHands: !digital,
    digitalInBezel: digital,
    digitalLayout:
        layout == 'stacked'
            ? WidgetDigital2x2Layout.stacked
            : WidgetDigital2x2Layout.inline,
    clockFace: face ?? config.defaultClockFace,
    skinId: config.skin.id,
    effects: config.effects,
    components: config.components,
    displayFontFamily: config.typography.displayFontFamily,
    fontFamily: config.typography.fontFamily,
    displayFontWeight:
        config.effects?.outlinedReadouts == false
            ? config.typography.headingWeight.value
            : null,
    pixelRatio: 1,
  );
}

Future<void> _pumpImportedHome(
  WidgetTester tester,
  SkinConfiguration config,
  Brightness mode,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('collection-home'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeService.getTheme(config.skin, mode),
        home: ClockHomeView(
          skin: config.skin,
          preferences: m2Preferences(
            readabilityPanels: false,
            showMap: false,
          ).copyWith(selectedClockFace: config.defaultClockFace),
          solarTime: _captureTime(config, mode),
          solarArc: SolarDayCalculator.previewArc(_captureTime(config, mode)),
          localTime: _captureTime(
            config,
            mode,
          ).subtract(const Duration(minutes: 34, seconds: 56)),
          coords: '47.50°N   19.04°E',
          offset: '+00:34:56',
          locationTitle: 'Budapest – public reference',
          sourceLabel: 'PUBLIC FIXTURE',
          dropdownItems: const [
            DropdownMenuItem(
              value: 'budapest',
              child: Text('Budapest – public reference'),
            ),
          ],
          dropdownValue: 'budapest',
          onLocationChanged: (_) {},
          onSettings: () {},
          onToday: () {},
          onLocationSettings: () {},
          onRefresh: () {},
          fixedTime: false,
          running: false,
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byType(ClockHomeView));
    for (final path in {
      if (config.backgroundImage case final path?) path,
      ...?config.atmosphere?.values,
    }) {
      await precacheImage(SkinAssets.imageProvider(path), context);
    }
  });
  await waitForM2ClockAssets(tester);
  await tester.pumpAndSettle();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late String fixtureRoot;
  setUpAll(() async {
    // Archives are generated outputs, not repository fixtures. Python 3.10+ is
    // also the supported standalone authoring dependency. The builder verifies
    // sources against the tracked receipt and never replaces existing files.
    const python = String.fromEnvironment('COMMUNITY_COLLECTION_PYTHON');
    final prepared = await Process.run(
      python.isNotEmpty ? python : (Platform.isWindows ? 'python' : 'python3'),
      ['tool/build_community_collection.py', '--output', _archiveRoot],
    );
    expect(
      prepared.exitCode,
      0,
      reason:
          'Community fixture preparation requires Python 3.10+: '
          '${prepared.stdout}\n${prepared.stderr}',
    );
    final archives =
        Directory(_archiveRoot)
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.solar-skin'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(
      archives,
      hasLength(_ids.length),
      reason:
          'Prepare the complete first collection before this acceptance suite',
    );
    SharedPreferences.setMockInitialValues({});
    final workspace = Directory.current.resolveSymbolicLinksSync();
    final reviewRoot = Directory('$workspace/build/skin-review').absolute.path;
    fixtureRoot =
        Directory(
          '$workspace/$_output/fixture-store/run-${DateTime.now().microsecondsSinceEpoch}',
        ).absolute.path;
    String normalized(String value) =>
        value.replaceAll('\\', '/').toLowerCase();
    expect(
      normalized(fixtureRoot).startsWith('${normalized(reviewRoot)}/'),
      isTrue,
    );
    await Directory(fixtureRoot).create(recursive: true);
    expect(
      normalized(Directory(fixtureRoot).resolveSymbolicLinksSync()).startsWith(
        '${normalized(Directory(reviewRoot).resolveSymbolicLinksSync())}/',
      ),
      isTrue,
    );
    var requestedFixture = false;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          requestedFixture = true;
          return fixtureRoot;
        }
        throw MissingPluginException(
          'Unexpected path-provider request: ${call.method}',
        );
      },
    );
    await _loadBundledFonts();
    for (final archive in archives) {
      final bytes = archive.readAsBytesSync();
      final files = SkinPackageZip.extract(bytes);
      final manifest =
          jsonDecode(utf8.decode(files['manifest.json']!))
              as Map<String, dynamic>;
      final id = manifest['id'] as String;
      expect(_ids, contains(id));
      expect(
        _archiveEvidence.containsKey(id),
        isFalse,
        reason: 'Duplicate package identity',
      );
      final revision = sha256.convert(bytes).toString();
      final declaredSidecar = File('${archive.path}.sha256');
      expect(
        declaredSidecar.existsSync(),
        isTrue,
        reason: '$id must retain its archive digest',
      );
      expect(
        declaredSidecar.readAsStringSync().split(RegExp(r'\s+')).first,
        revision,
      );
      var rasters = 0, fontBytes = 0, rgbaBytes = 0;
      for (final entry in files.entries.where(
        (entry) => entry.key.startsWith('assets/'),
      )) {
        if (RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(entry.key)) {
          fontBytes += entry.value.length;
        } else {
          final dimensions = await _imageDimensions(entry.value);
          expect(dimensions.width, greaterThan(0));
          expect(dimensions.height, greaterThan(0));
          rgbaBytes += dimensions.width * dimensions.height * 4;
          rasters++;
        }
      }
      final installed = await SkinPackageService.instance.importBytes(bytes);
      expect(
        installed.revision,
        revision,
        reason:
            'Actual external archive import must retain its content identity',
      );
      _archiveBytes += bytes.length;
      _packagedFontBytes += fontBytes;
      _decodedRgbaEstimate += rgbaBytes;
      _rasterCount += rasters;
      _archiveEvidence[id] = {
        'archive': archive.uri.pathSegments.last,
        'sha256': revision,
        'archiveBytes': bytes.length,
        'rasterCount': rasters,
        'packagedFontBytes': fontBytes,
        'estimatedPackagedRgbaBytes': rgbaBytes,
      };
    }
    expect(requestedFixture, isTrue);
    await SkinPackageService.instance.reload();
    expect(SkinPackageService.instance.unavailablePackageIds, isEmpty);
    await ThemeService.loadJsonSkins();
    for (final installed in SkinPackageService.instance.installed) {
      final config = ThemeService.getSkinConfiguration(installed.skin);
      expect(
        config.skin.id,
        installed.id,
        reason: 'The resolver must not fall back to a bundled skin',
      );
      _configurations[installed.id] = config;
      var activeBytes = 0;
      for (final path in _imagePaths(config).toSet()) {
        expect(
          path.startsWith('solar-skin:${installed.id}:${installed.revision}/'),
          isTrue,
        );
        final data = await SkinAssets.load(path);
        expect(data.lengthInBytes, greaterThan(0));
        activeBytes += data.lengthInBytes;
      }
      _activeEncodedImageBytes += activeBytes;
      _archiveEvidence[installed.id]!['activeEncodedImageBytes'] = activeBytes;
      _archiveEvidence[installed.id]!['declaredFaces'] =
          config.availableClockFaces;
    }
    if (_export) {
      await File(
        '$_output/fixture-store-location.txt',
      ).writeAsString('$fixtureRoot\n');
    }
  });
  tearDownAll(() async {
    if (_export && _configurations.isNotEmpty) {
      final report = {
        'packageCount': _configurations.length,
        'archiveBytes': _archiveBytes,
        'maxArchiveBytes': SkinPackageService.maxInstalledArchiveBytes,
        'activeEncodedImageBytes': _activeEncodedImageBytes,
        'maxActiveEncodedImageBytes': SkinPackageService.maxActiveAssetBytes,
        'packagedFontBytes': _packagedFontBytes,
        'packagedRasterCount': _rasterCount,
        'estimatedAllPackagedRgbaBytes': _decodedRgbaEstimate,
        'memoryNote':
            'The 64 MiB store limit counts extracted encoded image payloads, not RGBA pixel memory. The RGBA sum estimates all packaged images decoded at once; actual Flutter cache residency is separate.',
        'packages': _archiveEvidence,
        'captures': _captureEvidence,
        'fontRuntimeProof': _fontEvidence,
      };
      await File('$_output/collection-evidence.json').writeAsString(
        '${const JsonEncoder.withIndent('  ').convert(report)}\n',
      );
    }
    SkinAssets.replaceImported({});
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
  });

  test(
    'all ${_ids.length} real packages survive the fixture-store reload within actual store budgets',
    () {
      expect(_configurations.keys.toSet(), _ids.toSet());
      expect(
        _configurations.length,
        lessThanOrEqualTo(SkinPackageService.maxInstalledPackages),
      );
      expect(
        _archiveBytes,
        lessThanOrEqualTo(SkinPackageService.maxInstalledArchiveBytes),
      );
      expect(
        _activeEncodedImageBytes,
        lessThanOrEqualTo(SkinPackageService.maxActiveAssetBytes),
      );
      expect(
        File('pubspec.yaml').readAsStringSync(),
        isNot(contains('examples/community_skin')),
        reason:
            'Examples must be real external archives, not secretly bundled skin source',
      );
    },
  );

  test(
    'sun position reaches the analog widget only when marks are enabled',
    () async {
      final config = _configurations['community.sun_arc']!;
      Future<Uint8List> render(
        int hour,
        String face, {
        String layout = 'analog',
      }) => _widget(
        config,
        Brightness.light,
        face: face,
        layout: layout,
        arcTime: DateTime.utc(2026, 6, 21, hour),
      );
      // Keep the hands and digits fixed so only the solar position can change.
      for (final face in ['handsOnly', 'frameAndHands']) {
        expect(await render(9, face), await render(15, face));
      }
      const face = 'framedQuarterTicks';
      final morning = await render(9, face);
      expect(morning, isNot(equals(await render(15, face))));
      expect(morning, isNot(equals(await render(0, face))));
      expect(
        await render(9, face, layout: 'stacked'),
        await render(15, face, layout: 'stacked'),
      );
    },
  );

  test('minimal packages retain all native faces and their display fonts', () {
    for (final (id, style, font) in const [
      ('community.sun_arc', 'sunArc', 'Figtree'),
      ('community.disc', 'disc', 'IBMPlexMono'),
    ]) {
      final config = _configurations[id]!;
      expect(config.effects!.minimalStyle, style);
      expect(config.effects!.solidBackground, isTrue);
      expect(config.effects!.outlinedReadouts, isFalse);
      expect(config.defaultClockFace, 'framedQuarterTicks');
      expect(config.availableClockFaces, _faces);
      expect(config.typography.fontFamily, 'Figtree');
      expect(config.typography.displayFontFamily, font);
      expect(_imagePaths(config), isEmpty);
    }
  });

  test(
    'imported asset/font references resolve from the archive and app font manifest',
    () {
      expect(_rasterCount, greaterThan(24));
      for (final config in _configurations.values) {
        for (final family
            in [
              config.typography.fontFamily,
              config.typography.displayFontFamily,
            ].whereType<String>()) {
          expect(
            _bundledFonts.contains(family) ||
                family.startsWith('solar-skin:${config.skin.id}:'),
            isTrue,
            reason:
                '$family must be a loaded bundled face or validator-loaded packaged font',
          );
        }
        expect(config.availableClockFaces, isNotEmpty);
        expect(config.availableClockFaces, everyElement(isIn(_faces)));
      }
      final stencil =
          _configurations['community.cyberware_stencil']!
              .typography
              .displayFontFamily!;
      expect(stencil, startsWith('solar-skin:community.cyberware_stencil:'));
      final advances = <double>[];
      for (final digit in '0123456789'.split('')) {
        final painter = TextPainter(
          text: TextSpan(
            text: digit,
            style: TextStyle(
              fontFamily: stencil,
              fontSize: 100,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(
          painter.width,
          closeTo(68, .01),
          reason:
              'ChronoStencil has original 680/1000-em digit advances; a registered name with fallback glyphs must fail',
        );
        advances.add(painter.width);
        painter.dispose();
      }
      _fontEvidence['ChronoStencil'] = {
        'family': stencil,
        'requestedSizePx': 100,
        'measuredDigitAdvancesPx': advances,
        'sourceAdvanceUnits': 680,
        'sourceUnitsPerEm': 1000,
      };
    },
  );

  for (final id in _ids) {
    testWidgets(
      '$id actual home resolves external art, dynamic semantics and both palettes',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        try {
          final config = _configurations[id]!;
          for (final mode in Brightness.values) {
            final timeText = _captureTime(
              config,
              mode,
            ).toIso8601String().substring(11, 19);
            await _pumpImportedHome(tester, config, mode);
            expect(
              tester.widget<ClockHomeView>(find.byType(ClockHomeView)).skin.id,
              id,
            );
            expect(
              find.bySemanticsLabel('Solar time $timeText'),
              findsOneWidget,
            );
            final analog = tester.widget<AnalogClock>(find.byType(AnalogClock));
            expect(analog.handStyle, config.effects?.handStyle ?? 'instrument');
            expect(
              analog.numeralStyle,
              config.effects?.numeralStyle ?? 'arabic',
            );
            expect(analog.clockFace, config.defaultClockFace);
            final split = config.effects?.minimalStyle == 'sunArc';
            final digits = tester.widgetList<Text>(
              find.text(split ? timeText.substring(0, 5) : timeText),
            );
            if (split) {
              expect(find.text(timeText.substring(6)), findsOneWidget);
            }
            expect(digits, isNotEmpty);
            if (config.typography.displayFontFamily case final family?) {
              expect(digits.last.style!.fontFamily, family);
            } else {
              expect(_bundledFonts, contains(digits.last.style!.fontFamily));
            }
            await tester.runAsync(() async {
              final boundary = tester.renderObject<RenderRepaintBoundary>(
                find.byKey(const ValueKey('collection-home')),
              );
              final image = await boundary.toImage(pixelRatio: 1.5);
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              image.dispose();
              await _save(
                '${id.substring(10)}/home-${mode.name}',
                png!.buffer.asUint8List(),
              );
            });
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            PaintingBinding.instance.imageCache.clear();
            PaintingBinding.instance.imageCache.clearLiveImages();
          }
        } finally {
          semantics.dispose();
        }
      },
    );

    test(
      '$id keeps eight distinct renderer faces and four scene/clear widget layouts',
      () async {
        final config = _configurations[id]!;
        final faceHashes = <String>{};
        final faceTiles = <({String label, Uint8List png})>[];
        for (final face in _faces) {
          final png = await _widget(config, Brightness.light, face: face);
          expect(
            faceHashes.add(sha256.convert(png).toString()),
            isTrue,
            reason: '$id $face must retain its distinct functional frame/marks',
          );
          faceTiles.add((label: face, png: png));
        }
        if (_export) {
          await _save(
            '${id.substring(10)}/faces-light-sheet',
            await _sheet(faceTiles),
          );
        }
        for (final mode in Brightness.values) {
          final tiles = <({String label, Uint8List png})>[];
          for (final clear in [false, true]) {
            for (final layout in ['analog', 'stacked', 'inline', 'wide']) {
              final png = await _widget(
                config,
                mode,
                clear: clear,
                layout: layout,
              );
              final rgba = await _rgba(png);
              final alphas = [
                for (var at = 3; at < rgba.length; at += 4) rgba[at],
              ];
              expect(
                alphas.where((alpha) => alpha > 0).length,
                greaterThan(30),
                reason: 'A blank bitmap is not a rendered widget',
              );
              if (clear) {
                expect(
                  alphas.where((alpha) => alpha == 0).length,
                  greaterThan(0),
                  reason:
                      'Clear mode removes the backdrop while preserving each authored bezel and local glow footprint',
                );
              }
              final name = '${mode.name}-${clear ? 'clear' : 'scene'}-$layout';
              tiles.add((label: name, png: png));
              await _save('${id.substring(10)}/widget-$name', png);
            }
          }
          expect(
            await _widget(config, mode, clear: true),
            await _widget(config, mode, atmosphere: false),
            reason: 'Atmosphere-off must keep the clear launcher policy',
          );
          if (_export) {
            await _save(
              '${id.substring(10)}/widgets-${mode.name}-sheet',
              await _sheet(tiles),
            );
          }
        }
      },
    );
  }
}
