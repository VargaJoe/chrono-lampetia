// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_storage.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';

const _path = String.fromEnvironment('SKIN_CREATOR_PACKAGE');

class _Store implements SkinPackageStorage {
  Map<String, String> index = {};
  final blobs = <String, Uint8List>{};
  @override
  bool get supported => true;
  @override
  Future<Map<String, String>> readIndex() async => {...index};
  @override
  Future<Uint8List> readPackage(String revision) async => blobs[revision]!;
  @override
  Future<void> commit(
    Map<String, String> next, {
    String? revision,
    Uint8List? bytes,
  }) async {
    if (revision != null && bytes != null) {
      blobs[revision] = Uint8List.fromList(bytes);
    }
    index = {...next};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Actual browser download imports into the native application service',
    () async {
      final service = SkinPackageService(storage: _Store());
      final imported = await service.importBytes(File(_path).readAsBytesSync());
      expect(imported.name, 'Browser acceptance clock');
      expect(imported.version, '1.2.3');
      final config = service.configurations[imported.id]!;
      expect(config.backgroundImage, startsWith('solar-skin:'));
      expect(config.typography.fontFamily, contains(':font-'));
      final image = await SkinAssets.load(config.backgroundImage!);
      final fixture =
          File(
            '${File(_path).parent.path}/local-picture.png',
          ).readAsBytesSync();
      expect(
        image.buffer.asUint8List(image.offsetInBytes, image.lengthInBytes),
        fixture,
      );
      await service.reload();
      expect(service.installed.single.id, imported.id);
      expect(
        service.configurations[imported.id]!.backgroundImage,
        config.backgroundImage,
      );
    },
    skip:
        _path.isEmpty
            ? 'Run after browser acceptance with --dart-define=SKIN_CREATOR_PACKAGE=<download>'
            : false,
  );
}
