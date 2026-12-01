import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';

/// M10b highlights the wall a field measures. That wall must have exactly the typed length.
void main() {
  final samples = {
    ShapeKind.rect: [8000, 7200],
    ShapeKind.l: [10000, 8000, 6000, 4000],
    ShapeKind.u: [12000, 9000, 3000, 2500, 4000],
  };
  for (final e in samples.entries) {
    test('${e.key.name}: each field lights up the wall it measures', () {
      final t = ShapeFactory.of(e.key);
      final corners = ShapeFactory.build(e.key, e.value);
      expect(t.fieldWalls.length, t.fields.length);
      for (var i = 0; i < t.fields.length; i++) {
        expect(wallLength(corners, t.fieldWalls[i]), e.value[i], reason: t.fields[i]);
      }
    });
  }
}
