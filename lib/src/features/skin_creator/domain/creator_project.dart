// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import '../../../core/skin_packages/skin_package_image.dart';
import '../../../core/skin_packages/skin_package_validator.dart';
import '../../../core/skin_packages/skin_package_zip.dart';
import '../../clock/domain/clock_face_style.dart';

/// A bounded editable draft. Only an ordinary, validated .solar-skin package is
/// exported; that same file is the portable, resumable authoring project.
///
/// Maps intentionally retain author values, never revision-scoped runtime paths.
/// Use [set] for mirrored metadata and [replaceImage]/[addFont] for file edits.
/// A draft may be temporarily invalid; preview and export both use [validate].
class CreatorProject {
  static const templateIds = ['clean', 'ivory', 'botanical', 'neon'];
  static const maxJsonBytes = 256 * 1024;
  static const maxDocumentBytes = 128 * 1024;
  static const maxImagePixels = SkinPackageImage.maxPixels;
  static const maxCombinedPixels = 32 * 1024 * 1024;
  static const imagePaths = {
    'backgroundImage',
    'clockFaceImage',
    'atmosphere.dawn',
    'atmosphere.day',
    'atmosphere.noon',
    'atmosphere.dusk',
    'atmosphere.night',
    'components.bezelImage',
    'components.overlayImage',
    'components.hourHandImage',
    'components.minuteHandImage',
    'components.secondHandImage',
    'components.centerHubImage',
    'components.tickImage',
    'components.faceMask',
  };
  static const _metadata = {'id', 'name', 'author', 'version'};

  /// Human-readable v1 identity. No editor-only state enters the package.
  static String generatedPackageId(String name, String author) {
    String slug(String text, String fallback) {
      const folded = {
        'á': 'a',
        'à': 'a',
        'â': 'a',
        'ä': 'a',
        'ã': 'a',
        'å': 'a',
        'æ': 'ae',
        'ç': 'c',
        'č': 'c',
        'ć': 'c',
        'ď': 'd',
        'đ': 'd',
        'é': 'e',
        'è': 'e',
        'ê': 'e',
        'ë': 'e',
        'ě': 'e',
        'í': 'i',
        'ì': 'i',
        'î': 'i',
        'ï': 'i',
        'ł': 'l',
        'ñ': 'n',
        'ň': 'n',
        'ó': 'o',
        'ò': 'o',
        'ô': 'o',
        'ö': 'o',
        'ő': 'o',
        'õ': 'o',
        'ø': 'o',
        'œ': 'oe',
        'ř': 'r',
        'š': 's',
        'ś': 's',
        'ß': 'ss',
        'ť': 't',
        'ú': 'u',
        'ù': 'u',
        'û': 'u',
        'ü': 'u',
        'ű': 'u',
        'ů': 'u',
        'ý': 'y',
        'ÿ': 'y',
        'ž': 'z',
        'ź': 'z',
        'ż': 'z',
      };
      final normalized = text.trim().toLowerCase();
      final latin =
          normalized.runes.map((rune) {
            if (rune >= 0x300 && rune <= 0x36f) return '';
            final char = String.fromCharCode(rune);
            return folded[char] ?? char;
          }).join();
      final result = latin
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      if (result.isNotEmpty) return result;
      if (normalized.isEmpty) return fallback;
      return '$fallback-${sha256.convert(utf8.encode(normalized)).toString().substring(0, 10)}';
    }

    var body = '${slug(name, 'skin')}-${slug(author, 'author')}';
    // The full ID is at most 100 ASCII characters; retain a digest when a long
    // shared prefix is shortened, so different authors/names do not collapse.
    if (body.length > 90) {
      final digest = sha256
          .convert(utf8.encode(body))
          .toString()
          .substring(0, 10);
      body = '${body.substring(0, 79).replaceAll(RegExp(r'-+$'), '')}-$digest';
    }
    return 'community.$body';
  }

  final Map<String, dynamic> skin;
  final Map<String, dynamic> manifest;
  final Map<String, Uint8List> assets;
  String readme;
  String license;

  CreatorProject._(
    this.skin,
    this.manifest,
    this.assets,
    this.readme,
    this.license,
  );

