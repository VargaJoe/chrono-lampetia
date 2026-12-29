// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';

import '../theme/app_skin.dart';
import '../theme/skin_assets.dart';
import 'package_platform.dart';
import 'skin_package_storage.dart';
import 'skin_package_validator.dart';
import 'skin_package_zip.dart';

class SkinPackageException implements Exception {
  final String message;
  const SkinPackageException(this.message);
  @override
  String toString() => message;
}

class SkinPackageExistsException extends SkinPackageException {
  final String id;
  final String name;
  SkinPackageExistsException(this.id, this.name)
    : super(
        'A skin named $name is already installed. Confirm replacement first.',
      );
}

class InstalledSkinPackage {
  final String id, name, version, author, revision;
  final AppSkin skin;
  InstalledSkinPackage._(ValidatedSkinPackage package)
    : id = package.id,
      name = package.name,
      version = package.version,
      author = package.author,
      revision = package.revision,
      skin = AppSkin.fromJson(package.config);
}

/// Native app-owned community packages, independent of the UI and theme loader.
/// App/widget startup validates only the selected package. Settings and imports
/// load the complete catalog. Operations in each isolate are serialized.
class SkinPackageService {
  static final instance = SkinPackageService();
  static const maxArchiveBytes = SkinPackageZip.maxArchiveBytes;
  static const maxInstalledPackages = 24;
  static const maxInstalledArchiveBytes = 128 * 1024 * 1024;
  static const maxActiveAssetBytes = 64 * 1024 * 1024;
  final SkinPackageStorage _storage;
  bool _initialized = false;
  Future<void> _pending = Future.value();
  Map<String, String> _index = {};
  Map<String, ValidatedSkinPackage> _packages = {};
  Map<String, int> _archiveSizes = {};
  Set<String> _unavailable = {};

  SkinPackageService({SkinPackageStorage? storage})
    : _storage = storage ?? createSkinPackageStorage();

  bool get supported => _storage.supported;
  bool get catalogInitialized => _initialized;
  List<InstalledSkinPackage> get installed =>
      List.unmodifiable(_packages.values.map(InstalledSkinPackage._));

  /// Preserve unavailable package references until the user explicitly removes
  /// them: a failed read may be a transient storage error rather than damage.
  List<String> get unavailablePackageIds =>
      List<String>.unmodifiable(_unavailable.toList()..sort());

  Map<String, SkinConfiguration> get configurations => {
    for (final package in _packages.values)
      package.id: package.config.toSkinConfiguration(),
  };

  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _pending.then((_) => action());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> initialize() => _serial(() async {
    if (!_initialized) await _load(reuseValidated: true);
  });

  /// Resolve a saved selection without extracting/decoding unrelated archives.
  /// A selected cold revision still receives the full untrusted-input checks.
  /// This is not catalog initialization: mutations must load all packages before
  /// calculating aggregate limits. Keep cached catalog entries when unchanged,
  /// so a widget refresh cannot shrink an open Settings list.
  Future<void> loadSelected(String? id) => _serial(() async {
    if (id == null || !id.startsWith('community.')) return;
    final index = await _storage.readIndex();
    if (!mapEquals(index, _index)) _initialized = false;
    final loaded = <String, ValidatedSkinPackage>{
      for (final entry in _packages.entries)
        if (index[entry.key] == entry.value.revision) entry.key: entry.value,
    };
    final sizes = <String, int>{
      for (final key in loaded.keys) key: _archiveSizes[key]!,
    };
    final unavailable = <String>{
      for (final key in _unavailable)
        if (index.containsKey(key) && index[key] == _index[key]) key,
    };
    final revision = index[id];
    if (revision != null && !loaded.containsKey(id)) {
      try {
        if (index.length > maxInstalledPackages) {
          throw const FormatException('Stored package count exceeds limits.');
        }
        final bytes = await _storage.readPackage(revision);
        final package = await SkinPackageValidator.validate(
          bytes,
          expectedRevision: revision,
        );
        if (package.id != id) {
          throw const FormatException('Stored package identity mismatch.');
        }
        loaded[id] = package;
        unavailable.remove(id);
        sizes[id] = bytes.length;
        final assetBytes = loaded.values.fold<int>(
          0,
          (sum, p) =>
              sum + p.assets.values.fold<int>(0, (a, b) => a + b.length),
        );
        final archiveBytes = sizes.values.fold<int>(0, (a, b) => a + b);
        if (assetBytes > maxActiveAssetBytes ||
            archiveBytes > maxInstalledArchiveBytes) {
          // A changed selection may coexist with old cached catalog entries.
          // Release those entries rather than exceeding the memory budget.
          loaded.removeWhere((key, _) => key != id);
          sizes.removeWhere((key, _) => key != id);
          _initialized = false;
        }
      } catch (error) {
        unavailable.add(id);
        debugPrint('Ignoring damaged selected community skin $id: $error');
      }
    }
    _index = index;
    _archiveSizes = sizes;
    _unavailable = unavailable;
    _activate(loaded);
  });

  /// Re-read the index, reusing already verified immutable revisions in memory.
  /// New revisions still receive the full archive/asset validation.
  Future<void> refresh() => _serial(() => _load(reuseValidated: true));

