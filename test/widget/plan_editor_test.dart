import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import 'auth_flow_test.dart' show phoneSize;
import 'measure_flow_test.dart' show measureField, tapText;
import 'plan_helpers.dart';

Future<dynamic> openPlan(WidgetTester tester, {String room = 'Kelas XI-2'}) async {
  phoneSize(tester);
  final (s, _, _) = (await tester.runAsync(() => makeState()))!;
  await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
  await tester.pumpWidget(RuangScanApp(vms: s));
  await tester.pumpAndSettle();
  await tapText(tester, 'Gedung A');
  await tapText(tester, room);
  await tapText(tester, 'Mulai ukur manual');
  return s;
}

Future<void> typeWall(WidgetTester tester, int i, String v) async {
  await tapWall(tester, i);
  await tester.enterText(measureField('Panjang'), v);
  await tester.pump();
}

void main() {
  testWidgets('E02: draw an L by tapping corners, an off-axis tap becomes 45°', (tester) async {
    await openPlan(tester);
    await tapText(tester, 'Gambar sendiri');
    await tapText(tester, 'Mulai menggambar');
    expect(find.text('Ketuk tiap sudut ruangan, searah jarum jam.'), findsOneWidget);
    final box = find.byKey(const Key('sketch-canvas'));
    final tl = tester.getTopLeft(box), size = tester.getSize(box);
    Offset at(double fx, double fy) => tl + Offset(size.width * fx, size.height * fy);
    for (final p in [at(.1, .1), at(.9, .1), at(.9, .4), at(.5, .4), at(.5, .7), at(.1, .7)]) {
      await tester.tapAt(p);
      await tester.pump();
    }
    expect(find.text('6 sudut. Ketuk titik pertama untuk menutup.'), findsOneWidget);
    await tapText(tester, 'Urungkan');
    await tester.tapAt(at(.13, .66)); // a little off: snaps back onto the 90° line
    await tester.pump();
    await tester.tapAt(at(.1, .1)); // first point closes
    await tester.pumpAndSettle();
    expect(find.text('0 dari 6 dinding diukur'), findsOneWidget);
    final c = planCorners(tester);
    expect(c.length, 6);
    // Every wall runs straight along x or y.
    for (var i = 0; i < 6; i++) {
      final a = c[i], b = c[(i + 1) % 6];
      expect(a.x == b.x || a.y == b.y, isTrue, reason: 'D${i + 1}');
    }
  });

  testWidgets('E05: dragging a door moves it in 5 cm steps along its wall', (tester) async {
    final s = await openPlan(tester);
    await tapText(tester, 'Lanjut');
    await typeWall(tester, 0, '8');
    await typeWall(tester, 1, '6');
    await tapWall(tester, 0);
    await tapText(tester, 'Pintu');
    expect(find.text('Pintu di D1'), findsOneWidget);
    // Door centre is at 4,00 m. Drag it 2 m to the right.
    final from = planPoint(tester, 4000, 0);
    final to = planPoint(tester, 6000, 0);
    final g = await tester.startGesture(from);
    for (var k = 1; k <= 10; k++) {
      await g.moveTo(Offset.lerp(from, to, k / 10)!);
      await tester.pump();
    }
    expect(find.text('Menggeser pintu di D1'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('Pintu di D1'), findsOneWidget);
    final door = (s as dynamic).rooms.room('r-xi2').openings.single as Opening;
    expect(door.offsetMm % 50, 0);
    expect(door.offsetMm, closeTo(5550, 100));
    expect(tester.widget<TextField>(measureField('Jarak sisi kiri')).controller!.text, (door.offsetMm / 1000).toStringAsFixed(2).replaceAll('.', ','));
  });

  testWidgets('E08: all four walls measured with a 40 cm gap: warn, then keep it', (tester) async {
    await openPlan(tester);
    await tapText(tester, 'Lanjut');
    await typeWall(tester, 0, '8');
    await typeWall(tester, 1, '7,2');
    await typeWall(tester, 2, '8');
    await typeWall(tester, 3, '7,6');
    await closePanel(tester);
    expect(find.text('Ukuran tidak menutup, selisih 0,40 m'), findsOneWidget);
    expect(find.textContaining('(D2, D4)'), findsOneWidget);
    await tapText(tester, 'Lanjut');
    expect(find.text('Lantai, plafon, dan foto'), findsNothing);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tapText(tester, 'Tetap simpan dengan selisih');
    await tapText(tester, 'Lanjut');
    expect(find.text('Lantai, plafon, dan foto'), findsOneWidget);
  });

  testWidgets('E07: a corner set to 135° cuts the room; vents get a sill and height', (tester) async {
    final s = await openPlan(tester);
    await tapText(tester, 'Lanjut');
    await typeWall(tester, 0, '8');
    await typeWall(tester, 1, '6');
    await tapCorner(tester, 2);
    expect(find.text('Sudut D2 dan D3'), findsOneWidget);
    await tapText(tester, '135°');
    expect(find.text('Sudut ini dihitung dari sudut-sudut lain: 45°.'), findsNothing);
    await closePanel(tester);
    // Corner 0 takes up the difference and the room is no longer a rectangle.
    expect(planCorners(tester).any((p) => p.x != 0 && p.x != planCorners(tester)[1].x), isTrue);
    await tapWall(tester, 0);
    await tapText(tester, 'Ventilasi');
    expect(find.text('Ventilasi di D1'), findsOneWidget);
    expect(tester.widget<TextField>(measureField('Dari lantai')).controller!.text, '2,10');
    await tester.enterText(measureField('Tinggi'), '0,4');
    await tester.pump();
    await closePanel(tester);
    final vent = (s as dynamic).rooms.room('r-xi2').openings.single as Opening;
    expect(vent.span, (2100, 2500));
    expect(vent.type, OpeningType.ventilasi);
    expect(areaMm2(planCorners(tester)), greaterThan(0));
  });
}
