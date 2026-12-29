// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/clock/domain/clock_face_style.dart';
import '../theme/json_skin_config.dart';
import 'skin_package_image.dart';
import 'skin_package_zip.dart';

class ValidatedSkinPackage {
  final String id, name, author, version, revision;
  final JsonSkinConfig config;
  final Map<String, Uint8List> assets;
  ValidatedSkinPackage(
    this.id,
    this.name,
    this.author,
    this.version,
    this.revision,
    this.config,
    this.assets,
  );
}

/// Strict validation wraps the deliberately forgiving bundled-skin parser.
class SkinPackageValidator {
  static const _maxCachedFonts = 256;
  static const _maxWebFontBytes = 64 * 1024 * 1024;
  static final _fontLoads = <String, Future<void>>{};
  static final _loadingFonts = <String>{};
  static var _webFontBytes = 0;

  /// Flutter cannot unload registered font families. Content-scoped names keep
  /// repeated preview validation and metadata edits from registering duplicates.
  /// Browser sessions also have a hard registration budget; native acceptance
  /// is unchanged, with only its Dart future cache bounded to 256 entries.
  static Future<void> _loadFont(String family, Uint8List bytes) {
    final existing = _fontLoads[family];
    if (existing != null) return existing;
    if (kIsWeb) {
      if (_fontLoads.length >= _maxCachedFonts ||
          _webFontBytes + bytes.length > _maxWebFontBytes) {
        _fail(
          'Custom fonts reached the browser session limit. Remove the newly added font, save your package, then reload the creator before loading more fonts.',
        );
      }
      _webFontBytes += bytes.length;
    } else if (_fontLoads.length >= _maxCachedFonts) {
      final completed = _fontLoads.keys.where(
        (key) => !_loadingFonts.contains(key),
      );
      if (completed.isEmpty) {
        _fail('Too many custom fonts are loading concurrently.');
      }
      _fontLoads.remove(completed.first);
    }
    _loadingFonts.add(family);
    // Queue the load after storing its future so concurrent validations share
    // one registration, including while the platform loader is still pending.
    final future = Future<void>(() async {
      try {
        final loader = FontLoader(family);
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
        await loader.load();
      } catch (_) {
        _fontLoads.remove(family);
        if (kIsWeb) _webFontBytes -= bytes.length;
        rethrow;
      } finally {
        _loadingFonts.remove(family);
      }
    });
    _fontLoads[family] = future;
    return future;
  }

  static const _colorFields = {
    'primary',
    'secondary',
    'background',
    'surface',
    'onPrimary',
    'onSecondary',
    'onBackground',
    'onSurface',
    'accent',
    'error',
  };
  static const _clockColors = {
    'analogClockFace',
    'analogClockBorder',
    'analogHourHand',
    'analogMinuteHand',
    'analogSecondHand',
    'analogClockNumbers',
    'analogClockTicks',
    'digitalBackground',
    'digitalForeground',
    'digitalBorder',
    'solarTimeBackground',
    'solarTimeForeground',
    'solarTimeAccent',
  };
  static const _componentImages = {
    'bezelImage',
    'overlayImage',
    'hourHandImage',
    'minuteHandImage',
    'secondHandImage',
    'centerHubImage',
    'tickImage',
    'faceMask',
  };
  static const _builtinFonts = {
    'Roboto',
    'Arial',
    'Georgia',
    'sans-serif',
    'serif',
    'monospace',
    'Figtree',
    'Fraunces',
    'IBMPlexMono',
    'ChronoNeon',
  };

  static Never _fail(String message) => throw FormatException(message);
  static Map<String, dynamic> _map(dynamic value, String name) {
    if (value is! Map<String, dynamic>) _fail('$name must be an object.');
    return value;
  }