  factory CreatorProject.fromFiles(Map<String, Uint8List> files) {
    _checkFiles(files);
    final skin = _readJson(files['skin.json'], 'skin.json');
    final manifest = _readJson(files['manifest.json'], 'manifest.json');
    final assets = <String, Uint8List>{
      for (final file in files.entries)
        if (file.key.startsWith('assets/'))
          file.key: Uint8List.fromList(file.value),
    };
    _checkAssets(assets);
    return CreatorProject._(
      skin,
      manifest,
      assets,
      _readDocument(files['README.txt'], 'README.txt'),
      _readDocument(files['LICENSE.txt'], 'LICENSE.txt'),
    );
  }

  static Future<CreatorProject> fromArchive(Uint8List bytes) async {
    // Validate the original archive, including every unreferenced asset, before
    // allowing an imported draft to discard anything during later edits.
    final files = SkinPackageZip.extract(bytes);
    final project = CreatorProject.fromFiles(files);
    await SkinPackageValidator.validate(bytes);
    return project;
  }

  static Future<CreatorProject> template(String id) async {
    if (!templateIds.contains(id)) {
      throw const FormatException('Unknown creator template.');
    }
    final name = switch (id) {
      'ivory' => 'Ivory and Brass',
      'botanical' => 'Botanical',
      'neon' => 'Neon',
      _ => 'Clean',
    };
    final accent = switch (id) {
      'ivory' => '#A57C35',
      'botanical' => '#63834F',
      'neon' => '#00E5FF',
      _ => '#D39A37',
    };
    final dark = switch (id) {
      'ivory' => '#25221D',
      'botanical' => '#182B22',
      'neon' => '#101125',
      _ => '#1B2932',
    };
    final light = switch (id) {
      'ivory' => '#F5EEDB',
      'botanical' => '#EEF2E7',
      'neon' => '#E8F8FF',
      _ => '#F2F5F6',
    };
    final skin = <String, dynamic>{
      'id': generatedPackageId('My $name', 'Your name'),
      'name': 'My $name',
      'author': 'Your name',
      'version': '1.0.0',
      'description':
          'An original $name clock skin created with the Skin Creator.',
      'enabled': true,
      'defaultClockFace': 'allHours',
      'availableClockFaces': ClockFaceStyle.values.map((f) => f.name).toList(),
      'lightColors': _palette(light, dark, accent),
      'darkColors': _palette(dark, light, accent),
      'typography': {
        'fontFamily': id == 'ivory' ? 'Fraunces' : 'Figtree',
        'displayFontFamily':
            id == 'neon'
                ? 'ChronoNeon'
                : id == 'ivory'
                ? 'Fraunces'
                : 'Figtree',
        'headingWeight': 700,
        'bodyWeight': 400,
      },
      'clockTheme': {
        'light': _clockPalette(light, dark, accent),
        'dark': _clockPalette(dark, light, accent),
      },
      'effects': {
        'solidBackground': true,
        'handStyle': switch (id) {
          'ivory' => 'eyelet',
          'botanical' => 'botanical',
          'neon' => 'cybernetic',
          _ => 'standard',
        },
        'numeralStyle': id == 'ivory' ? 'roman' : 'arabic',
        'neonDisplay': id == 'neon',
        'glowMaxOpacity': id == 'neon' ? 0.7 : 0.0,
      },
    };
    return CreatorProject._(
      skin,
      {'formatVersion': 1, for (final field in _metadata) field: skin[field]},
      {},
      'Created with the ${name.toLowerCase()} template.\n'
          'Import this .solar-skin file in Chrono Lampetia, or reopen it in the Skin Creator.\n',
      'Template configuration: CC0-1.0.\n'
          'Add the license and credits for your own work, images and fonts here.\n'
          'Share only what you may redistribute. Official community sharing is free of charge.\n',
    );
  }

  dynamic get(String path) {
    if (path == 'readme') return readme;
    if (path == 'license') return license;
    final (root, parts) = _resolve(path);
    dynamic value = root;
    for (final part in parts) {
      if (value is Map<String, dynamic>) {
        value = value[part];
      } else if (value is List) {
        final index = int.tryParse(part);
        if (index == null || index < 0 || index >= value.length) return null;
        value = value[index];
      } else {
        return null;
      }
    }
    return value;
  }

  void set(String path, dynamic value) {
    if (path == 'readme' || path == 'license') {
      if (value is! String) {
        throw const FormatException('Document must be text.');
      }
      _documentBytes(value, path);
      if (path == 'readme') {
        readme = value;
      } else {
        license = value;
      }
      return;
    }
    final (root, parts) = _resolve(path);
    final cloned = _cloneValue(value);
    _put(root, parts, cloned);
    if (parts.length == 1 && _metadata.contains(parts.single)) {
      skin[parts.single] = cloned;
      manifest[parts.single] = cloned;
    }
  }

