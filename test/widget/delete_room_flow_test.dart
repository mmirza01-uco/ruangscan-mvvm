import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import 'auth_flow_test.dart' show phoneSize;

void main() {
  testWidgets('H01 + H03: pemilik swipes a room away after confirming', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.runAsync(() => s.workspaces.switchWorkspace('ws-rumah-demo'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Kamar 1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Kamar 1?'), findsOneWidget);
    expect(find.textContaining('ikut hilang dari web app'), findsOneWidget); // it was uploaded

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Kamar 1'), findsOneWidget); // cancelled: still there

    await tester.drag(find.text('Kamar 1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus ruangan'));
    await tester.pumpAndSettle();
    expect(find.text('Kamar 1'), findsNothing);
    expect(find.text('Kamar 1 dihapus.'), findsOneWidget);
  });

  testWidgets('H04: petugas sees only Hapus hasil ukur on a draft, and no swipe', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gedung A'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Kelas X-1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hapus Kelas X-1'), findsNothing); // uploaded: no swipe for petugas

    // A draft: swipe clears the measurement, the row stays
    await tester.drag(find.text('Kelas XI-1'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Hapus hasil ukur Kelas XI-1?'), findsOneWidget);
    await tester.tap(find.text('Hapus hasil ukur'));
    await tester.pumpAndSettle();
    expect(find.text('Kelas XI-1'), findsOneWidget);
    expect(find.text('Hasil ukur Kelas XI-1 dihapus.'), findsOneWidget);
    expect(s.rooms.room('r-xi1').corners, isEmpty);

    await tester.tap(find.text('Kelas X-1')); // uploaded → preview
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lainnya'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus ruangan'), findsNothing);
    expect(find.text('Hapus hasil ukur'), findsNothing);
    expect(find.text('Sudah terunggah. Hanya admin yang bisa menghapus.'), findsOneWidget);
  });
}
