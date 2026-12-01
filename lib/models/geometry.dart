import 'dart:math' as math;

/// Plan geometry. Coordinates are millimetres, y grows downward (screen direction),
/// corners run clockwise on screen. Wall i goes from corner i to corner i+1 and is called D(i+1).
/// This is the same format the web editor uses (docs/spek-editor-web.md).
class Pt {
  const Pt(this.x, this.y);

  final int x;
  final int y;

  Map<String, int> toJson() => {'x': x, 'y': y};
  factory Pt.fromJson(Map<String, dynamic> j) => Pt(j['x'] as int, j['y'] as int);

  @override
  bool operator ==(Object other) => other is Pt && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Pt($x, $y)';
}

/// Twice the signed area. Positive = clockwise on screen (y down).
double _signed2(List<Pt> c) {
  var s = 0.0;
  for (var i = 0; i < c.length; i++) {
    final a = c[i], b = c[(i + 1) % c.length];
    s += a.x.toDouble() * b.y - b.x.toDouble() * a.y;
  }
  return s;
}

double areaMm2(List<Pt> c) => c.length < 3 ? 0 : _signed2(c).abs() / 2;

int wallLength(List<Pt> c, int i) {
  final a = c[i], b = c[(i + 1) % c.length];
  return math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2)).round();
}

List<int> wallLengths(List<Pt> c) => [for (var i = 0; i < c.length; i++) wallLength(c, i)];

int perimeterMm(List<Pt> c) => wallLengths(c).fold(0, (a, b) => a + b);

/// Bounding box size: (width along x, depth along y). Used for "8,00 × 7,20 m".
({int w, int h}) boundsSize(List<Pt> c) {
  final xs = c.map((p) => p.x), ys = c.map((p) => p.y);
  return (w: xs.reduce(math.max) - xs.reduce(math.min), h: ys.reduce(math.max) - ys.reduce(math.min));
}

/// Puts the polygon in clockwise order without changing the first corner.
List<Pt> clockwise(List<Pt> c) {
  if (c.length < 3 || _signed2(c) >= 0) return c;
  return [c.first, ...c.sublist(1).reversed];
}

/// Shifts the plan so its top-left bound sits at (0, 0).
List<Pt> normalize(List<Pt> c) {
  final minX = c.map((p) => p.x).reduce(math.min), minY = c.map((p) => p.y).reduce(math.min);
  return [for (final p in c) Pt(p.x - minX, p.y - minY)];
}

/// Plain-language side for a wall ("atas", "kanan"...), from its outward normal.
String wallSide(List<Pt> c, int i) {
  final a = c[i], b = c[(i + 1) % c.length];
  final nx = (b.y - a.y).toDouble(), ny = -(b.x - a.x).toDouble(); // outward for clockwise
  final ang = math.atan2(ny, nx) * 180 / math.pi; // 0 = right, -90 = up
  if (ang > -112.5 && ang < -67.5) return 'atas';
  if (ang > -22.5 && ang < 22.5) return 'kanan';
  if (ang > 67.5 && ang < 112.5) return 'bawah';
  if (ang > 157.5 || ang < -157.5) return 'kiri';
  return 'miring';
}

// ---------------------------------------------------------------------------
// Shape templates (M10a). Factory: one place that turns a shape + a few numbers into corners.

enum ShapeKind { rect, l, u, custom }

class ShapeTemplate {
  const ShapeTemplate(this.kind, this.name, this.fields, this.preview, [this.fieldWalls = const []]);

  final ShapeKind kind;
  final String name;

  /// Labels of the numbers the user fills in, in order.
  final List<String> fields;

  /// Outline for the option card, in arbitrary units.
  final List<Pt> preview;

  /// The wall (index in [ShapeFactory.build]'s corners) each field measures, for the M10b highlight.
  final List<int> fieldWalls;

  String get need => kind == ShapeKind.custom ? 'Ketuk tiap sudut' : '${preview.length} dinding';
}

