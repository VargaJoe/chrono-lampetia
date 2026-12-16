// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_validator.dart';
import 'package:solar_time/src/core/theme/json_skin_config.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';

import 'skin_package_service_test.dart' as fixtures;

const _source = 'examples/community_skin/ivory_brass';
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

Map<String, dynamic> _json(String name) =>
    jsonDecode(File('$_source/$name').readAsStringSync())
        as Map<String, dynamic>;

Uint8List _package({Map<String, dynamic>? skin}) => fixtures.packageBytes(
  skin: skin ?? _json('skin.json'),
  manifest: _json('manifest.json'),
  extra: {
    for (final name in ['README.txt', 'LICENSE.txt'])
      name: File('$_source/$name').readAsBytesSync(),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => SkinAssets.replaceImported({}));

  test('new effects remain opt-in for existing packages', () {
    for (final effects in [
      const SkinEffects(),
      SkinEffects.fromJson({}),
      SkinEffects.fromJson({'numeralStyle': null, 'solidBackground': null}),
    ]) {
      expect(effects.numeralStyle, 'arabic');
      expect(effects.solidBackground, isFalse);
    }
    expect(const SkinEffects(handStyle: 'lancet').isInstrumentHands, isTrue);
    expect(const SkinEffects(handStyle: 'eyelet').isInstrumentHands, isTrue);
  });

  test(
    'real Ivory & Brass source imports and survives isolated storage restart',
    () async {
      final bytes = _package();
      final valid = await SkinPackageValidator.validate(bytes);
      expect(valid.id, 'community.ivory_brass');
      expect(valid.name, 'Ivory & Brass');
      expect(valid.version, '1.0.0');
      expect(
        valid.assets,
        isEmpty,
        reason: 'Native geometry requires no image files',
      );
      final storage = fixtures.MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      final installed = await writer.importBytes(bytes);
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.revision, installed.revision);
      expect(restarted.unavailablePackageIds, isEmpty);
      final config = restarted.configurations[installed.id]!;
      expect(config.effects!.handStyle, 'eyelet');
      expect(config.effects!.numeralStyle, 'roman');
      expect(config.effects!.solidBackground, isTrue);
      expect(config.effects!.outlinedReadouts, isFalse);
      expect(config.effects!.offsetBadge, isTrue);
      expect(config.effects!.glowMaxOpacity, 0);
      expect(config.effects!.fixedScene, isNull);
      expect(config.atmosphere, isNull);
      expect(config.components!.markingsRadius, .91);
      expect(config.components!.hasHandImages, isFalse);
      expect(config.defaultClockFace, 'allHours');
      expect(config.availableClockFaces, _faces);
      expect(config.typography.displayFontFamily, 'Fraunces');
      expect(config.typography.fontFamily, 'Figtree');
    },
  );

  test(
    'both native hand styles and both numeral scripts pass the strict contract',
    () async {
      for (final hand in ['lancet', 'eyelet']) {
        for (final numeral in ['arabic', 'roman']) {
          final skin = _json('skin.json');
          skin['effects']['handStyle'] = hand;
          skin['effects']['numeralStyle'] = numeral;
          final valid = await SkinPackageValidator.validate(
            _package(skin: skin),
          );
          expect(valid.config.effects!.handStyle, hand);
          expect(valid.config.effects!.numeralStyle, numeral);
        }
      }
    },
  );

  test(
    'strict package rejects malformed booleans, numeral scripts and hand styles',
    () async {
      for (final entry
          in <String, List<dynamic>>{
            'solidBackground': ['true', 'false', 0, 1, [], {}],
            'numeralStyle': ['Roman', 'latin', '', true, 1, [], {}],
            'handStyle': ['lancet-like', 'eyelets', '', true, 1, [], {}],
          }.entries) {
        for (final value in entry.value) {
          final skin = _json('skin.json');
          skin['effects'][entry.key] = value;
          await expectLater(
            SkinPackageValidator.validate(_package(skin: skin)),
            throwsFormatException,
            reason: '${entry.key}: $value',
          );
        }
      }
    },
  );

  test(
    'null or absent new capability keys preserve the portable legacy defaults',
    () async {
      for (final nullKeys in [false, true]) {
        final skin = _json('skin.json');
        for (final key in ['numeralStyle', 'solidBackground']) {
          if (nullKeys) {
            skin['effects'][key] = null;
          } else {
            skin['effects'].remove(key);
          }
        }
        final valid = await SkinPackageValidator.validate(_package(skin: skin));
        expect(valid.config.effects!.numeralStyle, 'arabic');
        expect(valid.config.effects!.solidBackground, isFalse);
      }
    },
  );

  test(
    'portable font weight remains the established 100-step contract',
    () async {
      final skin = _json('skin.json');
      expect(skin['typography']['headingWeight'], 400);
      skin['typography']['headingWeight'] = 420;
      await expectLater(
        SkinPackageValidator.validate(_package(skin: skin)),
        throwsFormatException,
      );
    },
  );
}