  /// Guided edits generate an ID. Low-level [set], advanced JSON and package
  /// reopening retain explicit IDs until the user edits the name or author.
  void updateIdentity({String? name, String? author}) {
    if (name != null) set('name', name);
    if (author != null) set('author', author);
    set(
      'id',
      generatedPackageId(skin['name'] as String, skin['author'] as String),
    );
  }

  Future<void> replaceImage(
    String path,
    String filename,
    Uint8List bytes,
  ) async {
    path = path.replaceFirst(RegExp(r'^skin\.'), '');
    if (!imagePaths.contains(path)) {
      throw const FormatException('Unknown image slot.');
    }
    final extension = _extension(filename, const {
      'png',
      'jpg',
      'jpeg',
      'webp',
    });
    _checkAssetSize(bytes);
    bytes = Uint8List.fromList(bytes);
    final name = 'assets/image-${sha256.convert(bytes)}.$extension';
    await SkinPackageImage.validate(bytes, name);
    final nextSkin = _cloneMap(skin);
    _put(nextSkin, path.split('.'), name);
    if (path == 'backgroundImage' || path.startsWith('atmosphere.')) {
      _put(nextSkin, ['effects', 'solidBackground'], false);
      if (path.startsWith('atmosphere.')) {
        (nextSkin['effects'] as Map<String, dynamic>).remove('fixedScene');
      }
    }
    final nextAssets = {...assets, name: bytes};
    _prune(nextAssets, nextSkin, manifest);
    _checkAssets(nextAssets);
    skin
      ..clear()
      ..addAll(nextSkin);
    assets
      ..clear()
      ..addAll(nextAssets);
    assets[name] = bytes;
  }

  void removeImage(String path) {
    path = path.replaceFirst(RegExp(r'^skin\.'), '');
    if (!imagePaths.contains(path)) {
      throw const FormatException('Unknown image slot.');
    }
    _remove(skin, path.split('.'));
    if (path.startsWith('atmosphere.')) {
      final effects = skin['effects'];
      if (effects is Map<String, dynamic>) effects.remove('fixedScene');
    }
    _prune(assets, skin, manifest);
  }

  Future<void> addFont(String family, String filename, Uint8List bytes) async {
    if (family.trim().isEmpty ||
        family.length > 80 ||
        family.codeUnits.any((c) => c < 32) ||
        family.startsWith('solar-skin:')) {
      throw const FormatException(
        'Use a font family of 1 to 80 printable characters.',
      );
    }
    final extension = _extension(filename, const {'ttf', 'otf'});
    _checkAssetSize(bytes);
    bytes = Uint8List.fromList(bytes);
    _checkFont(bytes);
    final nextManifest = _cloneMap(manifest);
    nextManifest['fonts'] ??= <String, dynamic>{};
    final fonts = nextManifest.putIfAbsent('fonts', () => <String, dynamic>{});
    if (fonts is! Map<String, dynamic>) {
      throw const FormatException('Fonts must be an object.');
    }
    final name = 'assets/font-${sha256.convert(bytes)}.$extension';
    fonts[family] = name;
    if (fonts.length > 8) {
      throw const FormatException('At most eight custom fonts are supported.');
    }
    final nextAssets = {...assets, name: bytes};
    _prune(nextAssets, skin, nextManifest);
    _checkAssets(nextAssets);
    manifest
      ..clear()
      ..addAll(nextManifest);
    assets
      ..clear()
      ..addAll(nextAssets);
    assets[name] = bytes;
  }

  void removeFont(String family) {
    final fonts = manifest['fonts'];
    if (fonts is Map<String, dynamic>) {
      fonts.remove(family);
      if (fonts.isEmpty) manifest.remove('fonts');
    }
    final typography = skin['typography'];
    if (typography is Map<String, dynamic>) {
      for (final field in ['fontFamily', 'displayFontFamily']) {
        if (typography[field] == family) typography[field] = 'Figtree';
      }
    }
    _prune(assets, skin, manifest);
  }

  Future<ValidatedSkinPackage> validate() => SkinPackageValidator.validate(
    _archive(),
    previewFontNamespace: 'creator-preview',
  );