  /// Explicit integrity/recovery check, including on-disk bytes of cached skins.
  Future<void> reload() => _serial(() => _load());

  Future<void> _load({bool reuseValidated = false}) async {
    final index = await _storage.readIndex();
    final loaded = <String, ValidatedSkinPackage>{};
    final sizes = <String, int>{};
    var archiveBytes = 0;
    var assetBytes = 0;
    for (final entry in index.entries) {
      try {
        final cached = _packages[entry.key];
        final reuse = reuseValidated && cached?.revision == entry.value;
        final bytes = reuse ? null : await _storage.readPackage(entry.value);
        final size = bytes?.length ?? _archiveSizes[entry.key]!;
        if (loaded.length >= maxInstalledPackages ||
            archiveBytes + size > maxInstalledArchiveBytes) {
          throw const FormatException(
            'Stored packages exceed limits or checksum failed.',
          );
        }
        // A fresh validation computes SHA-256 itself. For an already validated
        // revision, explicit reload still verifies its disk bytes once.
        if (!reuse &&
            cached?.revision == entry.value &&
            sha256.convert(bytes!).toString() != entry.value) {
          throw const FormatException('Stored package checksum mismatch.');
        }
        final package =
            cached?.revision == entry.value
                ? cached!
                : await SkinPackageValidator.validate(
                  bytes!,
                  expectedRevision: entry.value,
                );
        if (package.id != entry.key || package.revision != entry.value) {
          throw const FormatException('Stored package identity mismatch.');
        }
        final packageAssets = package.assets.values.fold<int>(
          0,
          (sum, b) => sum + b.length,
        );
        if (assetBytes + packageAssets > maxActiveAssetBytes) {
          throw const FormatException('Combined skin assets exceed 64 MiB.');
        }
        loaded[entry.key] = package;
        sizes[entry.key] = size;
        archiveBytes += size;
        assetBytes += packageAssets;
      } catch (error) {
        debugPrint('Ignoring damaged community skin ${entry.key}: $error');
      }
    }
    _index = index;
    _archiveSizes = sizes;
    _unavailable = index.keys.where((id) => !loaded.containsKey(id)).toSet();
    _activate(loaded);
    _initialized = true;
  }

  void _activate(Map<String, ValidatedSkinPackage> packages) {
    _packages = packages;
    SkinAssets.replaceImported({
      for (final package in packages.values) ...package.assets,
    });
  }

  Future<InstalledSkinPackage> importBytes(
    Uint8List bytes, {
    bool replace = false,
  }) => _serial(() async {
    if (!supported) {
      throw const SkinPackageException(
        'Community skin imports require Android or Windows.',
      );
    }
    if (!_initialized) await _load(reuseValidated: true);
    late ValidatedSkinPackage package;
    try {
      package = await SkinPackageValidator.validate(bytes);
    } catch (error) {
      throw SkinPackageException(
        error is FormatException
            ? error.message
            : 'The skin package contains invalid or unreadable assets.',
      );
    }
    if (_index.containsKey(package.id) && !replace) {
      throw SkinPackageExistsException(
        package.id,
        _packages[package.id]?.name ?? package.name,
      );
    }
    if (!_index.containsKey(package.id) &&
        _index.length >= maxInstalledPackages) {
      throw const SkinPackageException(
        'At most $maxInstalledPackages community skins can be installed.',
      );
    }
    final archivesSize = _archiveSizes.entries
        .where((e) => e.key != package.id)
        .fold<int>(bytes.length, (sum, e) => sum + e.value);
    final nextPackages = {..._packages, package.id: package};
    final assetsSize = nextPackages.values.fold<int>(
      0,
      (sum, p) =>
          sum + p.assets.values.fold<int>(0, (sum, b) => sum + b.length),
    );
    if (archivesSize > maxInstalledArchiveBytes ||
        assetsSize > maxActiveAssetBytes) {
      throw const SkinPackageException(
        'Installed skins exceed the 128 MiB archive or 64 MiB active asset limit.',
      );
    }
    final nextIndex = {..._index, package.id: package.revision};
    try {
      await _storage.commit(
        nextIndex,
        revision: package.revision,
        bytes: bytes,
      );
    } catch (_) {
      throw const SkinPackageException(
        'The package could not be saved. The previous skin is preserved.',
      );
    }
    // Publish only after successful durable commit. Never changes selection.
    _index = nextIndex;
    _archiveSizes[package.id] = bytes.length;
    _unavailable.remove(package.id);
    _activate(nextPackages);
    return InstalledSkinPackage._(package);
  });

  Future<void> remove(String id) => _serial(() async {
    if (!_initialized) await _load(reuseValidated: true);
    if (!_index.containsKey(id)) return;
    final nextIndex = {..._index}..remove(id);
    try {
      await _storage.commit(nextIndex);
    } catch (_) {
      throw const SkinPackageException(
        'The skin could not be removed. Please try again.',
      );
    }
    _index = nextIndex;
    _archiveSizes.remove(id);
    _unavailable.remove(id);
    _activate({..._packages}..remove(id));
  });
}
