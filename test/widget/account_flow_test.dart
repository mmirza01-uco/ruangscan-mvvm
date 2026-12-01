import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import 'auth_flow_test.dart' show field, phoneSize;

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A01-A02: lupa password sends the link and shows the countdown', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.enterText(field('Email'), 'siti@email.com');
    await tapText(tester, 'Lupa password?');
    expect(find.text('Reset password'), findsOneWidget);

    await tapText(tester, 'Kirim link reset');
    expect(find.text('Cek email kamu'), findsOneWidget);
    expect(find.text('Kirim ulang (1:00)'), findsOneWidget);
    expect((s.session.auth as FakeAuthRepository).resetsSent, ['siti@email.com']);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Kirim ulang (0:57)'), findsOneWidget);
    await tapText(tester, 'Kembali ke Masuk');
    expect(find.text('Masuk ke RuangScan'), findsOneWidget);
  });

  testWidgets('A04 + A07 + A10: delete account from Profil lands on Masuk with a toast', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    await tapText(tester, 'Profil');
    expect(find.text('Email terverifikasi'), findsOneWidget);
    expect(find.text('Ganti password'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Hapus akun'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, 'Hapus akun');
    expect(find.text('Hapus akun permanen?'), findsOneWidget);
    await tapText(tester, 'Hapus akun permanen');
    expect(find.text('Tulis password untuk konfirmasi.'), findsOneWidget);

    await tester.enterText(field('Tulis password untuk konfirmasi'), 'ruangscan123');
    await tapText(tester, 'Hapus akun permanen');
    expect(find.text('Masuk ke RuangScan'), findsOneWidget);
    expect(find.text('Akun sudah dihapus.'), findsOneWidget);
  });

  testWidgets('A03: verify banner on home after sign-up, closable', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    final u = (await tester.runAsync(() => s.session.signUp(name: 'Siti', email: 'siti@email.com', password: 'rahasia123')))!;
    await tester.runAsync(() => s.session.startWith(u, type: WorkspaceType.personal));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi email kamu'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi email kamu'), findsNothing);
  });
}
