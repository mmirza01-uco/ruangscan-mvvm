import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';

/// Read-only 3D preview (M11): the plan's walls raised to ceiling height, openings cut as light panels.
/// "Dollhouse" view: walls facing the viewer are left out so the room's inside is visible.
/// Drag sideways to turn. Drawn with plain 2D painting (orthographic projection + painter's algorithm),
/// so it needs no 3D engine and stays light on low-end phones. Repaints only while the finger moves.
class Room3DView extends StatefulWidget {
  const Room3DView({
    super.key,
    required this.corners,
    required this.openings,
    required this.heightMm,
    this.height = 300,
    this.wallSpecs = const {},
    this.pillars = const [],
    this.floorAreas = const [],
  });

  final List<Pt> corners;
  final List<Opening> openings;
  final Map<int, WallSpec> wallSpecs;
  final List<Pillar> pillars;
  final List<FloorArea> floorAreas;
  final int heightMm;
  final double height;

  @override
  State<Room3DView> createState() => _Room3DViewState();
}

class _Room3DViewState extends State<Room3DView> {
  double _yaw = -math.pi / 4; // start from a corner, like the hi-fi

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Model 3D ruangan. Geser ke kiri atau kanan untuk memutar.',
      child: GestureDetector(
        onHorizontalDragUpdate: (d) => setState(() => _yaw += d.delta.dx * 0.01),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(color: RsColors.subtle, borderRadius: BorderRadius.circular(RsSize.radius)),
          child: CustomPaint(
            size: Size.infinite,
            painter: Room3DPainter(
              widget.corners,
              widget.openings,
              widget.heightMm,
              _yaw,
              specs: widget.wallSpecs,
              pillars: widget.pillars,
              areas: widget.floorAreas,
            ),
          ),
        ),
      ),
    );
  }
}

class Room3DPainter extends CustomPainter {
  Room3DPainter(this.c, this.openings, this.heightMm, this.yaw, {this.specs = const {}, this.pillars = const [], this.areas = const []});

  final Map<int, WallSpec> specs;
  final List<Pillar> pillars;
  final List<FloorArea> areas;

  final List<Pt> c;
  final List<Opening> openings;
  final int heightMm;
  final double yaw;

  static const pitch = math.pi / 6; // 30° view from above

