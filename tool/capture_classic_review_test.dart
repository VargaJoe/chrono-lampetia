// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

// Review-only native Flutter proposals. Does not alter the production Classic.
// flutter test --no-pub tool/capture_classic_review_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/theme_service.dart';

import '../test/helpers/m2_home_fixture.dart';
import '../test/helpers/m2_test_harness.dart';

final _output = Directory('docs/design/classic');

Future<void> _capture(WidgetTester tester, String name, Key key) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '${_output.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _sheet(
  String name,
  List<String> files,
  List<String> labels,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFF172334), BlendMode.src);
  for (var i = 0; i < files.length; i++) {
    final codec = await ui.instantiateImageCodec(
      await File('${_output.path}/${files[i]}.png').readAsBytes(),
    );
    final image = (await codec.getNextFrame()).image;
    final origin = Offset((i % 2) * 410.0 + 10, (i ~/ 2) * 890.0 + 36);
    final label = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: labels[i],
        style: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 16,
          color: Colors.white,
        ),
      ),
    )..layout();
    label.paint(canvas, origin - const Offset(0, 26));
    label.dispose();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      origin & const Size(390, 844),
      Paint(),
    );
    codec.dispose();
    image.dispose();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(820, 890 * (files.length / 2).ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(
    '${_output.path}/$name.png',
  ).writeAsBytes(bytes!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
}

void main() {
  setUpAll(() async {
    await _output.create(recursive: true);
    await loadM2Fonts();
    // Georgia is the CURRENT Windows system face, not a bundled Android font.
    // Load it only for the explicitly labelled Windows baseline capture.
    await (FontLoader('Georgia')..addFont(
      File(
        'C:/Windows/Fonts/georgia.ttf',
      ).readAsBytes().then(ByteData.sublistView),
    )).load();
    await ThemeService.loadJsonSkins();
  });
  setUp(() {
    // This opt-in flutter_test harness deliberately lives outside test/.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
  });
  for (final dark in [false, true]) {
    testWidgets('current Classic Windows baseline dark=$dark', (tester) async {
      await pumpM2Home(
        tester,
        skin: AppSkin.classic,
        brightness: dark ? Brightness.dark : Brightness.light,
        fixedTime: false,
        solarTime: DateTime.utc(2026, 6, 21, 10, 10),
        localTime: DateTime(2026, 6, 21, 9, 35, 4),
        locationTitle: 'Budapest – public reference',
        preferences: m2Preferences(showMap: false, readabilityPanels: false),
      );
      await _capture(
        tester,
        'current-${dark ? 'dark' : 'light'}',
        const ValueKey('m2-capture'),
      );
      expect(tester.takeException(), isNull);
    });
    for (final warm in [false, true]) {
      testWidgets('Classic native concept warm=$warm dark=$dark', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('proposal'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: _ClassicProposal(warm: warm, dark: dark),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _capture(
          tester,
          'concept-${warm ? 'b' : 'a'}-${dark ? 'dark' : 'light'}',
          const ValueKey('proposal'),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('comparison boards', (tester) async {
    await tester.runAsync(() async {
      await _sheet(
        'current-pair',
        ['current-light', 'current-dark'],
        ['Current Classic / Windows light', 'Current Classic / Windows dark'],
      );
      await _sheet(
        'concept-01-comparison',
        [
          'concept-a-light',
          'concept-b-light',
          'concept-a-dark',
          'concept-b-dark',
        ],
        [
          'A / Cobalt Porcelain',
          'B / Ivory and Brass',
          'A / Night palette',
          'B / Night palette',
        ],
      );
    });
  });
}

class _ClassicProposal extends StatelessWidget {
  final bool warm, dark;
  const _ClassicProposal({required this.warm, required this.dark});
  @override
  Widget build(BuildContext context) {
    final bg =
        dark
            ? const Color(0xFF101C2B)
            : warm
            ? const Color(0xFFF3F0E7)
            : const Color(0xFFF3F6F8);
    final ink = dark ? const Color(0xFFF0EADD) : const Color(0xFF243D58);
    final accent =
        warm
            ? (dark ? const Color(0xFFD0B88A) : const Color(0xFF8D6F3E))
            : (dark ? const Color(0xFF91B7D8) : const Color(0xFF2D5E89));
    Text line(String value, double size, {Color? color, double spacing = 0}) =>
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Figtree',
            fontSize: size,
            color: color ?? ink,
            letterSpacing: spacing,
          ),
        );
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (final icon in [
                    Icons.brightness_6_outlined,
                    Icons.settings_outlined,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: .3),
                          ),
                        ),
                        child: Icon(icon, color: ink, size: 23),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: 300,
                height: 300,
                child: CustomPaint(
                  painter: _ClassicDial(warm: warm, dark: dark),
                ),
              ),
              const SizedBox(height: 30),
              Text(
                '10:10:00',
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontSize: 49,
                  fontVariations: const [
                    ui.FontVariation('wght', 420),
                    ui.FontVariation('opsz', 49),
                  ],
                  color: ink,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 10),
              line('SOLAR TIME', 12, color: accent, spacing: 2.3),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: accent.withValues(alpha: .35),
                    width: .7,
                  ),
                ),
                child: line('+00:34:56', 15, color: accent),
              ),
              const SizedBox(height: 16),
              line('Local  09:35:04', 15),
              const SizedBox(height: 8),
              line('47.50°N   19.04°E', 12, color: ink.withValues(alpha: .65)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color:
                      dark
                          ? const Color(0xFF1B2A3B)
                          : Colors.white.withValues(alpha: .7),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: accent.withValues(alpha: .2)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on_outlined, color: accent, size: 20),
                    const SizedBox(width: 9),
                    Expanded(child: line('Budapest – public reference', 13)),
                    Icon(Icons.expand_more, color: accent),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassicDial extends CustomPainter {
  final bool warm, dark;
  _ClassicDial({required this.warm, required this.dark});
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), r = size.shortestSide * .475;
    final ivory =
        dark
            ? const Color(0xFF192B3D)
            : warm
            ? const Color(0xFFFFFAED)
            : const Color(0xFFFFFEFB);
    final metal = warm ? const Color(0xFFAA8C56) : const Color(0xFF63839C);
    final ink = dark ? const Color(0xFFE2E4DD) : const Color(0xFF2D465E);
    final blue = dark ? const Color(0xFFA2C6DE) : const Color(0xFF28557B);
    canvas.drawShadow(
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
      Colors.black.withValues(alpha: .28),
      10,
      true,
    );
    canvas.drawCircle(center, r, Paint()..color = ivory);
    for (final spec in [(1.0, 2.0), (.978, .6), (.93, .45)]) {
      canvas.drawCircle(
        center,
        r * spec.$1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = spec.$2
          ..color = metal.withValues(alpha: .8),
      );
    }
    Offset at(double angle, double length) =>
        center + Offset(math.cos(angle), math.sin(angle)) * length;
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30 - math.pi / 2;
      canvas.drawLine(
        at(angle, r * (i % 5 == 0 ? .84 : .88)),
        at(angle, r * .91),
        Paint()
          ..color = ink.withValues(alpha: i % 5 == 0 ? .85 : .45)
          ..strokeWidth = i % 5 == 0 ? 1.4 : .6,
      );
    }
    const romans = [
      'XII',
      'I',
      'II',
      'III',
      'IV',
      'V',
      'VI',
      'VII',
      'VIII',
      'IX',
      'X',
      'XI',
    ];
    for (var i = 0; i < 12; i++) {
      final text = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: warm ? romans[i] : '${i == 0 ? 12 : i}',
          style: TextStyle(
            color: ink,
            fontFamily: 'Fraunces',
            fontSize: warm ? 17 : 20,
            fontVariations: const [
              ui.FontVariation('wght', 420),
              ui.FontVariation('opsz', 22),
            ],
          ),
        ),
      )..layout();
      final position = at(i * math.pi / 6 - math.pi / 2, r * .73);
      text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
    void hand(double angle, double length, double width) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final path =
          Path()
            ..moveTo(0, -length)
            ..lineTo(width * .55, -length * .54)
            ..quadraticBezierTo(width, -length * .3, width * .5, 9)
            ..lineTo(-width * .5, 9)
            ..quadraticBezierTo(
              -width,
              -length * .3,
              -width * .55,
              -length * .54,
            )
            ..close();
      canvas.drawShadow(path, Colors.black.withValues(alpha: .22), 1, true);
      canvas.drawPath(path, Paint()..color = blue);
      canvas.drawLine(
        Offset(0, -length * .88),
        const Offset(0, 4),
        Paint()
          ..color = dark ? Colors.white38 : Colors.white54
          ..strokeWidth = .7,
      );
      if (warm) {
        canvas.drawCircle(
          Offset(0, -length * .72),
          width * 1.25,
          Paint()..color = blue,
        );
        canvas.drawCircle(
          Offset(0, -length * .72),
          width * .65,
          Paint()..color = ivory,
        );
      }
      canvas.restore();
    }

    hand((10 + 10 / 60) * math.pi / 6, r * .48, 4.5);
    hand(10 * math.pi / 30, r * .69, 2.9);
    canvas.drawLine(
      center + const Offset(0, 19),
      center - Offset(0, r * .8),
      Paint()
        ..color = metal
        ..strokeWidth = .8,
    );
    canvas.drawCircle(center, 4, Paint()..color = metal);
    canvas.drawCircle(center, 1.8, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(_ClassicDial oldDelegate) =>
      oldDelegate.warm != warm || oldDelegate.dark != dark;
}
