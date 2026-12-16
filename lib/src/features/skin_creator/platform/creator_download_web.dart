// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// The creator targets Flutter JavaScript web, using the browser download flow
// rather than a platform-limited file-system permission API.
// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';

bool _unsaved = false;
bool _listening = false;

void markCreatorUnsaved(bool value) {
  _unsaved = value;
  if (_listening) return;
  _listening = true;
  html.window.onBeforeUnload.listen((event) {
    if (_unsaved) {
      event.preventDefault();
      (event as html.BeforeUnloadEvent).returnValue = '';
    }
  });
}

void downloadCreatorFile(Uint8List bytes, String name) {
  final url = html.Url.createObjectUrlFromBlob(
    html.Blob([bytes], 'application/zip'),
  );
  final link = html.AnchorElement(href: url)..download = name;
  html.document.body!.append(link);
  link.click();
  link.remove();
  // Keep the object URL alive while mobile browsers begin their download.
  Future<void>.delayed(const Duration(minutes: 1), () {
    html.Url.revokeObjectUrl(url);
  });
}

void leaveCreator() => html.window.location.assign('/');

void openCreatorSource({required bool hungarian}) {
  html.AnchorElement(href: hungarian ? '/hu/#source' : '/en/#source')
    ..target = '_blank'
    ..rel = 'noopener noreferrer'
    ..click();
}
