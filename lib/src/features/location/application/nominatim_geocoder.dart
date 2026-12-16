// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class GeocodedCity {
  const GeocodedCity({
    required this.latitude,
    required this.longitude,
    required this.displayName,
  });

  final double latitude;
  final double longitude;
  final String displayName;
}

/// User-triggered city lookup, with a shared queue and bounded result cache.
///
/// Browser requests use their normal Referer to identify the application. A
/// browser must not be asked to override its User-Agent header. Native clients
/// identify Solar Time explicitly. Keep one instance for the app session so the
/// public service's one-request-per-second limit also applies across pages.
/// See https://operations.osmfoundation.org/policies/nominatim/.
class NominatimGeocoder {
  NominatimGeocoder({
    required http.Client client,
    required bool isWeb,
    Uri? endpoint,
    String userAgent = 'SolarTime/1.0',
    DateTime Function()? now,
    Future<void> Function(Duration)? delay,
  }) : _client = client,
       _isWeb = isWeb,
       _endpoint = endpoint ?? Uri.parse(configuredEndpoint),
       _userAgent = userAgent,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  /// Web publishers can switch the service by updating their deployment.
  static const configuredEndpoint = String.fromEnvironment(
    'NOMINATIM_SEARCH_ENDPOINT',
    defaultValue: 'https://nominatim.openstreetmap.org/search',
  );

  final http.Client _client;
  final bool _isWeb;
  final Uri _endpoint;
  final String _userAgent;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _delay;
  final Map<String, GeocodedCity?> _cache = {};
  Future<void> _queue = Future<void>.value();
  DateTime? _lastRequestAt;

  Future<GeocodedCity?> search(String city) {
    final query = city.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (query.isEmpty) return Future<GeocodedCity?>.value();
    final key = query.toLowerCase();
    final result = _queue.then((_) => _search(query, key));
    // Failed requests must not poison the queue for a later user retry.
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<GeocodedCity?> _search(String query, String key) async {
    if (_cache.containsKey(key)) return _cache[key];
    final lastRequestAt = _lastRequestAt;
    if (lastRequestAt != null) {
      final remaining =
          const Duration(seconds: 1) - _now().difference(lastRequestAt);
      if (remaining > Duration.zero) await _delay(remaining);
    }
    _lastRequestAt = _now();
    final response = await _client
        .get(
          _endpoint.replace(
            queryParameters: {
              ..._endpoint.queryParameters,
              'q': query,
              'format': 'jsonv2',
              'limit': '1',
            },
          ),
          headers: {
            'Accept': 'application/json',
            'Accept-Language': 'en-US,en;q=0.9',
            if (!_isWeb) 'User-Agent': _userAgent,
          },
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw const FormatException('City search is temporarily unavailable.');
    }
    final data = jsonDecode(response.body);
    if (data is! List) {
      throw const FormatException('Invalid city search response.');
    }
    GeocodedCity? result;
    if (data.isNotEmpty) {
      final item = data.first;
      if (item is! Map) {
        throw const FormatException('Invalid city search result.');
      }
      final latitude = double.tryParse(item['lat'].toString());
      final longitude = double.tryParse(item['lon'].toString());
      if (latitude == null ||
          longitude == null ||
          !latitude.isFinite ||
          !longitude.isFinite ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        throw const FormatException('Invalid city search coordinates.');
      }
      final displayName = item['display_name'];
      result = GeocodedCity(
        latitude: latitude,
        longitude: longitude,
        displayName:
            displayName is String && displayName.isNotEmpty
                ? displayName
                : query,
      );
    }
    if (_cache.length >= 100) _cache.remove(_cache.keys.first);
    _cache[key] = result;
    return result;
  }
}
