import 'dart:math' as math;

import 'package:ruangscan/models/geometry.dart';

/// How a wall's length is known in the plan editor (hi-fi E03).
enum WallState { measured, computed, todo }

/// The plan editor's state (hi-fi board "Denah bebas", E01-E08).
///
/// The [sketch] gives the shape: drawn on the phone or taken from a template. Real sizes come from
/// typed [lengths] (null = not measured yet) and [angles] (interior angle at each corner, null = from the
/// sketch). Corner i sits between wall i-1 and wall i; wall i runs from corner i to corner i+1.
///
/// Closing the room: walking all walls must end where it started. That gives two equations, so two walls
/// can be computed from the rest (the last two that are not measured and not parallel). Corner 0's angle is
/// computed from the others the same way. When every wall is measured, the leftover is the gap: up to
/// [toleranceMm] it is spread over the walls quietly, more needs the user to re-measure or accept it.
class PlanDraft {
  PlanDraft({required this.sketch, List<int?>? lengths, List<double?>? angles, this.acceptGap = false, this.snap = true})
    : lengths = lengths ?? List<int?>.filled(sketch.length, null),
      angles = angles ?? List<double?>.filled(sketch.length, null);

  /// A drawn sketch or a template outline, in mm. Put in clockwise order, top-left at (0, 0).
  factory PlanDraft.fromSketch(List<Pt> pts) => PlanDraft(sketch: normalize(clockwise(pts)));

  /// An existing room (older drafts, LiDAR): every wall counts as measured and the angles are kept exact.
  factory PlanDraft.measured(List<Pt> corners) {
    final d = PlanDraft(sketch: corners, lengths: wallLengths(corners), snap: false);
    for (var i = 1; i < corners.length; i++) {
      d.angles[i] = d.sketchAngle(i);
    }
    return d;
  }

  /// Gaps up to this size are spread over the walls without asking.
  static const toleranceMm = 50;

  final List<Pt> sketch;
  final List<int?> lengths;
  final List<double?> angles;

  /// The user chose "Tetap simpan dengan selisih".
  bool acceptGap;

  /// Sketch angles round to 45°. Off for a room that came with exact corners.
  final bool snap;

  int get n => sketch.length;

  static double _norm180(double a) {
    var x = a % 360;
    if (x > 180) x -= 360;
    if (x <= -180) x += 360;
    return x;
  }

  static double _heading(Pt a, Pt b) => math.atan2((b.y - a.y).toDouble(), (b.x - a.x).toDouble()) * 180 / math.pi;

  double _snap(double a) => snap ? (a / 45).round() * 45.0 : a;

  /// Interior angle at corner [i] as drawn (snapped to 45° unless [snap] is off).
  double sketchAngle(int i) {
    final prev = sketch[(i - 1 + n) % n], cur = sketch[i], next = sketch[(i + 1) % n];
    final turn = _norm180(_heading(cur, next) - _heading(prev, cur));
    return _snap(180 - turn);
  }

  /// Interior angle at corner [i]. Corner 0 is computed so the angles add up to (n - 2) × 180.
  double angle(int i) {
    if (i != 0) return angles[i] ?? sketchAngle(i);
    var sum = 0.0;
    for (var k = 1; k < n; k++) {
      sum += angle(k);
    }
    return (n - 2) * 180 - sum;
  }

  /// Direction of each wall in degrees, 0 = +x, positive = clockwise on screen (y down).
  List<double> get headings {
    final h = <double>[_snap(_heading(sketch[0], sketch[1 % n]))];
    for (var i = 1; i < n; i++) {
      h.add(h[i - 1] + 180 - angle(i));
    }
    return h;
  }

