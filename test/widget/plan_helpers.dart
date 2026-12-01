import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/views/measure/plan_editor.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';

/// Where the plan editor draws [p] (mm) on screen, using the editor's own fit (pad 48, no zoom).
Offset planPoint(WidgetTester tester, double x, double y) {
  final box = find.byKey(const Key('plan-editor'));
  final c = tester.widget<PlanEditor>(find.byType(PlanEditor)).solution.corners;
  final fit = PlanFit(c, tester.getSize(box), pad: 48);
  return tester.getTopLeft(box) + fit.at(x, y);
}

List<Pt> planCorners(WidgetTester tester) => tester.widget<PlanEditor>(find.byType(PlanEditor)).solution.corners;

/// Taps the middle of wall [i] (0 = D1).
Future<void> tapWall(WidgetTester tester, int i) async {
  final c = planCorners(tester);
  final a = c[i], b = c[(i + 1) % c.length];
  await tester.tapAt(planPoint(tester, (a.x + b.x) / 2, (a.y + b.y) / 2));
  await tester.pumpAndSettle();
}

Future<void> tapCorner(WidgetTester tester, int i) async {
  final p = planCorners(tester)[i];
  await tester.tapAt(planPoint(tester, p.x.toDouble(), p.y.toDouble()));
  await tester.pumpAndSettle();
}

Future<void> closePanel(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Tutup'));
  await tester.pumpAndSettle();
}
