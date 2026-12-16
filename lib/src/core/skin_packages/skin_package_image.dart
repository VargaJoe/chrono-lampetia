// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Header preflight bounds memory before either a native or browser pixel
/// decoder runs. Web ImageDescriptor dimensions are unsupported, so browser
/// validation uses the codec and checks its decoded frame against the header.
class SkinPackageImage {
  static const maxPixels = 16 * 1024 * 1024;
  static const maxBytes = 16 * 1024 * 1024;

  static int pixels(Uint8List bytes, String path) {
    final (width, height) = dimensions(bytes, path);
    return width * height;
  }

  static Future<int> validate(Uint8List bytes, String path) async {
    final (width, height) = dimensions(bytes, path);
    // Decoders apply metadata orientation (for example JPEG EXIF6/8) and may
    // transpose the raw header dimensions. Both pairs have identical pixel
    // counts and side bounds; every other decoded size remains invalid.
    bool matches(int actualWidth, int actualHeight) =>
        actualWidth == width && actualHeight == height ||
        actualWidth == height && actualHeight == width;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      if (kIsWeb) {
        codec = await ui.instantiateImageCodec(bytes);
      } else {
        buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        descriptor = await ui.ImageDescriptor.encoded(buffer);
        if (!matches(descriptor.width, descriptor.height)) {
          throw const FormatException(
            'Image dimensions do not match its header.',
          );
        }
        codec = await descriptor.instantiateCodec();
      }
      if (codec.frameCount != 1) {
        throw const FormatException('Animated images are not supported.');
      }
      final frame = await codec.getNextFrame();
      var actualPixels = 0;
      try {
        if (!matches(frame.image.width, frame.image.height)) {
          throw const FormatException(
            'Image dimensions do not match its header.',
          );
        }
        actualPixels = frame.image.width * frame.image.height;
      } finally {
        frame.image.dispose();
      }
      return actualPixels;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  static (int, int) dimensions(Uint8List bytes, String path) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException(
        'An image must be nonempty and at most 16 MiB.',
      );
    }
    final data = ByteData.sublistView(bytes);
    var width = 0;
    var height = 0;
    final ext = path.split('.').last.toLowerCase();
    bool signature(int start, List<int> expected) =>
        bytes.length >= start + expected.length &&
        List.generate(
          expected.length,
          (i) => bytes[start + i] == expected[i],
        ).every((v) => v);
    if (ext == 'png' &&
        bytes.length >= 24 &&
        signature(0, [137, 80, 78, 71, 13, 10, 26, 10]) &&
        signature(12, [73, 72, 68, 82])) {
      width = data.getUint32(16);
      height = data.getUint32(20);
      // Browser image codecs can expose only the first APNG frame. Inspect
      // chunk metadata independently before allocating any decoded pixels.
      var chunk = 8;
      while (chunk + 8 <= bytes.length) {
        final length = data.getUint32(chunk);
        if (signature(chunk + 4, [97, 99, 84, 76])) {
          throw const FormatException('Animated images are not supported.');
        }
        if (chunk + 12 + length > bytes.length) break;
        if (signature(chunk + 4, [73, 69, 78, 68])) break;
        chunk += 12 + length;
      }
    } else if ((ext == 'jpg' || ext == 'jpeg') && signature(0, [255, 216])) {
      var at = 2;
      while (at + 3 < bytes.length) {
        if (bytes[at++] != 255) break;
        while (at < bytes.length && bytes[at] == 255) {
          at++;
        }
        if (at >= bytes.length) break;
        final marker = bytes[at++];
        if (marker == 0xd9 || marker == 0xda) break;
        if (marker == 0x01 || marker >= 0xd0 && marker <= 0xd8) continue;
        if (at + 2 > bytes.length) break;
        final size = data.getUint16(at);
        if (size < 2 || at + size > bytes.length) break;
        if (const {
              0xc0,
              0xc1,
              0xc2,
              0xc3,
              0xc5,
              0xc6,
              0xc7,
              0xc9,
              0xca,
              0xcb,
              0xcd,
              0xce,
              0xcf,
            }.contains(marker) &&
            size >= 8) {
          height = data.getUint16(at + 3);
          width = data.getUint16(at + 5);
          break;
        }
        at += size;
      }
    } else if (ext == 'webp' &&
        signature(0, [82, 73, 70, 70]) &&
        signature(8, [87, 69, 66, 80])) {
      var chunk = 12;
      var canvasWidth = 0;
      var canvasHeight = 0;
      var imageWidth = 0;
      var imageHeight = 0;
      while (chunk + 8 <= bytes.length) {
        final length = data.getUint32(chunk + 4, Endian.little);
        final body = chunk + 8;
        if (signature(chunk, [65, 78, 73, 77]) ||
            signature(chunk, [65, 78, 77, 70])) {
          throw const FormatException('Animated images are not supported.');
        }
        if (body + length > bytes.length) {
          throw const FormatException('WebP image chunk is truncated.');
        }
        if (signature(chunk, [86, 80, 56, 88])) {
          if (length < 10 || canvasWidth != 0) {
            throw const FormatException('Invalid WebP canvas header.');
          }
          if ((bytes[body] & 2) != 0) {
            throw const FormatException('Animated images are not supported.');
          }
          canvasWidth =
              1 +
              bytes[body + 4] +
              (bytes[body + 5] << 8) +
              (bytes[body + 6] << 16);
          canvasHeight =
              1 +
              bytes[body + 7] +
              (bytes[body + 8] << 8) +
              (bytes[body + 9] << 16);
          _bounds(canvasWidth, canvasHeight);
        } else if (signature(chunk, [86, 80, 56, 76]) ||
            signature(chunk, [86, 80, 56, 32])) {
          if (imageWidth != 0) {
            throw const FormatException('WebP must contain one static image.');
          }
          if (signature(chunk, [86, 80, 56, 76]) &&
              length >= 5 &&
              bytes[body] == 47) {
            final bits = data.getUint32(body + 1, Endian.little);
            imageWidth = 1 + (bits & 0x3fff);
            imageHeight = 1 + ((bits >> 14) & 0x3fff);
          } else if (length >= 10 && signature(body + 3, [157, 1, 42])) {
            imageWidth = data.getUint16(body + 6, Endian.little) & 0x3fff;
            imageHeight = data.getUint16(body + 8, Endian.little) & 0x3fff;
          }
          _bounds(imageWidth, imageHeight);
        }
        chunk = body + length + (length & 1);
      }
      if (canvasWidth != 0 &&
          (canvasWidth != imageWidth || canvasHeight != imageHeight)) {
        throw const FormatException(
          'WebP canvas and image dimensions must match.',
        );
      }
      width = imageWidth;
      height = imageHeight;
    }
    if (width <= 0 || height <= 0) {
      throw const FormatException(
        'Image data does not match its PNG, JPEG, or WebP extension.',
      );
    }
    _bounds(width, height);
    return (width, height);
  }

  static void _bounds(int width, int height) {
    if (width <= 0 ||
        height <= 0 ||
        width > 4096 ||
        height > 4096 ||
        width * height > maxPixels) {
      throw const FormatException('Image dimensions exceed 4096 by 4096.');
    }
  }
}
