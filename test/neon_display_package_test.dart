// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_validator.dart';
import 'skin_package_service_test.dart' as fixtures;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'strict package accepts neonDisplay, ChronoNeon and native cybernetic hands',
    () async {
      final skin = fixtures.skinJson();
      skin['effects'] = {'neonDisplay': true, 'handStyle': 'cybernetic'};
      skin['typography']['displayFontFamily'] = 'ChronoNeon';
      final valid = await SkinPackageValidator.validate(
        fixtures.packageBytes(skin: skin),
      );
      expect(valid.config.effects!.neonDisplay, isTrue);
      expect(valid.config.effects!.handStyle, 'cybernetic');
      expect(valid.config.typography.displayFontFamily, 'ChronoNeon');
    },
  );
  test(
    'strict package rejects nonboolean neon flags and misspelled native style',
    () async {
      for (final value in ['true', 1, [], {}]) {
        final skin = fixtures.skinJson();
        skin['effects'] = {'neonDisplay': value};
        await expectLater(
          SkinPackageValidator.validate(fixtures.packageBytes(skin: skin)),
          throwsFormatException,
        );
      }
      final skin = fixtures.skinJson();
      skin['effects'] = {'handStyle': 'cybernetik'};
      await expectLater(
        SkinPackageValidator.validate(fixtures.packageBytes(skin: skin)),
        throwsFormatException,
      );
    },
  );
}