class ShapeFactory {
  ShapeFactory._();

  static const templates = [
    ShapeTemplate(ShapeKind.rect, 'Persegi panjang', ['Panjang', 'Lebar'], [Pt(0, 0), Pt(40, 0), Pt(40, 30), Pt(0, 30)], [0, 3]),
    ShapeTemplate(
      ShapeKind.l,
      'Bentuk L',
      ['Panjang total', 'Lebar total', 'Panjang bagian bawah', 'Lebar bagian atas'],
      [Pt(0, 0), Pt(40, 0), Pt(40, 16), Pt(20, 16), Pt(20, 30), Pt(0, 30)],
      [0, 5, 4, 1],
    ),
    ShapeTemplate(
      ShapeKind.u,
      'Bentuk U',
      ['Panjang total', 'Lebar total', 'Lebar kaki kiri', 'Lebar kaki kanan', 'Dalam ceruk'],
      [Pt(0, 0), Pt(40, 0), Pt(40, 30), Pt(28, 30), Pt(28, 14), Pt(12, 14), Pt(12, 30), Pt(0, 30)],
      [0, 7, 6, 2, 3],
    ),
    ShapeTemplate(ShapeKind.custom, 'Gambar sendiri', [], []),
  ];

  static ShapeTemplate of(ShapeKind k) => templates.firstWhere((t) => t.kind == k);

  /// Checks that the numbers make a real shape. Returns a message, or null when fine.
  static String? problem(ShapeKind kind, List<int> v) {
    switch (kind) {
      case ShapeKind.rect:
        return null;
      case ShapeKind.l:
        if (v[2] >= v[0]) return 'Panjang bagian bawah harus lebih kecil dari panjang total.';
        if (v[3] >= v[1]) return 'Lebar bagian atas harus lebih kecil dari lebar total.';
        return null;
      case ShapeKind.u:
        if (v[2] + v[3] >= v[0]) return 'Kedua kaki terlalu lebar untuk panjang total.';
        if (v[4] >= v[1]) return 'Dalam ceruk harus lebih kecil dari lebar total.';
        return null;
      case ShapeKind.custom:
        return null;
    }
  }

  static List<Pt> build(ShapeKind kind, List<int> v) {
    switch (kind) {
      case ShapeKind.rect:
        return [Pt(0, 0), Pt(v[0], 0), Pt(v[0], v[1]), Pt(0, v[1])];
      case ShapeKind.l:
        final (a, b, c, d) = (v[0], v[1], v[2], v[3]);
        return [Pt(0, 0), Pt(a, 0), Pt(a, d), Pt(c, d), Pt(c, b), Pt(0, b)];
      case ShapeKind.u:
        final (a, b, left, right, depth) = (v[0], v[1], v[2], v[3], v[4]);
        final floor = b - depth;
        return [Pt(0, 0), Pt(a, 0), Pt(a, b), Pt(a - right, b), Pt(a - right, floor), Pt(left, floor), Pt(left, b), Pt(0, b)];
      case ShapeKind.custom:
        throw ArgumentError('Bentuk lain dibangun lewat PerimeterWalk');
    }
  }
}

// ---------------------------------------------------------------------------
// Perimeter walk (M10c, "Bentuk lain"): measure each wall and say where it turns.
// The last wall is computed, and the gap tells whether the numbers close the room.

class PerimeterWalk {
  PerimeterWalk(this.lengths, this.turns) : assert(lengths.length == turns.length);

  /// Wall lengths in mm, in the order walked.
  final List<int> lengths;

  /// Turn after each wall in degrees: +90 = right, -90 = left.
  /// The turn after the last entered wall is the direction of the computed closing wall.
  final List<double> turns;

