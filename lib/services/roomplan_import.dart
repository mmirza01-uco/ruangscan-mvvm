import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';

/// Turns a RoomPlan scan (Apple's CapturedRoom exported as JSON) into our plan format.
///
/// Each wall/door/window has `dimensions` [width, height, depth] in metres and a 4×4 `transform`
/// (column-major, 16 numbers or 4 columns). Column 0 is the wall's direction, column 3 its centre.
/// We read x and z as the floor plane (z toward the viewer = plan y downward).
///
/// Not tested against a real LiDAR device yet (none available); tested with sample data.
class RoomPlanImporter {
  const RoomPlanImporter();

  ({List<Pt> corners, List<Opening> openings, int heightMm}) parse(Map<String, dynamic> json) {
    final walls = [for (final w in json['walls'] as List) _Seg.of(w as Map<String, dynamic>)];
    if (walls.length < 3) throw const FormatException('Butuh minimal 3 dinding.');

    // Chain walls end to end: start with wall 0, keep picking the wall whose end is nearest.
    final order = <_Seg>[walls.first];
    final left = walls.sublist(1);
    while (left.isNotEmpty) {
      final end = order.last.b;
      left.sort((p, q) => math.min(p.a.dist(end), p.b.dist(end)).compareTo(math.min(q.a.dist(end), q.b.dist(end))));
      final next = left.removeAt(0);
      order.add(next.a.dist(end) <= next.b.dist(end) ? next : next.flipped);
    }
    // Corner i = where wall i-1 meets wall i (average of the two ends; scans rarely meet exactly).
    var corners = <Pt>[
      for (var i = 0; i < order.length; i++)
        _V((order[(i - 1 + order.length) % order.length].b.x + order[i].a.x) / 2, (order[(i - 1 + order.length) % order.length].b.y + order[i].a.y) / 2).mm,
    ];
    corners = clockwise(corners);
    final shift = _shiftOf(corners);
    corners = normalize(corners);

    final openings = <Opening>[];
    for (final (key, type) in [('doors', OpeningType.pintu), ('windows', OpeningType.jendela), ('openings', OpeningType.bukaan)]) {
      for (final o in (json[key] as List? ?? const [])) {
        final s = _Seg.of(o as Map<String, dynamic>);
        final c = _V((s.a.x + s.b.x) / 2, (s.a.y + s.b.y) / 2);
        // Nearest wall by distance from the opening's centre to the wall's line.
        var best = 0, bestD = double.infinity;
        for (var i = 0; i < corners.length; i++) {
          final d = _distToSeg(c, _V.of(corners[i]).plus(shift), _V.of(corners[(i + 1) % corners.length]).plus(shift));
          if (d < bestD) (best, bestD) = (i, d);
        }
        final a = _V.of(corners[best]).plus(shift), b = _V.of(corners[(best + 1) % corners.length]).plus(shift);
        final along = ((c.x - a.x) * (b.x - a.x) + (c.y - a.y) * (b.y - a.y)) / a.dist(b);
        final width = (s.len * 1000).round();
        openings.add(Opening(type: type, wall: best, offsetMm: math.max(0, (along * 1000 - width / 2).round()), widthMm: width));
      }
    }
    final height = (order.map((w) => w.height).reduce(math.max) * 1000).round();
    return (corners: corners, openings: openings, heightMm: height);
  }

  static _V _shiftOf(List<Pt> c) => _V(c.map((p) => p.x).reduce(math.min) / 1000, c.map((p) => p.y).reduce(math.min) / 1000);

  static double _distToSeg(_V p, _V a, _V b) {
    final l2 = math.pow(a.dist(b), 2);
    if (l2 == 0) return p.dist(a);
    final t = (((p.x - a.x) * (b.x - a.x) + (p.y - a.y) * (b.y - a.y)) / l2).clamp(0.0, 1.0);
    return p.dist(_V(a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)));
  }

  /// The sample scan bundled for demos and tests (an 8 × 7,2 m classroom).
  static Future<Map<String, dynamic>> loadSample() async {
    final raw = await rootBundle.loadString('assets/samples/roomplan_kelas.json');
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}

/// Metres, floor plane.
class _V {
  const _V(this.x, this.y);
  factory _V.of(Pt p) => _V(p.x / 1000, p.y / 1000);

  final double x, y;

  double dist(_V o) => math.sqrt(math.pow(x - o.x, 2) + math.pow(y - o.y, 2));
  _V plus(_V o) => _V(x + o.x, y + o.y);
  Pt get mm => Pt((x * 1000).round(), (y * 1000).round());
}

class _Seg {
  const _Seg(this.a, this.b, this.height);

  final _V a, b;
  final double height;

  double get len => a.dist(b);
  _Seg get flipped => _Seg(b, a, height);

  factory _Seg.of(Map<String, dynamic> j) {
    final d = [for (final v in j['dimensions'] as List) (v as num).toDouble()];
    final raw = j['transform'] as List;
    final m = raw.first is List
        ? [
            for (final col in raw)
              for (final v in col as List) (v as num).toDouble(),
          ]
        : [for (final v in raw) (v as num).toDouble()];
    // column-major: column k = m[4k .. 4k+3]
    final dir = _V(m[0], m[2]);
    final dl = dir.dist(const _V(0, 0));
    final ux = dir.x / dl, uz = dir.y / dl;
    final cx = m[12], cz = m[14];
    final h = d[0] / 2;
    return _Seg(_V(cx - ux * h, cz - uz * h), _V(cx + ux * h, cz + uz * h), d[1]);
  }
}
