// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'src/features/skin_creator/presentation/creator_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CreatorApp(initialLanguage: creatorLanguage(Uri.base)));
}

String creatorLanguage(Uri uri) {
  final explicit = uri.queryParameters['lang'];
  if (explicit == 'hu' || explicit == 'en') return explicit!;
  return uri.host == 'lampetia.vargajoe.hu' ? 'hu' : 'en';
}
