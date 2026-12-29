// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/package_platform_native.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_storage.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_zip.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';

Map<String, dynamic> skinJson({
  String id = 'community.test',
  String version = '1.0.0',
}) {
  final skin =
      jsonDecode(File('assets/skins/helio.json').readAsStringSync())
          as Map<String, dynamic>;
  skin.addAll({
    'id': id,
    'name': 'Community Test',
    'author': 'Test Author',
    'version': version,
  });
  skin.remove('atmosphere');
  skin.remove('components');
  skin.remove('backgroundImage');
  skin.remove('clockFaceImage');
  return skin;
}

Uint8List packageBytes({
  Map<String, dynamic>? skin,
  Map<String, dynamic>? manifest,
  Map<String, List<int>> extra = const {},
  Set<String> omit = const {},
}) {
  final config = skin ?? skinJson();
  final files = <String, List<int>>{
    'manifest.json': utf8.encode(
      jsonEncode(
        manifest ??
            {
              'formatVersion': 1,
              'id': config['id'],
              'name': config['name'],
              'author': config['author'],
              'version': config['version'],
            },
      ),
    ),
    'skin.json': utf8.encode(jsonEncode(config)),
    'README.txt': utf8.encode('Test skin documentation.'),
    'LICENSE.txt': utf8.encode('CC0-1.0'),
    ...extra,
  }..removeWhere((key, _) => omit.contains(key));
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

class MemoryStorage implements SkinPackageStorage {
  Map<String, String> index = {};
  final blobs = <String, Uint8List>{};
  bool failCommit = false;
  int indexReads = 0;
  int packageReads = 0;
  @override
  bool get supported => true;
  @override
  Future<Map<String, String>> readIndex() async {
    indexReads++;
    return {...index};
  }

  @override
  Future<Uint8List> readPackage(String revision) async {
    packageReads++;
    return blobs[revision]!;
  }

  @override
  Future<void> commit(
    Map<String, String> next, {
    String? revision,
    Uint8List? bytes,
  }) async {
    if (failCommit) throw const FileSystemException('Simulated disk failure');
    if (revision != null) blobs[revision] = Uint8List.fromList(bytes!);
    index = {...next};
  }
}

void main() {
  test('built-in startup does not read the community store', () async {
    final storage = MemoryStorage();
    final service = SkinPackageService(storage: storage);
    await service.loadSelected('metropolis');
    expect(storage.indexReads, 0);
    expect(storage.packageReads, 0);
  });

  test(
    'selected startup reads one archive and mutations load the rest',
    () async {
      final storage = MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      for (final id in ['community.one', 'community.two', 'community.three']) {
        await writer.importBytes(packageBytes(skin: skinJson(id: id)));
      }
      final reader = SkinPackageService(storage: storage);
      await reader.loadSelected('community.two');
      expect(storage.packageReads, 1);
      expect(reader.installed.single.id, 'community.two');
      expect(
        reader.unavailablePackageIds,
        isEmpty,
        reason: 'Unloaded packages are not damaged packages',
      );
      await reader.importBytes(
        packageBytes(skin: skinJson(id: 'community.four')),
      );
      expect(
        storage.packageReads,
        3,
        reason: 'Import must check aggregate limits',
      );
      expect(reader.installed, hasLength(4));
    },
  );

  test(
    'selected refresh keeps catalog entries and discovers changed selection',
    () async {
      final storage = MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      await writer.importBytes(
        packageBytes(skin: skinJson(id: 'community.one')),
      );
      await writer.importBytes(
        packageBytes(skin: skinJson(id: 'community.two')),
      );
      final reader = SkinPackageService(storage: storage);
      await reader.initialize();
      final reads = storage.packageReads;
      await reader.loadSelected('community.one');
      expect(storage.packageReads, reads);
      expect(reader.installed, hasLength(2));
      await writer.importBytes(
        packageBytes(skin: skinJson(id: 'community.one', version: '2.0.0')),
        replace: true,
      );
      await reader.loadSelected('community.one');
      expect(storage.packageReads, reads + 1);
      expect(
        reader.installed.firstWhere((p) => p.id == 'community.one').version,
        '2.0.0',
      );
      expect(reader.installed, hasLength(2));
      await writer.remove('community.two');
      await reader.loadSelected('community.one');
      expect(reader.installed.single.id, 'community.one');
    },
  );

  test(
    'cold selected validation rejects damage without reading unused packages',
    () async {
      final storage = MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      final selected = await writer.importBytes(packageBytes());
      await writer.importBytes(
        packageBytes(skin: skinJson(id: 'community.unused')),
      );
      storage.blobs[selected.revision] = packageBytes(
        skin: skinJson(version: '9.0.0'),
      );
      final reader = SkinPackageService(storage: storage);
      await reader.loadSelected(selected.id);
      expect(reader.installed, isEmpty);
      expect(storage.packageReads, 1);
      expect(reader.unavailablePackageIds, contains(selected.id));
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  test('minimal styles require an exact name and survive a restart', () async {
    final storage = MemoryStorage();
    final service = SkinPackageService(storage: storage);
    final skin = skinJson();
    for (final style in ['line', 'sunArc', 'disc']) {
      skin['effects'] = {'minimalStyle': style};
      final installed = await service.importBytes(
        packageBytes(skin: skin),
        replace: true,
      );
      final reader = SkinPackageService(storage: storage);
      await reader.initialize();
      expect(reader.configurations[installed.id]!.effects!.minimalStyle, style);
    }
    final revision = service.installed.single.revision;
    for (final invalid in [null, '', 'sunarc', ' disc', false, 1, [], {}]) {
      skin['effects'] = {'minimalStyle': invalid};
      await expectLater(
        service.importBytes(packageBytes(skin: skin), replace: true),
        throwsA(
          isA<SkinPackageException>().having(
            (error) => error.message,
            'message',
            contains('Unsupported minimalStyle'),
          ),
        ),
      );
      expect(service.installed.single.revision, revision);
    }
  });
  test(
    'botanical packages retain native components and face choices across restart',
    () async {
      final storage = MemoryStorage();
      final service = SkinPackageService(storage: storage);
      final skin = skinJson(id: 'community.botanical');
      skin['effects'] = {
        'handStyle': 'botanical',
        'bezelReplacesBorder': true,
        'glowMaxOpacity': 0,
        'outlinedReadouts': false,
        'offsetBadge': false,
      };
      skin['components'] = {
        'hourHandImage': null,
        'minuteHandImage': null,
        'secondHandImage': null,
        'centerHubImage': null,
        'tickImage': null,
        'faceMask': 'transparent',
        'markingsRadius': .86,
      };
      final installed = await service.importBytes(packageBytes(skin: skin));
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      final config = restarted.configurations[installed.id]!;
      expect(config.effects!.handStyle, 'botanical');
      expect(config.effects!.outlinedReadouts, isFalse);
      expect(config.effects!.offsetBadge, isFalse);
      expect(config.effects!.glowMaxOpacity, 0);
      expect(config.components!.markingsRadius, .86);
      expect(config.components!.hourHandImage, isNull);
      expect(config.components!.minuteHandImage, isNull);
      expect(config.components!.secondHandImage, isNull);
      expect(config.components!.centerHubImage, isNull);
      expect(config.components!.tickImage, isNull);
      expect(config.defaultClockFace, 'framedQuarterTicks');
      expect(config.availableClockFaces, const [
        'handsOnly',
        'frameAndHands',
        'quarterTicks',
        'allTicks',
        'framedQuarterTicks',
        'framedAllTicks',
        'quarterNumbers',
        'allHours',
      ]);
      skin['effects']['handStyle'] = 'botanic';
      await expectLater(
        restarted.importBytes(packageBytes(skin: skin), replace: true),
        throwsA(
          isA<SkinPackageException>().having(
            (error) => error.message,
            'message',
            contains('Unsupported handStyle'),
          ),
        ),
      );
      expect(restarted.installed.single.revision, installed.revision);
    },
  );
  test(
    'cold load rejects a valid archive stored under the wrong digest',
    () async {
      final storage = MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      final installed = await writer.importBytes(packageBytes());
      storage.blobs[installed.revision] = packageBytes(
        skin: skinJson(version: '2.0.0'),
      );
      final reader = SkinPackageService(storage: storage);
      await reader.initialize();
      expect(reader.installed, isEmpty);
      expect(reader.unavailablePackageIds, [installed.id]);
    },
  );
  test(
    'refresh reuses validated revisions and discovers disk changes',
    () async {
      final storage = MemoryStorage();
      final writer = SkinPackageService(storage: storage);
      await writer.importBytes(packageBytes());
      final reader = SkinPackageService(storage: storage);
      await reader.initialize();
      expect(storage.packageReads, 1);
      await Future.wait([
        reader.initialize(),
        reader.refresh(),
        reader.refresh(),
      ]);
      expect(storage.packageReads, 1, reason: 'Unchanged archives need no I/O');
      await writer.importBytes(
        packageBytes(skin: skinJson(version: '2.0.0')),
        replace: true,
      );
      await reader.refresh();
      expect(storage.packageReads, 2);
      expect(reader.installed.single.version, '2.0.0');
      // Integrity checks and a fresh process must still catch changed bytes.
      storage.blobs[storage.index.values.single] = Uint8List.fromList([
        1,
        2,
        3,
      ]);
      await reader.reload();
      expect(storage.packageReads, 3);
      expect(reader.installed, isEmpty);
      expect(reader.unavailablePackageIds, ['community.test']);
      await writer.remove('community.test');
      await reader.refresh();
      expect(reader.installed, isEmpty);
      expect(reader.unavailablePackageIds, isEmpty);
    },
  );
  test(
    'imports, asks for replacement, persists revisions across restart, removes',
    () async {
      final storage = MemoryStorage();
      final service = SkinPackageService(storage: storage);
      final first = await service.importBytes(packageBytes());
      expect(first.id, 'community.test');
      expect(first.author, 'Test Author');
      expect(
        service.configurations[first.id]!.availableClockFaces,
        contains('handsOnly'),
      );
      await expectLater(
        service.importBytes(packageBytes()),
        throwsA(isA<SkinPackageExistsException>()),
      );
      final replacement = await service.importBytes(
        packageBytes(skin: skinJson(version: '1.1.0')),
        replace: true,
      );
      expect(replacement.revision, isNot(first.revision));
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.version, '1.1.0');
      await restarted.remove(first.id);
      await restarted.reload();
      expect(restarted.installed, isEmpty);
    },
  );

  test(
    'invalid replacement and interrupted commit preserve previous package',
    () async {
      final storage = MemoryStorage();
      final service = SkinPackageService(storage: storage);
      final first = await service.importBytes(packageBytes());
      await expectLater(
        service.importBytes(packageBytes(omit: {'LICENSE.txt'}), replace: true),
        throwsA(isA<SkinPackageException>()),
      );
      storage.failCommit = true;
      await expectLater(
        service.importBytes(
          packageBytes(skin: skinJson(version: '2.0.0')),
          replace: true,
        ),
        throwsA(isA<SkinPackageException>()),
      );
      expect(service.installed.single.revision, first.revision);
      final restart = SkinPackageService(storage: storage);
      await restart.initialize();
      expect(restart.installed.single.revision, first.revision);
    },
  );

  test(
    'a corrupt stored skin is isolated from bundled and other imports',
    () async {
      final storage = MemoryStorage();
      final service = SkinPackageService(storage: storage);
      final first = await service.importBytes(packageBytes());
      await service.importBytes(
        packageBytes(skin: skinJson(id: 'community.other')),
      );
      storage.blobs[first.revision] = Uint8List.fromList([1, 2, 3]);
      await service.reload();
      expect(service.installed.map((p) => p.id), ['community.other']);
    },
  );

  test(
    'unavailable native packages can be explicitly removed to recover quota',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'solar-skin-unavailable-test-',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final storage = FileSkinPackageStorage(directoryPath: temporary.path);
      final service = SkinPackageService(storage: storage);
      const limit = SkinPackageService.maxInstalledPackages;
      final ids = List.generate(limit, (i) => 'community.test$i')..sort();
      for (final id in ids) {
        await service.importBytes(packageBytes(skin: skinJson(id: id)));
      }
      for (final file in temporary.listSync().whereType<File>().where(
        (file) => file.path.endsWith('.solar-skin'),
      )) {
        await file.delete();
      }
      await service.reload();
      expect(service.installed, isEmpty);
      expect(service.unavailablePackageIds, ids);
      // Loading must preserve references, since an unreadable package may be
      // temporarily unavailable. Recovery is an explicit user removal.
      expect((await storage.readIndex()).keys, unorderedEquals(ids));
      await expectLater(
        service.importBytes(packageBytes(skin: skinJson(id: 'community.new'))),
        throwsA(
          isA<SkinPackageException>().having(
            (error) => error.message,
            'message',
            contains('At most $limit'),
          ),
        ),
      );
      await service.remove(ids.first);
      expect(service.unavailablePackageIds, ids.skip(1).toList());
      expect(await storage.readIndex(), isNot(contains(ids.first)));
      final imported = await service.importBytes(
        packageBytes(skin: skinJson(id: 'community.new')),
      );
      expect(imported.id, 'community.new');
      expect(service.installed.single.id, imported.id);
      expect(service.unavailablePackageIds, ids.skip(1).toList());
      expect(await storage.readIndex(), hasLength(limit));
    },
  );

  test(
    'rejects namespace collisions, invalid face defaults, wrong types, missing assets',
    () async {
      for (final skin in [
        skinJson(id: 'helio'),
        skinJson()..['defaultClockFace'] = 'notAClockFace',
        skinJson()..['availableClockFaces'] = ['Hands Only'],
        skinJson()..['atmosphere'] = {'dawn': 12},
        skinJson()..['components'] = {'bezelImage': 'assets/missing.png'},
        skinJson()..['backgroundImage'] = 'https://example.test/image.png',
        skinJson()..['typography']['headingWeight'] = '600',
      ]) {
        await expectLater(
          SkinPackageService(
            storage: MemoryStorage(),
          ).importBytes(packageBytes(skin: skin)),
          throwsA(isA<SkinPackageException>()),
        );
      }
    },
  );

  test('rejects corrupt images and fonts before activation', () async {
    final service = SkinPackageService(storage: MemoryStorage());
    await expectLater(
      service.importBytes(
        packageBytes(
          extra: {
            'assets/bad.png': [1, 2, 3],
          },
        ),
      ),
      throwsA(isA<SkinPackageException>()),
    );
    final skin = skinJson();
    skin['typography']['fontFamily'] = 'BadFont';
    final manifest = {
      'formatVersion': 1,
      'id': skin['id'],
      'name': skin['name'],
      'version': skin['version'],
      'author': skin['author'],
      'fonts': {'BadFont': 'assets/bad.ttf'},
    };
    await expectLater(
      service.importBytes(
        packageBytes(
          skin: skin,
          manifest: manifest,
          extra: {'assets/bad.ttf': List.filled(32, 0)},
        ),
      ),
      throwsA(isA<SkinPackageException>()),
    );
    expect(service.installed, isEmpty);
  });

  test('oversized image headers are rejected before pixel decoding', () async {
    final image = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
    );
    final data = ByteData.sublistView(image);
    data.setUint32(16, 8192);
    data.setUint32(20, 8192);
    data.setUint32(29, getCrc32(image.sublist(12, 29)));
    final service = SkinPackageService(storage: MemoryStorage());
    await expectLater(
      service.importBytes(packageBytes(extra: {'assets/huge.png': image})),
      throwsA(isA<SkinPackageException>()),
    );
    expect(service.installed, isEmpty);
  });

  test('valid packaged fonts load under a content-scoped family name', () async {
    final skin = skinJson();
    skin['typography']['fontFamily'] = 'Community Font';
    final manifest = {
      'formatVersion': 1,
      'id': skin['id'],
      'name': skin['name'],
      'version': skin['version'],
      'author': skin['author'],
      'fonts': {'Community Font': 'assets/body.ttf'},
    };
    final service = SkinPackageService(storage: MemoryStorage());
    final package = await service.importBytes(
      packageBytes(
        skin: skin,
        manifest: manifest,
        extra: {
          'assets/body.ttf':
              File('assets/fonts/Figtree-Regular.ttf').readAsBytesSync(),
        },
      ),
    );
    expect(
      service.configurations[package.id]!.typography.fontFamily,
      'solar-skin:${package.id}:font-${sha256.convert(File('assets/fonts/Figtree-Regular.ttf').readAsBytesSync())}:Community Font',
    );
  });

  test(
    'valid image references are rewritten to revision scoped runtime bytes',
    () async {
      final image = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==',
      );
      final skin =
          skinJson()..['components'] = {'bezelImage': 'assets/bezel.png'};
      final service = SkinPackageService(storage: MemoryStorage());
      final package = await service.importBytes(
        packageBytes(skin: skin, extra: {'assets/bezel.png': image}),
      );
      final key = service.configurations[package.id]!.components!.bezelImage!;
      expect(
        key,
        'solar-skin:${package.id}:${package.revision}/assets/bezel.png',
      );
      expect((await SkinAssets.load(key)).lengthInBytes, image.length);
    },
  );

  test(
    'ZIP rejects traversal, duplicates, code, encryption and declared bombs before extraction',
    () {
      for (final path in [
        '../escape.png',
        '/absolute.png',
        'assets/../../escape.png',
        r'assets\escape.png',
        'assets/code.exe',
        'assets/CON.png',
      ]) {
        // ArchiveFile normalizes unsafe paths while encoding; replace equal-size
        // local + central names after encoding to model hostile ZIP bytes.
        final safe = 'assets/${List.filled(path.length - 11, 'a').join()}.png';
        final hostile = packageBytes(
          extra: {
            safe: [1],
          },
        );
        final original = ascii.encode(safe);
        for (
          var offset = 0;
          offset <= hostile.length - original.length;
          offset++
        ) {
          if (List.generate(
            original.length,
            (i) => hostile[offset + i] == original[i],
          ).every((v) => v)) {
            hostile.setRange(
              offset,
              offset + original.length,
              ascii.encode(path),
            );
          }
        }
        expect(
          () => SkinPackageZip.extract(hostile),
          throwsFormatException,
          reason: path,
        );
      }
      expect(
        () => SkinPackageZip.extract(
          packageBytes(
            extra: {
              'assets/a.png': [1],
              'assets/A.png': [2],
            },
          ),
        ),
        throwsFormatException,
      );
      final bytes = packageBytes();
      final data = ByteData.sublistView(bytes);
      for (var i = 0; i < bytes.length - 46; i++) {
        if (data.getUint32(i, Endian.little) == 0x02014b50) {
          data.setUint32(
            i + 24,
            SkinPackageZip.maxFileBytes + 1,
            Endian.little,
          );
          break;
        }
      }
      expect(() => SkinPackageZip.extract(bytes), throwsFormatException);
      for (final mode in ['encrypted', 'symlink', 'executable']) {
        final hostile = packageBytes();
        final headers = ByteData.sublistView(hostile);
        for (var offset = 0; offset < hostile.length - 46; offset++) {
          if (headers.getUint32(offset, Endian.little) != 0x02014b50) {
            continue;
          }
          if (mode == 'encrypted') {
            headers.setUint16(
              offset + 8,
              headers.getUint16(offset + 8, Endian.little) | 1,
              Endian.little,
            );
          } else {
            headers.setUint32(
              offset + 38,
              (mode == 'symlink' ? 0xa1ff : 0x81ed) << 16,
              Endian.little,
            );
          }
          break;
        }
        expect(
          () => SkinPackageZip.extract(hostile),
          throwsFormatException,
          reason: mode,
        );
      }
      expect(
        () => inflatePackageEntry(
          Uint8List.fromList(
            ZLibCodec(raw: true).encode(List.filled(1024 * 1024, 0)),
          ),
          20,
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'native immutable index recovers previous generation and isolates corrupt blob',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'solar-skin-test-',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final storage = FileSkinPackageStorage(directoryPath: temporary.path);
      final service = SkinPackageService(storage: storage);
      final first = await service.importBytes(packageBytes());
      await service.importBytes(
        packageBytes(skin: skinJson(version: '1.1.0')),
        replace: true,
      );
      final indexes =
          temporary
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => b.path.compareTo(a.path));
      await indexes.first.writeAsString('interrupted/corrupt index');
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.revision, first.revision);
      await File(
        '${temporary.path}/${first.revision}.solar-skin',
      ).writeAsBytes([1, 2, 3]);
      await restarted.reload();
      expect(restarted.installed, isEmpty);
    },
  );

  test(
    'native generations remain ordered after the wall clock moves backwards',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'solar-skin-clock-test-',
      );
      addTearDown(() => temporary.delete(recursive: true));
      final storage = FileSkinPackageStorage(directoryPath: temporary.path);
      final service = SkinPackageService(storage: storage);
      final first = await service.importBytes(packageBytes());
      final second = await service.importBytes(
        packageBytes(skin: skinJson(version: '1.1.0')),
        replace: true,
      );
      final indexes =
          temporary
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      // Move both committed generations ahead of the current wall clock,
      // simulating a clock correction without changing the device's time.
      final future =
          DateTime.now().add(const Duration(days: 1)).microsecondsSinceEpoch;
      for (var i = 0; i < indexes.length; i++) {
        final stamp = (future + i).toString().padLeft(20, '0');
        await indexes[i].rename('${temporary.path}/index-$stamp.json');
      }
      final replacement = await service.importBytes(
        packageBytes(skin: skinJson(version: '1.2.0')),
        replace: true,
      );
      expect((await storage.readIndex())[replacement.id], replacement.revision);
      final restarted = SkinPackageService(storage: storage);
      await restarted.initialize();
      expect(restarted.installed.single.version, '1.2.0');
      expect(
        temporary.listSync().whereType<File>().where(
          (file) => file.path.endsWith('.json'),
        ),
        hasLength(2),
      );
      expect(
        await File('${temporary.path}/${second.revision}.solar-skin').exists(),
        isTrue,
      );
      expect(
        await File('${temporary.path}/${first.revision}.solar-skin').exists(),
        isFalse,
      );
    },
  );

  test(
    'the committed Copper Dunes authoring example imports in the real validator',
    () async {
      final directory = Directory('examples/community_skin/copper_dunes');
      final archive = Archive();
      for (final file
          in directory.listSync(recursive: true).whereType<File>()) {
        final name = file.path
            .substring(directory.path.length + 1)
            .replaceAll('\\', '/');
        final bytes = file.readAsBytesSync();
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
      }
      final service = SkinPackageService(storage: MemoryStorage());
      final package = await service.importBytes(
        Uint8List.fromList(ZipEncoder().encode(archive)!),
      );
      expect(package.id, 'community.copper_dunes');
      final config = service.configurations[package.id]!;
      expect(config.atmosphere!.length, 4);
      expect(config.components!.hasHandImages, isTrue);
    },
  );
}
