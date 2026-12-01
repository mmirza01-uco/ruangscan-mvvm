import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';

void main() {
  testWidgets('two fingers zoom the plan, a wall tap still lands on the right wall, Lihat semua resets', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              child: PlanView(corners: const [Pt(0, 0), Pt(8000, 0), Pt(8000, 7200), Pt(0, 7200)], height: 300, onWallTap: taps.add),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(PlanView));
    final c = box.center;

    // Pinch out around the centre.
    final a = await tester.startGesture(c - const Offset(20, 0), pointer: 1);
    final b = await tester.startGesture(c + const Offset(20, 0), pointer: 2);
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(10, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(find.text('Lihat semua'), findsOneWidget);

    // Zoomed around the centre: the left wall is now off to the left, the plan's middle is still the middle.
    // Tapping just inside the box's left edge hits nothing; the room's centre-left wall moved out of view.
    await tester.tapAt(Offset(box.left + 4, c.dy));
    expect(taps, isEmpty);

    await tester.tap(find.text('Lihat semua'));
    await tester.pumpAndSettle();
    expect(find.text('Lihat semua'), findsNothing);

    // Back to the full plan: the left wall (D4) sits where it always did.
    final fit = PlanFit(const [Pt(0, 0), Pt(8000, 0), Pt(8000, 7200), Pt(0, 7200)], Size(box.width - 2, 300), pad: 44);
    await tester.tapAt(box.topLeft + const Offset(1, 1) + fit.at(0, 3600));
    expect(taps, [3]);
  });
}
