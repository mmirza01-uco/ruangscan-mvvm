import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';

bool isClockwise(List<Pt> c) {
  var s = 0.0;
  for (var i = 0; i < c.length; i++) {
    final a = c[i], b = c[(i + 1) % c.length];
    s += a.x * b.y - b.x * a.y;
  }
  return s > 0;
}

void main() {
  group('ShapeFactory', () {
    test('rectangle 8 × 7,2 m', () {
      final c = ShapeFactory.build(ShapeKind.rect, [8000, 7200]);
      expect(c.length, 4);
      expect(areaMm2(c), 57.6e6);
      expect(perimeterMm(c), 30400);
      expect(isClockwise(c), isTrue);
      expect(wallSide(c, 0), 'atas');
      expect(wallSide(c, 1), 'kanan');
      expect(wallSide(c, 2), 'bawah');
      expect(wallSide(c, 3), 'kiri');
    });

    test('L shape: area is the big box minus the cut corner', () {
      final c = ShapeFactory.build(ShapeKind.l, [10000, 8000, 6000, 3000]);
      expect(c.length, 6);
      expect(areaMm2(c), 10000 * 8000 - 4000 * 5000);
      expect(isClockwise(c), isTrue);
    });

    test('U shape: area is the box minus the notch', () {
      final c = ShapeFactory.build(ShapeKind.u, [12000, 8000, 3000, 3000, 5000]);
      expect(c.length, 8);
      expect(areaMm2(c), 12000 * 8000 - 6000 * 5000);
      expect(isClockwise(c), isTrue);
    });

    test('impossible numbers are explained', () {
      expect(ShapeFactory.problem(ShapeKind.l, [5000, 5000, 6000, 1000]), isNotNull);
      expect(ShapeFactory.problem(ShapeKind.u, [5000, 5000, 3000, 3000, 1000]), isNotNull);
      expect(ShapeFactory.problem(ShapeKind.l, [10000, 8000, 6000, 3000]), isNull);
    });
  });

  group('PerimeterWalk', () {
    test('three walls of a rectangle: the fourth is computed, no gap', () {
      final w = PerimeterWalk([8000, 7200, 8000], [90, 90, 90]);
      expect(w.closingLengthMm, 7200);
      expect(w.gapMm, 0);
      expect(areaMm2(w.corners), 57.6e6);
      expect(isClockwise(w.corners), isTrue);
    });

    test('walking left (counter-clockwise) is turned clockwise', () {
      final w = PerimeterWalk([4000, 3000, 4000], [-90, -90, -90]);
      expect(isClockwise(w.corners), isTrue);
      expect(areaMm2(w.corners), 12e6);
      expect(w.corners.every((p) => p.x >= 0 && p.y >= 0), isTrue);
    });

    test('a typo shows up as a gap', () {
      final w = PerimeterWalk([8000, 7200, 7800], [90, 90, 90]);
      expect(w.gapMm, 200);
    });

    test('entering every wall drops the duplicate start point', () {
      final w = PerimeterWalk([5000, 4000, 5000, 4000], [90, 90, 90, 90]);
      expect(w.corners.length, 4);
    });

    test('non-right angles report no gap check', () {
      final w = PerimeterWalk([5000, 4000], [120, 120]);
      expect(w.gapMm, 0);
      expect(w.corners.length, 3);
    });
  });
}