  @override
  void paint(Canvas canvas, Size size) {
    if (c.length < 3) return;
    final cx = c.map((p) => p.x).reduce((a, b) => a + b) / c.length;
    final cy = c.map((p) => p.y).reduce((a, b) => a + b) / c.length;
    final cosY = math.cos(yaw), sinY = math.sin(yaw);

    // Scale from the room's radius so the model does not jump in size while turning.
    final r = c.map((p) => math.sqrt(math.pow(p.x - cx, 2) + math.pow(p.y - cy, 2))).reduce(math.max);
    final s = math.min(size.width / (2.3 * r), size.height / (2 * r * math.sin(pitch) + heightMm * math.cos(pitch)) * 0.82);
    final centre = Offset(size.width / 2, size.height / 2 + heightMm * math.cos(pitch) * s / 2);

    // Plan point (mm) + height (mm) → screen. Returns the depth too (bigger = closer to viewer).
    (Offset, double) project(double x, double y, double z) {
      final dx = x - cx, dy = y - cy;
      final xr = dx * cosY - dy * sinY;
      final yr = dx * sinY + dy * cosY;
      return (centre + Offset(xr * s, (yr * math.sin(pitch) - z * math.cos(pitch)) * s), yr);
    }

    Offset p(double x, double y, double z) => project(x, y, z).$1;

    final ink = Paint()
      ..color = RsColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round;

    // Floor
    final floor = Path()..moveTo(p(c[0].x.toDouble(), c[0].y.toDouble(), 0).dx, p(c[0].x.toDouble(), c[0].y.toDouble(), 0).dy);
    for (final q in c.skip(1)) {
      final o = p(q.x.toDouble(), q.y.toDouble(), 0);
      floor.lineTo(o.dx, o.dy);
    }
    floor.close();
    canvas.drawPath(floor, Paint()..color = RsColors.surface);
    canvas.drawPath(floor, ink);

    // Floor areas at another height: a light green slab at their level, with its sides down (or up) to the
    // floor so it does not look like it floats. A raised area: sides far to near, then the top. A sunken one is
    // a pit: seen through its rim, so clip to the rim and draw the bottom and only the far inner sides.
    final edge = Paint()
      ..color = RsColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final sideFill = Paint()..color = Color.alphaBlend(RsColors.primary.withValues(alpha: 0.18), RsColors.primarySoft);
    for (final f in areas) {
      final pts = f.points;
      if (pts.length < 3 || f.deltaMm == 0) continue;
      final z = f.deltaMm.toDouble();
      Path ring(double h) => Path()..addPolygon([for (final q in pts) p(q.x.toDouble(), q.y.toDouble(), h)], true);
      double depthOf(Pt a, Pt b) => project((a.x + b.x) / 2, (a.y + b.y) / 2, 0).$2;
      final mx = pts.map((q) => q.x).reduce((a, b) => a + b) / pts.length;
      final my = pts.map((q) => q.y).reduce((a, b) => a + b) / pts.length;
      final centre = project(mx, my, 0).$2;
      final sides = [for (var i = 0; i < pts.length; i++) (pts[i], pts[(i + 1) % pts.length])]
        ..sort((u, v) => depthOf(u.$1, u.$2).compareTo(depthOf(v.$1, v.$2)));
      void side(Pt a, Pt b) {
        final q = Path()
          ..addPolygon([
            p(a.x.toDouble(), a.y.toDouble(), 0),
            p(b.x.toDouble(), b.y.toDouble(), 0),
            p(b.x.toDouble(), b.y.toDouble(), z),
            p(a.x.toDouble(), a.y.toDouble(), z),
          ], true);
        canvas.drawPath(q, sideFill);
        canvas.drawPath(q, edge);
      }

      if (z > 0) {
        for (final (a, b) in sides) {
          side(a, b);
        }
        canvas.drawPath(ring(z), Paint()..color = RsColors.primarySoft);
        canvas.drawPath(ring(z), edge);
      } else {
        canvas.save();
        canvas.clipPath(ring(0));
        canvas.drawPath(ring(z), Paint()..color = RsColors.primarySoft);
        canvas.drawPath(ring(z), edge);
        for (final (a, b) in sides) {
          if (depthOf(a, b) < centre) side(a, b);
        }
        canvas.restore();
        canvas.drawPath(ring(0), edge);
      }
    }

    // Walls whose outward side faces away from the viewer, far ones first.
    final faces = <({double depth, int i, double shade})>[];
    for (var i = 0; i < c.length; i++) {
      final a = c[i], b = c[(i + 1) % c.length];
      final len = wallLength(c, i);
      if (len == 0) continue;
      final nx = (b.y - a.y) / len, ny = -(b.x - a.x) / len; // outward, clockwise plan
      final nyr = nx * sinY + ny * cosY; // outward normal after turning; < 0 = points away
      if (nyr >= 0) continue;
      final mid = project((a.x + b.x) / 2, (a.y + b.y) / 2, 0).$2;
      final nxr = nx * cosY - ny * sinY;
      faces.add((depth: mid, i: i, shade: nxr));
    }
    faces.sort((u, v) => u.depth.compareTo(v.depth));

    for (final f in faces) {
      final a = c[f.i], b = c[(f.i + 1) % c.length];
      final spec = specs[f.i];
      if (spec?.kind == WallKind.tanpa) continue; // open side: nothing to raise
      final low = spec != null && spec.kind.hasHeight;
      final h = low ? math.min(spec.heightMm ?? spec.kind.defaultHeightMm, heightMm).toDouble() : heightMm.toDouble();
      final quad = Path()
        ..addPolygon([
          p(a.x.toDouble(), a.y.toDouble(), 0),
          p(b.x.toDouble(), b.y.toDouble(), 0),
          p(b.x.toDouble(), b.y.toDouble(), h),
          p(a.x.toDouble(), a.y.toDouble(), h),
        ], true);
      // Two greys by which way the wall faces, as in the hi-fi (c200 / c300). A railing is see-through.
      final grey = f.shade > 0 ? RsColors.c200 : RsColors.c300;
      canvas.drawPath(quad, Paint()..color = spec?.kind == WallKind.pagar ? grey.withValues(alpha: 0.35) : grey);
      canvas.drawPath(quad, ink);

      final len = wallLength(c, f.i).toDouble();
      final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
      for (final o in openings.where((o) => o.wall == f.i && !low)) {
        final (z0, z1) = o.span;
        final x0 = a.x + ux * o.offsetMm, y0 = a.y + uy * o.offsetMm;
        final x1 = a.x + ux * (o.offsetMm + o.widthMm), y1 = a.y + uy * (o.offsetMm + o.widthMm);
        final hole = Path()
          ..addPolygon([
            p(x0, y0, z0.toDouble()),
            p(x1, y1, z0.toDouble()),
            p(x1, y1, math.min(z1, heightMm).toDouble()),
            p(x0, y0, math.min(z1, heightMm).toDouble()),
          ], true);
        canvas.drawPath(hole, Paint()..color = o.type.raised ? RsColors.surface : RsColors.c100);
        canvas.drawPath(hole, ink..strokeWidth = 1);
      }
      // Thick top edge reads as the wall's cut, like the hi-fi.
      canvas.drawLine(
        p(a.x.toDouble(), a.y.toDouble(), h),
        p(b.x.toDouble(), b.y.toDouble(), h),
        Paint()
          ..color = RsColors.ink
          ..strokeWidth = 3,
      );
      ink.strokeWidth = 1.2;
    }

    // Openings on the hidden (front) walls still show on the floor line as a gap.
    for (final o in openings) {
      if (faces.any((f) => f.i == o.wall) || o.wall >= c.length) continue;
      final a = c[o.wall], b = c[(o.wall + 1) % c.length];
      final len = wallLength(c, o.wall).toDouble();
      if (len == 0) continue;
      final ux = (b.x - a.x) / len, uy = (b.y - a.y) / len;
      canvas.drawLine(
        p(a.x + ux * o.offsetMm, a.y + uy * o.offsetMm, 0),
        p(a.x + ux * (o.offsetMm + o.widthMm), a.y + uy * (o.offsetMm + o.widthMm), 0),
        Paint()
          ..color = o.type.raised ? RsColors.c500 : RsColors.primary
          ..strokeWidth = 4,
      );
    }
    _pillars(canvas, p, (x, y) => project(x, y, 0).$2);
  }

