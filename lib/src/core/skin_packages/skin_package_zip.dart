// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;

import 'package_platform.dart';

/// Tight ZIP subset: one disk, ordinary 32-bit entries, STORE/DEFLATE, UTF-8
/// names. Preflight every entry before decompressing even the first file.
class SkinPackageZip {
  static const maxArchiveBytes = 16 * 1024 * 1024;
  static const maxExpandedBytes = 48 * 1024 * 1024;
  static const maxFileBytes = 16 * 1024 * 1024;
  static const maxFiles = 128;

  static bool safePath(String name, {bool directory = false}) {
    if (name.isEmpty ||
        name.length > 240 ||
        name.contains('\\') ||
        name.startsWith('/') ||
        name.contains(':') ||
        name.codeUnits.any((v) => v < 32 || v > 126)) {
      return false;
    }
    final parts = (directory ? name.substring(0, name.length - 1) : name).split(
      '/',
    );
    if (parts.any(
      (p) =>
          p.isEmpty ||
          p == '.' ||
          p == '..' ||
          p.endsWith('.') ||
          p.endsWith(' ') ||
          RegExp(
            r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)',
            caseSensitive: false,
          ).hasMatch(p),
    )) {
      return false;
    }
    if (directory) return name == 'assets/' || name.startsWith('assets/');
    if (const {
      'manifest.json',
      'skin.json',
      'README.txt',
      'LICENSE.txt',
    }.contains(name)) {
      return true;
    }
    return name.startsWith('assets/') &&
        RegExp(
          r'\.(png|jpg|jpeg|webp|ttf|otf)$',
          caseSensitive: false,
        ).hasMatch(name);
  }

  static Map<String, Uint8List> extract(Uint8List bytes) {
    if (bytes.length < 22 || bytes.length > maxArchiveBytes) {
      throw const FormatException('Skin archive must be at most 16 MiB.');
    }
    final data = ByteData.sublistView(bytes);
    int u16(int at) => data.getUint16(at, Endian.little);
    int u32(int at) => data.getUint32(at, Endian.little);
    var end = -1;
    final minimum = (bytes.length - 65557).clamp(0, bytes.length);
    for (var i = bytes.length - 22; i >= minimum; i--) {
      if (u32(i) == 0x06054b50 && i + 22 + u16(i + 20) == bytes.length) {
        end = i;
        break;
      }
    }
    if (end < 0) throw const FormatException('ZIP directory is missing.');
    final count = u16(end + 10);
    final centralSize = u32(end + 12);
    final centralStart = u32(end + 16);
    if (u16(end + 4) != 0 ||
        u16(end + 6) != 0 ||
        u16(end + 8) != count ||
        count == 0 ||
        count > maxFiles ||
        centralStart + centralSize != end) {
      throw const FormatException('Unsupported or oversized ZIP directory.');
    }
    final entries = <_Entry>[];
    final names = <String>{};
    var cursor = centralStart;
    var expanded = 0;
    for (var i = 0; i < count; i++) {
      if (cursor + 46 > end || u32(cursor) != 0x02014b50) {
        throw const FormatException('Invalid ZIP directory entry.');
      }
      final flags = u16(cursor + 8);
      final method = u16(cursor + 10);
      final crc = u32(cursor + 16);
      final compressed = u32(cursor + 20);
      final size = u32(cursor + 24);
      final nameLength = u16(cursor + 28);
      final extraLength = u16(cursor + 30);
      final commentLength = u16(cursor + 32);
      final mode = u32(cursor + 38) >> 16;
      final offset = u32(cursor + 42);
      final next = cursor + 46 + nameLength + extraLength + commentLength;
      if (next > end ||
          nameLength == 0 ||
          u16(cursor + 34) != 0 ||
          (flags & ~0x080e) != 0 ||
          (flags & 1) != 0 ||
          (method != 0 && method != 8) ||
          size > maxFileBytes ||
          compressed > maxArchiveBytes ||
          (mode & 0xf000) == 0xa000 ||
          ((mode & 0xf000) != 0 &&
              (mode & 0xf000) != 0x8000 &&
              (mode & 0xf000) != 0x4000) ||
          ((mode & 0xf000) != 0x4000 && (mode & 0x49) != 0)) {
        throw const FormatException(
          'Unsafe, encrypted, or unsupported ZIP entry.',
        );
      }
      final name = utf8.decode(
        Uint8List.sublistView(bytes, cursor + 46, cursor + 46 + nameLength),
      );
      final directory = name.endsWith('/');
      if (!safePath(name, directory: directory) ||
          !names.add(name.toLowerCase()) ||
          (directory && size != 0)) {
        throw const FormatException('Unsafe or duplicate skin package path.');
      }
      // ZIP64, NTFS, Unicode-name, and other alternate metadata are outside v1.
      // Only timestamp and Unix uid/gid extras are safe and unnecessary to use.
      var extra = cursor + 46 + nameLength;
      while (extra < cursor + 46 + nameLength + extraLength) {
        if (extra + 4 > next) {
          throw const FormatException('Invalid ZIP extra field.');
        }
        final tag = u16(extra);
        final length = u16(extra + 2);
        if (!const {0x5455, 0x7875}.contains(tag) ||
            extra + 4 + length > cursor + 46 + nameLength + extraLength) {
          throw const FormatException('Unsupported ZIP metadata.');
        }
        extra += 4 + length;
      }
      expanded += size;
      if (expanded > maxExpandedBytes) {
        throw const FormatException('Expanded package exceeds 48 MiB.');
      }
      if (offset + 30 > centralStart ||
          u32(offset) != 0x04034b50 ||
          u16(offset + 6) != flags ||
          u16(offset + 8) != method) {
        throw const FormatException('Invalid ZIP local header.');
      }
      final localNameLength = u16(offset + 26);
      final start = offset + 30 + localNameLength + u16(offset + 28);
      if (start + compressed > centralStart ||
          start > centralStart ||
          localNameLength != nameLength ||
          utf8.decode(
                Uint8List.sublistView(
                  bytes,
                  offset + 30,
                  offset + 30 + localNameLength,
                ),
              ) !=
              name ||
          ((flags & 8) == 0 &&
              (u32(offset + 14) != crc ||
                  u32(offset + 18) != compressed ||
                  u32(offset + 22) != size))) {
        throw const FormatException('ZIP headers disagree.');
      }
      if (entries.any((e) => offset < e.end && start + compressed > e.offset)) {
        throw const FormatException('ZIP entries overlap.');
      }
      entries.add(
        _Entry(
          name,
          offset,
          start,
          start + compressed,
          size,
          method,
          crc,
          directory,
        ),
      );
      cursor = next;
    }
    if (cursor != end) {
      throw const FormatException('Unexpected ZIP directory data.');
    }
    final result = <String, Uint8List>{};
    for (final entry in entries) {
      final input = Uint8List.sublistView(bytes, entry.start, entry.end);
      final content =
          entry.method == 0
              ? Uint8List.fromList(input)
              : inflatePackageEntry(input, entry.size);
      if (content.length != entry.size || getCrc32(content) != entry.crc) {
        throw const FormatException(
          'Skin package content checksum or size mismatch.',
        );
      }
      if (!entry.directory) result[entry.name] = content;
    }
    return result;
  }
}

class _Entry {
  final String name;
  final int offset, start, end, size, method, crc;
  final bool directory;
  _Entry(
    this.name,
    this.offset,
    this.start,
    this.end,
    this.size,
    this.method,
    this.crc,
    this.directory,
  );
}
