import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';

void main() {
  const room = [Pt(0, 0), Pt(4000, 0), Pt(4000, 2000), Pt(0, 2000)]; // balkon 4,00 × 2,00

  test('snap to 5 cm', () {
    expect(snap50(1234), 1250);
    expect(snap50(1224), 1200);
  });

  test('inside the room, edges count', () {
    expect(insidePolygon(const Pt(2000, 1000), room), isTrue);
    expect(insidePolygon(const Pt(4000, 1000), room), isTrue);
    expect(insidePolygon(const Pt(4100, 1000), room), isFalse);
  });

  test('pillar against D3 (bottom, runs right to left) sits inside the room', () {
    // D3 goes (4000,2000) -> (0,2000); left end seen from inside = x 4000.
    final f = pillarFootprint(room, 2, 150, 0, 300, 300); // corner column at the left end
    expect(f.every((p) => insidePolygon(p, room)), isTrue);
    expect(f.map((p) => p.x).reduce((a, b) => a > b ? a : b), 4000);
    expect(f.map((p) => p.y).reduce((a, b) => a < b ? a : b), 1700);
  });

  test('room JSON keeps wall types, pillars, floor areas; old rooms still load', () {
    const r = Room(
      id: 'r',
      propertyId: 'p',
      name: 'Balkon',
      corners: room,
      wallSpecs: {1: WallSpec(WallKind.rendah, 1000), 2: WallSpec(WallKind.pagar, 1100), 3: WallSpec(WallKind.tanpa)},
      pillars: [Pillar(wall: 2, centerMm: 150, widthMm: 300, depthMm: 300)],
      floorAreas: [
        FloorArea(points: [Pt(0, 0), Pt(1000, 0), Pt(1000, 500), Pt(0, 500)], deltaMm: -150, name: 'Area turun'),
      ],
    );
    final back = Room.fromJson(r.toJson());
    expect(back.wallSpecs[2]!.kind, WallKind.pagar);
    expect(back.wallSpecs[2]!.heightMm, 1100);
    expect(back.wallSpecs[3]!.heightMm, isNull);
    expect(back.pillars.single.centerMm, 150);
    expect(back.floorAreas.single.deltaMm, -150);
    expect(back.floorAreas.single.name, 'Area turun');

    final old = Room.fromJson({'id': 'r', 'propertyId': 'p', 'name': 'Lama', 'status': 'draf'});
    expect(old.wallSpecs, isEmpty);
    expect(old.pillars, isEmpty);
    expect(old.floorAreas, isEmpty);
  });
}
