// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_validator.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';

import 'skin_package_service_test.dart' as fixtures;

final _image = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
);

Map<String, dynamic> _light() => {
  'x': .8,
  'y': .8,
  'width': .2,
  'height': .2,
  'color': '#fFC08A',
};

Map<String, dynamic> _skin({String profile = 'city'}) {
  final skin = fixtures.skinJson(id: 'community.fixed_$profile');
  skin['atmosphere'] = {
    'dawn': 'assets/master.png',
    if (profile == 'woodland') 'day': 'assets/master.png',
    if (profile == 'city') 'noon': 'assets/master.png',
    'dusk': 'assets/master.png',
    'night': 'assets/master.png',
  };
  skin['effects'] = <String, dynamic>{
    'handStyle': profile == 'city' ? 'architectural' : 'botanical',
    'fixedScene': {
      'profile': profile,
      if (profile == 'city') 'lights': [_light()],
    },
  };
  return skin;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => SkinAssets.replaceImported({}));

  for (final profile in ['woodland', 'city']) {
    test('$profile fixed scene imports and survives storage restart', () async {
      final skin = _skin(profile: profile);
      if (profile == 'city') {
        // Both aliases are allowed when they identify the same master.
        skin['atmosphere']['day'] = 'assets/master.png';
        skin['effects']['fixedScene']['lights'] = List.generate(
          256,
          (_) => _light(),
        );
      }
      final storage = fixtures.MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      final installed = await writer.importBytes(
        fixtures.packageBytes(skin: skin, extra: {'assets/master.png': _image}),
      );
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.revision, installed.revision);
      expect(restarted.unavailablePackageIds, isEmpty);
      final config = restarted.configurations[installed.id]!;
      final fixed = config.effects!.fixedScene!;
      expect(fixed.profile, profile);
      expect(config.atmosphere!.values.toSet(), hasLength(1));
      expect(
        fixed.masterPath(config.atmosphere),
        'solar-skin:${installed.id}:${installed.revision}/assets/master.png',
      );
      if (profile == 'woodland') {
        expect(fixed.lights, isEmpty);
      } else {
        expect(config.effects!.handStyle, 'architectural');
        expect(fixed.lights, hasLength(256));
        final light = fixed.lights.first;
        expect([light.x, light.y, light.width, light.height], [.8, .8, .2, .2]);
        expect(light.color, const Color(0xFFFFC08A));
      }
    });
  }

  test('null fixedScene preserves ordinary atmosphere behavior', () async {
    final skin = _skin()..remove('atmosphere');
    skin['effects']['fixedScene'] = null;
    final validated = await SkinPackageValidator.validate(
      fixtures.packageBytes(skin: skin),
    );
    expect(validated.config.effects!.fixedScene, isNull);
  });

  test(
    'fixed scene rejects malformed profiles, lists and rectangles',
    () async {
      final cases = <String, dynamic>{
        'boolean': false,
        'list': [],
        'text': 'city',
        'missing profile': <String, dynamic>{},
        'unknown profile': {'profile': 'forest'},
        'numeric profile': {'profile': 1},
        'unknown scene key': {'profile': 'city', 'extra': true},
        'null lights': {'profile': 'city', 'lights': null},
        'object lights': {'profile': 'city', 'lights': {}},
        'too many lights': {
          'profile': 'city',
          'lights': List.generate(257, (_) => _light()),
        },
        'null light': {
          'profile': 'city',
          'lights': [null],
        },
        'list light': {
          'profile': 'city',
          'lights': [[]],
        },
      };
      final badLights = <String, Map<String, dynamic>>{
        'negative x': {..._light(), 'x': -.01},
        'x beyond image': {..._light(), 'x': 1.01},
        'boolean x': {..._light(), 'x': true},
        'string y': {..._light(), 'y': '0.8'},
        'zero width': {..._light(), 'width': 0},
        'negative height': {..._light(), 'height': -.01},
        'oversized width': {..._light(), 'width': .201},
        'horizontal overflow': {..._light(), 'x': .81},
        'vertical overflow': {..._light(), 'y': .81},
        'alpha color': {..._light(), 'color': '#FFFFC08A'},
        'short color': {..._light(), 'color': '#FC0'},
        'color without hash': {..._light(), 'color': 'FFC08A'},
        'invalid hex': {..._light(), 'color': '#ZZC08A'},
        'null color': {..._light(), 'color': null},
        'extra light key': {..._light(), 'extra': true},
        'missing height': _light()..remove('height'),
      };
      for (final entry in badLights.entries) {
        cases[entry.key] = {
          'profile': 'city',
          'lights': [entry.value],
        };
      }
      for (final entry in cases.entries) {
        final skin = _skin();
        skin['effects']['fixedScene'] = entry.value;
        await expectLater(
          SkinPackageValidator.validate(
            fixtures.packageBytes(
              skin: skin,
              extra: {'assets/master.png': _image},
            ),
          ),
          throwsFormatException,
          reason: entry.key,
        );
      }
    },
  );

  test(
    'fixed scene rejects missing stops and differing master paths',
    () async {
      final cases = <String, Map<String, dynamic>>{};
      for (final stop in ['dawn', 'noon', 'dusk', 'night']) {
        final skin = _skin();
        skin['atmosphere'].remove(stop);
        cases['missing $stop'] = skin;
      }
      cases['missing atmosphere'] = _skin()..remove('atmosphere');
      final different = _skin();
      different['atmosphere']['night'] = 'assets/other.png';
      cases['different night master'] = different;
      final alias = _skin();
      alias['atmosphere']['day'] = 'assets/other.png';
      cases['different day alias'] = alias;
      for (final entry in cases.entries) {
        await expectLater(
          SkinPackageValidator.validate(
            fixtures.packageBytes(
              skin: entry.value,
              // Deliberately identical bytes still have different source paths.
              extra: {'assets/master.png': _image, 'assets/other.png': _image},
            ),
          ),
          throwsFormatException,
          reason: entry.key,
        );
      }
    },
  );

  test(
    'fixed scene rejects non-finite light numbers in archive JSON',
    () async {
      final skin = _skin();
      final json = jsonEncode(skin).replaceFirst('"x":0.8', '"x":1e999');
      await expectLater(
        SkinPackageValidator.validate(
          fixtures.packageBytes(
            skin: skin,
            extra: {
              'assets/master.png': _image,
              'skin.json': utf8.encode(json),
            },
          ),
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'invalid fixed scene replacement preserves the installed package',
    () async {
      final storage = fixtures.MemoryStorage();
      final service = SkinPackageService(storage: storage);
      final skin = _skin();
      final installed = await service.importBytes(
        fixtures.packageBytes(skin: skin, extra: {'assets/master.png': _image}),
      );
      skin['atmosphere']['night'] = 'assets/other.png';
      await expectLater(
        service.importBytes(
          fixtures.packageBytes(
            skin: skin,
            extra: {'assets/master.png': _image, 'assets/other.png': _image},
          ),
          replace: true,
        ),
        throwsA(isA<SkinPackageException>()),
      );
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.revision, installed.revision);
      expect(
        restarted.configurations[installed.id]!.effects!.fixedScene!.profile,
        'city',
      );
    },
  );
}
