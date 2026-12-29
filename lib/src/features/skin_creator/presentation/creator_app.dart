// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../../../core/skin_packages/skin_package_validator.dart';
import '../../../core/theme/app_skin.dart';
import '../../../core/theme/skin_assets.dart';
import '../../../core/theme/theme_service.dart';
import '../../../features/clock/domain/clock_face_style.dart';
import '../../../features/clock/presentation/clock_home_view.dart';
import '../../../features/settings/domain/display_preferences.dart';
import '../../solar_day/application/solar_day_calculator.dart';
import '../domain/creator_project.dart';
import '../platform/creator_download.dart';
import 'creator_widget_preview.dart';

class CreatorApp extends StatelessWidget {
  final String initialLanguage;
  final void Function(Uint8List bytes, String name)? onDownload;
  const CreatorApp({super.key, this.initialLanguage = 'en', this.onDownload});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Chrono Lampetia · Skin Studio',
    theme: ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: 'Figtree',
      scaffoldBackgroundColor: const Color(0xFF0C1724),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFD6B574),
        brightness: Brightness.dark,
        surface: const Color(0xFF142334),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
      ),
    ),
    home: CreatorPage(initialLanguage: initialLanguage, onDownload: onDownload),
  );
}

class CreatorPage extends StatefulWidget {
  final String initialLanguage;
  final void Function(Uint8List bytes, String name)? onDownload;
  const CreatorPage({super.key, this.initialLanguage = 'en', this.onDownload});
  @override
  State<CreatorPage> createState() => _CreatorPageState();
}

class _CreatorPageState extends State<CreatorPage> {
  CreatorProject? _project;
  ValidatedSkinPackage? _validated;
  late bool _hu;
  int _step = 0, _generation = 0, _ticket = 0;
  bool _busy = false, _dirty = false, _dark = true, _mobilePreview = false;
  bool _panels = false, _transparent = false;
  String? _error, _notice;
  String _view = 'analog', _face = 'framedQuarterTicks';
  double _hour = 12;
  Timer? _debounce;
  final ScrollController _homeScroll = ScrollController();

  String t(String en, String hu) => _hu ? hu : en;

