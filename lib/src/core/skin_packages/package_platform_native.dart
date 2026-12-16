// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'skin_package_storage.dart';

SkinPackageStorage createSkinPackageStorage() => FileSkinPackageStorage();

/// A bounded sink stops even a DEFLATE stream whose actual size lies about its
/// central-directory size. Feed compressed data in small chunks, never decode
/// an untrusted archive into an unbounded in-memory archive object.
Uint8List inflatePackageEntry(Uint8List input, int expectedSize) {
  final output = _BoundedSink(expectedSize);
  final decoder = ZLibDecoder(raw: true).startChunkedConversion(output);
  try {
    for (var offset = 0; offset < input.length; offset += 1024) {
      final end = (offset + 1024).clamp(0, input.length);
      decoder.add(Uint8List.sublistView(input, offset, end));
    }
    decoder.close();
  } catch (_) {
    throw const FormatException('Invalid or oversized compressed skin asset.');
  }
  return output.takeBytes();
}

class _BoundedSink implements Sink<List<int>> {
  final int limit;
  final BytesBuilder _bytes = BytesBuilder(copy: false);
  _BoundedSink(this.limit);
  @override
  void add(List<int> data) {
    if (_bytes.length + data.length > limit) {
      throw const FormatException('Expanded skin asset exceeds declared size.');
    }
    _bytes.add(data);
  }

  @override
  void close() {}
  Uint8List takeBytes() => _bytes.takeBytes();
}

/// The directory is app-owned, never an archive-selected destination. Every
/// revision and index is immutable; a flush + rename publishes the new index.
/// Two index generations and their blobs permit recovery after interruption.
class FileSkinPackageStorage implements SkinPackageStorage {
  final String? directoryPath;
  FileSkinPackageStorage({this.directoryPath});
  @override
  bool get supported =>
      Platform.isAndroid || Platform.isWindows || directoryPath != null;

  Future<Directory> _directory() async {
    final directory =
        directoryPath == null
            ? Directory(
              '${(await getApplicationSupportDirectory()).path}/skin_packages_v1',
            )
            : Directory(directoryPath!);
    await directory.create(recursive: true);
    return directory;
  }

  bool _revisionIsSafe(String value) =>
      RegExp(r'^[a-f0-9]{64}$').hasMatch(value);

  Future<List<File>> _indices(Directory directory) async {
    final files =
        await directory
            .list()
            .where(
              (e) =>
                  e is File &&
                  RegExp(
                    r'index-[0-9]+\.json$',
                  ).hasMatch(e.path.split(Platform.pathSeparator).last),
            )
            .cast<File>()
            .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<Map<String, String>> _readIndexFile(File file) async {
    if (await file.length() > 128 * 1024) {
      throw const FormatException('Skin package index is too large.');
    }
    final envelope =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final payload = envelope['payload'] as String;
    if (sha256.convert(utf8.encode(payload)).toString() != envelope['sha256']) {
      throw const FormatException('Skin package index checksum mismatch.');
    }
    final index = Map<String, String>.from(jsonDecode(payload) as Map);
    if (index.length > 128 || index.values.any((v) => !_revisionIsSafe(v))) {
      throw const FormatException('Invalid skin package index.');
    }
    return index;
  }

  @override
  Future<Map<String, String>> readIndex() async {
    if (!supported) return {};
    for (final file in await _indices(await _directory())) {
      try {
        return await _readIndexFile(file);
      } catch (_) {
        /* older good index */
      }
    }
    return {};
  }

  @override
  Future<Uint8List> readPackage(String revision) async {
    if (!_revisionIsSafe(revision)) {
      throw const FormatException('Invalid revision.');
    }
    final file = File('${(await _directory()).path}/$revision.solar-skin');
    if (await file.length() > 16 * 1024 * 1024) {
      throw const FormatException('Stored package exceeds archive size limit.');
    }
    // The service/validator verifies the revision before using these bytes.
    return file.readAsBytes();
  }

  @override
  Future<void> commit(
    Map<String, String> index, {
    String? revision,
    Uint8List? bytes,
  }) async {
    if (!supported) {
      throw UnsupportedError('Imports require Android or Windows.');
    }
    final directory = await _directory();
    if (revision != null && bytes != null) {
      if (!_revisionIsSafe(revision) ||
          sha256.convert(bytes).toString() != revision) {
        throw const FormatException('Invalid package revision.');
      }
      final blob = File('${directory.path}/$revision.solar-skin');
      // Rewriting an existing revision is unnecessary; verify it in case a
      // previous interrupted disk write left damaged bytes at that location.
      var good = false;
      if (await blob.exists()) {
        try {
          good =
              sha256.convert(await readPackage(revision)).toString() ==
              revision;
        } catch (_) {}
      }
      if (!good) {
        final temporary = File('${blob.path}.pending');
        await temporary.writeAsBytes(bytes, flush: true);
        if (await blob.exists()) await blob.delete();
        await temporary.rename(blob.path);
      }
    }
    final payload = jsonEncode(index);
    // Wall clocks can move backwards after a time correction. A published
    // generation must still sort after every existing index, including a
    // damaged one, or recovery/cleanup could select an older index and delete
    // the new generation or the blobs it still references.
    var generation = DateTime.now().microsecondsSinceEpoch;
    for (final file in await _indices(directory)) {
      final previous = int.tryParse(
        RegExp(r'index-([0-9]+)\.json$').firstMatch(file.path)!.group(1)!,
      );
      if (previous != null && previous >= generation) {
        generation = previous + 1;
      }
    }
    final stamp = generation.toString().padLeft(20, '0');
    final target = '${directory.path}/index-$stamp.json';
    final temporary = File('$target.pending');
    await temporary.writeAsString(
      jsonEncode({
        'payload': payload,
        'sha256': sha256.convert(utf8.encode(payload)).toString(),
      }),
      flush: true,
    );
    await temporary.rename(target);
    // Garbage collection follows publication; failure cannot invalidate it.
    try {
      final generations = await _indices(directory);
      final keep = <String>{...index.values};
      for (final old in generations.skip(1).take(1)) {
        try {
          keep.addAll((await _readIndexFile(old)).values);
        } catch (_) {}
      }
      for (final old in generations.skip(2)) {
        await old.delete();
      }
      await for (final entry in directory.list()) {
        if (entry is File && entry.path.endsWith('.solar-skin')) {
          final name = entry.path.split(Platform.pathSeparator).last;
          if (!keep.contains(name.replaceFirst('.solar-skin', ''))) {
            await entry.delete();
          }
        }
      }
    } catch (_) {
      /* harmless orphan cleanup can retry on next mutation */
    }
  }
}
