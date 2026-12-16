// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solar_time/src/features/location/application/nominatim_geocoder.dart';

const _cityResponse = '[{"lat":"51.5","lon":"-0.12","display_name":"London"}]';

void main() {
  test(
    'browser lookup sends a city query without overriding User-Agent',
    () async {
      final geocoder = NominatimGeocoder(
        isWeb: true,
        client: MockClient((request) async {
          expect(request.url.host, 'nominatim.openstreetmap.org');
          expect(request.url.queryParameters, {
            'q': 'London',
            'format': 'jsonv2',
            'limit': '1',
          });
          expect(
            request.headers.keys.map((key) => key.toLowerCase()),
            isNot(contains('user-agent')),
          );
          expect(
            request.headers.keys.map((key) => key.toLowerCase()),
            isNot(contains('referer')),
          );
          return http.Response(_cityResponse, 200);
        }),
      );
      final result = await geocoder.search('  London  ');
      expect(result?.latitude, 51.5);
      expect(result?.longitude, -0.12);
      expect(result?.displayName, 'London');
    },
  );

  test(
    'native clients identify Solar Time and allow a replacement service',
    () async {
      final geocoder = NominatimGeocoder(
        isWeb: false,
        endpoint: Uri.parse('https://geocoder.example/search'),
        client: MockClient((request) async {
          expect(request.headers['User-Agent'], 'SolarTime/1.0');
          expect(request.url.host, 'geocoder.example');
          return http.Response(_cityResponse, 200);
        }),
      );
      expect(await geocoder.search('London'), isNotNull);
    },
  );

  test(
    'concurrent searches are serialized at least one second apart',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      final started = <DateTime>[];
      final firstResponse = Completer<http.Response>();
      final geocoder = NominatimGeocoder(
        isWeb: true,
        now: () => now,
        delay: (duration) async {
          now = now.add(duration);
        },
        client: MockClient((request) {
          started.add(now);
          return started.length == 1
              ? firstResponse.future
              : Future.value(http.Response('[]', 200));
        }),
      );
      final first = geocoder.search('London');
      final second = geocoder.search('Paris');
      final third = geocoder.search('Rome');
      await Future<void>.delayed(Duration.zero);
      expect(started, hasLength(1));
      firstResponse.complete(http.Response(_cityResponse, 200));
      await Future.wait([first, second, third]);
      expect(started, [
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 1, 1, 0, 0, 1),
        DateTime.utc(2026, 1, 1, 0, 0, 2),
      ]);
    },
  );

  test(
    'cached searches normalize casing and whitespace, including no results',
    () async {
      var requests = 0;
      final geocoder = NominatimGeocoder(
        isWeb: true,
        client: MockClient((request) async {
          requests++;
          return http.Response('[]', 200);
        }),
      );
      expect(await geocoder.search('  Example   City  '), isNull);
      expect(await geocoder.search('example city'), isNull);
      expect(requests, 1);
    },
  );

  test(
    'simultaneous duplicate queries reuse the first successful result',
    () async {
      var requests = 0;
      final geocoder = NominatimGeocoder(
        isWeb: true,
        client: MockClient((request) async {
          requests++;
          return http.Response(_cityResponse, 200);
        }),
      );
      final results = await Future.wait([
        geocoder.search('London'),
        geocoder.search(' LONDON '),
      ]);
      expect(identical(results[0], results[1]), isTrue);
      expect(requests, 1);
    },
  );

  test(
    'a failed request can be retried without breaking the rate limit',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      final starts = <DateTime>[];
      final geocoder = NominatimGeocoder(
        isWeb: true,
        now: () => now,
        delay: (duration) async {
          now = now.add(duration);
        },
        client: MockClient((request) async {
          starts.add(now);
          return starts.length == 1
              ? http.Response('unavailable', 429)
              : http.Response(_cityResponse, 200);
        }),
      );
      await expectLater(geocoder.search('London'), throwsFormatException);
      expect(await geocoder.search('London'), isNotNull);
      expect(starts[1].difference(starts[0]), const Duration(seconds: 1));
    },
  );

  test('blank queries never send a request', () async {
    final geocoder = NominatimGeocoder(
      isWeb: true,
      client: MockClient((_) => throw StateError('Unexpected request')),
    );
    expect(await geocoder.search(' \t\n '), isNull);
  });

  for (final body in [
    '{}',
    '[null]',
    '[{"lat":"NaN","lon":"0"}]',
    '[{"lat":"0","lon":"Infinity"}]',
    '[{"lat":"91","lon":"0"}]',
    '[{"lat":"0","lon":"-181"}]',
  ]) {
    test('invalid provider coordinates are rejected: $body', () async {
      final geocoder = NominatimGeocoder(
        isWeb: true,
        client: MockClient((_) async => http.Response(body, 200)),
      );
      await expectLater(geocoder.search('Example City'), throwsFormatException);
    });
  }
}
