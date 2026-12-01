import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/plan_draft.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';

/// What is selected on the plan (hi-fi E04-E07). Select first, then the panel below edits it.
enum SelKind { wall, corner, opening, pillar }

typedef Sel = ({SelKind kind, int i});

/// The plan as the workplace (hi-fi board "Denah bebas"): tap a wall, a corner, a door or a column to
/// select it; drag a door or column along its wall (5 cm steps); two fingers zoom and move the plan.
class PlanEditor extends StatefulWidget {
  const PlanEditor({
    super.key,
    required this.solution,
    required this.openings,
    required this.pillars,
    required this.wallSpecs,
    required this.selected,
    required this.onSelect,
    required this.onMoveOpening,
    required this.onMovePillar,
    this.fromLeft = true,
    this.onDrag,
  });

  final PlanSolution solution;
  final List<Opening> openings;
  final List<Pillar> pillars;
  final Map<int, WallSpec> wallSpecs;
  final Sel? selected;
  final ValueChanged<Sel?> onSelect;
  final void Function(int index, int offsetMm) onMoveOpening;
  final void Function(int index, int centerMm) onMovePillar;

  /// Which side's distance is the filled label for a selected door or column.
  final bool fromLeft;

  /// True while a door or column is being dragged (the panel shrinks to a strip, E05).
  final ValueChanged<bool>? onDrag;

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _zoomAtStart = 1;
  Offset _panAtStart = Offset.zero, _focalAtStart = Offset.zero;
  Offset? _downAt;
  Sel? _dragging;
  Size _size = Size.zero;

  List<Pt> get _c => widget.solution.corners;

  @override
  void didUpdateWidget(PlanEditor old) {
    super.didUpdateWidget(old);
    if (old.solution.corners.length != _c.length) _reset();
  }

  void _reset() {
    _zoom = 1;
    _pan = Offset.zero;
  }

  PlanFit _fit() {
    final base = PlanFit(_c, _size, pad: 48);
    if (_zoom == 1 && _pan == Offset.zero) return base;
    return PlanFit.raw(_c, base.s * _zoom, base.ox * _zoom + _pan.dx, base.oy * _zoom + _pan.dy);
  }

  // ------------------------------------------------------------------ hit testing

