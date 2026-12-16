// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// A location map whose tiles, marker and diagnostics are independent of skins.
/// [retryRevision] changes only when the existing home refresh action is used.
class SolarLocationMap extends StatefulWidget {
  final double latitude;
  final double longitude;
  final int retryRevision;
  final Widget? attribution;

  /// Allows deterministic tile loading in tests; production uses the default
  /// flutter_map network provider and the same OpenStreetMap endpoint.
  final TileProvider? tileProvider;

  const SolarLocationMap({
    super.key,
    required this.latitude,
    required this.longitude,
    this.retryRevision = 0,
    this.attribution,
    this.tileProvider,
  });

  static const background = Color(0xFFE7E9E4);
  static const ink = Color(0xFF17242C);

  @override
  State<SolarLocationMap> createState() => _SolarLocationMapState();
}

enum _MapStatus { loading, unavailable, incomplete, ready }

enum _TileStatus { loading, failed, ready }

class _SolarLocationMapState extends State<SolarLocationMap> {
  final Map<String, _TileStatus> _tiles = {};
  final Map<String, ImageProvider> _failedImages = {};
  late TileProvider _tileProvider;
  int _generation = 0;
  int _attempt = 0;
  bool _restarting = false;
  bool _statusUpdateScheduled = false;

  @override
  void initState() {
    super.initState();
    _tileProvider = widget.tileProvider ?? NetworkTileProvider();
  }

  _MapStatus get _status {
    if (_restarting || _tiles.isEmpty) return _MapStatus.loading;
    if (_tiles.values.contains(_TileStatus.failed)) {
      return _tiles.values.contains(_TileStatus.ready)
          ? _MapStatus.incomplete
          : _MapStatus.unavailable;
    }
    return _tiles.values.contains(_TileStatus.loading)
        ? _MapStatus.loading
        : _MapStatus.ready;
  }

  @override
  void didUpdateWidget(covariant SolarLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.retryRevision != widget.retryRevision) {
      _retry();
    } else if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude ||
        oldWidget.tileProvider != widget.tileProvider) {
      _attempt++;
      _generation++;
      _tileProvider = widget.tileProvider ?? NetworkTileProvider();
      _restarting = false;
      _tiles.clear();
      _failedImages.clear();
    }
  }

  Future<void> _retry() async {
    final attempt = ++_attempt;
    _restarting = true;
    // Flutter can retain failed image entries. Evict those exact entries before
    // replacing the layer, so an unchanged location issues fresh tile requests.
    final failedImages = _failedImages.values.toSet();
    _tiles.clear();
    _failedImages.clear();
    await Future.wait(
      failedImages.map((image) => image.evict().catchError((_) => false)),
    );
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _restarting = false;
      _generation++;
      _tileProvider = widget.tileProvider ?? NetworkTileProvider();
    });
  }

  void _record(int attempt, TileImage tile, _TileStatus status) {
    if (!mounted || _restarting || attempt != _attempt) return;
    final key = tile.coordinatesKey;
    if (_tiles[key] == status) return;
    _tiles[key] = status;
    if (status == _TileStatus.failed) {
      _failedImages[key] = tile.imageProvider;
    } else {
      _failedImages.remove(key);
    }
    // tileBuilder can report a cached success during layout. Aggregate changes
    // after the frame instead of rebuilding an ancestor from a tile's build.
    if (_statusUpdateScheduled) return;
    _statusUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _statusUpdateScheduled = false;
      if (mounted) setState(() {});
    });
  }

  String get _message => switch (_status) {
    _MapStatus.loading =>
      'Map tiles are loading. Your selected location is unchanged. '
          'If the map does not appear, use Refresh or Recalculate to try again.',
    _MapStatus.unavailable =>
      'Map tiles could not load. Use Refresh or Recalculate to try again '
          'when a connection is available. Your selected location and solar clock are unchanged.',
    _MapStatus.incomplete =>
      'Some map tiles could not load. Use Refresh or Recalculate to retry '
          'the map. Your selected location and solar clock are unchanged.',
    _MapStatus.ready => 'Map loaded.',
  };

  void _showStatus() => showDialog<void>(
    context: context,
    builder:
        (context) => AlertDialog(
          backgroundColor: Colors.white,
          scrollable: true,
          title: const Text(
            'Map status',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 20,
              color: SolarLocationMap.ink,
            ),
          ),
          content: Text(
            _message,
            style: const TextStyle(
              fontFamily: 'Roboto',
              fontSize: 16,
              color: SolarLocationMap.ink,
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: SolarLocationMap.ink,
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Close',
                style: TextStyle(fontFamily: 'Roboto'),
              ),
            ),
          ],
        ),
  );

  @override
  Widget build(BuildContext context) {
    final attempt = _attempt;
    final status = _status;
    final label = switch (status) {
      _MapStatus.loading => 'Loading map…',
      _MapStatus.unavailable => 'Map unavailable',
      _MapStatus.incomplete => 'Map incomplete',
      _MapStatus.ready => '',
    };
    return Semantics(
      label: status == _MapStatus.ready ? 'Location map' : _message,
      liveRegion: status != _MapStatus.ready,
      button: status != _MapStatus.ready,
      onTap: status == _MapStatus.ready ? null : _showStatus,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: status == _MapStatus.ready ? null : _showStatus,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              key: ValueKey(
                'location-map-${widget.latitude}-${widget.longitude}-$_generation',
              ),
              options: MapOptions(
                backgroundColor: SolarLocationMap.background,
                initialCenter: LatLng(widget.latitude, widget.longitude),
                initialZoom: 10,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.solar_time.app',
                  tileProvider: _tileProvider,
                  panBuffer: 0,
                  keepBuffer: 0,
                  tileDisplay: const TileDisplay.instantaneous(),
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  errorTileCallback:
                      (tile, error, stack) =>
                          _record(attempt, tile, _TileStatus.failed),
                  tileBuilder: (context, image, tile) {
                    _record(
                      attempt,
                      tile,
                      tile.loadError
                          ? _TileStatus.failed
                          : tile.imageInfo != null
                          ? _TileStatus.ready
                          : _TileStatus.loading,
                    );
                    return image;
                  },
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(widget.latitude, widget.longitude),
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: Semantics(
                        label: 'Selected location',
                        child: const Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              Icons.location_on,
                              key: ValueKey('map-marker-outline'),
                              color: Colors.white,
                              size: 40,
                            ),
                            Icon(
                              Icons.location_on,
                              key: ValueKey('map-marker-fill'),
                              color: SolarLocationMap.ink,
                              size: 32,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.attribution != null) widget.attribution!,
              ],
            ),
            if (status != _MapStatus.ready)
              Positioned(
                // The 24px lane sits below the 48px actions at y=8, even on an
                // 80px pinned map. Credits retain the bottom-left 52px lane.
                left: 60,
                right: 8,
                bottom: 0,
                height: 24,
                child: Tooltip(
                  message: _message,
                  excludeFromSemantics: true,
                  child: ExcludeSemantics(
                    child: ColoredBox(
                      color: Colors.white.withAlpha(248),
                      child: Center(
                        child: Text(
                          label,
                          key: const ValueKey('map-load-status'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 12,
                            height: 1,
                            color: SolarLocationMap.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
