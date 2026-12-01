import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import 'auth_flow_test.dart' show phoneSize;
import 'plan_helpers.dart';

Finder measureField(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextField),
);

Future<void> tapText(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('B01-B05: balcony walls, a corner tiang and a raised floor area reach the preview', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    await tapText(tester, 'Gedung A');
    await tapText(tester, 'Kelas XI-2');
    await tapText(tester, 'Mulai ukur manual');
    await tapText(tester, 'Lanjut');
    await tapWall(tester, 0);
    await tester.enterText(measureField('Panjang'), '4');
    await tester.pump();
    await tapWall(tester, 1);
    await tester.enterText(measureField('Panjang'), '2');
    await tester.pump();

    // B01 in the wall panel: D3 becomes a railing, 1,10 m by default; D2 has no wall
    await tapWall(tester, 2);
    await tapText(tester, 'Pagar');
    expect(find.text('Tinggi pagar'), findsOneWidget);
    expect(tester.widget<TextField>(measureField('Tinggi pagar')).controller!.text, '1,10');
    await tapWall(tester, 1);
    await tapText(tester, 'Tanpa');

    // B03: a 0,30 tiang in the left corner of D3
    await tapWall(tester, 2);
    await tapText(tester, 'Tiang');
    expect(find.text('Tiang di D3'), findsOneWidget);
    await tester.enterText(measureField('Jarak sisi kiri'), '0');
    await tester.pump();
    expect(find.text('Ke tepi tiang. Sisi kanan jadi 3,70 m.'), findsOneWidget);
    await tester.enterText(measureField('Jarak dari D3'), '5');
    await tester.pump();
    expect(find.textContaining('Tiang keluar dari ruangan'), findsOneWidget);
    await tester.enterText(measureField('Jarak dari D3'), '0');
    await tester.pump();
    await closePanel(tester);
    await tapText(tester, 'Lanjut');

    // B04/B05: a raised area, default size, +0,15
    expect(find.text('Lantai, plafon, dan foto'), findsOneWidget);
    await tapText(tester, 'Tambah area lantai');
    expect(find.text('Area lantai'), findsOneWidget);
    await tapText(tester, 'Selesai');
    expect(find.text('Area 1'), findsOneWidget);
    expect(find.text('+0,15 m'), findsOneWidget);

    final r = s.rooms.room('r-xi2');
    expect(r.wallSpecs[2]!.kind, WallKind.pagar);
    expect(r.wallSpecs[2]!.heightMm, 1100);
    expect(r.wallSpecs[1]!.kind, WallKind.tanpa);
    // D3 runs right to left; its left end seen from inside is x 4000, so the column's centre is 150 from it.
    expect(r.pillars.single.centerMm, 150);
    expect(r.floorAreas.single.deltaMm, 150);
  });
}
