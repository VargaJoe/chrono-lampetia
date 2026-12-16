// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_storage.dart';

class _Archives implements SkinPackageStorage {
  final Map<String, String> index = {};
  final Map<String, Uint8List> blobs = {};
  int reads = 0;
  int bytes = 0;
  @override
  bool get supported => true;
  @override
  Future<Map<String, String>> readIndex() async => {...index};
  @override
  Future<Uint8List> readPackage(String revision) async {
    reads++;
    bytes += blobs[revision]!.length;
    return blobs[revision]!;
  }

  @override
  Future<void> commit(
    Map<String, String> next, {
    String? revision,
    Uint8List? bytes,
  }) => throw UnsupportedError('Measurement is read-only');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'measure full collection versus selected-only cold service startup',
    () async {
      final root = Directory('artifacts/community-examples/1.0.0');
      final catalog =
          jsonDecode(File('${root.path}/catalog.json').readAsStringSync())
              as Map;
      final results = <Map<String, Object>>[];
      for (final selection in [
        null,
        'metropolis',
        'community.cyberware_stencil',
        'community.nature_legacy',
      ]) {
        final storage = _Archives();
        for (final p in catalog['packages'] as List) {
          storage.index[p['id'] as String] = p['sha256'] as String;
          storage.blobs[p['sha256'] as String] =
              File('${root.path}/${p['archive']}').readAsBytesSync();
        }
        final service = SkinPackageService(storage: storage);
        final watch = Stopwatch()..start();
        if (selection == null) {
          await service.initialize();
        } else {
          await service.loadSelected(selection);
        }
        watch.stop();
        expect(
          storage.reads,
          selection == null
              ? 13
              : selection.startsWith('community.')
              ? 1
              : 0,
        );
        expect(service.installed.length, storage.reads);
        results.add({
          'selection': selection ?? 'previous full-catalog path',
          'microseconds': watch.elapsedMicroseconds,
          'archivesRead': storage.reads,
          'archiveBytesRead': storage.bytes,
        });
      }
      final output = File(
        'build/skin-performance-20261116/collection-startup.json',
      );
      output.parent.createSync(recursive: true);
      output.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({'scope': 'Flutter host engine; fresh service per case, archives already in memory, OS/engine caches shared; not phone or whole-process startup', 'results': results})}\n',
      );
      // Timings are evidence, not machine-dependent pass/fail thresholds.
      // ignore: avoid_print
      print('COLLECTION_STARTUP ${jsonEncode(results)}');
    },
  );
}