  static double _segDist(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final l2 = ab.distanceSquared;
    if (l2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  (Offset, Offset) _openingEnds(PlanFit fit, Opening o) {
    final a = _c[o.wall], b = _c[(o.wall + 1) % _c.length];
    final len = math.max(1, wallLength(_c, o.wall)).toDouble();
    final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
    return (fit.at(a.x + ux * o.offsetMm, a.y + uy * o.offsetMm), fit.at(a.x + ux * (o.offsetMm + o.widthMm), a.y + uy * (o.offsetMm + o.widthMm)));
  }

  /// Items first (they sit on walls), then corners, then walls. Finger-sized tolerances.
  Sel? _hit(Offset p) {
    if (_c.length < 3) return null;
    final fit = _fit();
    Sel? best;
    var bestD = 22.0;
    for (var i = 0; i < widget.openings.length; i++) {
      final o = widget.openings[i];
      if (o.wall >= _c.length) continue;
      final (p1, p2) = _openingEnds(fit, o);
      final d = _segDist(p, p1, p2);
      if (d < bestD) (best, bestD) = ((kind: SelKind.opening, i: i), d);
    }
    for (var i = 0; i < widget.pillars.length; i++) {
      final pl = widget.pillars[i];
      if (pl.wall >= _c.length) continue;
      final f = pillarFootprint(_c, pl.wall, pl.centerMm, pl.insetMm, pl.widthMm, pl.depthMm);
      final cx = f.map((q) => q.x).reduce((a, b) => a + b) / 4, cy = f.map((q) => q.y).reduce((a, b) => a + b) / 4;
      final d = (fit.at(cx, cy) - p).distance;
      if (d < bestD) (best, bestD) = ((kind: SelKind.pillar, i: i), d);
    }
    if (best != null) return best;
    bestD = 22;
    for (var i = 0; i < _c.length; i++) {
      final d = (fit.o(_c[i]) - p).distance;
      if (d < bestD) (best, bestD) = ((kind: SelKind.corner, i: i), d);
    }
    if (best != null) return best;
    bestD = 28;
    for (var i = 0; i < _c.length; i++) {
      final d = _segDist(p, fit.o(_c[i]), fit.o(_c[(i + 1) % _c.length]));
      if (d < bestD) (best, bestD) = ((kind: SelKind.wall, i: i), d);
    }
    return best;
  }

  /// Distance along wall [wall] (mm from its start) of the screen point [p].
  double _along(int wall, Offset p) {
    final fit = _fit();
    final a = _c[wall], b = _c[(wall + 1) % _c.length];
    final len = math.max(1, wallLength(_c, wall)).toDouble();
    final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
    final mx = (p.dx - fit.ox) / fit.s, my = (p.dy - fit.oy) / fit.s;
    return (mx - a.x) * ux + (my - a.y) * uy;
  }

  // ------------------------------------------------------------------ gestures

  void _onStart(ScaleStartDetails d) {
    _zoomAtStart = _zoom;
    _panAtStart = _pan;
    _focalAtStart = d.localFocalPoint;
    _dragging = null;
    if (d.pointerCount == 1 && _downAt != null) {
      final h = _hit(_downAt!);
      if (h != null && (h.kind == SelKind.opening || h.kind == SelKind.pillar)) {
        _dragging = h;
        if (widget.selected != h) widget.onSelect(h);
        widget.onDrag?.call(true);
      }
    }
  }

  void _onUpdate(ScaleUpdateDetails d) {
    final drag = _dragging;
    if (drag != null && d.pointerCount == 1) {
      if (drag.kind == SelKind.opening) {
        final o = widget.openings[drag.i];
        final len = wallLength(_c, o.wall);
        final at = snap50(_along(o.wall, d.localFocalPoint) - o.widthMm / 2).clamp(0, math.max(0, len - o.widthMm)).toInt();
        if (at != o.offsetMm) widget.onMoveOpening(drag.i, at);
      } else {
        final p = widget.pillars[drag.i];
        final len = wallLength(_c, p.wall);
        final half = p.widthMm ~/ 2;
        final at = snap50(_along(p.wall, d.localFocalPoint)).clamp(half, math.max(half, len - half)).toInt();
        if (at != p.centerMm) widget.onMovePillar(drag.i, at);
      }
      return;
    }
    if (d.pointerCount < 2) {
      if (_zoom > 1) setState(() => _pan = _panAtStart + d.localFocalPoint - _focalAtStart);
      return;
    }
    final z = (_zoomAtStart * d.scale).clamp(1.0, 6.0);
    setState(() {
      _zoom = z;
      _pan = d.localFocalPoint - (_focalAtStart - _panAtStart) * (z / _zoomAtStart);
      if (z == 1) _pan = Offset.zero;
    });
  }

  void _onEnd(ScaleEndDetails d) {
    if (_dragging != null) widget.onDrag?.call(false);
    _dragging = null;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.divider),
        borderRadius: BorderRadius.circular(RsSize.radius),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          _size = Size(box.maxWidth, box.maxHeight);
          return Stack(
            children: [
              Listener(
                onPointerDown: (e) => _downAt = e.localPosition,
                child: GestureDetector(
                  onScaleStart: _onStart,
                  onScaleUpdate: _onUpdate,
                  onScaleEnd: _onEnd,
                  onTapUp: (d) => widget.onSelect(_hit(d.localPosition)),
                  child: CustomPaint(key: const Key('plan-editor'), size: _size, painter: _EditorPainter(widget, _fit(), _dragging)),
                ),
              ),
              if (_zoom > 1)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Material(
                    color: RsColors.surface,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: RsColors.border),
                      borderRadius: BorderRadius.circular(RsSize.radius),
                    ),
                    child: InkWell(
                      onTap: () => setState(_reset),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text('Lihat semua', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

enum _Tag { measured, computed, todo, active, warn, muted }

class _EditorPainter extends CustomPainter {
  _EditorPainter(this.w, this.fit, this.dragging);

  final PlanEditor w;
  final PlanFit fit;
  final Sel? dragging;

  List<Pt> get c => w.solution.corners;

  @override
  void paint(Canvas canvas, Size size) {
    if (c.length < 3) return;
    final s = w.solution;
    final sel = w.selected;
    canvas.drawPath(fit.path(), Paint()..color = RsColors.c50);

    // Walls the gap runs along, yellow behind (E08).
    for (final i in s.warnWalls) {
      if (s.acceptGap) break;
      canvas.drawLine(
        fit.o(c[i]),
        fit.o(c[(i + 1) % c.length]),
        Paint()
          ..color = RsColors.focus.withValues(alpha: 0.55)
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round,
      );
    }
    final activeWall = sel?.kind == SelKind.wall ? sel!.i : null;
    for (var i = 0; i < c.length; i++) {
      if (i == activeWall) continue;
      paintWall(canvas, fit.o(c[i]), fit.o(c[(i + 1) % c.length]), w.wallSpecs[i]?.kind ?? WallKind.penuh, RsColors.ink);
    }
    if (activeWall != null && activeWall < c.length) {
      final a = fit.o(c[activeWall]), b = fit.o(c[(activeWall + 1) % c.length]);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = RsColors.primary.withValues(alpha: 0.22)
          ..strokeWidth = 18
          ..strokeCap = StrokeCap.round,
      );
      paintWall(canvas, a, b, w.wallSpecs[activeWall]?.kind ?? WallKind.penuh, RsColors.primary, active: true);
    }

    for (var i = 0; i < w.openings.length; i++) {
      if (w.openings[i].wall >= c.length) continue;
      paintOpening(canvas, fit, c, w.openings[i], selected: sel?.kind == SelKind.opening && sel!.i == i);
    }
    for (var i = 0; i < w.pillars.length; i++) {
      final p = w.pillars[i];
      if (p.wall >= c.length) continue;
      final on = sel?.kind == SelKind.pillar && sel!.i == i;
      if (on) {
        final f = pillarFootprint(c, p.wall, p.centerMm, p.insetMm, p.widthMm, p.depthMm);
        final r = Path()..addPolygon([for (final q in f) fit.o(q)], true);
        canvas.drawPath(
          r,
          Paint()
            ..color = RsColors.focus
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8,
        );
      }
      paintPillar(canvas, fit, c, p);
    }

    // Corners: small dots say "tap me"; the selected one is yellow with its angle (E07).
    final selCorner = sel?.kind == SelKind.corner ? sel!.i : null;
    for (var i = 0; i < c.length; i++) {
      final a = s.angles[i];
      // Right angles (90°, and 270° inside an L) need no label; only slanted corners and the selected one.
      if (i == selCorner || (a % 90).abs() > 0.5 && (a % 90 - 90).abs() > 0.5) _angle(canvas, i, a, filled: i == selCorner);
    }
    for (var i = 0; i < c.length; i++) {
      final on = i == selCorner;
      canvas.drawCircle(fit.o(c[i]), on ? 10 : 5, Paint()..color = on ? RsColors.focus : RsColors.surface);
      canvas.drawCircle(
        fit.o(c[i]),
        on ? 10 : 5,
        Paint()
          ..color = RsColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    // Wall labels: typed (green outline), computed (grey), still to measure (dashed "D3 ?").
    final focusItem = sel?.kind == SelKind.opening || sel?.kind == SelKind.pillar ? sel : null;
    for (var i = 0; i < c.length; i++) {
      final a = c[i], b = c[(i + 1) % c.length];
      final len = wallLength(c, i);
      if (len == 0) continue;
      final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
      final out = Offset(uy, -ux);
      final span = _itemSpan(focusItem);
      if (span != null && span.$1 == i) {
        final (_, s0, s1) = span;
        final l1 = fit.at(a.x + ux * s0 / 2, a.y + uy * s0 / 2);
        final l2 = fit.at(a.x + ux * (s1 + len) / 2, a.y + uy * (s1 + len) / 2);
        final both = dragging != null;
        _label(canvas, l1 + out * 22, formatMeters(s0), both || w.fromLeft ? _Tag.active : _Tag.muted);
        _label(canvas, l2 + out * 22, formatMeters(len - s1), both || !w.fromLeft ? _Tag.active : _Tag.muted);
        continue;
      }
      final mid = fit.at((a.x + b.x) / 2, (a.y + b.y) / 2) + out * 22;
      final state = s.states[i];
      final warn = s.warnWalls.contains(i) && !s.acceptGap;
      final tag = i == activeWall
          ? _Tag.active
          : warn
          ? _Tag.warn
          : switch (state) {
              WallState.measured => _Tag.measured,
              WallState.computed => _Tag.computed,
              WallState.todo => _Tag.todo,
            };
      final text = state == WallState.todo && i != activeWall ? 'D${i + 1} ?' : formatMeters(s.lengths[i]);
      _label(canvas, mid, text, tag);
    }
  }

  /// (wall, start, end) in mm of the selected door or column, for the two side labels.
  (int, int, int)? _itemSpan(Sel? s) {
    if (s == null) return null;
    if (s.kind == SelKind.opening && s.i < w.openings.length) {
      final o = w.openings[s.i];
      return (o.wall, o.offsetMm, o.offsetMm + o.widthMm);
    }
    if (s.kind == SelKind.pillar && s.i < w.pillars.length) {
      final p = w.pillars[s.i];
      return (p.wall, p.centerMm - p.widthMm ~/ 2, p.centerMm + p.widthMm ~/ 2);
    }
    return null;
  }

  void _angle(Canvas canvas, int i, double deg, {required bool filled}) {
    final n = c.length;
    final v = fit.o(c[i]), prev = fit.o(c[(i - 1 + n) % n]), next = fit.o(c[(i + 1) % n]);
    final a0 = math.atan2(next.dy - v.dy, next.dx - v.dx);
    final a1 = math.atan2(prev.dy - v.dy, prev.dx - v.dx);
    // Interior side: from the next wall, sweep [deg] toward the previous wall (clockwise plan, y down).
    final sweep = deg * math.pi / 180;
    final dir = (((a1 - a0) % (2 * math.pi)) - sweep).abs() < 0.05 ? 1.0 : -1.0;
    const r = 24.0;
    final arc = Path()
      ..moveTo(v.dx, v.dy)
      ..arcTo(Rect.fromCircle(center: v, radius: r), a0, sweep * dir, false)
      ..close();
    if (filled) canvas.drawPath(arc, Paint()..color = RsColors.primarySoft);
    canvas.drawPath(
      arc,
      Paint()
        ..color = RsColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = filled ? 2 : 1.2,
    );
    final mid = a0 + sweep * dir / 2;
    final at = v + Offset(math.cos(mid), math.sin(mid)) * (r + 22);
    _label(canvas, at, '${deg.round()}°', filled ? _Tag.active : _Tag.measured, small: true);
  }

  void _label(Canvas canvas, Offset at, String text, _Tag tag, {bool small = false}) {
    final (bg, fg, border, dashed) = switch (tag) {
      _Tag.active => (RsColors.primary, Colors.white, null, false),
      _Tag.measured => (RsColors.surface, RsColors.primary, RsColors.primary, false),
      _Tag.computed => (RsColors.subtle, RsColors.ink2, null, false),
      _Tag.todo => (RsColors.surface, RsColors.ink2, RsColors.c500, true),
      _Tag.warn => (RsColors.warnSoft, RsColors.warn, RsColors.warn, false),
      _Tag.muted => (RsColors.surface, RsColors.ink2, RsColors.c500, true),
    };
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: kMono, fontSize: small ? 11 : 13, fontWeight: FontWeight.w700, color: fg),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = Rect.fromCenter(center: at, width: tp.width + 14, height: small ? 18 : 22);
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(2));
    canvas.drawRRect(rr, Paint()..color = bg);
    if (border != null) {
      final p = Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      if (dashed) {
        for (final m in (Path()..addRRect(rr)).computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 6) {
            canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), p);
          }
        }
      } else {
        canvas.drawRRect(rr, p);
      }
    }
    tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_EditorPainter old) => true;
}

// ---------------------------------------------------------------------------------------------
// E02 Gambar sudut: tap each corner; lines snap to 90°, an off-axis tap becomes 45°.

/// Sketch canvas in plan mm. Shows a 1 m dot grid over a 12 × 16 m area.
class SketchCanvas extends StatelessWidget {
  const SketchCanvas({super.key, required this.points, required this.onAdd, required this.onClose});

  final List<Pt> points;
  final ValueChanged<Pt> onAdd;
  final VoidCallback onClose;

  static const worldW = 12000, worldH = 16000, grid = 250;

  /// Where a tap at [p] (mm) lands: on the grid for the first corner, then along the nearest 45° direction.
  static Pt snapNext(List<Pt> pts, Pt p) {
    if (pts.isEmpty) return Pt((p.x / grid).round() * grid, (p.y / grid).round() * grid);
    final last = pts.last;
    final dx = (p.x - last.x).toDouble(), dy = (p.y - last.y).toDouble();
    final dir = (math.atan2(dy, dx) / (math.pi / 4)).round() * (math.pi / 4);
    final ux = math.cos(dir), uy = math.sin(dir);
    final len = math.max(grid, ((dx * ux + dy * uy) / grid).round() * grid);
    return Pt((last.x + ux * len).round(), (last.y + uy * len).round());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.divider),
        borderRadius: BorderRadius.circular(RsSize.radius),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          final fit = PlanFit(const [Pt(0, 0), Pt(worldW, 0), Pt(worldW, worldH), Pt(0, worldH)], size, pad: 12);
          return GestureDetector(
            onTapUp: (d) {
              final p = d.localPosition;
              if (points.length >= 3 && (fit.o(points.first) - p).distance < 28) return onClose();
              final mm = Pt(((p.dx - fit.ox) / fit.s).round(), ((p.dy - fit.oy) / fit.s).round());
              final next = snapNext(points, mm);
              if (points.isNotEmpty && next == points.last) return;
              onAdd(next);
            },
            child: CustomPaint(key: const Key('sketch-canvas'), size: size, painter: _SketchPainter(points, fit)),
          );
        },
      ),
    );
  }
}

