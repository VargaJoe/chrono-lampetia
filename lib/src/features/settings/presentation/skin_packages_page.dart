// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:solar_time/src/core/brand/app_brand.dart';
import 'package:solar_time/src/core/skin_packages/skin_package_service.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/platform/home_widget/solar_home_widget_service.dart';

import 'skin_preview_page.dart';

/// App-owned installed packages; selection is returned to the Settings draft.
class SkinPackagesPage extends StatefulWidget {
  final AppSkin selectedSkin;
  final DisplayPreferences preferences;
  final Brightness brightness;

  /// Test seam for the system picker; production always uses openFile.
  final Future<Uint8List?> Function()? pickPackage;
  final SkinPackageService? service;

  const SkinPackagesPage({
    super.key,
    required this.selectedSkin,
    required this.preferences,
    required this.brightness,
    this.pickPackage,
    this.service,
  });

  @override
  State<SkinPackagesPage> createState() => _SkinPackagesPageState();
}

class _SkinPackagesPageState extends State<SkinPackagesPage> {
  SkinPackageService get _service =>
      widget.service ?? SkinPackageService.instance;
  bool _busy = false;
  String? _error;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.windows);

  Future<Uint8List?> _pick() async {
    // Android merges type groups into one MIME filter. Including a ZIP group
    // alongside an empty "All files" group still restricts it to ZIP MIME,
    // leaving custom .solar-skin files disabled. Open Android without filters;
    // the package validator checks actual content before anything is saved.
    final file = await openFile(
      acceptedTypeGroups:
          defaultTargetPlatform == TargetPlatform.android
              ? const []
              : const [
                XTypeGroup(
                  label: '${AppBrand.name} skin',
                  extensions: ['solar-skin', 'zip'],
                ),
                XTypeGroup(label: 'All files'),
              ],
    );
    if (file == null) return null;
    if (await file.length() > SkinPackageService.maxArchiveBytes) {
      throw const FormatException('Package is larger than 16 MiB.');
    }
    return file.readAsBytes();
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              scrollable: true,
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    AppSkin? imported;
    try {
      final bytes = await (widget.pickPackage ?? _pick)();
      if (bytes == null || !mounted) return;
      try {
        imported = (await _service.importBytes(bytes)).skin;
      } on SkinPackageExistsException catch (e) {
        if (!mounted ||
            !await _confirm(
              'Replace installed skin?',
              'Replace ${e.id} with this package? Your location and display settings will be kept. The previous working copy stays in place if validation fails.',
              'Replace',
            )) {
          return;
        }
        imported = (await _service.importBytes(bytes, replace: true)).skin;
      }
      await ThemeService.loadJsonSkins();
      await SolarHomeWidgetService.update();
    } catch (e) {
      if (mounted) setState(() => _error = 'Skin was not imported. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (imported != null && mounted) await _preview(imported);
  }

  Future<void> _preview(AppSkin skin) async {
    final chosen = await Navigator.push<AppSkin>(
      context,
      MaterialPageRoute(
        builder:
            (_) => SkinPreviewPage(
              initialSkin: skin,
              initialBrightness: widget.brightness,
              initialPreferences: widget.preferences,
              allowSelection: true,
            ),
      ),
    );
    if (chosen != null && mounted) {
      Navigator.pop(context, chosen);
    }
  }

  Future<void> _remove(String id) async {
    if (!await _confirm(
          'Remove community skin?',
          'Remove $id from this app? If it is selected, the built-in Helio skin will be used. Other settings and saved locations are kept.',
          'Remove',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.remove(id);
      await ThemeService.loadJsonSkins();
      await SolarHomeWidgetService.update();
    } catch (e) {
      if (mounted) setState(() => _error = 'Skin could not be removed. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported = _supported || widget.pickPackage != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Community skins')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Import a .solar-skin package made with the ${AppBrand.name} skin helper. A validated copy is stored inside the app, so you can delete the original afterwards.',
            ),
            const SizedBox(height: 12),
            if (!supported)
              const Text(
                'Package import is available on Android and Windows. Built-in skins and preview remain available here.',
              ),
            FilledButton.icon(
              key: const ValueKey('import-skin'),
              onPressed: supported && !_busy ? _import : null,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Import skin package'),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 8),
                    Text('Checking and saving package…'),
                  ],
                ),
              ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Installed packages',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (_service.installed.isEmpty &&
                _service.unavailablePackageIds.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No community skins installed yet. Built-in skins are in Settings.',
                ),
              ),
            for (final package in _service.installed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        package.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${package.id}\n${package.version} · ${package.author}',
                      ),
                      if (package.id == widget.selectedSkin.id)
                        const Text('Selected in Settings'),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: () => _preview(package.skin),
                            icon: const Icon(Icons.visibility_outlined),
                            label: const Text('Preview / choose'),
                          ),
                          TextButton.icon(
                            onPressed: () => _remove(package.id),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Remove'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (_service.unavailablePackageIds.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Unavailable packages',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const Text(
                'These skin files could not be loaded. Reimport the package to restore it, or remove the entry to free an installation slot.',
              ),
              for (final id in _service.unavailablePackageIds)
                Card(
                  key: ValueKey('unavailable-skin-$id'),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(id),
                        TextButton.icon(
                          key: ValueKey('remove-unavailable-$id'),
                          onPressed: () => _remove(id),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Remove'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            const Text(
              'To update a skin, import a package with the same community ID and confirm Replace. Choose a skin in preview, then Apply in Settings to save your selection.',
            ),
          ],
        ),
      ),
    );
  }
}