  Future<Uint8List> exportPackage() async {
    final bytes = _archive();
    await SkinPackageValidator.validate(bytes);
    return bytes;
  }

  Uint8List _archive() {
    // Encoding new maps, then validating the encoded snapshot, keeps runtime
    // namespacing performed by the native validator out of the editable draft.
    final nextAssets = Map<String, Uint8List>.from(assets);
    _prune(nextAssets, skin, manifest);
    final files = <String, Uint8List>{
      'manifest.json': _jsonBytes(manifest),
      'skin.json': _jsonBytes(skin),
      'README.txt': _documentBytes(readme, 'README.txt'),
      'LICENSE.txt': _documentBytes(license, 'LICENSE.txt'),
      ...nextAssets,
    };
    _checkFiles(files);
    _checkAssets(nextAssets);
    final archive = Archive();
    for (final file in files.entries) {
      // Already-compressed images and fonts are stored, keeping export CPU and
      // memory bounded. Small textual package files use ordinary DEFLATE.
      archive.addFile(
        file.key.startsWith('assets/')
            ? ArchiveFile.noCompress(file.key, file.value.length, file.value)
            : ArchiveFile(file.key, file.value.length, file.value),
      );
    }
    final output = _ArchiveOutput();
    ZipEncoder().encode(archive, output: output, modified: DateTime.utc(2020));
    return Uint8List.fromList(output.getBytes());
  }

  (Map<String, dynamic>, List<String>) _resolve(String path) {
    var root = skin;
    if (path.startsWith('manifest.')) {
      root = manifest;
      path = path.substring(9);
    } else if (path.startsWith('skin.')) {
      path = path.substring(5);
    }
    final parts = path.split('.');
    if (parts.length > 16 || parts.any((p) => p.isEmpty || p.length > 100)) {
      throw const FormatException('Invalid property path.');
    }
    return (root, parts);
  }

  static void _put(
    Map<String, dynamic> root,
    List<String> parts,
    dynamic value,
  ) {
    dynamic current = root;
    for (final part in parts.take(parts.length - 1)) {
      if (current is Map<String, dynamic>) {
        current[part] ??= <String, dynamic>{};
        current = current[part];
      } else if (current is List) {
        final index = int.tryParse(part);
        if (index == null || index < 0 || index >= current.length) {
          throw const FormatException('Invalid list index.');
        }
        current = current[index];
      } else {
        throw const FormatException('Property parent must be an object.');
      }
    }
    if (current is Map<String, dynamic>) {
      current[parts.last] = value;
    } else if (current is List) {
      final index = int.tryParse(parts.last);
      if (index == null || index < 0 || index >= current.length) {
        throw const FormatException('Invalid list index.');
      }
      current[index] = value;
    } else {
      throw const FormatException('Property parent must be an object.');
    }
  }

  static void _remove(Map<String, dynamic> root, List<String> parts) {
    var current = root;
    for (final part in parts.take(parts.length - 1)) {
      if (current[part] is! Map<String, dynamic>) return;
      current = current[part] as Map<String, dynamic>;
    }
    current.remove(parts.last);
    // Empty optional containers can be omitted; required maps remain intact.
    if (parts.length == 2 &&
        current.isEmpty &&
        const {'atmosphere', 'components'}.contains(parts.first)) {
      root.remove(parts.first);
    }
  }

  static Set<String> _references(
    Map<String, dynamic> skin,
    Map<String, dynamic> manifest,
  ) {
    final paths = <String>{};
    final checkedSkin = _cloneMap(skin);
    final checkedManifest = _cloneMap(manifest);
    for (final path in imagePaths) {
      dynamic value = checkedSkin;
      for (final part in path.split('.')) {
        value = value is Map<String, dynamic> ? value[part] : null;
      }
      if (value is String && value.startsWith('assets/')) paths.add(value);
    }
    final fonts = checkedManifest['fonts'];
    if (fonts is Map<String, dynamic>) {
      for (final value in fonts.values) {
        if (value is String && value.startsWith('assets/')) paths.add(value);
      }
    }
    return paths;
  }

  static void _prune(
    Map<String, Uint8List> assets,
    Map<String, dynamic> skin,
    Map<String, dynamic> manifest,
  ) {
    final referenced = _references(skin, manifest);
    assets.removeWhere((path, _) => !referenced.contains(path));
  }

