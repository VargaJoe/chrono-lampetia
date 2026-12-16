// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';

/// Immutable blobs plus an atomically committed index. Implementations must
/// preserve the preceding index when a write fails or the process stops.
abstract class SkinPackageStorage {
  bool get supported;
  Future<Map<String, String>> readIndex();

  /// Bounded archive bytes. The caller verifies their digest against [revision]
  /// before reusing a validated package or parsing a fresh one.
  Future<Uint8List> readPackage(String revision);
  Future<void> commit(
    Map<String, String> index, {
    String? revision,
    Uint8List? bytes,
  });
}
