import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/measure/floor_area_screen.dart';
import 'package:ruangscan/views/theme/app_theme.dart';

import 'auth_flow_test.dart' show phoneSize;

const room = [Pt(0, 0), Pt(8000, 0), Pt(8000, 7200), Pt(0, 7200)];

Finder measureField(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextField),
);

/// Opens the editor from a button and keeps what it hands back.
Future<List<FloorAreaEdit?>> openEditor(WidgetTester tester, {FloorArea? area}) async {
  final results = <FloorAreaEdit?>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => results.add(
                await Navigator.of(ctx).push<FloorAreaEdit>(
                  MaterialPageRoute(
                    builder: (_) => FloorAreaScreen(corners: room, area: area),
                  ),
                ),
              ),
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('buka'));
  await tester.pumpAndSettle();
  return results;
}

Future<void> tapText(WidgetTester tester, String text) async {
  // The editor's list only builds rows near the screen: scroll until this one exists.
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('B05: new area starts in the middle, numbers can be typed, Selesai hands it back', (tester) async {
    phoneSize(tester);
    final res = await openEditor(tester);
    // 2,00 × 1,50 centred in 8,00 × 7,20: x 3,00, y 2,85
    expect(find.text('Dari D4 (kiri)'), findsOneWidget);
    expect(find.text('Dari D1 (atas)'), findsOneWidget);
    expect(tester.widget<TextField>(measureField('Dari D4 (kiri)')).controller!.text, '3,00');
    expect(tester.widget<TextField>(measureField('Dari D1 (atas)')).controller!.text, '2,85');

    await tester.enterText(measureField('Dari D1 (atas)'), '0');
    await tester.enterText(measureField('Panjang'), '3');
    await tester.enterText(measureField('Lebih tinggi'), '0,2');
    await tester.scrollUntilVisible(find.text('Nama area (boleh kosong)'), 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(
      find.descendant(
        of: find.ancestor(of: find.text('Nama area (boleh kosong)'), matching: find.byType(Column)).first,
        matching: find.byType(TextField),
      ),
      'Panggung depan',
    );
    await tapText(tester, 'Selesai');

    final a = res.single!.area!;
    expect(a.points, const [Pt(3000, 0), Pt(6000, 0), Pt(6000, 1500), Pt(3000, 1500)]);
    expect(a.deltaMm, 200);
    expect(a.name, 'Panggung depan');
  });

  testWidgets('B05: dragging the area moves it in 5 cm steps and stays in the room', (tester) async {
    phoneSize(tester);
    final res = await openEditor(tester);
    final centre = tester.getCenter(find.byKey(const ValueKey('floor-area-plan')));
    // Like a finger: a small move to start the drag, then far past the left wall.
    final g = await tester.startGesture(centre);
    await g.moveBy(const Offset(-30, 0));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(-60, 0));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(measureField('Dari D4 (kiri)')).controller!.text, '0,00');
    await tapText(tester, 'Turun');
    await tapText(tester, 'Selesai');
    final a = res.single!.area!;
    expect(a.points.first.x, 0);
    expect(a.points.every((p) => p.x % 50 == 0 && p.y % 50 == 0), isTrue);
    expect(a.deltaMm, -150);
  });

  testWidgets('B06: free shape, corners can be added back to a rectangle; outside the room is refused', (tester) async {
    phoneSize(tester);
    final res = await openEditor(tester);
    await tapText(tester, 'Ubah bentuk (tambah sudut)');
    expect(find.text('Sudut 3 dari 4'), findsOneWidget);
    await tester.enterText(measureField('Dari D4 (kiri)'), '8,5');
    await tester.pump();
    expect(find.textContaining('Maksimal'), findsOneWidget);
    await tapText(tester, 'Hapus sudut');
    expect(find.text('Sudut 3 dari 3'), findsOneWidget);
    await tapText(tester, 'Kembali ke persegi');
    expect(find.text('Panjang'), findsOneWidget);
    await tapText(tester, 'Selesai');
    expect(res.single!.area!.points.length, 4);
  });

  testWidgets('existing area: Hapus hands back a delete', (tester) async {
    phoneSize(tester);
    final res = await openEditor(tester, area: const FloorArea(points: [Pt(0, 0), Pt(1000, 0), Pt(1000, 1000), Pt(0, 1000)], deltaMm: 200));
    expect(find.text('Hapus'), findsOneWidget);
    await tapText(tester, 'Hapus');
    expect(res.single!.deleted, isTrue);
  });
}
