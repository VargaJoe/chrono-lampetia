// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:solar_time/src/features/location/application/nominatim_geocoder.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';

class LocationSettingsPage extends StatefulWidget {
  final LocationSourceType activeLocationSourceType;
  final SavedLocation? manualLocationDetails;
  final List<SavedLocation> savedLocations;
  final Function(LocationSourceType, SavedLocation?) onLocationSourceChanged;
  final Function(SavedLocation) onSavedLocationAdded;
  final Function(List<SavedLocation>) updateSavedLocations;

  const LocationSettingsPage({
    super.key,
    required this.activeLocationSourceType,
    required this.manualLocationDetails,
    required this.savedLocations,
    required this.onLocationSourceChanged,
    required this.onSavedLocationAdded,
    required this.updateSavedLocations,
  });

  @override
  State<LocationSettingsPage> createState() => _LocationSettingsPageState();
}

class _LocationSettingsPageState extends State<LocationSettingsPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late TextEditingController _latController;
  late TextEditingController _lonController;
  late TextEditingController _cityNameController;
  late TextEditingController _saveLocationNameController;
  late List<SavedLocation> _savedLocations;
  String? _selectedSavedLocationKey;
  final MapController _mapController = MapController();
  bool _mapIsReady = false;
  LocationSourceType _activeLocationSourceType = LocationSourceType.gps;
  bool _isGeocoding = false;
  bool _isSavingSettings = false;
  bool _isUpdatingSavedLocations = false;
  bool get _isSaving => _isSavingSettings || _isUpdatingSavedLocations;

  bool get _usesHttpGeocoding =>
      kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS);

  // Shared across page openings: retrying a cached city does not hit the server.
  static const _nominatimEmail = String.fromEnvironment('NOMINATIM_EMAIL');
  static final NominatimGeocoder _httpGeocoder = NominatimGeocoder(
    client: http.Client(),
    isWeb: kIsWeb,
    userAgent:
        _nominatimEmail.isNotEmpty && _nominatimEmail != 'user@example.com'
            ? 'SolarTime/1.0 ($_nominatimEmail)'
            : 'SolarTime/1.0',
  );

  Map<String, SavedLocation> get _savedLocationsByKey => {
    for (final location in _savedLocations) location.selectionKey: location,
  };

  @override
  void initState() {
    super.initState();
    _latController = TextEditingController(
      text: (widget.manualLocationDetails?.latitude ?? 0.0).toString(),
    );
    _lonController = TextEditingController(
      text: (widget.manualLocationDetails?.longitude ?? 0.0).toString(),
    );
    _cityNameController = TextEditingController();
    _saveLocationNameController = TextEditingController(
      text: widget.manualLocationDetails?.name ?? '',
    );
    _savedLocations = List.of(widget.savedLocations);
    final initialKey = widget.manualLocationDetails?.selectionKey;
    _selectedSavedLocationKey =
        _savedLocationsByKey.containsKey(initialKey) ? initialKey : null;
    _activeLocationSourceType = widget.activeLocationSourceType;
  }

  @override
  void didUpdateWidget(covariant LocationSettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.savedLocations != widget.savedLocations) {
      _savedLocations = List.of(widget.savedLocations);
      if (!_savedLocationsByKey.containsKey(_selectedSavedLocationKey)) {
        _selectedSavedLocationKey = null;
      }
    }
  }

  @override
  void dispose() {
    _latController.dispose();
    _lonController.dispose();
    _cityNameController.dispose();
    _saveLocationNameController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<GeocodedCity?> _geocodeCityPlatformSpecific(String cityName) async {
    if (_usesHttpGeocoding) return _httpGeocoder.search(cityName);
    final locations = await geocoding.locationFromAddress(cityName);
    if (locations.isEmpty) return null;
    return GeocodedCity(
      latitude: locations.first.latitude,
      longitude: locations.first.longitude,
      displayName: cityName,
    );
  }

  bool _coordinatesAreValid(double? latitude, double? longitude) =>
      latitude != null &&
      longitude != null &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  void _moveMapToCoordinates() {
    final latitude = double.tryParse(_latController.text);
    final longitude = double.tryParse(_lonController.text);
    if (_mapIsReady && _coordinatesAreValid(latitude, longitude)) {
      _mapController.move(
        LatLng(latitude!, longitude!),
        _mapController.camera.zoom,
      );
    }
  }

  void _selectSavedLocation(SavedLocation location) {
    setState(() {
      if (_activeLocationSourceType != LocationSourceType.manual) {
        _mapIsReady = false;
      }
      _activeLocationSourceType = LocationSourceType.manual;
      _selectedSavedLocationKey = location.selectionKey;
      _latController.text = location.latitude.toString();
      _lonController.text = location.longitude.toString();
      _cityNameController.clear();
      _saveLocationNameController.text = location.name ?? '';
    });
    _moveMapToCoordinates();
  }

  void _onCoordinatesEdited(String _) {
    setState(() => _selectedSavedLocationKey = null);
    _moveMapToCoordinates();
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Location Settings'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Location Settings Section
              _buildSectionTitle('LOCATION SETTINGS'),
              _buildLocationSourceSelector(),
              const SizedBox(height: 16),

              // Manual Location Settings
              if (_activeLocationSourceType == LocationSourceType.manual)
                _buildManualLocationSettings(),

              const Divider(height: 32),

              // Saved Locations Management
              _buildSectionTitle('SAVED LOCATIONS MANAGEMENT'),
              _buildSavedLocationsManagement(),

              const SizedBox(height: 24),

              // Save Button
              Center(
                child: ElevatedButton.icon(
                  onPressed: _isSaving || _isGeocoding ? null : _saveSettings,
                  icon: const Icon(Icons.save),
                  label: Text(_isSavingSettings ? 'Saving…' : 'Save Settings'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildLocationSourceSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Location Source:'),
        const SizedBox(height: 8),
        DropdownButtonFormField<LocationSourceType>(
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          value: _activeLocationSourceType,
          items: const [
            DropdownMenuItem(
              value: LocationSourceType.gps,
              child: Text('Current Location (GPS)'),
            ),
            DropdownMenuItem(
              value: LocationSourceType.manual,
              child: Text('Manual Location'),
            ),
          ],
          onChanged:
              _isSaving
                  ? null
                  : (value) {
                    if (value != null) {
                      setState(() {
                        // Update the local state to control visibility of manual location settings
                        if (value != _activeLocationSourceType) {
                          _mapIsReady = false;
                        }
                        _activeLocationSourceType = value;
                      });
                    }
                  },
        ),
      ],
    );
  }

  Widget _buildManualLocationSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        // City Name Input and Geocode Button
        TextFormField(
          controller: _cityNameController,
          enabled: !_isGeocoding && !_isSaving,
          decoration: const InputDecoration(
            labelText: 'Enter City Name (Optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _isGeocoding || _isSaving ? null : _geocodeCity,
          child: Text(_isGeocoding ? 'Searching…' : 'Geocode City'),
        ),
        if (_usesHttpGeocoding)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              'City search: © OpenStreetMap contributors / Nominatim.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),

        const SizedBox(height: 16),
        const Text("Or select a saved location:"),
        // Saved Locations Dropdown
        if (_savedLocations.isNotEmpty)
          DropdownButtonFormField<String>(
            decoration: const InputDecoration(
              labelText: 'Saved Locations',
              border: OutlineInputBorder(),
            ),
            value:
                _savedLocationsByKey.containsKey(_selectedSavedLocationKey)
                    ? _selectedSavedLocationKey
                    : null,
            hint: const Text('Select a saved location'),
            isExpanded: true,
            items:
                _savedLocationsByKey.values.map((location) {
                  return DropdownMenuItem<String>(
                    value: location.selectionKey,
                    child: Text(location.toString()),
                  );
                }).toList(),
            onChanged:
                _isSaving || _isGeocoding
                    ? null
                    : (key) {
                      final location = _savedLocationsByKey[key];
                      if (location != null) _selectSavedLocation(location);
                    },
          )
        else
          const Text('No saved locations yet.'),

        const SizedBox(height: 16),
        const Text("Or enter coordinates directly:"),
        TextFormField(
          controller: _latController,
          enabled: !_isSaving && !_isGeocoding,
          onChanged: _onCoordinatesEdited,
          decoration: const InputDecoration(
            labelText: 'Latitude (-90 to 90)',
            border: OutlineInputBorder(),
          ),
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) return 'Please enter latitude';
            final n = double.tryParse(value);
            if (n == null || !n.isFinite) return 'Invalid number';
            if (n < -90 || n > 90) return 'Latitude must be between -90 and 90';
            return null;
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _lonController,
          enabled: !_isSaving && !_isGeocoding,
          onChanged: _onCoordinatesEdited,
          decoration: const InputDecoration(
            labelText: 'Longitude (-180 to 180)',
            border: OutlineInputBorder(),
          ),
          keyboardType: const TextInputType.numberWithOptions(
            signed: true,
            decimal: true,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) return 'Please enter longitude';
            final n = double.tryParse(value);
            if (n == null || !n.isFinite) return 'Invalid number';
            if (n < -180 || n > 180) {
              return 'Longitude must be between -180 and 180';
            }
            return null;
          },
        ),

        const SizedBox(height: 16),
        const Text("Interactive Map - Tap to set location:"),
        SizedBox(
          height: 200,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _buildInteractiveMapWidget(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
          child: Text(
            'Map data © OpenStreetMap contributors',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),

        const SizedBox(height: 20),
        const Text("Save current Lat/Lon as a new location:"),
        TextFormField(
          controller: _saveLocationNameController,
          enabled: !_isSaving && !_isGeocoding,
          onChanged: (_) => setState(() => _selectedSavedLocationKey = null),
          decoration: const InputDecoration(
            labelText: 'Location Name (Optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _isSaving || _isGeocoding ? null : _saveCurrentLocation,
          child: const Text('Save Current Lat/Lon'),
        ),
      ],
    );
  }

  // Method to build the interactive map widget
  Widget _buildInteractiveMapWidget() {
    final enteredLatitude = double.tryParse(_latController.text);
    final enteredLongitude = double.tryParse(_lonController.text);
    final valid = _coordinatesAreValid(enteredLatitude, enteredLongitude);
    final latitude = valid ? enteredLatitude! : 0.0;
    final longitude = valid ? enteredLongitude! : 0.0;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: LatLng(latitude, longitude),
        initialZoom: 10.0,
        onMapReady: () => _mapIsReady = true,
        // Enable user interactions for the map in settings
        onTap: (tapPosition, latLng) {
          if (_isSaving || _isGeocoding) return;
          setState(() {
            _latController.text = latLng.latitude.toString();
            _lonController.text =
                (((latLng.longitude + 180) % 360) - 180).toString();
            _selectedSavedLocationKey = null;
            _cityNameController.clear();
            _saveLocationNameController.clear();
          });
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.solar_time.app',
        ),
        MarkerLayer(
          markers: [
            if (valid)
              Marker(
                point: LatLng(latitude, longitude),
                width: 40,
                height: 40,
                child: Icon(
                  Icons.location_on,
                  color: Theme.of(context).colorScheme.primary,
                  size: 40,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSavedLocationsManagement() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Manage your saved locations:'),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child:
              _savedLocations.isEmpty
                  ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text(
                        'No saved locations yet. Save locations above to manage them here.',
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      ..._savedLocations.asMap().entries.map((entry) {
                        int index = entry.key;
                        SavedLocation location = entry.value;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8.0),
                          child: ListTile(
                            title: Text(location.name ?? 'Unnamed Location'),
                            subtitle: Text(
                              'Lat: ${location.latitude.toStringAsFixed(4)}, Lon: ${location.longitude.toStringAsFixed(4)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.edit,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                  tooltip: 'Edit Location',
                                  onPressed:
                                      _isSaving || _isGeocoding
                                          ? null
                                          : () => _editSavedLocation(
                                            location,
                                            index,
                                          ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  tooltip: 'Delete Location',
                                  onPressed:
                                      _isSaving || _isGeocoding
                                          ? null
                                          : () => _deleteSavedLocation(index),
                                ),
                              ],
                            ),
                            onTap:
                                _isSaving || _isGeocoding
                                    ? null
                                    : () => _selectSavedLocation(location),
                          ),
                        );
                      }),
                    ],
                  ),
        ),
      ],
    );
  }

  Future<void> _editSavedLocation(SavedLocation location, int index) async {
    final nameController = TextEditingController(text: location.name ?? '');
    final latController = TextEditingController(
      text: location.latitude.toString(),
    );
    final lonController = TextEditingController(
      text: location.longitude.toString(),
    );
    var saving = false;
    String? error;

    final dialogRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (dialogContext, setDialogState) => AlertDialog(
                  title: const Text('Edit Location'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: nameController,
                          enabled: !saving,
                          decoration: const InputDecoration(
                            labelText: 'Location Name',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: latController,
                          enabled: !saving,
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: lonController,
                          enabled: !saving,
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            signed: true,
                            decimal: true,
                          ),
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(dialogContext).colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed:
                          saving
                              ? null
                              : () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed:
                          saving
                              ? null
                              : () async {
                                final latitude = double.tryParse(
                                  latController.text,
                                );
                                final longitude = double.tryParse(
                                  lonController.text,
                                );
                                if (!_coordinatesAreValid(
                                  latitude,
                                  longitude,
                                )) {
                                  setDialogState(
                                    () =>
                                        error =
                                            'Enter finite latitude (-90 to 90) and longitude (-180 to 180).',
                                  );
                                  return;
                                }
                                final name = nameController.text.trim();
                                final replacement = SavedLocation(
                                  name: name.isEmpty ? null : name,
                                  latitude: latitude!,
                                  longitude: longitude!,
                                );
                                final updatedLocations = List<SavedLocation>.of(
                                  _savedLocations,
                                );
                                updatedLocations[index] = replacement;
                                setDialogState(() {
                                  saving = true;
                                  error = null;
                                });
                                setState(
                                  () => _isUpdatingSavedLocations = true,
                                );
                                try {
                                  await widget.updateSavedLocations(
                                    updatedLocations,
                                  );
                                  if (!mounted) return;
                                  setState(() {
                                    _savedLocations = updatedLocations;
                                    if (_selectedSavedLocationKey ==
                                        location.selectionKey) {
                                      _selectedSavedLocationKey =
                                          replacement.selectionKey;
                                      _latController.text = latitude.toString();
                                      _lonController.text =
                                          longitude.toString();
                                      _saveLocationNameController.text = name;
                                    }
                                  });
                                  _moveMapToCoordinates();
                                  if (dialogContext.mounted) {
                                    Navigator.of(dialogContext).pop();
                                  }
                                  _showMessage('Location updated');
                                } catch (_) {
                                  if (dialogContext.mounted) {
                                    setDialogState(() {
                                      saving = false;
                                      error =
                                          'Could not update location. Please try again.';
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(
                                      () => _isUpdatingSavedLocations = false,
                                    );
                                  }
                                }
                              },
                      child: Text(saving ? 'Saving…' : 'Save'),
                    ),
                  ],
                ),
          ),
    );
    await Navigator.of(context).push(dialogRoute);
    await dialogRoute.completed;
    nameController.dispose();
    latController.dispose();
    lonController.dispose();
  }

  Future<void> _deleteSavedLocation(int index) async {
    final deletedLocation = _savedLocations[index];
    var deleting = false;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (dialogContext, setDialogState) => AlertDialog(
                  title: const Text('Delete Location'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Are you sure you want to delete this location?',
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(dialogContext).colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed:
                          deleting
                              ? null
                              : () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed:
                          deleting
                              ? null
                              : () async {
                                final updatedLocations = List<SavedLocation>.of(
                                  _savedLocations,
                                )..removeAt(index);
                                setDialogState(() {
                                  deleting = true;
                                  error = null;
                                });
                                setState(
                                  () => _isUpdatingSavedLocations = true,
                                );
                                try {
                                  await widget.updateSavedLocations(
                                    updatedLocations,
                                  );
                                  if (!mounted) return;
                                  setState(() {
                                    _savedLocations = updatedLocations;
                                    if (_selectedSavedLocationKey ==
                                            deletedLocation.selectionKey &&
                                        !_savedLocationsByKey.containsKey(
                                          _selectedSavedLocationKey,
                                        )) {
                                      _selectedSavedLocationKey = null;
                                    }
                                  });
                                  if (dialogContext.mounted) {
                                    Navigator.of(dialogContext).pop();
                                  }
                                  _showMessage('Location deleted');
                                } catch (_) {
                                  if (dialogContext.mounted) {
                                    setDialogState(() {
                                      deleting = false;
                                      error =
                                          'Could not delete location. Please try again.';
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(
                                      () => _isUpdatingSavedLocations = false,
                                    );
                                  }
                                }
                              },
                      child: Text(deleting ? 'Deleting…' : 'Delete'),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _geocodeCity() async {
    if (_isGeocoding || _isSaving) return;
    final query = _cityNameController.text.trim();
    if (query.isEmpty) {
      _showMessage('Please enter a city name to geocode.');
      return;
    }
    setState(() => _isGeocoding = true);
    try {
      final result = await _geocodeCityPlatformSpecific(query);
      if (!mounted) return;
      // Changing to GPS while the request runs must not apply an obsolete result.
      if (_activeLocationSourceType != LocationSourceType.manual) return;
      if (result == null ||
          !_coordinatesAreValid(result.latitude, result.longitude)) {
        _showMessage(
          'City not found. You can enter coordinates or use the map.',
        );
        return;
      }
      setState(() {
        _latController.text = result.latitude.toString();
        _lonController.text = result.longitude.toString();
        _saveLocationNameController.text = result.displayName;
        _selectedSavedLocationKey = null;
      });
      _moveMapToCoordinates();
      _showMessage('Geocoded: ${result.displayName}');
    } catch (_) {
      _showMessage(
        'City search is unavailable. Try again or enter coordinates/use the map.',
      );
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _saveCurrentLocation() async {
    if (_isSaving || _isGeocoding) return;
    if (!_formKey.currentState!.validate()) return;
    final latitude = double.tryParse(_latController.text);
    final longitude = double.tryParse(_lonController.text);
    if (!_coordinatesAreValid(latitude, longitude)) {
      _showMessage('Enter valid latitude and longitude to save.');
      return;
    }
    final name = _saveLocationNameController.text.trim();
    final newLocation = SavedLocation(
      name: name.isEmpty ? null : name,
      latitude: latitude!,
      longitude: longitude!,
    );
    if (_savedLocationsByKey.containsKey(newLocation.selectionKey)) {
      _showMessage('This location is already saved.');
      return;
    }
    setState(() => _isUpdatingSavedLocations = true);
    try {
      await widget.onSavedLocationAdded(newLocation);
      if (!mounted) return;
      setState(() {
        if (!_savedLocationsByKey.containsKey(newLocation.selectionKey)) {
          _savedLocations = [..._savedLocations, newLocation];
        }
        _selectedSavedLocationKey = newLocation.selectionKey;
      });
      _showMessage('Location "$newLocation" saved!');
    } catch (_) {
      _showMessage('Could not save location. Please try again.');
    } finally {
      if (mounted) setState(() => _isUpdatingSavedLocations = false);
    }
  }

  Future<void> _saveSettings() async {
    if (_isSaving || _isGeocoding || !_formKey.currentState!.validate()) return;
    SavedLocation? manualLocation;
    if (_activeLocationSourceType == LocationSourceType.manual) {
      final name = _saveLocationNameController.text.trim();
      manualLocation = SavedLocation(
        name: name.isEmpty ? null : name,
        latitude: double.parse(_latController.text),
        longitude: double.parse(_lonController.text),
      );
    }
    setState(() => _isSavingSettings = true);
    try {
      await widget.onLocationSourceChanged(
        _activeLocationSourceType,
        manualLocation,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      _showMessage('Could not save settings. Please try again.');
    } finally {
      if (mounted) setState(() => _isSavingSettings = false);
    }
  }
}
