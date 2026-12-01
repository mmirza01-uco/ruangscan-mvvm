// Renders the main screens to PNG with the real fonts, for a visual check against the hi-fi.
// Run: flutter test test/screens --update-goldens   (writes test/screens/out/*.png)
// Not part of the normal suite: skipped unless RENDER=1.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import '../widget/measure_flow_test.dart' show measureField;
import '../widget/plan_helpers.dart';

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }

  const fonts = 'assets/fonts';
  await load('IBM Plex Sans', [
    '$fonts/IBMPlexSans-Regular.ttf',
    '$fonts/IBMPlexSans-Medium.ttf',
    '$fonts/IBMPlexSans-SemiBold.ttf',
    '$fonts/IBMPlexSans-Bold.ttf',
  ]);
  await load('IBM Plex Mono', ['$fonts/IBMPlexMono-Regular.ttf', '$fonts/IBMPlexMono-Bold.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  await load('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
}

void main() {
  final run = Platform.environment['RENDER'] == '1';

  testWidgets('render screens', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    }

    Future<void> tap(String t) async {
      // A long ListView only builds what is near the screen: scroll until it exists.
      final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable));
      if (find.text(t).evaluate().isEmpty) await tester.scrollUntilVisible(find.text(t), 300, scrollable: list.first);
      // Middle of the screen, clear of the footer bar.
      await Scrollable.ensureVisible(tester.element(find.text(t).last), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t).last);
      await tester.pumpAndSettle();
    }

    await shot('m04_beranda');
    await tap('SMA Averos');
    await shot('m06_workspace');
    await tester.tapAt(const Offset(195, 60));
    await tester.pumpAndSettle();
    await tap('Gedung A');
    await shot('m07_ruangan');
    await tap('Kelas XI-2');
    await shot('m08_cara');
    await tap('Mulai ukur manual');
    await tap('Gambar sendiri');
    await shot('e01_mulai');
    await tap('Bentuk L');
    await tap('Lanjut');
    await shot('e03_denah');
    Future<void> wall(int i, String v) async {
      await tapWall(tester, i);
      await tester.enterText(measureField('Panjang'), v);
      await tester.pump();
    }

    await wall(0, '8');
    await wall(1, '4');
    await wall(2, '3');
    await wall(3, '3,2');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('e04_dinding');
    await tapWall(tester, 0);
    await tap('Jendela');
    await tester.enterText(measureField('Jarak sisi kiri'), '2,8');
    await tester.pump();
    await tapWall(tester, 4);
    await tap('Pintu');
    await tester.enterText(measureField('Jarak sisi kiri'), '1');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('e06_pintu');
    await tapCorner(tester, 2);
    await shot('e07_sudut');
    await tap('90°');
    await wall(5, '7,6');
    await closePanel(tester);
    await shot('e08_selisih');
    await wall(5, '7,2');
    await closePanel(tester);
    await shot('e03_siap');
    await tap('Lanjut');
    await tester.enterText(measureField('Tinggi plafon'), '3,2');
    await tap('Foto D1');
    await tap('Foto D2');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('m10e_foto');
    await tap('Batal');
    await shot('s09_keluar');
    await tap('Lanjut mengukur');
    for (var i = 3; i <= 6; i++) {
      await tap('Foto D$i');
    }
    await tap('Simpan dan lihat pratinjau');
    await shot('m11_pratinjau');

    // Drawing a room by its corners
    await tester.runAsync(() => s.rooms.addRoom('p-a', 'Aula'));
    Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
    await tester.pumpAndSettle();
    await tap('Aula');
    await tap('Mulai ukur manual');
    await tap('Gambar sendiri');
    await tap('Mulai menggambar');
    final box = find.byKey(const Key('sketch-canvas'));
    final tl = tester.getTopLeft(box), size = tester.getSize(box);
    for (final (fx, fy) in [(.1, .1), (.9, .1), (.9, .4), (.6, .4), (.6, .6)]) {
      await tester.tapAt(tl + Offset(size.width * fx, size.height * fy));
      await tester.pump();
    }
    await shot('e02_gambar');

    // Upload queue with every status, offline
    await tester.runAsync(() async {
      s.network.online = false;
      final base = s.rooms.room('r-xii1');
      await s.rooms.saveRoom(
        base.copyWith(status: RoomStatus.gagal, corners: ShapeFactory.build(ShapeKind.rect, [7800, 7200]), error: 'Foto dinding D2 hilang.'),
      );
      await s.rooms.saveRoom(s.rooms.room('r-kim').copyWith(status: RoomStatus.menunggu, corners: ShapeFactory.build(ShapeKind.l, [10000, 8000, 6000, 3000])));
      await s.rooms.saveRoom(s.rooms.room('r-x2').copyWith(uploadedAt: DateTime.now()));
    });
    Navigator.of(tester.element(find.byType(Scaffold).last)).popUntil((r) => r.isFirst);
    await tester.pumpAndSettle();
    await tap('Unggah');
    await shot('m12_antrean');
    await tap('Properti');
    await shot('s06_offline');

    await tester.runAsync(() => s.workspaces.switchWorkspace('ws-rumah-demo'));
    await tester.pumpAndSettle();
    await shot('m05_pribadi');
    await tap('Tambah properti');
    await shot('s13_kuota');
  }, skip: !run);
}