  PlanSolution solve() {
    final h = headings;
    final u = [for (final d in h) (math.cos(d * math.pi / 180), math.sin(d * math.pi / 180))];
    final sk = wallLengths(sketch);
    final measured = [
      for (var i = 0; i < n; i++)
        if (lengths[i] != null) i,
    ];
    final open = [
      for (var i = 0; i < n; i++)
        if (lengths[i] == null) i,
    ];
    var skM = 0, lenM = 0;
    for (final i in measured) {
      skM += sk[i];
      lenM += lengths[i]!;
    }
    final scale = skM == 0 ? 1.0 : lenM / skM;
    final len = [for (var i = 0; i < n; i++) (lengths[i] ?? sk[i] * scale).toDouble()];
    final states = [for (var i = 0; i < n; i++) lengths[i] != null ? WallState.measured : WallState.todo];
    String? problem;

    final a0 = angle(0);
    if (n < 3) {
      problem = 'Ruangan butuh minimal 3 dinding.';
    } else if (a0 <= 0 || a0 >= 360) {
      problem = 'Sudut-sudutnya tidak cocok. Periksa sudut yang diubah.';
    }

    (double, double) sumExcept(Set<int> skip) {
      var x = 0.0, y = 0.0;
      for (var i = 0; i < n; i++) {
        if (skip.contains(i)) continue;
        x += len[i] * u[i].$1;
        y += len[i] * u[i].$2;
      }
      return (x, y);
    }

    // Two computed walls: the last pair of open walls that are not parallel.
    (int, int)? pair;
    for (var j = open.length - 1; j >= 1 && pair == null; j--) {
      for (var k = j - 1; k >= 0; k--) {
        final p = u[open[k]], q = u[open[j]];
        if ((p.$1 * q.$2 - p.$2 * q.$1).abs() > 0.2) {
          pair = (open[k], open[j]);
          break;
        }
      }
    }

    var rx = 0.0, ry = 0.0; // what is left over after walking every wall
    if (pair != null) {
      final (a, b) = pair;
      final (sx, sy) = sumExcept({a, b});
      final ua = u[a], ub = u[b];
      final det = ua.$1 * ub.$2 - ua.$2 * ub.$1;
      final la = (-sx * ub.$2 + ub.$1 * sy) / det;
      final lb = (-ua.$1 * sy + sx * ua.$2) / det;
      states[a] = states[b] = WallState.computed;
      if (la < 100 || lb < 100) {
        problem ??= 'Ukurannya tidak cocok dengan bentuk ini. Periksa angka dan sudutnya.';
        final (x, y) = sumExcept({});
        (rx, ry) = (x, y);
      } else {
        len[a] = la;
        len[b] = lb;
      }
    } else if (open.isNotEmpty) {
      final j = open.last;
      final (sx, sy) = sumExcept({j});
      final lj = -(sx * u[j].$1 + sy * u[j].$2);
      states[j] = WallState.computed;
      if (lj < 100) {
        problem ??= 'Ukurannya tidak cocok dengan bentuk ini. Periksa angka dan sudutnya.';
      } else {
        len[j] = lj;
      }
      final (x, y) = sumExcept({});
      (rx, ry) = (x, y);
    } else {
      final (x, y) = sumExcept({});
      (rx, ry) = (x, y);
    }

    final todo = states.contains(WallState.todo);
    final gap = todo ? 0 : math.sqrt(rx * rx + ry * ry).round();

    // Walk the walls, spreading the leftover in proportion to the distance walked.
    final total = len.fold(0.0, (a, b) => a + b);
    final pts = <Pt>[];
    var x = 0.0, y = 0.0, walked = 0.0;
    for (var i = 0; i < n; i++) {
      final k = total == 0 ? 0 : walked / total;
      pts.add(Pt((x - rx * k).round(), (y - ry * k).round()));
      x += len[i] * u[i].$1;
      y += len[i] * u[i].$2;
      walked += len[i];
    }

    final warn = <int>{};
    if (gap > toleranceMm) {
      final g = math.sqrt(rx * rx + ry * ry);
      for (var i = 0; i < n; i++) {
        if ((u[i].$1 * rx + u[i].$2 * ry).abs() / g > 0.5) warn.add(i);
      }
    }

    return PlanSolution(
      corners: n < 3 ? pts : normalize(pts),
      lengths: [for (var i = 0; i < n; i++) lengths[i] ?? len[i].round()],
      states: states,
      angles: [for (var i = 0; i < n; i++) angle(i)],
      gapMm: gap,
      warnWalls: warn,
      problem: problem,
      acceptGap: acceptGap,
    );
  }

  Map<String, dynamic> toJson() => {
    'sketch': [for (final p in sketch) p.toJson()],
    'lengths': lengths,
    'angles': angles,
    'acceptGap': acceptGap,
    'snap': snap,
  };

  factory PlanDraft.fromJson(Map<String, dynamic> j) => PlanDraft(
    sketch: [for (final p in j['sketch'] as List) Pt.fromJson(p as Map<String, dynamic>)],
    lengths: [for (final l in j['lengths'] as List) l as int?],
    angles: [for (final a in j['angles'] as List) (a as num?)?.toDouble()],
    acceptGap: j['acceptGap'] as bool? ?? false,
    snap: j['snap'] as bool? ?? true,
  );
}

class PlanSolution {
  const PlanSolution({
    required this.corners,
    required this.lengths,
    required this.states,
    required this.angles,
    required this.gapMm,
    required this.warnWalls,
    required this.problem,
    required this.acceptGap,
  });

  /// The room as it would be saved: clockwise, top-left at (0, 0).
  final List<Pt> corners;

  /// Shown length per wall: typed, computed, or an estimate from the sketch (for walls still to measure).
  final List<int> lengths;
  final List<WallState> states;
  final List<double> angles;

  /// How far the measured walls miss closing the room. 0 while some walls are still to measure.
  final int gapMm;

  /// Walls that run along the gap: the likely place of a wrong number.
  final Set<int> warnWalls;
  final String? problem;
  final bool acceptGap;

  List<int> get todo => [
    for (var i = 0; i < states.length; i++)
      if (states[i] == WallState.todo) i,
  ];
  List<int> get computed => [
    for (var i = 0; i < states.length; i++)
      if (states[i] == WallState.computed) i,
  ];
  int get measuredCount => states.where((s) => s == WallState.measured).length;

  bool get bigGap => gapMm > PlanDraft.toleranceMm;

  /// Everything known and closing (or the gap accepted): "Lanjut" can go on.
  bool get ready => problem == null && todo.isEmpty && (!bigGap || acceptGap);
}
