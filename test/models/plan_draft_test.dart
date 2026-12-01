import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/plan_draft.dart';

void main() {
  const rect = [Pt(0, 0), Pt(4000, 0), Pt(4000, 3000), Pt(0, 3000)];
  const lShape = [Pt(0, 0), Pt(8000, 0), Pt(8000, 4000), Pt(5000, 4000), Pt(5000, 7200), Pt(0, 7200)];

  test('rectangle: two measured walls, the other two computed', () {
    final d = PlanDraft.fromSketch(rect);
    expect(d.solve().todo, [0, 1]);
    d.lengths[0] = 8000;
    expect(d.solve().todo, [1]); // D1 alone is not enough: D2 is still to measure
    d.lengths[0] = 8000;
    d.lengths[1] = 7200;
    final s = d.solve();
    expect(s.states, [WallState.measured, WallState.measured, WallState.computed, WallState.computed]);
    expect(s.corners, const [Pt(0, 0), Pt(8000, 0), Pt(8000, 7200), Pt(0, 7200)]);
    expect(s.ready, isTrue);
    expect(s.angles, [90, 90, 90, 90]);
  });

  test('L shape: four measured, D5 and D6 computed', () {
    final d = PlanDraft.fromSketch(lShape);
    for (final (i, v) in [(0, 8000), (1, 4000), (2, 3000), (3, 3200)]) {
      d.lengths[i] = v;
    }
    final s = d.solve();
    expect(s.computed, [4, 5]);
    expect(s.lengths, [8000, 4000, 3000, 3200, 5000, 7200]);
    expect(s.corners, lShape);
  });

  test('all walls measured: a small gap is spread, a big one warns on the walls along it', () {
    final d = PlanDraft.fromSketch(rect);
    d.lengths.setAll(0, [8000, 7200, 8030, 7200]);
    var s = d.solve();
    expect(s.gapMm, 30);
    expect(s.bigGap, isFalse);
    expect(s.ready, isTrue);
    expect(s.corners.length, 4);

    d.lengths[3] = 7600;
    s = d.solve();
    expect(s.gapMm, 401); // 3 cm along x, 40 cm along y
    expect(s.ready, isFalse);
    expect(s.warnWalls, {1, 3}); // the vertical walls
    d.acceptGap = true;
    expect(d.solve().ready, isTrue);
  });

  test('a cut corner at 135°: sketch angles snap to 45 and the room closes', () {
    final d = PlanDraft.fromSketch(const [Pt(0, 0), Pt(8000, 0), Pt(8000, 5200), Pt(6000, 7200), Pt(0, 7200)]);
    expect(d.angle(2), 135);
    expect(d.angle(3), 135);
    d.lengths[0] = 8000;
    d.lengths[1] = 5200;
    d.lengths[2] = 2828;
    final s = d.solve();
    expect(s.computed, [3, 4]);
    expect(s.lengths[3], closeTo(6000, 2));
    expect(s.lengths[4], closeTo(7200, 2));
  });

  test('an off-axis drawing becomes 45°, then the angle can be typed', () {
    // Drawn slightly off: 80° turn instead of 90.
    final d = PlanDraft.fromSketch(const [Pt(0, 0), Pt(4000, 0), Pt(4300, 3000), Pt(0, 3000)]);
    expect(d.angle(1), 90); // 95.7° rounds to 90
    d.angles[1] = 100;
    expect(d.angle(0), 80); // corner 0 takes up the difference
    expect(d.angle(1) + d.angle(2) + d.angle(3) + d.angle(0), 360);
  });

  test('numbers that cannot make the shape are reported', () {
    final d = PlanDraft.fromSketch(lShape);
    d.lengths.setAll(0, [8000, 4000, 9000, 3200]); // inner step longer than the whole room
    final s = d.solve();
    expect(s.problem, isNotNull);
    expect(s.ready, isFalse);
  });

  test('counter-clockwise drawing is turned clockwise', () {
    final d = PlanDraft.fromSketch(const [Pt(0, 0), Pt(0, 3000), Pt(4000, 3000), Pt(4000, 0)]);
    expect(d.angle(1), 90);
    expect(areaMm2(d.solve().corners), greaterThan(0));
    expect(d.headings.first, 0); // starts heading right
  });

  test('an existing room resumes with every wall measured and exact angles', () {
    final d = PlanDraft.measured(lShape);
    final s = d.solve();
    expect(s.measuredCount, 6);
    expect(s.gapMm, 0);
    expect(s.corners, lShape);
  });

  test('json round trip, inside a room too', () {
    final d = PlanDraft.fromSketch(rect)
      ..lengths[0] = 8000
      ..angles[2] = 135
      ..acceptGap = true;
    final back = PlanDraft.fromJson(d.toJson());
    expect(back.lengths, d.lengths);
    expect(back.angles, d.angles);
    expect(back.acceptGap, isTrue);
    final room = Room(id: 'r', propertyId: 'p', name: 'X', plan: d);
    expect(Room.fromJson(room.toJson()).plan!.lengths, [8000, null, null, null]);
  });

  test('vents carry their own height and sill', () {
    const v = Opening(type: OpeningType.ventilasi, wall: 0, offsetMm: 100, widthMm: 600);
    expect(v.span, (2100, 2400));
    final w = v.copyWith(sillMm: 2000, heightMm: 500);
    expect(Opening.fromJson(w.toJson()).span, (2000, 2500));
  });
}
