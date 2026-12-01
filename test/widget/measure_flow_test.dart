import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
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
  // A long ListView only builds what is near the screen: scroll until it exists.
  final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable));
  if (find.text(text).evaluate().isEmpty) await tester.scrollUntilVisible(find.text(text), 300, scrollable: list.first);
  // Middle of the screen, clear of the footer bar.
  await Scrollable.ensureVisible(tester.element(find.text(text).last), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('measure a rectangular room from home to upload queue', (tester) async {
    phoneSize(tester);
    final (s, _, up) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();

    // M04 → M07 → M08
    await tapText(tester, 'Gedung A');
    await tapText(tester, 'Kelas XI-2');
    expect(find.text('Pilih cara mengukur'), findsOneWidget);
    expect(find.text('Hanya iPhone dan iPad Pro yang punya LiDAR. HP ini tidak punya.'), findsOneWidget);
    await tapText(tester, 'Mulai ukur manual');

    // E01 → E03: the rectangle opens in the plan editor, nothing measured yet
    expect(find.text('Denah ruangan'), findsOneWidget);
    await tapText(tester, 'Lanjut');
    expect(find.text('0 dari 4 dinding diukur'), findsOneWidget);
    await tapText(tester, 'Lanjut');
    expect(find.text('Ukur dulu D1, D2.'), findsOneWidget);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pumpAndSettle();

    // E04: tap D1, type its length; D2 gets an odd number and a suggestion (S08)
    await tapWall(tester, 0);
    expect(find.text('Dinding D1'), findsOneWidget);
    await tester.enterText(measureField('Panjang'), '8');
    await tester.pump();
    await tapWall(tester, 1);
    expect(find.text('Dinding D2'), findsOneWidget);
    await tester.enterText(measureField('Panjang'), '72');
    await tester.pump();
    expect(find.text('72 m? Mungkin maksudnya 7,20 m.'), findsOneWidget);
    await tapText(tester, 'Pakai 7,20');
    await closePanel(tester);
    expect(find.text('2 dari 4 dinding diukur'), findsOneWidget);
    expect(find.text('D3, D4 dihitung dari yang lain.'), findsOneWidget);
    expect(planCorners(tester), const [Pt(0, 0), Pt(8000, 0), Pt(8000, 7200), Pt(0, 7200)]);

    // E04 → E06: a door on D3 lands in the middle; running past the end is refused
    await tapWall(tester, 2);
    expect(find.text('Dinding D3'), findsOneWidget);
    await tapText(tester, 'Pintu');
    expect(find.text('Pintu di D3'), findsOneWidget);
    expect(find.text('Sisi kanan jadi 3,55 m.'), findsOneWidget);
    await tester.enterText(measureField('Jarak sisi kiri'), '7,5');
    await tester.pump();
    expect(find.textContaining('melewati ujung dinding'), findsOneWidget);
    await tester.enterText(measureField('Jarak sisi kiri'), '6');
    await tester.pump();
    expect(find.text('Sisi kanan jadi 1,10 m.'), findsOneWidget);
    await tapText(tester, 'Sisi kanan');
    await tester.enterText(measureField('Jarak sisi kanan'), '0,5');
    await tester.pump();
    expect(find.text('Sisi kiri jadi 6,60 m.'), findsOneWidget);
    await tapText(tester, 'Kiri');
    await tapText(tester, 'Ke luar');
    await closePanel(tester);
    await tapText(tester, 'Lanjut');

    // M10e: height + four photos
    expect(find.text('Lantai, plafon, dan foto'), findsOneWidget);
    await tester.enterText(measureField('Tinggi plafon'), '3,2');
    for (var i = 1; i <= 4; i++) {
      await tapText(tester, 'Foto D$i');
    }
    final done = find.text('Minimal 1 foto per dinding. 4 dari 4 sudah ada.');
    await tester.scrollUntilVisible(
      done,
      -300,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
    );
    expect(done, findsOneWidget);
    await tapText(tester, 'Simpan dan lihat pratinjau');

    // M11 → upload
    expect(find.text('Pratinjau Kelas XI-2'), findsOneWidget);
    expect(find.text('1 pintu, 0 jendela'), findsOneWidget);
    await tapText(tester, 'Unggah');
    expect(find.text('Kelas XI-2 masuk antrean unggah'), findsOneWidget);

    final room = s.rooms.room('r-xi2');
    expect(room.status, RoomStatus.terunggah);
    expect(room.corners.length, 4);
    expect(room.heightMm, 3200);
    expect(up.sent, 1);
  });

  testWidgets('leaving mid-way keeps a draft (S09)', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    await tapText(tester, 'Gedung A');
    await tapText(tester, 'Kelas XI-3');
    await tapText(tester, 'Mulai ukur manual');
    await tapText(tester, 'Lanjut');
    await tapWall(tester, 0);
    await tester.enterText(measureField('Panjang'), '6');
    await tester.pump();
    await tapText(tester, 'Batal');
    expect(find.text('Keluar dari pengukuran?'), findsOneWidget);
    await tapText(tester, 'Simpan draf dan keluar');
    expect(s.rooms.room('r-xi3').status, RoomStatus.draf);
    expect(s.rooms.room('r-xi3').plan!.lengths.first, 6000);
  });

  testWidgets('offline: room waits in the queue, then sends', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();

    await tapText(tester, 'Profil');
    await tapText(tester, 'Mode offline (uji)');
    await tapText(tester, 'Properti');
    expect(find.textContaining('Offline sejak'), findsOneWidget);

    final r = s.rooms.room('r-xi1');
    await s.upload.queueUpload(r.copyWith(heightMm: 3200, photos: {0: 'a', 1: 'b', 2: 'c', 3: 'd'}));
    await tapText(tester, 'Unggah');
    expect(find.text('Menunggu sinyal'), findsOneWidget);

    s.network.online = true;
    await tester.pumpAndSettle();
    expect(s.rooms.room('r-xi1').status, RoomStatus.terunggah);
  });
}
