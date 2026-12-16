// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:typed_data';

import 'skin_package_storage.dart';

SkinPackageStorage createSkinPackageStorage() => _UnsupportedStorage();

/// Browser authoring may read packages, while persistent app import remains
/// unsupported. Bound every DEFLATE write, including dishonest ZIP sizes.
Uint8List inflatePackageEntry(Uint8List input, int expectedSize) {
  if (expectedSize < 0 ||
      expectedSize > 16 * 1024 * 1024 ||
      input.length > 16 * 1024 * 1024) {
    throw const FormatException('Compressed skin asset exceeds size limits.');
  }
  try {
    return _RawDeflate(input, expectedSize).decode();
  } catch (_) {
    throw const FormatException('Invalid or oversized compressed skin asset.');
  }
}

/// RFC 1951 reader with fixed-size output, bounded Huffman tables, and explicit
/// stream completion. Generic archive decoders can grow output or silently stop
/// on malformed streams; neither behavior is appropriate for browser uploads.
class _RawDeflate {
  final Uint8List input, output;
  int _at = 0, _buffer = 0, _bits = 0, _written = 0;
  int _tableWork = 0, _dynamicBlocks = 0;
  _RawDeflate(this.input, int size) : output = Uint8List(size);

  static Never _invalid() =>
      throw const FormatException('Invalid DEFLATE stream.');

  void _fill(int count) {
    while (_bits < count && _at < input.length) {
      _buffer |= input[_at++] << _bits;
      _bits += 8;
    }
  }

  int _read(int count) {
    _fill(count);
    if (_bits < count) _invalid();
    final value = _buffer & ((1 << count) - 1);
    _buffer >>= count;
    _bits -= count;
    return value;
  }

  int _symbol(_Huffman tree) {
    _fill(tree.bits);
    final entry = tree.table[_buffer & (tree.table.length - 1)];
    final count = entry >> 16;
    if (count == 0 || count > _bits) _invalid();
    _buffer >>= count;
    _bits -= count;
    return entry & 0xffff;
  }

  void _reserve(int count) {
    if (count < 0 || _written + count > output.length) _invalid();
  }

  Uint8List decode() {
    var finalBlock = false;
    var blocks = 0;
    while (!finalBlock) {
      if (++blocks > 65536) _invalid();
      finalBlock = _read(1) != 0;
      switch (_read(2)) {
        case 0:
          _read(_bits % 8); // stored blocks start at the next byte boundary
          final length = _read(16);
          if ((_read(16) ^ 0xffff) != length) _invalid();
          _reserve(length);
          for (var i = 0; i < length; i++) {
            output[_written++] = _read(8);
          }
        case 1:
          _compressed(_fixedLiteral, _fixedDistance);
        case 2:
          final (literal, distance) = _dynamicTrees();
          _compressed(literal, distance);
        default:
          _invalid();
      }
    }
    if (_written != output.length ||
        (_at * 8 - _bits + 7) ~/ 8 != input.length) {
      _invalid();
    }
    return output;
  }

  (_Huffman, _Huffman) _dynamicTrees() {
    if (++_dynamicBlocks > 1024) _invalid();
    final literalCount = _read(5) + 257;
    final distanceCount = _read(5) + 1;
    final codeCount = _read(4) + 4;
    if (literalCount > 286) _invalid();
    const order = [
      16,
      17,
      18,
      0,
      8,
      7,
      9,
      6,
      10,
      5,
      11,
      4,
      12,
      3,
      13,
      2,
      14,
      1,
      15,
    ];
    final codes = List<int>.filled(19, 0);
    for (var i = 0; i < codeCount; i++) {
      codes[order[i]] = _read(3);
    }
    final codeTree = _tree(codes, complete: true);
    final lengths = <int>[];
    final total = literalCount + distanceCount;
    while (lengths.length < total) {
      final code = _symbol(codeTree);
      if (code < 16) {
        lengths.add(code);
        continue;
      }
      final repeat = switch (code) {
        16 => _read(2) + 3,
        17 => _read(3) + 3,
        18 => _read(7) + 11,
        _ => _invalid(),
      };
      if (lengths.length + repeat > total || code == 16 && lengths.isEmpty) {
        _invalid();
      }
      final value = code == 16 ? lengths.last : 0;
      for (var i = 0; i < repeat; i++) {
        lengths.add(value);
      }
    }
    if (lengths[256] == 0) _invalid();
    return (
      _tree(lengths.sublist(0, literalCount)),
      _tree(lengths.sublist(literalCount), allowEmpty: true),
    );
  }

