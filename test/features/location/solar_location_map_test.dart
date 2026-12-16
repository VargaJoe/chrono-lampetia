// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/location/presentation/solar_location_map.dart';
import '../../helpers/m2_test_harness.dart';

enum _Mode { pending, failed, successful, mixed }

class _SyntheticTiles extends TileProvider {
  final ui.Image image;
  _Mode mode;
  int requests = 0;
  int loads = 0;
  int evictions = 0;
  final List<Completer<ImageInfo>> pending = [];
  _SyntheticTiles(this.image, this.mode);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    requests++;
    return _SyntheticImage(this, coordinates.key);
  }

  void succeed() {
    for (final result in pending) {
      result.complete(ImageInfo(image: image.clone()));
    }
    pending.clear();
  }
}

class _SyntheticImage extends ImageProvider<Object> {
  final _SyntheticTiles owner;
  final String coordinates;
  const _SyntheticImage(this.owner, this.coordinates);

  @override
  Future<Object> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<Object>((owner, coordinates));

  @override
  ImageStreamCompleter loadImage(Object key, ImageDecoderCallback decode) {
    owner.loads++;
    if (owner.mode == _Mode.pending) {
      final result = Completer<ImageInfo>();
      owner.pending.add(result);
      return OneFrameImageStreamCompleter(result.future);
    }
    final fail =
        owner.mode == _Mode.failed ||
        (owner.mode == _Mode.mixed && owner.loads.isOdd);
    return OneFrameImageStreamCompleter(
      Future<ImageInfo>.sync(() {
        if (fail) throw StateError('Synthetic tile unavailable');
        return ImageInfo(image: owner.image.clone());
      }),
    );
  }

  @override
  Future<bool> evict({
    ImageCache? cache,
    ImageConfiguration configuration = ImageConfiguration.empty,
  }) {
    owner.evictions++;
    return super.evict(cache: cache, configuration: configuration);
  }
}