class _SketchPainter extends CustomPainter {
  _SketchPainter(this.pts, this.fit);

  final List<Pt> pts;
  final PlanFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = RsColors.c300;
    for (var x = 0; x <= SketchCanvas.worldW; x += 1000) {
      for (var y = 0; y <= SketchCanvas.worldH; y += 1000) {
        canvas.drawCircle(fit.at(x.toDouble(), y.toDouble()), 1.3, dot);
      }
    }
    final wall = Paint()
      ..color = RsColors.ink
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.square;
    for (var i = 0; i + 1 < pts.length; i++) {
      canvas.drawLine(fit.o(pts[i]), fit.o(pts[i + 1]), wall);
    }
    if (pts.length >= 3) {
      // Where "Tutup ruangan" would close it.
      final a = fit.o(pts.last), b = fit.o(pts.first);
      final d = (b - a).distance;
      final dash = Paint()
        ..color = RsColors.primary
        ..strokeWidth = 3;
      for (var t = 0.0; t < d; t += 14) {
        canvas.drawLine(Offset.lerp(a, b, t / d)!, Offset.lerp(a, b, math.min(t + 8, d) / d)!, dash);
      }
    }
    for (var i = 0; i < pts.length; i++) {
      final first = i == 0 && pts.length >= 3;
      if (first) {
        canvas.drawCircle(fit.o(pts[i]), 16, Paint()..color = RsColors.primarySoft);
        canvas.drawCircle(
          fit.o(pts[i]),
          16,
          Paint()
            ..color = RsColors.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawCircle(fit.o(pts[i]), 5, Paint()..color = RsColors.primary);
      } else {
        canvas.drawCircle(fit.o(pts[i]), 5, Paint()..color = RsColors.surface);
        canvas.drawCircle(
          fit.o(pts[i]),
          5,
          Paint()
            ..color = RsColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SketchPainter old) => true;
}
