import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';

Finder field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextField),
);

void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('first launch shows onboarding, then sign-in', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState(onboarded: false)))!;
    await tester.pumpWidget(RuangScanApp(vms: s));
    expect(find.text('Ukur ruangan, foto, unggah'), findsOneWidget);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsWidgets);
  });

  testWidgets('login validates empty fields', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('wrong password shows banner, demo account lands on Properti', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.enterText(field('Email'), 'demo@ruangscan.id');
    await tester.enterText(field('Password'), 'salah-sekali');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Email atau password salah.'), findsOneWidget);

    await tester.enterText(field('Password'), 'ruangscan123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('3 properti ditugaskan kepadamu.'), findsOneWidget);
    expect(find.text('Gedung A'), findsOneWidget);
  });

  testWidgets('sign up as Organisasi lands on an empty workspace', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.tap(find.text('Daftar gratis'));
    await tester.pumpAndSettle();

    await tester.enterText(field('Nama'), 'Siti Rahma');
    await tester.enterText(field('Email'), 'siti@email.com');
    await tester.enterText(field('Password'), 'rahasia123');
    await tester.tap(find.text('Saya setuju dengan syarat dan'));
    await tester.ensureVisible(find.text('Buat akun').last);
    await tester.tap(find.text('Buat akun').last);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Mau dipakai untuk apa?'), findsOneWidget);

    await tester.tap(find.text('Organisasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut'));
    await tester.pump();
    expect(find.text('Nama organisasi wajib diisi.'), findsOneWidget);

    await tester.enterText(field('Nama organisasi'), 'Yayasan Contoh');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Yayasan Contoh'), findsOneWidget);
    expect(find.text('Belum ada properti'), findsOneWidget);
  });

  testWidgets('signed in without a workspace on this phone goes to Jenis akun', (tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() async {
      await s.session.signUp(name: 'Baru', email: 'baru@contoh.id', password: 'rahasia123');
      await s.session.signIn('baru@contoh.id', 'rahasia123');
    });
    await tester.pumpWidget(RuangScanApp(vms: s));
    expect(find.text('Jenis akun'), findsOneWidget);
  });
}
