import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';

void main() {
  test('new opening goes in the middle of the wall', () {
    expect(placeOpening(8000, 900, []), 3550);
  });

  test('middle taken: centre of the widest free gap', () {
    // window 2500-4500 covers the middle; gaps 0-2500 and 4500-8000 (wider)
    expect(placeOpening(8000, 900, [(2500, 4500)]), 4500 + (3500 - 900) ~/ 2);
  });

  test('no room or wider than the wall: null', () {
    expect(placeOpening(2000, 900, [(0, 1500)]), isNull);
    expect(placeOpening(800, 900, []), isNull);
  });

  test('right gap is the wall minus offset and width', () {
    const o = Opening(type: OpeningType.pintu, wall: 2, offsetMm: 6000, widthMm: 900);
    expect(o.rightGapMm(8000), 1100);
  });

  test('rooms saved before hinge/swing still load, new fields round-trip', () {
    final old = Opening.fromJson({'type': 'pintu', 'wall': 0, 'offset': 100, 'width': 900});
    expect(old.hinge, HingeSide.kanan);
    expect(old.swing, DoorSwing.masuk);
    final o = old.copyWith(hinge: HingeSide.kiri, swing: DoorSwing.keluar);
    final back = Opening.fromJson(o.toJson());
    expect(back.hinge, HingeSide.kiri);
    expect(back.swing, DoorSwing.keluar);
  });
}