  /// Corners before closing: start at (0,0) heading right (+x).
  List<Pt> get openCorners {
    final pts = <Pt>[const Pt(0, 0)];
    var x = 0.0, y = 0.0, heading = 0.0; // radians, 0 = +x, positive = clockwise on screen
    for (var i = 0; i < lengths.length; i++) {
      x += lengths[i] * math.cos(heading);
      y += lengths[i] * math.sin(heading);
      pts.add(Pt(x.round(), y.round()));
      heading += turns[i] * math.pi / 180;
    }
    return pts;
  }

  /// Can close once there are at least two walls (third is computed).
  bool get canClose => lengths.length >= 2;

  /// The room: the computed closing wall runs from the last point back to the start.
  /// The closing wall runs from the last point back to the start, so it is implicit in the polygon.
  /// If the walked walls already end at the start (within 1 cm), that duplicate point is dropped.
  List<Pt> get corners {
    final pts = openCorners;
    if (closingLengthMm <= 10) pts.removeLast();
    return normalize(clockwise(pts));
  }

  int get closingLengthMm {
    final p = openCorners.last;
    return math.sqrt(p.x.toDouble() * p.x + p.y.toDouble() * p.y).round();
  }

  /// When all turns are right angles, the closing wall should also run straight along x or y.
  /// The gap is how far it is off (mm). Non-right-angle rooms report 0.
  int get gapMm {
    if (turns.any((t) => t.abs() != 90)) return 0;
    final p = openCorners.last;
    return math.min(p.x.abs(), p.y.abs());
  }
}

/// Where a new opening of [widthMm] goes on a wall of [wallMm] (M10d): the middle if it is free,
/// otherwise the middle of the widest free gap that fits. Null when nothing fits.
/// [taken] = (start, end) of the openings already on that wall.
int? placeOpening(int wallMm, int widthMm, List<(int, int)> taken) {
  if (widthMm > wallMm) return null;
  bool free(int s) => taken.every((t) => s + widthMm <= t.$1 || s >= t.$2);
  final mid = (wallMm - widthMm) ~/ 2;
  if (free(mid)) return mid;
  final sorted = [...taken]..sort((a, b) => a.$1.compareTo(b.$1));
  var cursor = 0;
  (int, int)? best;
  for (final t in [...sorted, (wallMm, wallMm)]) {
    final gap = (cursor, t.$1);
    if (gap.$2 - gap.$1 >= widthMm && (best == null || gap.$2 - gap.$1 > best.$2 - best.$1)) best = gap;
    if (t.$2 > cursor) cursor = t.$2;
  }
  return best == null ? null : best.$1 + (best.$2 - best.$1 - widthMm) ~/ 2;
}

/// Rounds to the 5 cm grid used when dragging on the plan.
int snap50(num mm) => (mm / 50).round() * 50;

/// Even-odd test; points on the edge count as inside.
bool insidePolygon(Pt p, List<Pt> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    // On the edge?
    final cross = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
    if (cross == 0 && p.x >= math.min(a.x, b.x) && p.x <= math.max(a.x, b.x) && p.y >= math.min(a.y, b.y) && p.y <= math.max(a.y, b.y)) {
      return true;
    }
    if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) inside = !inside;
  }
  return inside;
}

/// Footprint of a column against wall [wall]: [centerMm] along the wall from its start, [insetMm] into
/// the room, [widthMm] along the wall, [depthMm] across it. Returns 4 corners in plan mm.
List<Pt> pillarFootprint(List<Pt> c, int wall, int centerMm, int insetMm, int widthMm, int depthMm) {
  final a = c[wall], b = c[(wall + 1) % c.length];
  final len = wallLength(c, wall).toDouble();
  final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
  final nx = -uy, ny = ux; // into the room for a clockwise plan (y down)
  Pt at(double along, double into) => Pt((a.x + ux * along + nx * into).round(), (a.y + uy * along + ny * into).round());
  final s0 = centerMm - widthMm / 2, s1 = centerMm + widthMm / 2;
  final d0 = insetMm.toDouble(), d1 = (insetMm + depthMm).toDouble();
  return [at(s0, d0), at(s1, d0), at(s1, d1), at(s0, d1)];
}