  @override
  void initState() {
    super.initState();
    _hu = widget.initialLanguage == 'hu';
    _loadTemplate('clean', initial: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _homeScroll.dispose();
    ThemeService.setAuthoringPreview(null);
    SkinAssets.replaceImported({});
    super.dispose();
  }

  Future<bool> _discard() async {
    if (!_dirty) return true;
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: Text(
                  t('Replace this project?', 'Lecseréled a projektet?'),
                ),
                content: Text(
                  t(
                    'Download your skin first to keep these changes. The new base replaces the current project.',
                    'A módosítások megőrzéséhez előbb mentsd le a skint. Az új alap lecseréli a mostani projektet.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(t('Keep editing', 'Szerkesztem tovább')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(t('Replace', 'Lecserélem')),
                  ),
                ],
              ),
        ) ??
        false;
  }

  Future<void> _loadTemplate(String id, {bool initial = false}) async {
    if (!initial && !await _discard()) return;
    await _operation(() async {
      final project = await CreatorProject.template(id);
      if (!mounted) return;
      _adopt(project);
      await _refreshPreview();
    });
  }

  void _adopt(CreatorProject project) {
    _debounce?.cancel();
    _ticket++;
    setState(() {
      _project = project;
      _validated = null;
      _generation++;
      _error = null;
      _notice = null;
      _dirty = false;
      _face = project.skin['defaultClockFace'] as String;
    });
    markCreatorUnsaved(false);
  }

  Future<void> _operation(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = _describe(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _describe(Object error) {
    final message =
        error is FormatException ? error.message.toString() : error.toString();
    return t('Please check your project: ', 'Ellenőrizd a projektet: ') +
        message;
  }

  void _edit(String path, dynamic value) {
    try {
      if (path == 'name') {
        _project!.updateIdentity(name: value as String);
      } else if (path == 'author') {
        _project!.updateIdentity(author: value as String);
      } else {
        _project!.set(path, value);
      }
      _changed();
    } catch (error) {
      setState(() => _error = _describe(error));
    }
  }

  void _changed() {
    setState(() {
      _dirty = true;
      _notice = null;
      _error = null;
    });
    markCreatorUnsaved(true);
    _ticket++;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _refreshPreview);
  }

  Future<void> _refreshPreview() async {
    final ticket = ++_ticket;
    final project = _project;
    if (project == null) return;
    try {
      final validated = await project.validate();
      if (!mounted || ticket != _ticket) return;
      SkinAssets.replaceImported(validated.assets);
      ThemeService.setAuthoringPreview(validated.config.toSkinConfiguration());
      setState(() {
        _validated = validated;
        _error = null;
        final faces =
            (project.skin['availableClockFaces'] as List).cast<String>();
        if (!faces.contains(_face)) {
          _face = project.skin['defaultClockFace'] as String;
        }
      });
    } catch (error) {
      if (mounted && ticket == _ticket) {
        setState(() => _error = _describe(error));
      }
    }
  }

  Future<void> _openProject() async {
    if (!await _discard()) return;
    await _operation(() async {
      // No extension filter: mobile pickers may not recognise .solar-skin.
      final file = await openFile();
      if (file == null) return;
      if (await file.length() > 16 * 1024 * 1024) {
        throw const FormatException('Maximum package size is 16 MiB.');
      }
      final project = await CreatorProject.fromArchive(
        await file.readAsBytes(),
      );
      if (!mounted) return;
      _adopt(project);
      await _refreshPreview();
      if (mounted) {
        setState(
          () =>
              _notice = t(
                'Project opened. All files remain on this device.',
                'Projekt megnyitva. Minden fájl ezen az eszközön marad.',
              ),
        );
      }
    });
  }

  String get _importInstructions {
    final effects = _project?.skin['effects'];
    final requiresMinimal = effects is Map && effects['minimalStyle'] != null;
    final version =
        requiresMinimal
            ? t(
              'This design requires a Lampetia build with Minimal dial support. Alpha.2 cannot import it.',
              'Ehhez a skinhez az új Minimal számlapokat támogató Lampetia szükséges. Az alpha.2 még nem tudja importálni.',
            )
            : t(
              'Use Lampetia 1.0.0-alpha.2 or newer.',
              'Az importáláshoz a Lampetia 1.0.0-alpha.2 vagy újabb verziója kell.',
            );
    return t(
      '$version Open Settings → Community skin packages → Import skin package. Select your download, check the preview, then choose Use this skin and Apply.',
      '$version Nyisd meg a Settings → Community skin packages → Import skin package menüt. Válaszd ki a fájlt, ellenőrizd az előnézetet, majd koppints a Use this skin és az Apply gombra.',
    );
  }

  Future<void> _save() async => _operation(() async {
    final project = _project!;
    final bytes = await project.exportPackage();
    (widget.onDownload ?? downloadCreatorFile)(
      bytes,
      '${project.manifest['id']}.solar-skin',
    );
    markCreatorUnsaved(false);
    if (mounted) {
      setState(() {
        _dirty = false;
        _error = null;
        _notice = t(
          'Download started. $_importInstructions You can also reopen this file here to continue editing.',
          'A letöltés elindult. $_importInstructions A fájlt itt is újranyithatod a szerkesztés folytatásához.',
        );
      });
    }
  });

  Future<void> _chooseImage(String path) async => _operation(() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images',
          extensions: ['png', 'jpg', 'jpeg', 'webp'],
          mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
        ),
      ],
    );
    if (file == null) return;
    if (await file.length() > 16 * 1024 * 1024) {
      throw const FormatException('Maximum file size is 16 MiB.');
    }
    await _project!.replaceImage(path, file.name, await file.readAsBytes());
    if (mounted) {
      _generation++;
      _changed();
    }
  });

  Future<void> _font() async => _operation(() async {
    final controller = TextEditingController();
    final family = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(t('Add your font', 'Saját betűtípus')),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: t('Font family name', 'Betűcsalád neve'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('Cancel', 'Mégse')),
              ),
              FilledButton(
                onPressed: () {
                  if (controller.text.trim().isNotEmpty) {
                    Navigator.pop(context, controller.text.trim());
                  }
                },
                child: Text(t('Choose TTF / OTF', 'TTF / OTF kiválasztása')),
              ),
            ],
          ),
    );
    controller.dispose();
    if (family == null) return;
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Fonts', extensions: ['ttf', 'otf']),
      ],
    );
    if (file == null) return;
    if (await file.length() > 16 * 1024 * 1024) {
      throw const FormatException('Font file is too large.');
    }
    await _project!.addFont(family, file.name, await file.readAsBytes());
    _project!.set('typography.fontFamily', family);
    if (mounted) {
      _generation++;
      _changed();
    }
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: t('Lampetia website', 'Lampetia weboldal'),
        onPressed: leaveCreator,
        icon: const Icon(Icons.wb_sunny_outlined),
      ),
      title: Text(t('Skin Studio', 'Skinkészítő')),
      actions: [
        IconButton(
          tooltip: t('Source code', 'Forráskód'),
          onPressed: () => openCreatorSource(hungarian: _hu),
          icon: const Icon(Icons.code),
        ),
        TextButton(
          onPressed: () => setState(() => _hu = !_hu),
          child: Text(_hu ? 'EN' : 'HU'),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body:
        _project == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
              children: [
                _progress(),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                if (_error != null) _message(_error!, error: true),
                if (_notice != null) _message(_notice!),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final wide = bounds.maxWidth >= 1050;
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 6, child: _editor()),
                            const VerticalDivider(width: 1),
                            Expanded(flex: 5, child: _preview()),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                  value: false,
                                  label: Text(t('Edit', 'Szerkesztés')),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text(t('Preview', 'Előnézet')),
                                ),
                              ],
                              selected: {_mobilePreview},
                              onSelectionChanged:
                                  (v) =>
                                      setState(() => _mobilePreview = v.first),
                            ),
                          ),
                          Expanded(
                            child: _mobilePreview ? _preview() : _editor(),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                _footer(),
              ],
            ),
  );

  Widget _progress() {
    final labels = [
      t('Base', 'Alap'),
      t('Images', 'Képek'),
      t('Style', 'Stílus'),
      t('Details', 'Adatok'),
      t('Save', 'Mentés'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${i + 1}. ${labels[i]}'),
                  selected: _step == i,
                  onSelected:
                      _busy
                          ? null
                          : (_) => setState(() {
                            _step = i;
                            _mobilePreview = false;
                          }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _message(String text, {bool error = false}) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(maxHeight: 126),
    color: error ? const Color(0xFF512E34) : const Color(0xFF244339),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    child: SingleChildScrollView(
      child: Text(text, style: const TextStyle(fontSize: 15)),
    ),
  );

  Widget _editor() => ListView(
    key: ValueKey('editor-$_step'),
    padding: const EdgeInsets.all(24),
    children: [
      if (_step == 0) ..._bases(),
      if (_step == 1) ..._images(),
      if (_step == 2) ..._style(),
      if (_step == 3) ..._details(),
      if (_step == 4) ..._saveStep(),
      const SizedBox(height: 24),
    ],
  );

  Widget _heading(String title, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        Text(text, style: const TextStyle(fontSize: 16, height: 1.5)),
      ],
    ),
  );

  List<Widget> _bases() => [
    _heading(
      t('Make it yours.', 'Alkosd meg a sajátodat.'),
      t(
        'Start with a complete base or reopen a skin. Your pictures and settings stay in this browser. No account or upload is needed.',
        'Válassz egy kész alapot, vagy nyiss meg egy skint. A képeid és beállításaid a böngészőben maradnak. Nincs szükség fiókra vagy feltöltésre.',
      ),
    ),
    for (final (id, icon, title, description) in [
      (
        'clean',
        Icons.radio_button_unchecked,
        t('Clean instrument', 'Letisztult műszer'),
        t(
          'A clear face and simple hands. A quiet starting point.',
          'Tiszta számlap és egyszerű mutatók. Nyugodt kiindulópont.',
        ),
      ),
      (
        'ivory',
        Icons.watch_outlined,
        'Ivory & Brass',
        t(
          'Roman numerals, blue eyelet hands and warm ivory.',
          'Római számok, kék lyukas mutatók és meleg elefántcsont.',
        ),
      ),
      (
        'botanical',
        Icons.spa_outlined,
        t('Botanical', 'Botanikus'),
        t(
          'Leaf-shaped hands and forest colours. Add your own scenery.',
          'Levélformájú mutatók és erdei színek. Adj hozzá saját tájat.',
        ),
      ),
      (
        'neon',
        Icons.bolt,
        'Neon',
        t(
          'Cybernetic hands and striped neon digits.',
          'Kibernetikus mutatók és csíkozott neon számjegyek.',
        ),
      ),
    ])
      Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: Icon(icon, color: const Color(0xFFD6B574), size: 32),
          title: Text(title),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(description),
          ),
          onTap: _busy ? null : () => _loadTemplate(id),
        ),
      ),
    const SizedBox(height: 20),
    OutlinedButton.icon(
      onPressed: _busy ? null : _openProject,
      icon: const Icon(Icons.folder_open),
      label: Text(
        t('Open a .solar-skin project', '.solar-skin projekt megnyitása'),
      ),
    ),
    const SizedBox(height: 16),
    Text(
      t(
        'Tip: after editing, download a copy before closing the tab. You can reopen the same file here at any time.',
        'Tipp: szerkesztés után tölts le egy példányt a lap bezárása előtt. Ugyanezt a fájlt később itt is megnyithatod.',
      ),
    ),
  ];

  List<Widget> _images() => [
    _heading(
      t('Replace the layers.', 'Cseréld ki a rétegeket.'),
      t(
        'Choose PNG, JPEG or WebP files from your device. Backgrounds fill the screen; transparent PNGs work best for clock parts. Maximum 4096 px per side. Oversized or damaged files are rejected before use.',
        'Válassz PNG, JPEG vagy WebP fájlokat az eszközödről. A háttér kitölti a képernyőt; az óraelemekhez átlátszó PNG ajánlott. Legfeljebb 4096 px oldalanként. A túl nagy vagy sérült fájlokat a készítő ellenőrzi.',
      ),
    ),
    _asset(
      'backgroundImage',
      t('Single background', 'Állandó háttér'),
      t(
        'Used when no time-of-day scenery is set.',
        'Akkor jelenik meg, ha nincs napszakos háttér.',
      ),
    ),
    _asset(
      'clockFaceImage',
      t('Dial artwork', 'Számlapkép'),
      t(
        'Square image, centred on the clock.',
        'Négyzetes kép, az óra közepére igazítva.',
      ),
    ),
    for (final (id, en, hu) in [
      ('dawn', 'Dawn', 'Hajnal'),
      ('noon', 'Noon', 'Dél'),
      ('dusk', 'Dusk', 'Alkonyat'),
      ('night', 'Night', 'Éjszaka'),
    ])
      _asset(
        'atmosphere.$id',
        t('$en scenery', '$hu háttere'),
        t(
          'The app blends scenery between these times.',
          'Az app átmenettel vált a napszakos hátterek között.',
        ),
      ),
    for (final (id, en, hu) in [
      ('bezelImage', 'Clock frame', 'Órakeret'),
      ('hourHandImage', 'Hour hand', 'Óramutató'),
      ('minuteHandImage', 'Minute hand', 'Percmutató'),
      ('secondHandImage', 'Second hand', 'Másodpercmutató'),
      ('centerHubImage', 'Centre hub', 'Mutatóközép'),
      ('tickImage', 'Tick mark', 'Osztásjel'),
      ('overlayImage', 'Decorative overlay', 'Díszítőréteg'),
    ])
      _asset(
        'components.$id',
        t(en, hu),
        id.contains('Hand')
            ? t(
              'Transparent image pointing up. Rotation pivot: bottom centre. Use the angle controls in Style to fine-tune.',
              'Felfelé mutató átlátszó kép. Forgáspont: alul, középen. A Stílus oldalon szögkorrekció is állítható.',
            )
            : t(
              'Keep functional numbers and ticks out of frame artwork; they are drawn by the app.',
              'A keretképbe ne rajzolj működő számokat vagy osztásokat; ezeket az app rajzolja.',
            ),
      ),
  ];

  Widget _asset(String path, String label, String help) {
    final reference = _project!.get(path);
    final bytes = reference is String ? _project!.assets[reference] : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(help),
            if (bytes != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(
                  color: const Color(0xFF364353),
                  height: 100,
                  width: double.infinity,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    cacheWidth: 320,
                    errorBuilder:
                        (_, _, _) => const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            if (bytes != null)
              Text(
                '${reference.toString().split('.').last.toUpperCase()} · ${(bytes.length / 1024).toStringAsFixed(1)} KiB',
                style: const TextStyle(fontSize: 14),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _chooseImage(path),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(t('Choose image', 'Kép kiválasztása')),
                ),
                if (reference != null)
                  TextButton(
                    onPressed:
                        _busy
                            ? null
                            : () {
                              _project!.removeImage(path);
                              _generation++;
                              _changed();
                            },
                    child: Text(t('Remove', 'Eltávolítás')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _text(
    String path,
    String label, {
    int lines = 1,
    String? help,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey('$_generation:$path'),
      initialValue: _project!.get(path)?.toString() ?? '',
      enabled: !_busy,
      maxLines: lines,
      keyboardType:
          number
              ? const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              )
              : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        helperMaxLines: 3,
        suffixIcon:
            path.contains('Colors.') ||
                    path.startsWith('clockTheme.') && !number
                ? IconButton(
                  tooltip: t('Choose colour', 'Szín kiválasztása'),
                  onPressed: _busy ? null : () => _chooseColour(path),
                  icon: const Icon(Icons.color_lens_outlined),
                )
                : null,
      ),
      onChanged:
          (value) => _edit(path, number ? num.tryParse(value) ?? value : value),
    ),
  );

  Future<void> _chooseColour(String path) async {
    var hex = _project!.get(path)?.toString().replaceFirst('#', '') ?? '';
    if (hex.length == 6) hex = 'FF$hex';
    var colour = Color(int.tryParse(hex, radix: 16) ?? 0xFFD6B574);
    final result = await showDialog<Color>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, update) {
              final hsl = HSLColor.fromColor(colour);
              return AlertDialog(
                title: Text(t('Choose colour', 'Szín kiválasztása')),
                content: SizedBox(
                  width: 360,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 64,
                        width: double.infinity,
                        color: colour,
                      ),
                      for (final (label, value, maximum, change) in <
                        (String, double, double, HSLColor Function(double))
                      >[
                        (t('Hue', 'Színárnyalat'), hsl.hue, 360, hsl.withHue),
                        (
                          t('Saturation', 'Telítettség'),
                          hsl.saturation,
                          1,
                          hsl.withSaturation,
                        ),
                        (
                          t('Lightness', 'Világosság'),
                          hsl.lightness,
                          1,
                          hsl.withLightness,
                        ),
                        (
                          t('Opacity', 'Fedettség'),
                          hsl.alpha,
                          1,
                          hsl.withAlpha,
                        ),
                      ])
                        Row(
                          children: [
                            SizedBox(width: 100, child: Text(label)),
                            Expanded(
                              child: Slider(
                                value: value,
                                max: maximum,
                                onChanged:
                                    (v) => update(
                                      () => colour = change(v).toColor(),
                                    ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(t('Cancel', 'Mégse')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, colour),
                    child: Text(t('Apply', 'Alkalmazás')),
                  ),
                ],
              );
            },
          ),
    );
    if (result != null && mounted) {
      _generation++;
      _edit(
        path,
        '#${result.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}',
      );
    }
  }

  Widget _select(String path, String label, List<String> values) {
    final value = _project!.get(path)?.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$_generation:$path'),
        value: values.contains(value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final v in values) DropdownMenuItem(value: v, child: Text(v)),
        ],
        onChanged:
            _busy
                ? null
                : (v) {
                  if (v != null) {
                    _edit(path, path.endsWith('Weight') ? int.parse(v) : v);
                  }
                },
      ),
    );
  }

  Widget _toggle(String path, String label) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    value: _project!.get(path) == true,
    onChanged: _busy ? null : (v) => _edit(path, v),
  );

  List<Widget> _style() {
    final fonts =
        {
          'Figtree',
          'Fraunces',
          'IBMPlexMono',
          'ChronoNeon',
          ...((_project!.manifest['fonts'] as Map?)?.keys.cast<String>() ??
              const <String>[]),
        }.toList();
    return [
      _heading(
        t('Shape the clock.', 'Formáld az órát.'),
        t(
          'Colours use #RRGGBB, or #AARRGGBB with transparency. Try every supported face in the preview. Image hands are optional for the built-in hand styles.',
          'Színformátum: #RRGGBB, átlátszósággal #AARRGGBB. Próbáld ki az előnézetben a számlapokat is. A beépített mutatóstílusokhoz nem szükséges külön mutatókép.',
        ),
      ),
      _select('effects.handStyle', t('Hand style', 'Mutatóstílus'), [
        'standard',
        'instrument',
        'sculpted',
        'botanical',
        'architectural',
        'cybernetic',
        'lancet',
        'eyelet',
        'image',
      ]),
      _select('effects.numeralStyle', t('Numbers', 'Számok'), [
        'arabic',
        'roman',
      ]),
      _select(
        'defaultClockFace',
        t('Default face', 'Alapértelmezett számlap'),
        (_project!.skin['availableClockFaces'] as List).cast<String>(),
      ),
      ExpansionTile(
        title: Text(t('Available clock faces', 'Választható számlapok')),
        children: [
          for (final face in ClockFaceStyle.values.where(
            (f) => f.name != 'branded',
          ))
            CheckboxListTile(
              title: Text(face.label),
              value: (_project!.skin['availableClockFaces'] as List).contains(
                face.name,
              ),
              onChanged:
                  _busy
                      ? null
                      : (v) {
                        final faces = List<String>.from(
                          _project!.skin['availableClockFaces'] as List,
                        );
                        if (v == true) {
                          faces.add(face.name);
                        } else {
                          if (faces.length == 1) return;
                          faces.remove(face.name);
                        }
                        _project!.set('availableClockFaces', faces);
                        if (!faces.contains(
                          _project!.skin['defaultClockFace'],
                        )) {
                          _project!.set('defaultClockFace', faces.first);
                        }
                        _generation++;
                        _changed();
                      },
            ),
        ],
      ),
      const SizedBox(height: 16),
      _select('typography.fontFamily', t('Text font', 'Szövegbetű'), fonts),
      _select(
        'typography.displayFontFamily',
        t('Display font', 'Órabetű'),
        fonts,
      ),
      _select(
        'typography.headingWeight',
        t('Heading weight', 'Címek vastagsága'),
        ['100', '200', '300', '400', '500', '600', '700', '800', '900'],
      ),
      OutlinedButton.icon(
        onPressed: _busy ? null : _font,
        icon: const Icon(Icons.text_fields),
        label: Text(
          t('Add licensed TTF / OTF', 'Saját, használható TTF / OTF'),
        ),
      ),
      for (final family
          in ((_project!.manifest['fonts'] as Map?)?.keys.cast<String>() ??
              const <String>[]))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(family),
          trailing: TextButton(
            onPressed:
                _busy
                    ? null
                    : () {
                      _project!.removeFont(family);
                      _generation++;
                      _changed();
                    },
            child: Text(t('Remove font', 'Betűtípus eltávolítása')),
          ),
        ),
      const SizedBox(height: 16),
      for (final mode in ['light', 'dark'])
        ExpansionTile(
          title: Text(
            mode == 'light'
                ? t('Light colours', 'Világos színek')
                : t('Dark colours', 'Sötét színek'),
          ),
          children: [
            for (final field in [
              'primary',
              'secondary',
              'background',
              'surface',
              'onPrimary',
              'onSecondary',
              'onBackground',
              'onSurface',
              'accent',
              'error',
            ])
              _text('${mode}Colors.$field', field),
            for (final field in [
              'analogClockFace',
              'analogClockBorder',
              'analogHourHand',
              'analogMinuteHand',
              'analogSecondHand',
              'analogClockNumbers',
              'analogClockTicks',
              'digitalBackground',
              'digitalForeground',
              'digitalBorder',
              'solarTimeBackground',
              'solarTimeForeground',
              'solarTimeAccent',
            ])
              _text('clockTheme.$mode.$field', field),
          ],
        ),
      ExpansionTile(
        title: Text(t('Effects and alignment', 'Hatások és igazítás')),
        children: [
          _toggle(
            'effects.solidBackground',
            t('Use solid background colour', 'Egyszínű háttér használata'),
          ),
          _toggle(
            'effects.clockFaceTransparent',
            t('Transparent clock face', 'Átlátszó számlap'),
          ),
          _toggle(
            'effects.bezelReplacesBorder',
            t(
              'Artwork replaces clock border',
              'A keretkép helyettesíti az óraszegélyt',
            ),
          ),
          _toggle(
            'effects.outlinedReadouts',
            t('Outlined text', 'Kontúros feliratok'),
          ),
          _toggle('effects.neonDisplay', t('Neon display', 'Neon kijelző')),
          _toggle(
            'effects.offsetBadge',
            t('Offset badge', 'Időeltérés kerettel'),
          ),
          _text(
            'components.markingsRadius',
            t('Markings radius (0.1–1)', 'Osztások sugara (0.1–1)'),
            number: true,
          ),
          for (final (key, en, hu) in [
            (
              'handRotationOffsetDegrees',
              'All hands angle',
              'Összes mutató szöge',
            ),
            (
              'hourHandRotationOffsetDegrees',
              'Hour hand angle',
              'Óramutató szöge',
            ),
            (
              'minuteHandRotationOffsetDegrees',
              'Minute hand angle',
              'Percmutató szöge',
            ),
            (
              'secondHandRotationOffsetDegrees',
              'Second hand angle',
              'Másodpercmutató szöge',
            ),
          ])
            _text(
              'components.$key',
              t('$en (−360…360°)', '$hu (−360…360°)'),
              number: true,
            ),
        ],
      ),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: _busy ? null : _advanced,
        child: Text(t('Advanced configuration', 'Haladó konfiguráció')),
      ),
    ];
  }

  Future<void> _advanced() async {
    final controller = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(_project!.skin),
    );
    String? error;
    final edited = await showDialog<Map<String, dynamic>>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, update) => AlertDialog(
                  title: Text(
                    t('Advanced configuration', 'Haladó konfiguráció'),
                  ),
                  content: SizedBox(
                    width: 720,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t(
                              'Edit supported skin settings. The package metadata stays synchronised. Invalid changes cannot replace the working project.',
                              'A támogatott skinbeállítások szerkeszthetők. A csomagadatok szinkronban maradnak. Hibás konfiguráció nem cserélheti le a működő projektet.',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: controller,
                            maxLines: 16,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexMono',
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              errorText: error,
                              errorMaxLines: 5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(t('Cancel', 'Mégse')),
                    ),
                    FilledButton(
                      onPressed: () async {
                        try {
                          final decoded = jsonDecode(controller.text);
                          if (decoded is! Map<String, dynamic>) {
                            throw const FormatException(
                              'Expected a JSON object.',
                            );
                          }
                          final files = <String, Uint8List>{
                            'manifest.json': Uint8List.fromList(
                              utf8.encode(
                                jsonEncode({
                                  ..._project!.manifest,
                                  for (final field in [
                                    'id',
                                    'name',
                                    'author',
                                    'version',
                                  ])
                                    field: decoded[field],
                                }),
                              ),
                            ),
                            'skin.json': Uint8List.fromList(
                              utf8.encode(jsonEncode(decoded)),
                            ),
                            'README.txt': Uint8List.fromList(
                              utf8.encode(_project!.readme),
                            ),
                            'LICENSE.txt': Uint8List.fromList(
                              utf8.encode(_project!.license),
                            ),
                            ..._project!.assets,
                          };
                          final candidate = CreatorProject.fromFiles(files);
                          await candidate.validate();
                          if (context.mounted) Navigator.pop(context, decoded);
                        } catch (e) {
                          update(() => error = _describe(e));
                        }
                      },
                      child: Text(t('Apply', 'Alkalmazás')),
                    ),
                  ],
                ),
          ),
    );
    controller.dispose();
    if (edited != null && mounted) {
      _project!.skin
        ..clear()
        ..addAll(edited);
      for (final field in ['id', 'name', 'author', 'version']) {
        _project!.manifest[field] = edited[field];
      }
      _generation++;
      _changed();
    }
  }

  List<Widget> _details() => [
    _heading(
      t('Name your creation.', 'Nevezd el az alkotásod.'),
      t(
        'Name your skin and credit its author. The package ID follows these two fields. Keep them unchanged when updating an existing skin, and increase its version. Include attribution for pictures and fonts you use.',
        'Adj nevet a skinnek, és tüntesd fel a szerzőjét. A csomagazonosító ebből a két adatból készül. Meglévő skin frissítésekor tartsd meg őket, és növeld a verziót. Add meg a képek és betűk forrásait is.',
      ),
    ),
    _text('name', t('Skin name', 'Skin neve')),
    _text('author', t('Author', 'Szerző')),
    Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Package ID', 'Csomagazonosító'),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          SelectableText(_project!.skin['id'] as String),
          const SizedBox(height: 6),
          Text(
            t(
              'Generated from the name and author. Opening a package preserves its ID; advanced JSON can set a custom one.',
              'A névből és a szerzőből készül. Megnyitáskor a csomag meglévő azonosítója megmarad; a haladó JSON-ban egyedi is megadható.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    _text('version', t('Version', 'Verzió'), help: '1.0.0'),
    _text('description', t('Description', 'Leírás'), lines: 3),
    TextFormField(
      key: ValueKey('$_generation:readme'),
      enabled: !_busy,
      initialValue: _project!.readme,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: t('Readme / credits', 'Leírás / források'),
      ),
      onChanged: (v) {
        _project!.readme = v;
        _changed();
      },
    ),
    const SizedBox(height: 16),
    TextFormField(
      key: ValueKey('$_generation:license'),
      enabled: !_busy,
      initialValue: _project!.license,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: t(
          'Usage permission / licence',
          'Felhasználási engedély / licenc',
        ),
        helperMaxLines: 5,
        helperText: t(
          'Only share materials you may redistribute. Sharing in the official community is free.',
          'Csak olyan tartalmat ossz meg, amelyet továbbadhatsz. A hivatalos közösségben a megosztás ingyenes.',
        ),
      ),
      onChanged: (v) {
        _project!.license = v;
        _changed();
      },
    ),
  ];

  List<Widget> _saveStep() => [
    _heading(
      t('Ready for Lampetia.', 'Irány a Lampetia.'),
      t(
        'Download one self-contained .solar-skin file. It includes the configuration, pictures, fonts and credits. The same file works as an editable project here and as an import in the Android / Windows app.',
        'Egyetlen önálló .solar-skin fájlt tölthetsz le. Ez tartalmazza a konfigurációt, képeket, betűket és forrásokat. Ugyanezt a fájlt itt tovább szerkesztheted, vagy az Android / Windows appba importálhatod.',
      ),
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.palette_outlined),
      title: Text(_project!.skin['name'].toString()),
      subtitle: Text(
        '${_project!.manifest['id']} · ${_project!.manifest['version']}',
      ),
    ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.image_outlined),
      title: Text(
        t(
          '${_project!.assets.length} asset files',
          '${_project!.assets.length} assetfájl',
        ),
      ),
      subtitle: Text(
        t(
          'Export checks package size, image dimensions, configuration and references.',
          'Az export ellenőrzi a csomagméretet, képméreteket, beállításokat és hivatkozásokat.',
        ),
      ),
    ),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: _busy ? null : _save,
      icon: const Icon(Icons.download_outlined),
      label: Text(t('Download .solar-skin', '.solar-skin letöltése')),
    ),
    const SizedBox(height: 24),
    Text(
      _importInstructions,
      style: const TextStyle(fontSize: 16, height: 1.5),
    ),
    const SizedBox(height: 16),
    Text(
      t(
        'The preview is a fixed appearance sample, using the app’s own renderer. It does not request your location. No pictures, file names or project settings are sent to analytics or a server.',
        'Az előnézet rögzített megjelenési minta, az app saját megjelenítőjével. Nem kér helyadatot. Képek, fájlnevek és projektbeállítások nem kerülnek analitikába vagy szerverre.',
      ),
    ),
  ];

  Widget _footer() => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment:
              _step == 0 ? WrapAlignment.end : WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (_step > 0)
              TextButton(
                onPressed:
                    _busy
                        ? null
                        : () => setState(() {
                          _step--;
                          _mobilePreview = false;
                        }),
                child: Text(t('Back', 'Vissza')),
              ),
            if (_step < 4)
              FilledButton(
                onPressed:
                    _busy
                        ? null
                        : () => setState(() {
                          _step++;
                          _mobilePreview = false;
                        }),
                child: Text(t('Next', 'Tovább')),
              ),
            if (_step == 4)
              TextButton.icon(
                onPressed: _busy ? null : _openProject,
                icon: const Icon(Icons.folder_open),
                label: Text(t('Open project', 'Projekt megnyitása')),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _preview() {
    final validated = _validated;
    final brightness = _dark ? Brightness.dark : Brightness.light;
    final time = DateTime.utc(
      2026,
      6,
      21,
      _hour.floor(),
      ((_hour % 1) * 60).round(),
      30,
    );
    final skin = validated == null ? null : AppSkin.fromJson(validated.config);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          t('Appearance preview', 'Megjelenési előnézet'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          t(
            'Fixed sample time · app labels are English',
            'Rögzített mintaidő · az app feliratai angolok',
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (id, label) in [
              ('analog', t('Analog', 'Analóg')),
              ('digital', t('Digital', 'Digitális')),
              ('widget', 'Widget'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _view == id,
                onSelected: (_) => setState(() => _view = id),
              ),
            FilterChip(
              label: Text(t('Dark', 'Sötét')),
              selected: _dark,
              onSelected: (v) => setState(() => _dark = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (hour, en, hu) in [
              (6.0, 'Dawn', 'Hajnal'),
              (12.0, 'Noon', 'Dél'),
              (18.5, 'Dusk', 'Alkonyat'),
              (0.0, 'Night', 'Éjszaka'),
            ])
              ChoiceChip(
                label: Text(t(en, hu)),
                selected: _hour == hour,
                onSelected: (_) => setState(() => _hour = hour),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (validated != null)
          DropdownButtonFormField<String>(
            value: _face,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: t('Preview face', 'Előnézet számlapja'),
            ),
            items: [
              for (final f in validated.config.availableClockFaces)
                DropdownMenuItem(
                  value: f,
                  child: Text(
                    ClockFaceStyle.resolve(
                      f,
                      supported: validated.config.availableClockFaces,
                      defaultFace: validated.config.defaultClockFace,
                    ).label,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _face = v);
            },
          ),
        if (_view != 'widget')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Readability panels', 'Olvashatósági panelek')),
            value: _panels,
            onChanged: (v) => setState(() => _panels = v),
          ),
        if (_view == 'widget')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Transparent widget', 'Átlátszó widget')),
            value: _transparent,
            onChanged: (v) => setState(() => _transparent = v),
          ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              t(
                'Showing the last valid preview. Correct the highlighted configuration before saving.',
                'Az utolsó érvényes előnézet látható. Mentés előtt javítsd a jelzett beállítást.',
              ),
            ),
          ),
        if (skin == null)
          const SizedBox(
            height: 420,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_view == 'widget')
          CreatorWidgetPreview(
            key: ValueKey(
              '${validated!.revision}:$_face:$_dark:$_hour:$_transparent',
            ),
            package: validated,
            time: time,
            brightness: brightness,
            face: _face,
            transparent: _transparent,
          )
        else
          Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 430),
              height: 620,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFF516070), width: 2),
              ),
              child: Theme(
                data: ThemeService.getTheme(skin, brightness),
                child: PrimaryScrollController(
                  controller: _homeScroll,
                  child: ClockHomeView(
                    key: ValueKey(
                      '${validated!.revision}:$_face:$_view:$_dark:$_hour:$_panels',
                    ),
                    skin: skin,
                    preferences: DisplayPreferences(
                      componentVisibility: {
                        for (final c in ClockComponent.values)
                          c:
                              c != ClockComponent.locationMap &&
                              c != ClockComponent.locationSelector &&
                              c != ClockComponent.locationSettings &&
                              (c != ClockComponent.analogClock ||
                                  _view == 'analog'),
                      },
                      selectedClockFace: _face,
                      readabilityPanels: _panels,
                    ),
                    solarTime: time,
                    solarArc: SolarDayCalculator.previewArc(time),
                    localTime: time.add(const Duration(minutes: 44)),
                    locationTitle: 'Budapest · sample',
                    sourceLabel: 'PREVIEW',
                    coords: '47.5000° N · 19.0400° E',
                    offset: '−44 min from local time',
                    dropdownItems: const [],
                    dropdownValue: null,
                    onLocationChanged: (_) {},
                    onSettings: () {},
                    onLocationSettings: () {},
                    onRefresh: () {},
                    showAppBar: false,
                    fixedTime: true,
                    running: false,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