  _Huffman _tree(
    List<int> lengths, {
    bool complete = false,
    bool allowEmpty = false,
  }) {
    final bits = lengths.fold(0, (max, size) => size > max ? size : max);
    // Charge both allocation/fill and canonical-code construction before any
    // table is built. Weight by declared output so a tiny, zero-output stream
    // cannot buy thousands of large tables. Across ZIP entries the base charge
    // is bounded by file count and the size charge by the expanded ZIP limit.
    _tableWork += (1 << bits) + lengths.length * 16;
    final budget = (65536 + output.length).clamp(65536, 8 * 1024 * 1024);
    if (_tableWork > budget) _invalid();
    return _Huffman(lengths, complete: complete, allowEmpty: allowEmpty);
  }

  void _compressed(_Huffman literal, _Huffman distance) {
    while (true) {
      final code = _symbol(literal);
      if (code < 256) {
        _reserve(1);
        output[_written++] = code;
      } else if (code == 256) {
        return;
      } else {
        if (code > 285) _invalid();
        final index = code - 257;
        final length = _lengthBase[index] + _read(_lengthExtra[index]);
        final distanceCode = _symbol(distance);
        if (distanceCode > 29) _invalid();
        final back =
            _distanceBase[distanceCode] + _read(_distanceExtra[distanceCode]);
        if (back > _written) _invalid();
        _reserve(length);
        for (var i = 0; i < length; i++) {
          output[_written] = output[_written - back];
          _written++;
        }
      }
    }
  }

  static final _fixedLiteral = _Huffman([
    ...List.filled(144, 8),
    ...List.filled(112, 9),
    ...List.filled(24, 7),
    ...List.filled(8, 8),
  ]);
  static final _fixedDistance = _Huffman(List.filled(32, 5));
  static const _lengthBase = [
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    13,
    15,
    17,
    19,
    23,
    27,
    31,
    35,
    43,
    51,
    59,
    67,
    83,
    99,
    115,
    131,
    163,
    195,
    227,
    258,
  ];
  static const _lengthExtra = [
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    1,
    1,
    2,
    2,
    2,
    2,
    3,
    3,
    3,
    3,
    4,
    4,
    4,
    4,
    5,
    5,
    5,
    5,
    0,
  ];
  static const _distanceBase = [
    1,
    2,
    3,
    4,
    5,
    7,
    9,
    13,
    17,
    25,
    33,
    49,
    65,
    97,
    129,
    193,
    257,
    385,
    513,
    769,
    1025,
    1537,
    2049,
    3073,
    4097,
    6145,
    8193,
    12289,
    16385,
    24577,
  ];
  static const _distanceExtra = [
    0,
    0,
    0,
    0,
    1,
    1,
    2,
    2,
    3,
    3,
    4,
    4,
    5,
    5,
    6,
    6,
    7,
    7,
    8,
    8,
    9,
    9,
    10,
    10,
    11,
    11,
    12,
    12,
    13,
    13,
  ];
}

class _Huffman {
  late final Uint32List table;
  late final int bits;
  _Huffman(
    List<int> lengths, {
    bool complete = false,
    bool allowEmpty = false,
  }) {
    final counts = List<int>.filled(16, 0);
    bits = lengths.fold(0, (max, length) => length > max ? length : max);
    if (bits == 0) {
      if (!allowEmpty) _RawDeflate._invalid();
      table = Uint32List(1);
      return;
    }
    if (bits > 15) _RawDeflate._invalid();
    for (final length in lengths) {
      if (length > 0) counts[length]++;
    }
    var left = 1;
    for (var i = 1; i <= bits; i++) {
      left = (left << 1) - counts[i];
      if (left < 0) _RawDeflate._invalid();
    }
    if (left > 0 && (complete || bits != 1)) _RawDeflate._invalid();
    table = Uint32List(1 << bits);
    final next = List<int>.filled(16, 0);
    var code = 0;
    for (var i = 1; i <= bits; i++) {
      code = (code + counts[i - 1]) << 1;
      next[i] = code;
    }
    for (var symbol = 0; symbol < lengths.length; symbol++) {
      final size = lengths[symbol];
      if (size == 0) continue;
      var normal = next[size]++;
      var reversed = 0;
      for (var i = 0; i < size; i++) {
        reversed = (reversed << 1) | (normal & 1);
        normal >>= 1;
      }
      for (var index = reversed; index < table.length; index += 1 << size) {
        table[index] = (size << 16) | symbol;
      }
    }
  }
}

class _UnsupportedStorage implements SkinPackageStorage {
  @override
  bool get supported => false;
  @override
  Future<Map<String, String>> readIndex() async => {};
  @override
  Future<Uint8List> readPackage(String revision) =>
      throw UnsupportedError(
        'Community skin imports require Android or Windows.',
      );
  @override
  Future<void> commit(
    Map<String, String> index, {
    String? revision,
    Uint8List? bytes,
  }) =>
      throw UnsupportedError(
        'Community skin imports require Android or Windows.',
      );
}
