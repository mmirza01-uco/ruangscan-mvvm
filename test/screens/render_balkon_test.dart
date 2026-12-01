// Renders the "Lantai dan balkon" screens (B01-B06) for a visual check. Skipped unless RENDER=1.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/main.dart';
import 'package:ruangscan/views/widgets/room_3d.dart';

import '../helpers.dart';
import '../widget/balcony_flow_test.dart' show measureField, tapText;
import 'render_screens_test.dart' show loadFonts;

void main() {
  final run = Platform.environment['RENDER'] == '1';

  testWidgets('render balcony + floor screens', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    Future<void> shot(String name) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    }

    await tapText(tester, 'Gedung A');
    await tapText(tester, 'Kelas XI-2');
    await tapText(tester, 'Mulai ukur manual');
    await tapText(tester, 'Lanjut');
    await tester.enterText(measureField('Panjang'), '4');
    await tester.enterText(measureField('Lebar'), '2');
    await tapText(tester, 'Lanjut');
    await tapText(tester, 'D2');
    await tapText(tester, 'Rendah');
    await tapText(tester, 'D4');
    await tapText(tester, 'Rendah');
    await tapText(tester, 'D3');
    await tapText(tester, 'Pagar');
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await shot('b01_jenis_dinding');
    await tapText(tester, 'Tiang');
    await tapText(tester, 'Pasang tiang di tengah D3');
    await tester.enterText(measureField('Jarak sisi kiri'), '0');
    await shot('b03_tiang');
    await tapText(tester, 'Selesai');
    await tapText(tester, 'Lanjut');
    await tapText(tester, 'Tambah area lantai');
    await shot('b05_area');
    await tapText(tester, 'Ubah bentuk (tambah sudut)');
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await shot('b06_area_bebas');
    await tapText(tester, 'Selesai');
    await shot('b04_langkah3');

    // 3D of the same balcony, straight from the saved room
    final r = s.rooms.room('r-xi2');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Room3DView(
              corners: r.corners,
              openings: r.openings,
              heightMm: 3000,
              wallSpecs: r.wallSpecs,
              pillars: r.pillars,
              floorAreas: r.floorAreas,
              height: 400,
            ),
          ),
        ),
      ),
    );
    await shot('b07_3d');
  }, skip: !run);
}