  /// Columns: boxes from the floor to the ceiling, sides drawn far to near.
  void _pillars(Canvas canvas, Offset Function(double, double, double) p, double Function(double, double) depth) {
    final h = heightMm.toDouble();
    for (final pl in pillars) {
      if (pl.wall >= c.length) continue;
      final f = pillarFootprint(c, pl.wall, pl.centerMm, pl.insetMm, pl.widthMm, pl.depthMm);
      final sides = [for (var i = 0; i < 4; i++) (f[i], f[(i + 1) % 4])]
        ..sort((u, v) => depth((u.$1.x + u.$2.x) / 2, (u.$1.y + u.$2.y) / 2).compareTo(depth((v.$1.x + v.$2.x) / 2, (v.$1.y + v.$2.y) / 2)));
      for (final (a, b) in sides) {
        final q = Path()
          ..addPolygon([
            p(a.x.toDouble(), a.y.toDouble(), 0),
            p(b.x.toDouble(), b.y.toDouble(), 0),
            p(b.x.toDouble(), b.y.toDouble(), h),
            p(a.x.toDouble(), a.y.toDouble(), h),
          ], true);
        canvas.drawPath(q, Paint()..color = RsColors.c500);
        canvas.drawPath(
          q,
          Paint()
            ..color = RsColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Room3DPainter old) => old.yaw != yaw || old.c != c || old.openings != openings || old.heightMm != heightMm;
}