void main() {
  setUpAll(() async {
    if (const bool.fromEnvironment('CAPTURE_MAP_REVIEW')) {
      await loadM2Fonts();
      // Review captures use the SDK's actual Roboto, never the Ahem test font.
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final font = File('${artifacts.path}/material_fonts/roboto-regular.ttf');
      final loader = FontLoader('Roboto')..addFont(
        font.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
      await loader.load();
    }
  });

  Future<_SyntheticTiles> tiles(
    WidgetTester tester,
    _Mode mode, {
    Color color = Colors.white,
  }) async {
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(color, BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(1, 1);
      picture.dispose();
      return image;
    });
    addTearDown(image!.dispose);
    return _SyntheticTiles(image, mode);
  }

  Widget app(
    _SyntheticTiles provider, {
    int revision = 0,
    double height = 180,
    double scale = 1,
    bool chrome = false,
  }) => MaterialApp(
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink),
      fontFamily: 'SkinFont',
    ),
    builder:
        (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: const ValueKey('map-review-capture'),
          child: SizedBox(
            width: 288,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SolarLocationMap(
                  latitude: 47.5,
                  longitude: 19.04,
                  retryRevision: revision,
                  tileProvider: provider,
                  attribution: chrome ? solarMapAttribution() : null,
                ),
                if (chrome)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Row(
                      children: [
                        HelioGlassFab(
                          key: const ValueKey('test-manage-map'),
                          icon: Icons.location_on,
                          tooltip: 'Manage locations',
                          onPressed: () {},
                          borderColor: SolarLocationMap.ink,
                          iconColor: SolarLocationMap.ink,
                          fill: Colors.white,
                        ),
                        SizedBox(width: 8),
                        HelioGlassFab(
                          key: const ValueKey('test-refresh-map'),
                          icon: Icons.refresh,
                          tooltip: 'Refresh',
                          onPressed: () {},
                          borderColor: SolarLocationMap.ink,
                          iconColor: SolarLocationMap.ink,
                          fill: Colors.white,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'loading reflects tile callbacks and clears only after actual success',
    (tester) async {
      final provider = await tiles(tester, _Mode.pending);
      await tester.pumpWidget(app(provider));
      await settle(tester);
      expect(find.text('Loading map…'), findsOneWidget);
      expect(provider.requests, greaterThan(0));
      provider.succeed();
      await settle(tester);
      expect(find.byKey(const ValueKey('map-load-status')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'explicit retry evicts failed tiles and succeeds at identical coordinates',
    (tester) async {
      final provider = await tiles(tester, _Mode.failed);
      await tester.pumpWidget(app(provider));
      await settle(tester);
      expect(find.text('Map unavailable'), findsOneWidget);
      final requests = provider.requests;
      final originalMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
      provider.mode = _Mode.successful;
      // A routine rebuild or skin change must not pretend a failed tile loaded.
      await tester.pumpWidget(app(provider));
      await settle(tester);
      expect(find.text('Map unavailable'), findsOneWidget);
      expect(provider.requests, requests);
      await tester.pumpWidget(app(provider, revision: 1));
      await settle(tester);
      expect(provider.evictions, greaterThan(0));
      expect(provider.requests, greaterThan(requests));
      expect(find.byKey(const ValueKey('map-load-status')), findsNothing);
      final retriedMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(
        retriedMap.options.initialCenter,
        originalMap.options.initialCenter,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a successful tile does not conceal other failed tiles', (
    tester,
  ) async {
    final provider = await tiles(tester, _Mode.mixed);
    await tester.pumpWidget(app(provider, height: 260));
    await settle(tester);
    expect(provider.loads, greaterThan(1));
    expect(find.text('Map incomplete'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Some map tiles could not load')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    '80px map at 200% keeps status, credits and actions apart with neutral styling',
    (tester) async {
      final provider = await tiles(tester, _Mode.failed);
      await tester.pumpWidget(
        app(provider, height: 80, scale: 2, chrome: true),
      );
      await settle(tester);
      final status = tester.getRect(
        find.byKey(const ValueKey('map-load-status')),
      );
      for (final finder in [
        find.byTooltip('Map credits'),
        find.byKey(const ValueKey('test-manage-map')),
        find.byKey(const ValueKey('test-refresh-map')),
      ]) {
        expect(status.overlaps(tester.getRect(finder)), isFalse);
      }
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(map.options.backgroundColor, SolarLocationMap.background);
      final text = tester.widget<Text>(
        find.byKey(const ValueKey('map-load-status')),
      );
      expect(text.style!.fontFamily, 'Roboto');
      expect(text.style!.color, SolarLocationMap.ink);
      expect(
        tester
            .widget<Icon>(find.byKey(const ValueKey('map-marker-outline')))
            .color,
        Colors.white,
      );
      expect(
        tester
            .widget<Icon>(find.byKey(const ValueKey('map-marker-fill')))
            .color,
        SolarLocationMap.ink,
      );
      expect(find.byType(ColorFiltered), findsNothing);
      final layer = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(
        layer.urlTemplate,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      );
      if (const bool.fromEnvironment('CAPTURE_MAP_REVIEW')) {
        await expectLater(
          find.byKey(const ValueKey('map-review-capture')),
          matchesGoldenFile(
            '../../../build/map-review/unavailable_80px_200.png',
          ),
        );
      }
      await tester.tap(find.byKey(const ValueKey('map-load-status')));
      await settle(tester);
      expect(find.text('Map status'), findsOneWidget);
      expect(find.textContaining('Use Refresh or Recalculate'), findsOneWidget);
      expect(find.text('Close').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'a loaded dark map retains an outlined marker independent of skin colors',
    (tester) async {
      final provider = await tiles(
        tester,
        _Mode.successful,
        color: const Color(0xFF111419),
      );
      await tester.pumpWidget(
        app(provider, height: 80, scale: 2, chrome: true),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('map-load-status')), findsNothing);
      final marker = tester.getRect(
        find.byKey(const ValueKey('map-marker-outline')),
      );
      // Projection rounds the geographic center by less than one pixel.
      expect(marker.top, greaterThanOrEqualTo(-1));
      expect(marker.bottom, lessThanOrEqualTo(56));
      if (const bool.fromEnvironment('CAPTURE_MAP_REVIEW')) {
        await expectLater(
          find.byKey(const ValueKey('map-review-capture')),
          matchesGoldenFile(
            '../../../build/map-review/loaded_dark_80px_200.png',
          ),
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
