import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/main.dart';

import '../helpers.dart';
import 'auth_flow_test.dart' show phoneSize;

/// View → ViewModel → Repository for property update and delete (admin of MTs Sains Algebra).
void main() {
  Future<void> openProperty(WidgetTester tester) async {
    phoneSize(tester);
    final (s, _, _) = (await tester.runAsync(() => makeState()))!;
    await tester.runAsync(() => s.session.signIn('demo@ruangscan.id', 'ruangscan123'));
    await tester.runAsync(() => s.workspaces.switchWorkspace('ws-algebra'));
    await tester.pumpWidget(RuangScanApp(vms: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gedung utama'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu properti'));
    await tester.pumpAndSettle();
  }

  testWidgets('rename a property from the ⋮ menu', (tester) async {
    await openProperty(tester);
    await tester.tap(find.text('Ubah nama properti'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Gedung Utama MTs');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Gedung Utama MTs'), findsOneWidget);
    expect(find.text('Nama properti diganti.'), findsOneWidget);
  });

  testWidgets('delete a property: confirm, back to home, no errors while the list closes', (tester) async {
    await openProperty(tester);
    await tester.tap(find.text('Hapus properti'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus Gedung utama?'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Hapus properti').hitTestable().first, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada properti'), findsOneWidget);
  });
}
