import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';

/// Small outline of a room for list rows. Empty = not measured yet (dashed square).
class MiniPlan extends StatelessWidget {
  const MiniPlan(this.corners, {super.key, this.size = 48});

  final List<Pt> corners;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.divider),
        borderRadius: BorderRadius.circular(RsSize.radius),
      ),
      padding: const EdgeInsets.all(6),
      child: CustomPaint(painter: _MiniPainter(corners)),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.c);

  final List<Pt> c;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RsColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (c.length < 3) {
      paint.color = RsColors.c500;
      _dashedRect(canvas, Offset.zero & size, paint);
      return;
    }
    final fit = PlanFit(c, size, pad: 1);
    canvas.drawPath(fit.path(), paint);
  }

  void _dashedRect(Canvas canvas, Rect r, Paint p) {
    for (final (a, b) in [(r.topLeft, r.topRight), (r.topRight, r.bottomRight), (r.bottomRight, r.bottomLeft), (r.bottomLeft, r.topLeft)]) {
      final len = (b - a).distance;
      for (var t = 0.0; t < len; t += 6) {
        canvas.drawLine(Offset.lerp(a, b, t / len)!, Offset.lerp(a, b, math.min(t + 3, len) / len)!, p);
      }
    }
  }

  @override
  bool shouldRepaint(_MiniPainter old) => old.c != c;
}

/// Scales plan mm into a box, keeping proportions, centred. Shared with the floor-area editor.
class PlanFit {
  PlanFit(this.c, Size size, {double pad = 40}) {
    final b = boundsSize(c);
    final w = math.max(b.w, 1).toDouble(), h = math.max(b.h, 1).toDouble();
    s = math.min((size.width - pad * 2) / w, (size.height - pad * 2) / h);
    final minX = c.map((p) => p.x).reduce(math.min), minY = c.map((p) => p.y).reduce(math.min);
    ox = (size.width - w * s) / 2 - minX * s;
    oy = (size.height - h * s) / 2 - minY * s;
  }

  /// Same fit, already scaled and moved (the floor-area editor's pinch zoom).
  PlanFit.raw(this.c, this.s, this.ox, this.oy);

  final List<Pt> c;
  late final double s, ox, oy;

  Offset o(Pt p) => Offset(ox + p.x * s, oy + p.y * s);
  Offset at(double x, double y) => Offset(ox + x * s, oy + y * s);

  Path path() {
    final p = Path()..moveTo(o(c.first).dx, o(c.first).dy);
    for (final q in c.skip(1)) {
      p.lineTo(o(q).dx, o(q).dy);
    }
    return p..close();
  }
}

/// The 2D plan in the measuring flow (M10b, M10c, M10d): walls, wall lengths, openings, area.
/// [activeWall] is drawn green with a filled label. [open] = a perimeter still being walked (not closed).
/// Two fingers zoom (1-6x) and move the plan; lines and labels stay their normal size. "Lihat semua" resets.
class PlanView extends StatefulWidget {
  const PlanView({
    super.key,
    required this.corners,
    this.openings = const [],
    this.activeWall,
    this.open = false,
    this.showArea = true,
    this.showLabels = true,
    this.height = 220,
    this.onWallTap,
    this.focus,
    this.focusFromLeft = true,
    this.faded = false,
    this.wallSpecs = const {},
    this.pillars = const [],
    this.floorAreas = const [],
    this.numbered = false,
    this.doneWalls = const {},
  });

  /// Labels show the wall number (D1, D2, ...) instead of the length: the photo step.
  final bool numbered;

  /// With [numbered]: walls already done (photographed) get a grey label.
  final Set<int> doneWalls;

  final Map<int, WallSpec> wallSpecs;
  final List<Pillar> pillars;
  final List<FloorArea> floorAreas;

  /// Numbers not complete yet: the other walls go light grey, the active wall stays at full strength.
  final bool faded;

  /// M10d2: the opening being placed. Its wall shows the two side lengths instead of the full length,
  /// the side being measured filled. Left = the wall's start, seen from inside.
  final Opening? focus;
  final bool focusFromLeft;

