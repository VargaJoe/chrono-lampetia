// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/features/skin_creator/domain/creator_project.dart';

import '../../skin_package_service_test.dart' show MemoryStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (template, hands, numerals, displayFont) in const [
    ('clean', 'standard', 'arabic', 'Figtree'),
    ('ivory', 'eyelet', 'roman', 'Fraunces'),
    ('botanical', 'botanical', 'arabic', 'Figtree'),
    ('neon', 'cybernetic', 'arabic', 'ChronoNeon'),
  ]) {
    test(
      '$template export preserves styling on import and cold reload',
      () async {
        final project = await CreatorProject.template(template);
        final storage = MemoryStorage();
        final importer = SkinPackageService(storage: storage);
        final imported = await importer.importBytes(
          await project.exportPackage(),
        );

        void expectStyle(SkinPackageService service) {
          expect(service.unavailablePackageIds, isEmpty);
          expect(service.installed.single.id, imported.id);
          final config = service.configurations[imported.id]!;
          final effects = config.effects!;
          expect(effects.solidBackground, isTrue);
          expect(effects.handStyle, hands);
          expect(effects.numeralStyle, numerals);
          expect(effects.neonDisplay, template == 'neon');
          expect(effects.glowMaxOpacity, template == 'neon' ? 0.7 : 0.0);
          expect(config.typography.displayFontFamily, displayFont);
        }

        expectStyle(importer);
        // A new service must parse the stored archive without a cached config.
        final reader = SkinPackageService(storage: storage);
        await reader.reload();
        expectStyle(reader);
      },
    );
  }
}
