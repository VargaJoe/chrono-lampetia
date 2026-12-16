// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:archive/archive.dart' show getCrc32;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // These tests run unchanged on the VM and Chrome. In Chrome they exercise
  // the codec path without touching unsupported ImageDescriptor dimensions.
  for (final image
      in <String, Uint8List>{
        'static.png': base64Decode(_png),
        'static.jpg': base64Decode(_jpeg),
        'static.webp': base64Decode(_webp),
      }.entries) {
    test('bounded static ${image.key} decodes on native and browser', () async {
      final pixels = SkinPackageImage.pixels(image.value, image.key);
      expect(pixels, image.key.endsWith('png') ? 1 : 4);
      expect(await SkinPackageImage.validate(image.value, image.key), pixels);
    });
  }

  test('PNG animation metadata is rejected before decoding pixels', () async {
    final original = base64Decode(_png);
    final chunk = Uint8List(20);
    final data = ByteData.sublistView(chunk);
    data.setUint32(0, 8);
    chunk.setRange(4, 8, ascii.encode('acTL'));
    data.setUint32(8, 2);
    data.setUint32(16, getCrc32(Uint8List.sublistView(chunk, 4, 16)));
    final animated = Uint8List.fromList([
      ...original.sublist(0, 33),
      ...chunk,
      ...original.sublist(33),
    ]);
    expect(
      () => SkinPackageImage.pixels(animated, 'animated.png'),
      throwsFormatException,
    );
    await expectLater(
      SkinPackageImage.validate(animated, 'animated.png'),
      throwsFormatException,
    );
  });

  test(
    'WebP animation metadata and hidden large frame dimensions are rejected',
    () async {
      final static = base64Decode(_webp);
      final extended = _extendedWebp(static);
      expect(await SkinPackageImage.validate(extended, 'extended.webp'), 4);
      final flag = Uint8List.fromList(extended)..[20] = 2;
      expect(
        () => SkinPackageImage.pixels(flag, 'flag.webp'),
        throwsFormatException,
      );
      final anim = Uint8List.fromList([
        ...static,
        ...ascii.encode('ANIM'),
        6,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
      ]);
      ByteData.sublistView(anim).setUint32(4, anim.length - 8, Endian.little);
      expect(
        () => SkinPackageImage.pixels(anim, 'anim.webp'),
        throwsFormatException,
      );
      final hiddenLargeFrame = _extendedWebp(static);
      // VP8 payload follows the 18-byte VP8X chunk. Its own frame dimensions
      // must be checked even when the outer canvas claims just 2 by 2 pixels.
      ByteData.sublistView(hiddenLargeFrame).setUint16(44, 8192, Endian.little);
      expect(
        () => SkinPackageImage.pixels(hiddenLargeFrame, 'large.webp'),
        throwsFormatException,
      );
      final mismatch = _extendedWebp(static)..[24] = 0;
      expect(
        () => SkinPackageImage.pixels(mismatch, 'mismatch.webp'),
        throwsFormatException,
      );
    },
  );

  test('oversized PNG and JPEG headers fail before codec allocation', () async {
    final png = base64Decode(_png);
    ByteData.sublistView(png).setUint32(16, 4097);
    await expectLater(
      SkinPackageImage.validate(png, 'large.png'),
      throwsFormatException,
    );
    final jpeg = base64Decode(_jpeg);
    final start = _find(jpeg, [255, 192]);
    expect(start, greaterThan(0));
    ByteData.sublistView(jpeg).setUint16(start + 7, 4097);
    await expectLater(
      SkinPackageImage.validate(jpeg, 'large.jpg'),
      throwsFormatException,
    );
  });

  for (final orientation in [6, 8]) {
    test(
      'nonsquare JPEG EXIF orientation $orientation remains valid',
      () async {
        final bytes = _orientedJpeg(orientation);
        expect(SkinPackageImage.dimensions(bytes, 'phone.jpg'), (2, 3));
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          final frame = await codec.getNextFrame();
          try {
            final decoded = (frame.image.width, frame.image.height);
            if (kIsWeb) {
              expect(decoded, anyOf((2, 3), (3, 2)));
            } else {
              // Native Skia applies the valid EXIF quarter turn; the SOF header
              // still describes the original, unrotated 2 by 3 image.
              expect(decoded, (3, 2));
            }
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
        expect(await SkinPackageImage.validate(bytes, 'phone.jpg'), 6);
      },
    );
  }
}

Uint8List _orientedJpeg(int orientation) {
  final original = base64Decode(_portraitJpeg);
  final exif = Uint8List(36);
  final data = ByteData.sublistView(exif);
  exif.setRange(0, 2, [255, 225]);
  data.setUint16(2, 34);
  exif.setRange(4, 10, [69, 120, 105, 102, 0, 0]);
  exif.setRange(10, 12, [73, 73]);
  data.setUint16(12, 42, Endian.little);
  data.setUint32(14, 8, Endian.little);
  data.setUint16(18, 1, Endian.little);
  data.setUint16(20, 0x112, Endian.little);
  data.setUint16(22, 3, Endian.little);
  data.setUint32(24, 1, Endian.little);
  data.setUint16(28, orientation, Endian.little);
  return Uint8List.fromList([
    ...original.sublist(0, 2),
    ...exif,
    ...original.sublist(2),
  ]);
}

Uint8List _extendedWebp(Uint8List original) {
  final extended = Uint8List.fromList([
    ...original.sublist(0, 12),
    ...ascii.encode('VP8X'),
    10,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    1,
    0,
    0,
    ...original.sublist(12),
  ]);
  ByteData.sublistView(
    extended,
  ).setUint32(4, extended.length - 8, Endian.little);
  return extended;
}

int _find(Uint8List bytes, List<int> marker) {
  for (var i = 0; i + marker.length <= bytes.length; i++) {
    if (List.generate(
      marker.length,
      (j) => bytes[i + j] == marker[j],
    ).every((v) => v)) {
      return i;
    }
  }
  return -1;
}

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4nGMAAQAABQABDQottAAAAABJRU5ErkJggg==';
// Original solid-color 2 by 2 fixtures generated locally with Pillow.
const _jpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAACAAIDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDzyiiiu04D/9k=';
const _webp =
    'UklGRjIAAABXRUJQVlA4ICYAAACQAQCdASoCAAIAAUAmJQBOl0AAhgAA/vcNb4tikNzPiF3sYUAAAA==';

const _portraitJpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAUDBAQEAwUEBAQFBQUGBwwIBwcHBw8LCwkMEQ8SEhEPERETFhwXExQaFRERGCEYGh0dHx8fExciJCIeJBweHx7/2wBDAQUFBQcGBw4ICA4eFBEUHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh4eHh7/wAARCAADAAIDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDs/AV40vgbQJZbXTpJH0y2ZnewhLMTEuSSU5NFFFfiWLx+KVef72W76vv6n19PK8FKClKjFt/3V/kf/9k=';
