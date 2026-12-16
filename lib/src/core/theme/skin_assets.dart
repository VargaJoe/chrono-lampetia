// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Resolves bundled assets and validated, revision-scoped community assets.
class SkinAssets {
  static final Map<String, Uint8List> _imported = {};

  static bool isMissingImported(String key) =>
      key.startsWith('solar-skin:') && !_imported.containsKey(key);

  static void replaceImported(Map<String, Uint8List> assets) {
    _imported
      ..clear()
      ..addAll(assets);
  }

  static ImageProvider imageProvider(String key) {
    final bytes = _imported[key];
    if (bytes != null) return MemoryImage(bytes);
    // A stale revision resolves as a normal asynchronous missing-asset error,
    // allowing Image.errorBuilder to handle an in-flight replacement/removal.
    return AssetImage(key);
  }

  static Future<ByteData> load(String key) async {
    final bytes = _imported[key];
    if (bytes != null) return ByteData.sublistView(bytes);
    if (key.startsWith('solar-skin:')) {
      throw StateError('Community skin asset is unavailable: $key');
    }
    return rootBundle.load(key);
  }
}