  final List<Pt> corners;
  final List<Opening> openings;
  final int? activeWall;
  final bool open;
  final bool showArea;
  final bool showLabels;
  final double height;
  final ValueChanged<int>? onWallTap;

  @override
  State<PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends State<PlanView> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  double _zoomAtStart = 1;
  Offset _panAtStart = Offset.zero, _focalAtStart = Offset.zero;

  @override
  void didUpdateWidget(PlanView old) {
    super.didUpdateWidget(old);
    // A different outline (new wall walked, other shape) refits from scratch.
    if (old.corners.length != widget.corners.length) _reset();
  }

  void _reset() {
    _zoom = 1;
    _pan = Offset.zero;
  }

  void _onStart(ScaleStartDetails d) {
    _zoomAtStart = _zoom;
    _panAtStart = _pan;
    _focalAtStart = d.localFocalPoint;
  }

  void _onUpdate(ScaleUpdateDetails d) {
    if (d.pointerCount < 2) {
      // One finger only moves a zoomed plan; vertical drags still scroll the page (they win the gesture first).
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

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Container(
      height: w.height,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.divider),
        borderRadius: BorderRadius.circular(RsSize.radius),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, w.height);
          final painter = _PlanPainter(
            w.corners,
            w.openings,
            w.activeWall,
            w.open,
            w.showArea,
            w.showLabels,
            w.focus,
            w.focusFromLeft,
            w.faded,
            w.wallSpecs,
            w.pillars,
            w.floorAreas,
            _zoom,
            _pan,
            numbered: w.numbered,
            doneWalls: w.doneWalls,
          );
          return Stack(
            children: [
              GestureDetector(
                onScaleStart: w.corners.length < 2 ? null : _onStart,
                onScaleUpdate: w.corners.length < 2 ? null : _onUpdate,
                onTapUp: w.onWallTap == null || w.corners.length < 3
                    ? null
                    : (d) {
                        final hit = painter.nearestWall(d.localPosition, size);
                        if (hit != null) w.onWallTap!(hit);
                      },
                child: CustomPaint(size: size, painter: painter),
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

class _PlanPainter extends CustomPainter {
  _PlanPainter(
    this.c,
    this.openings,
    this.active,
    this.open,
    this.showArea,
    this.showLabels,
    this.focus,
    this.focusFromLeft,
    this.faded,
    this.specs,
    this.pillars,
    this.areas,
    this.zoom,
    this.pan, {
    this.numbered = false,
    this.doneWalls = const {},
  });

  final bool numbered;
  final Set<int> doneWalls;
  final double zoom;
  final Offset pan;

  /// The fitted plan, then the pinch zoom on top.
  PlanFit _fit(Size size) {
    final base = PlanFit(c, size, pad: 44);
    if (zoom == 1 && pan == Offset.zero) return base;
    return PlanFit.raw(c, base.s * zoom, base.ox * zoom + pan.dx, base.oy * zoom + pan.dy);
  }

  final Map<int, WallSpec> specs;
  final List<Pillar> pillars;
  final List<FloorArea> areas;

  final bool faded;

  final Opening? focus;
  final bool focusFromLeft;

  final List<Pt> c;
  final List<Opening> openings;
  final int? active;
  final bool open;
  final bool showArea;
  final bool showLabels;

  int get wallCount => open ? c.length - 1 : c.length;

  int? nearestWall(Offset p, Size size) {
    final fit = _fit(size);
    int? best;
    var bestD = 28.0; // finger-sized tolerance
    for (var i = 0; i < wallCount; i++) {
      final a = fit.o(c[i]), b = fit.o(c[(i + 1) % c.length]);
      final d = _segDist(p, a, b);
      if (d < bestD) (best, bestD) = (i, d);
    }
    return best;
  }

  static double _segDist(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final l2 = ab.distanceSquared;
    if (l2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (c.length < 2) {
      // Nothing walked yet: just the start dot.
      final dot = Paint()..color = RsColors.ink;
      canvas.drawCircle(size.center(Offset.zero), 7, dot);
      return;
    }
    final fit = _fit(size);
    if (!open && showArea) {
      canvas.drawPath(fit.path(), Paint()..color = RsColors.c50);
    }
    for (final f in areas) {
      paintFloorArea(canvas, fit, f);
    }
    // Active wall: a light green band behind a thicker green line, drawn last so it sits on top.
    // Dark green and near-black ink alone are too close to tell apart at a glance.
    for (var i = 0; i < wallCount; i++) {
      if (i == active) continue;
      final a = fit.o(c[i]), b = fit.o(c[(i + 1) % c.length]);
      paintWall(canvas, a, b, specs[i]?.kind ?? WallKind.penuh, faded ? RsColors.c300 : RsColors.ink);
    }
    if (active != null && active! < wallCount) {
      final a = fit.o(c[active!]), b = fit.o(c[(active! + 1) % c.length]);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = RsColors.primary.withValues(alpha: 0.22)
          ..strokeWidth = 18
          ..strokeCap = StrokeCap.round,
      );
      paintWall(canvas, a, b, specs[active!]?.kind ?? WallKind.penuh, RsColors.primary, active: true);
    }
    // Height of low walls and railings, small and inside the room.
    for (final e in specs.entries) {
      if (!e.value.kind.hasHeight || e.key >= wallCount || e.value.heightMm == null) continue;
      final a = c[e.key], b = c[(e.key + 1) % c.length];
      final len = wallLength(c, e.key);
      if (len == 0) continue;
      final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
      final mid = fit.at((a.x + b.x) / 2, (a.y + b.y) / 2);
      // Far enough in that it clears the length label outside the wall, on side walls too.
      final along = Offset(ux, uy) * (fit.s * len * 0.25).clamp(0.0, 40.0);
      _tag(canvas, mid + Offset(-uy, ux) * 18 + along, 'h ${formatM(e.value.heightMm!)}');
    }
    if (open) {
      // The computed closing wall, dashed.
      final a = fit.o(c.last), b = fit.o(c.first);
      final len = (b - a).distance;
      final dash = Paint()
        ..color = RsColors.c500
        ..strokeWidth = 2.5;
      for (var t = 0.0; t < len; t += 11) {
        canvas.drawLine(Offset.lerp(a, b, t / len)!, Offset.lerp(a, b, math.min(t + 6, len) / len)!, dash);
      }
      canvas.drawCircle(fit.o(c.first), 7, Paint()..color = RsColors.ink);
    }

    for (final o in openings) {
      if (o.wall >= wallCount) continue;
      paintOpening(canvas, fit, c, o);
    }

    for (final p in pillars) {
      if (p.wall >= wallCount) continue;
      paintPillar(canvas, fit, c, p);
    }

    // Wall length labels outside each wall.
    final placed = <Rect>[]; // numbered labels so far: a clash moves the next one inside the room
    for (var i = 0; showLabels && i < wallCount; i++) {
      final a = c[i], b = c[(i + 1) % c.length];
      final len = wallLength(c, i);
      if (len == 0) continue;
      final mid = fit.at((a.x + b.x) / 2, (a.y + b.y) / 2);
      final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
      final out = Offset(uy, -ux); // outward for clockwise
      if (numbered) {
        var at = mid + out * 16;
        Rect box(Offset o) => Rect.fromCenter(center: o, width: 40, height: 24);
        if (placed.any((r) => r.overlaps(box(at)))) at = mid - out * 16;
        placed.add(box(at));
        _label(canvas, at, 'D${i + 1}', active: i == active, muted: i != active && doneWalls.contains(i));
        continue;
      }
      final f = focus;
      if (f != null && f.wall == i) {
        // The two pieces of wall either side of the opening.
        final l1 = fit.at(a.x + ux * f.offsetMm / 2, a.y + uy * f.offsetMm / 2);
        final r0 = f.offsetMm + f.widthMm;
        final l2 = fit.at(a.x + ux * (r0 + len) / 2, a.y + uy * (r0 + len) / 2);
        _label(canvas, l1 + out * 22, formatMeters(f.offsetMm), active: focusFromLeft, muted: !focusFromLeft);
        _label(canvas, l2 + out * 22, formatMeters(len - r0), active: !focusFromLeft, muted: focusFromLeft);
        continue;
      }
      _label(canvas, mid + out * 22, formatMeters(len), active: i == active);
    }
    if (!open && showArea && c.length >= 3) {
      final tp = TextPainter(
        text: TextSpan(
          text: formatArea(areaMm2(c)),
          style: const TextStyle(fontFamily: kMono, fontSize: 14, color: RsColors.ink2),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final centre = fit.at(c.map((p) => p.x).reduce((a, b) => a + b) / c.length, c.map((p) => p.y).reduce((a, b) => a + b) / c.length);
      tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _tag(Canvas canvas, Offset at, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(fontFamily: kMono, fontSize: 10, fontWeight: FontWeight.w600, color: RsColors.ink2),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = Rect.fromCenter(center: at, width: tp.width + 8, height: 16);
    canvas.drawRect(r, Paint()..color = RsColors.surface);
    canvas.drawRect(
      r,
      Paint()
        ..color = RsColors.c500
        ..style = PaintingStyle.stroke,
    );
    tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _label(Canvas canvas, Offset at, String text, {bool active = false, bool muted = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: kMono,
          fontSize: 13,
          fontWeight: muted ? FontWeight.w500 : FontWeight.w700,
          color: active ? Colors.white : (muted ? RsColors.ink2 : RsColors.primary),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = Rect.fromCenter(center: at, width: tp.width + 14, height: 22);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = active ? RsColors.primary : RsColors.surface);
    if (!active) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        Paint()
          ..color = muted ? RsColors.c500 : RsColors.primary
          ..style = PaintingStyle.stroke,
      );
    }
    tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_PlanPainter old) => true;
}

// ---------------------------------------------------------------------------------------------
// Shared plan pieces (hi-fi board "Lantai dan balkon"): wall types, columns, floor areas.

/// Penuh = solid 5 px, rendah = grey 4 px, pagar = thin line with posts, tanpa = dashed hairline.
void paintWall(Canvas canvas, Offset a, Offset b, WallKind kind, Color color, {bool active = false}) {
  switch (kind) {
    case WallKind.penuh:
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = active ? 7 : 5
          ..strokeCap = StrokeCap.square,
      );
    case WallKind.rendah:
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = color == RsColors.ink ? RsColors.c600 : color
          ..strokeWidth = active ? 5 : 4
          ..strokeCap = StrokeCap.square,
      );
    case WallKind.pagar:
      final line = Paint()
        ..color = color
        ..strokeWidth = active ? 2 : 1.5;
      canvas.drawLine(a, b, line);
      final len = (b - a).distance;
      final n = math.max(1, (len / 9).floor());
      for (var i = 0; i <= n; i++) {
        canvas.drawRect(Rect.fromCenter(center: Offset.lerp(a, b, i / n)!, width: 3.5, height: 3.5), Paint()..color = color);
      }
    case WallKind.tanpa:
      final len = (b - a).distance;
      final dash = Paint()
        ..color = color == RsColors.ink ? RsColors.c500 : color
        ..strokeWidth = active ? 2 : 1.2;
      for (var t = 0.0; t < len; t += 8) {
        canvas.drawLine(Offset.lerp(a, b, t / len)!, Offset.lerp(a, b, math.min(t + 4, len) / len)!, dash);
      }
  }
}

/// Opening: a white gap in the wall, a thin frame (window), a dashed line (vent), and a swing arc for doors.
/// [selected] adds a yellow band, like the hi-fi E05/E06.
void paintOpening(Canvas canvas, PlanFit fit, List<Pt> c, Opening o, {bool selected = false}) {
  final a = c[o.wall], b = c[(o.wall + 1) % c.length];
  final len = wallLength(c, o.wall).toDouble();
  if (len == 0) return;
  final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
  final s0 = o.offsetMm.clamp(0, len).toDouble(), s1 = (o.offsetMm + o.widthMm).clamp(0, len).toDouble();
  final p1 = fit.at(a.x + ux * s0, a.y + uy * s0);
  final p2 = fit.at(a.x + ux * s1, a.y + uy * s1);
  if (selected) {
    canvas.drawLine(
      p1,
      p2,
      Paint()
        ..color = RsColors.focus.withValues(alpha: 0.85)
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round,
    );
  }
  canvas.drawLine(
    p1,
    p2,
    Paint()
      ..color = RsColors.surface
      ..strokeWidth = 7,
  );
  final frame = Paint()
    ..color = o.type.raised ? RsColors.ink : RsColors.primary
    ..strokeWidth = selected ? 2.5 : 1.5
    ..style = PaintingStyle.stroke;
  switch (o.type) {
    case OpeningType.jendela:
      final n = Offset(-uy, ux) * 3;
      canvas.drawLine(p1 + n, p2 + n, frame);
      canvas.drawLine(p1 - n, p2 - n, frame);
    case OpeningType.ventilasi:
      final d = (p2 - p1).distance;
      for (var t = 0.0; t < d; t += 5) {
        canvas.drawLine(Offset.lerp(p1, p2, t / d)!, Offset.lerp(p1, p2, math.min(t + 2.5, d) / d)!, frame);
      }
    case OpeningType.pintu:
      // Inward normal for a clockwise plan (y down) is (-uy, ux). Hinge kiri = the start-side jamb.
      final r = (p2 - p1).distance;
      final leaf = o.swing == DoorSwing.masuk ? Offset(-uy, ux) : Offset(uy, -ux);
      final (hinge, free) = o.hinge == HingeSide.kiri ? (p1, p2) : (p2, p1);
      canvas.drawLine(hinge, hinge + leaf * r, frame);
      final rect = Rect.fromCircle(center: hinge, radius: r);
      final start = math.atan2(free.dy - hinge.dy, free.dx - hinge.dx);
      final end = math.atan2(leaf.dy, leaf.dx);
      var sweep = end - start;
      while (sweep > math.pi) {
        sweep -= 2 * math.pi;
      }
      while (sweep < -math.pi) {
        sweep += 2 * math.pi;
      }
      canvas.drawArc(rect, start, sweep, false, frame..strokeWidth = 1);
    case OpeningType.bukaan:
      break;
  }
}

void paintPillar(Canvas canvas, PlanFit fit, List<Pt> c, Pillar p, {Color color = RsColors.ink}) {
  final f = pillarFootprint(c, p.wall, p.centerMm, p.insetMm, p.widthMm, p.depthMm);
  final path = Path()..addPolygon([for (final q in f) fit.o(q)], true);
  canvas.drawPath(path, Paint()..color = color);
}

/// Green hatch, dashed outline, and the height difference as a tag ("+0,20 m").
void paintFloorArea(Canvas canvas, PlanFit fit, FloorArea f, {bool selected = false}) {
  if (f.points.length < 3) return;
  final path = Path()..addPolygon([for (final p in f.points) fit.o(p)], true);
  canvas.drawPath(path, Paint()..color = RsColors.primarySoft.withValues(alpha: 0.75));
  canvas.save();
  canvas.clipPath(path);
  final b = path.getBounds();
  final hatch = Paint()
    ..color = RsColors.primary.withValues(alpha: 0.4)
    ..strokeWidth = 1.2;
  for (var x = b.left - b.height; x < b.right; x += 7) {
    canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height, b.top), hatch);
  }
  canvas.restore();
  final edge = Paint()
    ..color = RsColors.primary
    ..style = PaintingStyle.stroke
    ..strokeWidth = selected ? 2 : 1.5;
  if (selected) {
    canvas.drawPath(path, edge);
  } else {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), edge);
      }
    }
  }
  final tag = '${f.deltaMm >= 0 ? '+' : '−'}${formatMeters(f.deltaMm.abs())}';
  final tp = TextPainter(
    text: TextSpan(
      text: tag,
      style: const TextStyle(fontFamily: kMono, fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final r = Rect.fromCenter(center: b.center, width: tp.width + 12, height: 20);
  canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = RsColors.primary);
  tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2));
}
