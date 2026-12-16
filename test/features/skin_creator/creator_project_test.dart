// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/package_platform_stub.dart'
    as web;
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_storage.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_validator.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_zip.dart';
import 'package:solar_time/src/core/theme/skin_assets.dart';
import 'package:solar_time/src/features/skin_creator/domain/creator_project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('guided IDs follow name and author using valid bounded ASCII slugs', () {
    expect(
      CreatorProject.generatedPackageId('First Test', 'Alex'),
      'community.first-test-alex',
    );
    expect(
      CreatorProject.generatedPackageId('  First   Test! ', 'ALEX'),
      'community.first-test-alex',
    );
    expect(
      CreatorProject.generatedPackageId('Árvíztűrő Tükörfúrógép', 'József Őri'),
      'community.arvizturo-tukorfurogep-jozsef-ori',
    );
    expect(
      CreatorProject.generatedPackageId('Őr', 'Űr'),
      CreatorProject.generatedPackageId('O\u030br', 'U\u030br'),
    );
    expect(CreatorProject.generatedPackageId('', ''), 'community.skin-author');
    final unicode = CreatorProject.generatedPackageId('猫', '李');
    expect(unicode, matches(RegExp(r'^community\.[a-z0-9][a-z0-9-]*$')));
    expect(unicode, isNot(CreatorProject.generatedPackageId('犬', '李')));
    final long = CreatorProject.generatedPackageId('a' * 200, 'Alex');
    expect(long.length, lessThanOrEqualTo(100));
    expect(long, isNot(CreatorProject.generatedPackageId('a' * 200, 'Jane')));
    expect(long, isNot(endsWith('-')));
  });

  test(
    'guided metadata generates mirrored IDs while explicit/import IDs survive',
    () async {
      final project = await CreatorProject.template('neon');
      expect(
        project.skin['id'],
        CreatorProject.generatedPackageId(
          project.skin['name'],
          project.skin['author'],
        ),
      );
      project.updateIdentity(name: 'First Test', author: 'Alex');
      expect(project.skin['id'], 'community.first-test-alex');
      expect(project.manifest['id'], project.skin['id']);
      final native = await SkinPackageValidator.validate(
        await project.exportPackage(),
      );
      expect(native.id, 'community.first-test-alex');
      project.set('id', 'community.explicit.custom');
      final reopened = await CreatorProject.fromArchive(
        await project.exportPackage(),
      );
      expect(reopened.skin['id'], 'community.explicit.custom');
      reopened.set('version', '2.0.0');
      reopened.set('name', 'Advanced name');
      expect(reopened.manifest['id'], 'community.explicit.custom');
      reopened.updateIdentity(author: 'Jane');
      expect(reopened.skin['id'], 'community.advanced-name-jane');
    },
  );

  test('all procedural templates pass the strict native importer', () async {
    final storage = _MemoryStorage();
    final importer = SkinPackageService(storage: storage);
    for (final id in CreatorProject.templateIds) {
      final project = await CreatorProject.template(id);
      final package = await project.exportPackage();
      final installed = await importer.importBytes(package);
      expect(installed.id, project.skin['id']);
      expect(installed.name, project.skin['name']);
      expect(project.assets, isEmpty);
      expect(importer.configurations[installed.id], isNotNull);
    }
    expect(importer.installed, hasLength(4));
    expect(
      (await CreatorProject.template('ivory')).get('effects.numeralStyle'),
      'roman',
    );
    expect(
      (await CreatorProject.template('botanical')).get('effects.handStyle'),
      'botanical',
    );
    expect(
      (await CreatorProject.template(
        'neon',
      )).get('typography.displayFontFamily'),
      'ChronoNeon',
    );
    await expectLater(
      CreatorProject.template('unknown'),
      throwsFormatException,
    );
  });

  test('templates distinguish CC0 from community sharing rules', () async {
    final project = await CreatorProject.template('neon');
    final files = SkinPackageZip.extract(await project.exportPackage());
    final terms = utf8.decode(files['LICENSE.txt']!);
    expect(terms, contains('Template configuration: CC0-1.0'));
    expect(terms, contains('Official community sharing is free of charge'));
    expect(files.keys.where((name) => name.startsWith('assets/')), isEmpty);
  });

  test('metadata and all authoring choices survive package reopen', () async {
    final project = await CreatorProject.template('ivory');
    project.set('name', 'Golden Hour');
    project.set('manifest.author', 'Clock Maker');
    project.set('skin.id', 'community.golden-hour');
    project.set('version', '2.3.4');
    project.set('lightColors.primary', '#CC8844');
    project.set('clockTheme.dark.analogClockBorderWidth', 6.5);
    project.set('effects.glassBlurSigma', 4.0);
    project.set('effects.widgetTransparent', {
      'digitalFill': '#88FFFFFF',
      'glowOpacity': 0.3,
    });
    project.set('readme', 'A clock for golden hour.');
    project.set('license', 'CC0-1.0');
    expect(project.skin['author'], 'Clock Maker');
    expect(project.manifest['name'], 'Golden Hour');
    final exported = await project.exportPackage();
    final files = SkinPackageZip.extract(exported);
    expect(files.keys.toSet(), {
      'manifest.json',
      'skin.json',
      'README.txt',
      'LICENSE.txt',
    });
    final reopened = await CreatorProject.fromArchive(exported);
    expect(reopened.skin, project.skin);
    expect(reopened.manifest, project.manifest);
    expect(reopened.readme, project.readme);
    expect(reopened.license, project.license);
    expect(await reopened.exportPackage(), exported);
  });

  test(
    'image replacement uses generated names and prunes only unreferenced bytes',
    () async {
      final project = await CreatorProject.template('clean');
      final red = await _png(0xffff0000);
      final blue = await _png(0xff0000ff);
      await project.replaceImage(
        'backgroundImage',
        r'C:\Example Folder\secret holiday.png',
        red,
      );
      final oldPath = project.get('backgroundImage') as String;
      expect(project.get('effects.solidBackground'), isFalse);
      expect(oldPath, matches(r'^assets/image-[a-f0-9]{64}\.png$'));
      project.set('components.bezelImage', oldPath);
      await project.replaceImage('backgroundImage', 'blue.png', blue);
      expect(
        project.assets,
        hasLength(2),
        reason: 'The old image is still used as a bezel.',
      );
      final newPath = project.get('backgroundImage');
      project.removeImage('components.bezelImage');
      expect(project.assets.keys.toList(), [newPath]);
      final before = jsonEncode(project.skin);
      final validated = await project.validate();
      expect(
        validated.assets.keys.single,
        contains('solar-skin:community.my-clean-your-name:'),
      );
      expect(
        jsonEncode(project.skin),
        before,
        reason: 'Native validation must not rewrite author references.',
      );
      final package = await project.exportPackage();
      final reopened = await CreatorProject.fromArchive(package);
      expect(reopened.assets[newPath], blue);
      expect(reopened.get('backgroundImage'), newPath);
      final importer = SkinPackageService(storage: _MemoryStorage());
      final installed = await importer.importBytes(package);
      final nativeConfig = importer.configurations[installed.id]!;
      expect(
        nativeConfig.backgroundImage,
        'solar-skin:${installed.id}:${installed.revision}/$newPath',
      );
      final nativeAsset = await SkinAssets.load(nativeConfig.backgroundImage!);
      expect(
        nativeAsset.buffer.asUint8List(
          nativeAsset.offsetInBytes,
          nativeAsset.lengthInBytes,
        ),
        blue,
      );
      expect(nativeConfig.effects?.handStyle, project.get('effects.handStyle'));
      expect(
        utf8.decode(package, allowMalformed: true),
        isNot(contains('secret holiday')),
      );
      project.removeImage('backgroundImage');
      expect(project.assets, isEmpty);
      expect(project.get('backgroundImage'), isNull);
      await project.validate();
    },
  );

  test(
    'failed replacement is atomic and rejects mismatched, animated and oversized assets',
    () async {
      final project = await CreatorProject.template('clean');
      final bytes = await _png(0xff00ff00);
      await project.replaceImage('backgroundImage', 'valid.png', bytes);
      final before = jsonEncode(project.skin);
      final assetPaths = project.assets.keys.toList();
      final oversizedHeader = Uint8List.fromList(bytes);
      ByteData.sublistView(oversizedHeader).setUint32(16, 4097);
      await expectLater(
        project.replaceImage(
          'backgroundImage',
          'too-wide.png',
          oversizedHeader,
        ),
        throwsFormatException,
      );
      await expectLater(
        project.replaceImage('backgroundImage', 'wrong.jpg', bytes),
        throwsFormatException,
      );
      await expectLater(
        project.replaceImage('effects.handStyle', 'wrong.png', bytes),
        throwsFormatException,
      );
      await expectLater(
        project.replaceImage('backgroundImage', 'bad.svg', bytes),
        throwsFormatException,
      );
      await expectLater(
        project.replaceImage('backgroundImage', 'empty.png', Uint8List(0)),
        throwsFormatException,
      );
      await expectLater(
        project.replaceImage(
          'backgroundImage',
          'huge.png',
          Uint8List(SkinPackageZip.maxFileBytes + 1),
        ),
        throwsFormatException,
      );
      final webp =
          Uint8List(30)
            ..setRange(0, 4, ascii.encode('RIFF'))
            ..setRange(8, 12, ascii.encode('WEBP'))
            ..setRange(12, 16, ascii.encode('VP8X'));
      webp[20] = 2;
      await expectLater(
        project.replaceImage('backgroundImage', 'animated.webp', webp),
        throwsFormatException,
      );
      expect(jsonEncode(project.skin), before);
      expect(project.assets.keys.toList(), assetPaths);
    },
  );

  test('custom fonts retain author family names and remove safely', () async {
    final project = await CreatorProject.template('clean');
    final data = await rootBundle.load('assets/fonts/Figtree-Regular.ttf');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    await project.addFont('My Display', 'private-font.ttf', bytes);
    project.set('typography.fontFamily', 'My Display');
    project.set('typography.displayFontFamily', 'My Display');
    final fontPath = (project.manifest['fonts'] as Map)['My Display'] as String;
    expect(fontPath, matches(r'^assets/font-[a-f0-9]{64}\.ttf$'));
    await project.validate();
    expect(project.get('typography.fontFamily'), 'My Display');
    final firstFamily = (await project.validate()).config.typography.fontFamily;
    project.set('name', 'Renamed without font changes');
    final renamedFamily =
        (await project.validate()).config.typography.fontFamily;
    expect(
      renamedFamily,
      firstFamily,
      reason: 'Metadata edits must reuse the existing registered font.',
    );
    project.updateIdentity(name: 'First Test', author: 'Alex');
    expect(
      (await project.validate()).config.typography.fontFamily,
      firstFamily,
      reason:
          'Generated ID edits must not register the same preview font again.',
    );
    final changedData = await rootBundle.load(
      'assets/fonts/Figtree-Medium.ttf',
    );
    final changedBytes = changedData.buffer.asUint8List(
      changedData.offsetInBytes,
      changedData.lengthInBytes,
    );
    await project.addFont('My Display', 'changed.ttf', changedBytes);
    expect(
      (await project.validate()).config.typography.fontFamily,
      isNot(firstFamily),
    );
    expect(
      project.assets,
      hasLength(1),
      reason: 'Replaced font bytes are pruned.',
    );
    await project.addFont('My Display', 'original.ttf', bytes);
    final reopened = await CreatorProject.fromArchive(
      await project.exportPackage(),
    );
    expect(reopened.get('typography.fontFamily'), 'My Display');
    expect(reopened.assets[fontPath], bytes);
    reopened.removeFont('My Display');
    expect(reopened.manifest['fonts'], isNull);
    expect(reopened.get('typography.fontFamily'), 'Figtree');
    expect(reopened.get('typography.displayFontFamily'), 'Figtree');
    expect(reopened.assets, isEmpty);
    await reopened.validate();
    await expectLater(
      project.addFont('Bad', 'bad.ttf', Uint8List(12)),
      throwsFormatException,
    );
  });

  test(
    'scene edits reveal uploaded backgrounds and detach fixed-scene lighting',
    () async {
      final project = await CreatorProject.template('botanical');
      final master = await _png(0xff334422);
      await project.replaceImage('atmosphere.dawn', 'master.png', master);
      final path = project.get('atmosphere.dawn');
      for (final stop in ['noon', 'dusk', 'night']) {
        project.set('atmosphere.$stop', path);
      }
      project.set('effects.fixedScene', {'profile': 'woodland', 'lights': []});
      project.set('effects.solidBackground', true);
      final imported = await CreatorProject.fromArchive(
        await project.exportPackage(),
      );
      final removed = await CreatorProject.fromArchive(
        await project.exportPackage(),
      );
      removed.removeImage('atmosphere.dawn');
      expect(removed.get('effects.fixedScene'), isNull);
      expect(removed.get('atmosphere.dawn'), isNull);
      await removed.validate();
      await imported.replaceImage(
        'atmosphere.dawn',
        'independent.png',
        await _png(0xffddbbaa),
      );
      expect(imported.get('effects.solidBackground'), isFalse);
      expect(imported.get('effects.fixedScene'), isNull);
      expect(imported.get('atmosphere.noon'), path);
      expect(imported.get('atmosphere.dawn'), isNot(path));
      await imported.validate();
    },
  );

  test('valid optional null objects can be edited normally', () async {
    final project = await CreatorProject.template('clean');
    for (final field in ['effects', 'components', 'atmosphere']) {
      project.skin[field] = null;
    }
    project.manifest['fonts'] = null;
    final imported = await CreatorProject.fromArchive(
      await project.exportPackage(),
    );
    imported.set('effects.glassBlurSigma', 1.0);
    final png = await _png(0xff334455);
    await imported.replaceImage('components.bezelImage', 'bezel.png', png);
    await imported.replaceImage('atmosphere.dawn', 'dawn.png', png);
    final font = await rootBundle.load('assets/fonts/Figtree-Regular.ttf');
    await imported.addFont(
      'My Font',
      'body.ttf',
      font.buffer.asUint8List(font.offsetInBytes, font.lengthInBytes),
    );
    imported.set('typography.fontFamily', 'My Font');
    expect(imported.get('effects.glassBlurSigma'), 1.0);
    expect(imported.get('effects.solidBackground'), isFalse);
    await imported.validate();
  });

  test(
    'drafts can be incomplete but preview and export require native validity',
    () async {
      final project = await CreatorProject.template('clean');
      project.set('name', '');
      expect(project.get('name'), isEmpty);
      await expectLater(project.validate(), throwsFormatException);
      await expectLater(project.exportPackage(), throwsFormatException);
      project.set('name', 'Ready');
      project.set('effects.unknownAuthorState', true);
      await expectLater(project.exportPackage(), throwsFormatException);
      (project.skin['effects'] as Map).remove('unknownAuthorState');
      await project.validate();
    },
  );

  test(
    'file imports reject unsafe paths, extra state and bounded JSON inputs',
    () async {
      final project = await CreatorProject.template('clean');
      final files = SkinPackageZip.extract(await project.exportPackage());
      for (final path in [
        '../secret.txt',
        'creator-state.json',
        'assets/../secret.png',
        'assets/run.exe',
      ]) {
        expect(
          () => CreatorProject.fromFiles({...files, path: Uint8List(1)}),
          throwsFormatException,
        );
      }
      expect(
        () => CreatorProject.fromFiles({
          ...files,
          'SKIN.JSON': files['skin.json']!,
        }),
        throwsFormatException,
      );
      expect(
        () => CreatorProject.fromFiles({
          ...files,
          'skin.json': Uint8List(CreatorProject.maxJsonBytes + 1),
        }),
        throwsFormatException,
      );
      expect(
        () => CreatorProject.fromFiles({
          ...files,
          'README.txt': Uint8List(CreatorProject.maxDocumentBytes + 1),
        }),
        throwsFormatException,
      );
      final nested = '{"a":${'[' * 40}0${']' * 40}}';
      expect(
        () => CreatorProject.fromFiles({
          ...files,
          'skin.json': Uint8List.fromList(utf8.encode(nested)),
        }),
        throwsFormatException,
      );
      final value = <String, dynamic>{};
      value['cycle'] = value;
      expect(() => project.set('effects', value), throwsFormatException);
      expect(
        () =>
            project.set('description', 'a' * (CreatorProject.maxJsonBytes + 1)),
        throwsFormatException,
      );
    },
  );

  test(
    'fromFiles takes owned copies and import rejects unsafe original assets',
    () async {
      final project = await CreatorProject.template('clean');
      final png = await _png(0xff00ff00);
      await project.replaceImage('backgroundImage', 'image.png', png);
      final files = SkinPackageZip.extract(await project.exportPackage());
      final copy = CreatorProject.fromFiles(files);
      final imagePath = copy.get('backgroundImage') as String;
      files[imagePath]![0] = 0;
      expect(copy.assets[imagePath]![0], 137);
      final archive = Archive();
      final cleanFiles = SkinPackageZip.extract(
        await (await CreatorProject.template('clean')).exportPackage(),
      );
      cleanFiles['assets/hidden.png'] = Uint8List.fromList([1, 2, 3]);
      for (final file in cleanFiles.entries) {
        archive.addFile(ArchiveFile(file.key, file.value.length, file.value));
      }
      await expectLater(
        CreatorProject.fromArchive(
          Uint8List.fromList(ZipEncoder().encode(archive)!),
        ),
        throwsFormatException,
      );
      await expectLater(
        CreatorProject.fromArchive(
          Uint8List(SkinPackageZip.maxArchiveBytes + 1),
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'browser inflater reads DEFLATE with a hard declared-size bound and no persistent imports',
    () {
      final original = Uint8List.fromList(
        utf8.encode('bounded DEFLATE ' * 500),
      );
      final compressed = Uint8List.fromList(Deflate(original).getBytes());
      expect(web.inflatePackageEntry(compressed, original.length), original);
      expect(
        () => web.inflatePackageEntry(compressed, 20),
        throwsFormatException,
      );
      expect(
        () => web.inflatePackageEntry(compressed, original.length + 1),
        throwsFormatException,
      );
      expect(
        () => web.inflatePackageEntry(
          compressed,
          SkinPackageZip.maxFileBytes + 1,
        ),
        throwsFormatException,
      );
      expect(web.createSkinPackageStorage().supported, isFalse);
    },
  );

  test(
    'browser inflater verifies stored, fixed and dynamic block completion',
    () {
      final random = Random(481);
      final cases = <List<int>>[
        [],
        [65],
        utf8.encode('A small fixed block.'),
        utf8.encode(
          'a larger repeating pattern for dynamic codes and distances ' * 3000,
        ),
        List.generate(100000, (_) => random.nextInt(256)),
      ];
      final blockTypes = <int>{};
      for (final bytes in cases) {
        for (final level in [0, 1, 9]) {
          final compressed = Uint8List.fromList(
            Deflate(bytes, level: level).getBytes(),
          );
          blockTypes.add((compressed.first >> 1) & 3);
          expect(web.inflatePackageEntry(compressed, bytes.length), bytes);
          expect(
            () => web.inflatePackageEntry(
              Uint8List.fromList([...compressed, 0]),
              bytes.length,
            ),
            throwsFormatException,
          );
        }
      }
      expect(blockTypes, containsAll([0, 1, 2]));
      expect(
        () => web.inflatePackageEntry(Uint8List.fromList([7]), 0),
        throwsFormatException,
      );
      expect(
        () => web.inflatePackageEntry(Uint8List.fromList([1, 0, 0, 0, 0]), 0),
        throwsFormatException,
      );
      final compressed = Uint8List.fromList(Deflate(cases[3]).getBytes());
      expect(
        () => web.inflatePackageEntry(
          Uint8List.sublistView(compressed, 0, compressed.length - 1),
          cases[3].length,
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'browser inflater bounds cumulative Huffman work for zero-output blocks',
    () {
      expect(web.inflatePackageEntry(_emptyDynamicBlocks(1), 0), isEmpty);
      expect(
        () => web.inflatePackageEntry(_emptyDynamicBlocks(32), 0),
        throwsFormatException,
      );
    },
  );

  test('exports have an independently validated native revision', () async {
    final project = await CreatorProject.template('neon');
    final bytes = await project.exportPackage();
    final native = await SkinPackageValidator.validate(bytes);
    expect(native.id, 'community.my-neon-your-name');
    expect(
      native.config.toSkinConfiguration().effects?.handStyle,
      'cybernetic',
    );
    expect(native.revision, hasLength(64));
  });
}

Future<Uint8List> _png(int color) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawColor(ui.Color(color), ui.BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(2, 2);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
}

Uint8List _emptyDynamicBlocks(int blocks) {
  final bytes = <int>[];
  var pending = 0;
  var bits = 0;
  void write(int value, int count) {
    for (var i = 0; i < count; i++) {
      pending |= ((value >> i) & 1) << bits++;
      if (bits == 8) {
        bytes.add(pending);
        pending = 0;
        bits = 0;
      }
    }
  }

  const order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1];
  for (var block = 0; block < blocks; block++) {
    write(block == blocks - 1 ? 1 : 0, 1);
    write(2, 2); // dynamic block
    write(0, 5);
    write(0, 5);
    write(14, 4);
    for (final symbol in order) {
      write(symbol == 0 || symbol == 1 ? 1 : 0, 3);
    }
    // One literal symbol (end-of-block) with a one-bit code; no distances.
    for (var i = 0; i < 258; i++) {
      write(i == 256 ? 1 : 0, 1);
    }
    write(0, 1);
  }
  if (bits > 0) bytes.add(pending);
  return Uint8List.fromList(bytes);
}

class _MemoryStorage implements SkinPackageStorage {
  Map<String, String> _index = {};
  final _packages = <String, Uint8List>{};
  @override
  bool get supported => true;
  @override
  Future<Map<String, String>> readIndex() async => {..._index};
  @override
  Future<Uint8List> readPackage(String revision) async => _packages[revision]!;
  @override
  Future<void> commit(
    Map<String, String> index, {
    String? revision,
    Uint8List? bytes,
  }) async {
    if (revision != null && bytes != null) {
      _packages[revision] = Uint8List.fromList(bytes);
    }
    _index = {...index};
  }
}