  static String _extension(String filename, Set<String> allowed) {
    final extension = filename.split('.').last.toLowerCase();
    if (!filename.contains('.') || !allowed.contains(extension)) {
      throw FormatException('Choose a ${allowed.join(', ')} file.');
    }
    return extension;
  }

  static void _checkAssetSize(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > SkinPackageZip.maxFileBytes) {
      throw const FormatException(
        'An asset must be nonempty and at most 16 MiB.',
      );
    }
  }

  static void _checkFiles(Map<String, Uint8List> files) {
    if (files.isEmpty || files.length > SkinPackageZip.maxFiles) {
      throw const FormatException('A project may contain at most 128 files.');
    }
    var total = 0;
    final names = <String>{};
    for (final entry in files.entries) {
      if (!SkinPackageZip.safePath(entry.key) ||
          !names.add(entry.key.toLowerCase())) {
        throw const FormatException('Unsafe or duplicate project file path.');
      }
      if (entry.value.length > SkinPackageZip.maxFileBytes) {
        throw const FormatException('A project file exceeds 16 MiB.');
      }
      total += entry.value.length;
      if (total > SkinPackageZip.maxExpandedBytes) {
        throw const FormatException('Expanded project exceeds 48 MiB.');
      }
    }
  }

  static void _checkAssets(Map<String, Uint8List> assets) {
    if (assets.length > SkinPackageZip.maxFiles - 4) {
      throw const FormatException('Too many project assets.');
    }
    var totalBytes = 0;
    var pixels = 0;
    for (final entry in assets.entries) {
      if (!entry.key.startsWith('assets/') ||
          !SkinPackageZip.safePath(entry.key)) {
        throw const FormatException('Unsafe asset path.');
      }
      _checkAssetSize(entry.value);
      totalBytes += entry.value.length;
      if (totalBytes > SkinPackageZip.maxExpandedBytes) {
        throw const FormatException('Expanded project exceeds 48 MiB.');
      }
      if (RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(entry.key)) {
        _checkFont(entry.value);
      } else {
        pixels += SkinPackageImage.pixels(entry.value, entry.key);
        if (pixels > maxCombinedPixels) {
          throw const FormatException(
            'Combined images exceed 32 million pixels.',
          );
        }
      }
    }
  }

  static void _checkFont(Uint8List bytes) {
    if (bytes.length < 12) throw const FormatException('Font data is corrupt.');
    final data = ByteData.sublistView(bytes);
    final magic = data.getUint32(0);
    final count = data.getUint16(4);
    if ((magic != 0x00010000 && magic != 0x4f54544f) ||
        count == 0 ||
        count > 128 ||
        12 + 16 * count > bytes.length) {
      throw const FormatException('Font must be a valid TTF or OTF.');
    }
    final tables = <String, (int, int)>{};
    for (var i = 0; i < count; i++) {
      final at = 12 + i * 16;
      final tag = String.fromCharCodes(bytes.sublist(at, at + 4));
      final offset = data.getUint32(at + 8);
      final length = data.getUint32(at + 12);
      if (tables.containsKey(tag) ||
          offset < 12 + 16 * count ||
          offset + length > bytes.length) {
        throw const FormatException('Font table is corrupt.');
      }
      tables[tag] = (offset, length);
    }
    if (!tables.keys.toSet().containsAll({'cmap', 'head', 'maxp', 'name'})) {
      throw const FormatException('Font is missing required tables.');
    }
    final head = tables['head']!;
    final cmap = tables['cmap']!;
    final maxp = tables['maxp']!;
    final name = tables['name']!;
    if (head.$2 < 54 ||
        data.getUint32(head.$1 + 12) != 0x5f0f3cf5 ||
        cmap.$2 < 4 ||
        data.getUint16(cmap.$1) != 0 ||
        data.getUint16(cmap.$1 + 2) == 0 ||
        4 + 8 * data.getUint16(cmap.$1 + 2) > cmap.$2 ||
        maxp.$2 < 6 ||
        data.getUint16(maxp.$1 + 4) == 0 ||
        name.$2 < 6 ||
        6 + 12 * data.getUint16(name.$1 + 2) > name.$2) {
      throw const FormatException('Font metadata tables are corrupt.');
    }
  }

  static Map<String, dynamic> _readJson(Uint8List? bytes, String name) {
    if (bytes == null || bytes.isEmpty || bytes.length > maxJsonBytes) {
      throw FormatException('$name is missing or exceeds 256 KiB.');
    }
    // Check lexical nesting before jsonDecode, which otherwise accepts deeply
    // nested untrusted JSON. Brackets inside quoted strings do not count.
    var depth = 0;
    var quoted = false;
    var escaped = false;
    for (final byte in bytes) {
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (byte == 92) {
          escaped = true;
        } else if (byte == 34) {
          quoted = false;
        }
      } else if (byte == 34) {
        quoted = true;
      } else if (byte == 123 || byte == 91) {
        if (++depth > 32) {
          throw const FormatException('Project nesting exceeds 32 levels.');
        }
      } else if (byte == 125 || byte == 93) {
        depth--;
      }
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('$name must be an object.');
    }
    _jsonBytes(decoded);
    return decoded;
  }

  static dynamic _cloneValue(dynamic value) =>
      jsonDecode(utf8.decode(_jsonBytes(value)));
  static Map<String, dynamic> _cloneMap(Map<String, dynamic> value) =>
      _cloneValue(value) as Map<String, dynamic>;

  static Uint8List _jsonBytes(dynamic value) {
    var nodes = 0;
    var characters = 0;
    void check(dynamic node, int depth) {
      if (++nodes > 20000 || depth > 32) {
        throw const FormatException('Project JSON is too complex.');
      }
      if (node is String) {
        characters += node.length;
      } else if (node is Map<String, dynamic>) {
        for (final entry in node.entries) {
          characters += entry.key.length;
          check(entry.value, depth + 1);
        }
      } else if (node is List) {
        for (final child in node) {
          check(child, depth + 1);
        }
      } else if (node != null &&
          node is! bool &&
          (node is! num || !node.isFinite)) {
        throw const FormatException(
          'Project values must be finite JSON values.',
        );
      }
      if (characters > maxJsonBytes) {
        throw const FormatException('Project JSON exceeds 256 KiB.');
      }
    }

    check(value, 0);
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(value)));
    if (bytes.length > maxJsonBytes) {
      throw const FormatException('Project JSON exceeds 256 KiB.');
    }
    return bytes;
  }

  static String _readDocument(Uint8List? bytes, String name) {
    if (bytes == null || bytes.length > maxDocumentBytes) {
      throw FormatException('$name is missing or exceeds 128 KiB.');
    }
    return utf8.decode(bytes);
  }

  static Uint8List _documentBytes(String text, String name) {
    if (text.length > maxDocumentBytes) {
      throw FormatException('$name exceeds 128 KiB.');
    }
    final bytes = Uint8List.fromList(utf8.encode(text));
    if (bytes.length > maxDocumentBytes) {
      throw FormatException('$name exceeds 128 KiB.');
    }
    return bytes;
  }

  static Map<String, dynamic> _palette(
    String background,
    String foreground,
    String accent,
  ) => {
    'primary': accent,
    'secondary': foreground,
    'background': background,
    'surface': background,
    'onPrimary': background,
    'onSecondary': background,
    'onBackground': foreground,
    'onSurface': foreground,
    'accent': accent,
    'error': '#D95155',
  };

  static Map<String, dynamic> _clockPalette(
    String background,
    String foreground,
    String accent,
  ) => {
    'analogClockFace': background,
    'analogClockBorder': accent,
    'analogClockBorderWidth': 2.0,
    'analogHourHand': foreground,
    'analogMinuteHand': foreground,
    'analogSecondHand': accent,
    'analogClockNumbers': foreground,
    'analogClockTicks': accent,
    'digitalBackground': background,
    'digitalForeground': foreground,
    'digitalBorder': accent,
    'solarTimeBackground': background,
    'solarTimeForeground': foreground,
    'solarTimeAccent': accent,
  };
}

class _ArchiveOutput extends OutputStream {
  _ArchiveOutput() : super(size: 32 * 1024);
  void _reserve(int count) {
    if (count < 0 || length + count > SkinPackageZip.maxArchiveBytes) {
      throw const FormatException('Exported skin archive exceeds 16 MiB.');
    }
  }

  @override
  void writeByte(int value) {
    _reserve(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, [int? len]) {
    _reserve(len ?? bytes.length);
    super.writeBytes(bytes, len);
  }

  @override
  void writeInputStream(InputStreamBase stream) {
    _reserve(stream.length);
    super.writeInputStream(stream);
  }
}