  static String _text(dynamic value, String name, {int max = 200}) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.length > max ||
        value.codeUnits.any((c) => c < 32 && c != 10 && c != 13)) {
      _fail('$name must be nonempty text (at most $max characters).');
    }
    return value;
  }

  static void _keys(
    Map<String, dynamic> map,
    Set<String> allowed,
    String name,
  ) {
    if (map.keys.any((k) => !allowed.contains(k))) {
      _fail('$name contains an unsupported field.');
    }
  }

  static void _color(dynamic value, String name) {
    if (value is! String ||
        !RegExp(r'^#[a-fA-F0-9]{6}([a-fA-F0-9]{2})?$').hasMatch(value)) {
      _fail('$name must be #RRGGBB or #AARRGGBB.');
    }
  }

  static void _number(dynamic value, String name, double min, double max) {
    if (value is! num || !value.isFinite || value < min || value > max) {
      _fail('$name must be a finite number between $min and $max.');
    }
  }

  static Map<String, dynamic> _json(Uint8List? bytes, String name) {
    if (bytes == null || bytes.isEmpty || bytes.length > 256 * 1024) {
      _fail('$name is missing or too large.');
    }
    return _map(jsonDecode(utf8.decode(bytes)), name);
  }

  static Future<ValidatedSkinPackage> validate(
    Uint8List bytes, {
    String? expectedRevision,
    // Preview identities can change on each keystroke. Reuse content-scoped
    // fonts there; native imports/exports keep their actual package namespace.
    String? previewFontNamespace,
  }) async {
    if (bytes.length > SkinPackageZip.maxArchiveBytes) {
      _fail('Skin archive exceeds 16 MiB.');
    }
    final revision = sha256.convert(bytes).toString();
    if (expectedRevision != null && revision != expectedRevision) {
      _fail('Stored package checksum mismatch.');
    }
    final files = SkinPackageZip.extract(bytes);
    final manifest = _json(files['manifest.json'], 'manifest.json');
    final skin = _json(files['skin.json'], 'skin.json');
    _keys(manifest, {
      'formatVersion',
      'id',
      'name',
      'version',
      'author',
      'fonts',
    }, 'manifest.json');
    if (manifest['formatVersion'] != 1 || manifest['formatVersion'] is! int) {
      _fail('Only .solar-skin formatVersion 1 is supported.');
    }
    final id = _text(manifest['id'], 'manifest.id', max: 100);
    if (!RegExp(r'^community\.[a-z0-9][a-z0-9._-]*$').hasMatch(id) ||
        id.contains('..') ||
        id.endsWith('.')) {
      _fail('Package id must use the community namespace.');
    }
    final name = _text(manifest['name'], 'manifest.name');
    final author = _text(manifest['author'], 'manifest.author');
    final version = _text(manifest['version'], 'manifest.version', max: 60);
    if (!RegExp(
      r'^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?(\+[a-zA-Z0-9.-]+)?$',
    ).hasMatch(version)) {
      _fail('Package version must be a semantic version, such as 1.0.0.');
    }
    for (final field in ['id', 'name', 'author', 'version']) {
      if (skin[field] != manifest[field]) {
        _fail('manifest.json and skin.json must have matching $field.');
      }
    }
    for (final document in ['README.txt', 'LICENSE.txt']) {
      final content = files[document];
      if (content == null ||
          content.length > 128 * 1024 ||
          utf8.decode(content).trim().isEmpty) {
        _fail('$document is required and must be nonempty UTF-8 text.');
      }
    }
    _keys(skin, {
      'id',
      'name',
      'description',
      'author',
      'version',
      'enabled',
      'defaultClockFace',
      'availableClockFaces',
      'lightColors',
      'darkColors',
      'typography',
      'clockTheme',
      'backgroundImage',
      'clockFaceImage',
      'atmosphere',
      'effects',
      'components',
    }, 'skin.json');
    _text(skin['description'], 'skin.description', max: 2000);
    if (skin['enabled'] != true) {
      _fail('Imported skin must have enabled: true.');
    }
    final faces = skin['availableClockFaces'];
    final canonical = ClockFaceStyle.values.map((e) => e.name).toSet();
    if (faces is! List ||
        faces.isEmpty ||
        faces.length > canonical.length ||
        faces.any((f) => f is! String || !canonical.contains(f)) ||
        faces.toSet().length != faces.length ||
        !faces.contains(skin['defaultClockFace'])) {
      _fail(
        'Clock faces must use unique canonical IDs and include defaultClockFace.',
      );
    }
    for (final mode in ['lightColors', 'darkColors']) {
      final palette = _map(skin[mode], mode);
      _keys(palette, _colorFields, mode);
      for (final color in _colorFields) {
        _color(palette[color], '$mode.$color');
      }
    }
    final clock = _map(skin['clockTheme'], 'clockTheme');
    _keys(clock, {'light', 'dark'}, 'clockTheme');
    for (final mode in ['light', 'dark']) {
      final palette = _map(clock[mode], 'clockTheme.$mode');
      _keys(palette, {
        ..._clockColors,
        'analogClockBorderWidth',
      }, 'clockTheme.$mode');
      for (final color in _clockColors) {
        _color(palette[color], 'clockTheme.$mode.$color');
      }
      _number(
        palette['analogClockBorderWidth'],
        'analogClockBorderWidth',
        0,
        30,
      );
    }
    final typography = _map(skin['typography'], 'typography');
    _keys(typography, {
      'fontFamily',
      'displayFontFamily',
      'headingWeight',
      'bodyWeight',
    }, 'typography');
    for (final weight in ['headingWeight', 'bodyWeight']) {
      final value = typography[weight];
      if (value is! int || value < 100 || value > 900 || value % 100 != 0) {
        _fail('$weight must be a multiple of 100 between 100 and 900.');
      }
    }
    final fonts =
        manifest['fonts'] == null
            ? <String, dynamic>{}
            : _map(manifest['fonts'], 'fonts');
    if (fonts.length > 8) _fail('At most eight custom fonts are supported.');
    final fontNames = <String, String>{};
    final fontFiles = <String>{};
    for (final font in fonts.entries) {
      _text(font.key, 'font family', max: 80);
      final path = _text(font.value, 'font path');
      if (!SkinPackageZip.safePath(path) ||
          !RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(path) ||
          !files.containsKey(path)) {
        _fail('Custom font must reference a packaged TTF or OTF asset.');
      }
      final digest = sha256.convert(files[path]!).toString();
      fontNames[font.key] =
          'solar-skin:${previewFontNamespace ?? id}:font-$digest:${font.key}';
      fontFiles.add(path);
    }
    for (final field in ['fontFamily', 'displayFontFamily']) {
      final family = typography[field];
      if (field == 'displayFontFamily' && family == null) continue;
      _text(family, 'typography.$field', max: 80);
      if (!fonts.containsKey(family) && !_builtinFonts.contains(family)) {
        _fail(
          'Font $family is neither bundled nor declared in manifest fonts.',
        );
      }
      if (fontNames.containsKey(family)) typography[field] = fontNames[family];
    }
    final assets = <String, Uint8List>{};
    String imageReference(dynamic value, String field) {
      final path = _text(value, field);
      if (!SkinPackageZip.safePath(path) ||
          !path.startsWith('assets/') ||
          !RegExp(
            r'\.(png|jpg|jpeg|webp)$',
            caseSensitive: false,
          ).hasMatch(path) ||
          !files.containsKey(path)) {
        _fail('$field must reference a packaged PNG, JPEG, or WebP image.');
      }
      final key = 'solar-skin:$id:$revision/$path';
      assets[key] = files[path]!;
      return key;
    }

    for (final field in ['backgroundImage', 'clockFaceImage']) {
      if (skin[field] != null) skin[field] = imageReference(skin[field], field);
    }
    if (skin['atmosphere'] != null) {
      final atmosphere = _map(skin['atmosphere'], 'atmosphere');
      _keys(atmosphere, {'dawn', 'day', 'noon', 'dusk', 'night'}, 'atmosphere');
      for (final key in atmosphere.keys.toList()) {
        atmosphere[key] = imageReference(atmosphere[key], 'atmosphere.$key');
      }
    }
    if (skin['components'] != null) {
      final components = _map(skin['components'], 'components');
      _keys(components, {
        ..._componentImages,
        'markingsRadius',
        'handRotationOffsetDegrees',
        'hourHandRotationOffsetDegrees',
        'minuteHandRotationOffsetDegrees',
        'secondHandRotationOffsetDegrees',
      }, 'components');
      for (final field in _componentImages) {
        if (components[field] == null ||
            (field == 'faceMask' && components[field] == 'transparent')) {
          continue;
        }
        components[field] = imageReference(
          components[field],
          'components.$field',
        );
      }
      if (components['markingsRadius'] != null) {
        _number(components['markingsRadius'], 'markingsRadius', .1, 1);
      }
      for (final field in components.keys.where((k) => k.endsWith('Degrees'))) {
        _number(components[field], field, -360, 360);
      }
    }
    if (skin['effects'] != null) {
      final effects = _map(skin['effects'], 'effects');
      _effects(effects);
      if (effects['fixedScene'] != null) {
        final atmosphere = _map(skin['atmosphere'], 'atmosphere');
        if (!atmosphere.keys.toSet().containsAll({'dawn', 'dusk', 'night'}) ||
            !(atmosphere.containsKey('noon') ||
                atmosphere.containsKey('day'))) {
          _fail('fixedScene requires dawn, noon (or day), dusk and night.');
        }
        if (atmosphere.values.toSet().length != 1) {
          _fail(
            'fixedScene atmosphere must reference one unique master image.',
          );
        }
      }
    }
    // Validate unreferenced assets too; hidden corrupt/executable payloads are
    // never saved just because the skin does not use them yet.
    var totalPixels = 0;
    for (final entry in files.entries.where(
      (e) => e.key.startsWith('assets/'),
    )) {
      if (RegExp(r'\.(ttf|otf)$', caseSensitive: false).hasMatch(entry.key)) {
        if (!fontFiles.contains(entry.key)) {
          _fail('Every font asset must be declared in manifest fonts.');
        }
        _validateFont(entry.value);
      } else {
        totalPixels += await _validateImage(entry.value, entry.key);
        if (totalPixels > 32 * 1024 * 1024) {
          _fail('Combined images exceed 32 million pixels.');
        }
      }
    }
    for (final entry in fonts.entries) {
      await _loadFont(fontNames[entry.key]!, files[entry.value]!);
    }
    final config = JsonSkinConfig.fromJson(skin);
    config.toSkinConfiguration(); // exercise all parsing before persistence
    return ValidatedSkinPackage(
      id,
      name,
      author,
      version,
      revision,
      config,
      assets,
    );
  }

  static void _effects(Map<String, dynamic> effects) {
    const bools = {
      'clockFaceTransparent',
      'bezelReplacesBorder',
      'outlinedReadouts',
      'offsetBadge',
      'neonDisplay',
      'solidBackground',
    };
    const colors = {'glassTintLight', 'glassTintDark'};
    _keys(effects, {
      ...bools,
      ...colors,
      'glassBlurSigma',
      'glassRadius',
      'handStyle',
      'numeralStyle',
      'minimalStyle',
      'glowMaxOpacity',
      'widgetTransparent',
      'fixedScene',
    }, 'effects');
    for (final field in bools) {
      if (effects[field] != null && effects[field] is! bool) {
        _fail('$field must be boolean.');
      }
    }
    for (final field in colors) {
      if (effects[field] != null) _color(effects[field], field);
    }
    if (effects['glassBlurSigma'] != null) {
      _number(effects['glassBlurSigma'], 'glassBlurSigma', 0, 40);
    }
    if (effects['glassRadius'] != null) {
      _number(effects['glassRadius'], 'glassRadius', 0, 100);
    }
    if (effects['glowMaxOpacity'] != null) {
      _number(effects['glowMaxOpacity'], 'glowMaxOpacity', 0, 1);
    }
    if (effects['handStyle'] != null &&
        !{
          'standard',
          'instrument',
          'image',
          'sculpted',
          'botanical',
          'architectural',
          'cybernetic',
          'lancet',
          'eyelet',
        }.contains(effects['handStyle'])) {
      _fail('Unsupported handStyle.');
    }
    if (effects['numeralStyle'] != null &&
        !{'arabic', 'roman'}.contains(effects['numeralStyle'])) {
      _fail('Unsupported numeralStyle.');
    }
    if (effects.containsKey('minimalStyle') &&
        !const {'line', 'sunArc', 'disc'}.contains(effects['minimalStyle'])) {
      _fail('Unsupported minimalStyle.');
    }
    if (effects['fixedScene'] != null) {
      _fixedScene(_map(effects['fixedScene'], 'fixedScene'));
    }
    if (effects['widgetTransparent'] != null) {
      final wt = _map(effects['widgetTransparent'], 'widgetTransparent');
      const fills = {
        'digitalFill',
        'captionFill',
        'glowColor',
        'hourHandFill',
        'minuteHandFill',
        'secondHandFill',
        'ringFill',
        'tickFill',
      };
      _keys(wt, {
        ...fills,
        'dualSilhouette',
        'handOutline',
        'glowOpacity',
        'glowBlurDp',
      }, 'widgetTransparent');
      for (final field in fills) {
        if (wt[field] != null) _color(wt[field], field);
      }
      for (final field in ['dualSilhouette', 'handOutline']) {
        if (wt[field] != null && wt[field] is! bool) {
          _fail('$field must be boolean.');
        }
      }
      if (wt['glowOpacity'] != null) {
        _number(wt['glowOpacity'], 'glowOpacity', 0, 1);
      }
      if (wt['glowBlurDp'] != null) {
        _number(wt['glowBlurDp'], 'glowBlurDp', 0, 40);
      }
    }
  }

  static void _fixedScene(Map<String, dynamic> scene) {
    _keys(scene, {'profile', 'lights'}, 'fixedScene');
    if (!{'woodland', 'city'}.contains(scene['profile'])) {
      _fail('fixedScene.profile must be woodland or city.');
    }
    if (!scene.containsKey('lights')) return;
    final lights = scene['lights'];
    if (lights is! List || lights.length > 256) {
      _fail('fixedScene.lights must be a list of at most 256 lights.');
    }
    for (var index = 0; index < lights.length; index++) {
      final name = 'fixedScene.lights[$index]';
      final light = _map(lights[index], name);
      _keys(light, {'x', 'y', 'width', 'height', 'color'}, name);
      for (final axis in ['x', 'y']) {
        _number(light[axis], '$name.$axis', 0, 1);
      }
      for (final size in ['width', 'height']) {
        _number(light[size], '$name.$size', 0, .2);
        if (light[size] == 0) _fail('$name.$size must be greater than zero.');
      }
      if (light['x'] + light['width'] > 1 || light['y'] + light['height'] > 1) {
        _fail('$name must fit within the source image.');
      }
      if (light['color'] is! String ||
          !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(light['color'])) {
        _fail('$name.color must be #RRGGBB.');
      }
    }
  }

  static Future<int> _validateImage(Uint8List bytes, String path) =>
      SkinPackageImage.validate(bytes, path);

  static void _validateFont(Uint8List bytes) {
    if (bytes.length < 12) _fail('Font data is corrupt.');
    final data = ByteData.sublistView(bytes);
    final magic = data.getUint32(0);
    final count = data.getUint16(4);
    if ((magic != 0x00010000 && magic != 0x4f54544f) ||
        count == 0 ||
        count > 128 ||
        12 + 16 * count > bytes.length) {
      _fail('Font must be a valid TTF or OTF.');
    }
    final tags = <String>{};
    final tables = <String, (int, int)>{};
    for (var i = 0; i < count; i++) {
      final at = 12 + i * 16;
      final tag = String.fromCharCodes(bytes.sublist(at, at + 4));
      final offset = data.getUint32(at + 8);
      final length = data.getUint32(at + 12);
      if (!tags.add(tag) ||
          offset + length > bytes.length ||
          offset < 12 + 16 * count) {
        _fail('Font table is corrupt.');
      }
      tables[tag] = (offset, length);
    }
    if (!tags.containsAll({'cmap', 'head', 'maxp', 'name'})) {
      _fail('Font is missing required tables.');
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
      _fail('Font metadata tables are corrupt.');
    }
  }
}
