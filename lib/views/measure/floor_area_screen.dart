import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/measure/measure_flow.dart' show RsBannerInline;

/// What the editor hands back: the area, or that it was deleted. Null (back button) = no change.
class FloorAreaEdit {
  const FloorAreaEdit.saved(FloorArea this.area) : deleted = false;
  const FloorAreaEdit.deleted() : area = null, deleted = true;

  final FloorArea? area;
  final bool deleted;
}

/// B05/B06 Area lantai: part of the floor at another height. Starts as a rectangle in the middle of the room;
/// drag it or its corners (5 cm steps), pinch with two fingers to zoom, or type every number.
/// "Ubah bentuk" switches to free corners: drag them, tap + on an edge to add one.
class FloorAreaScreen extends StatefulWidget {
  const FloorAreaScreen({super.key, required this.corners, this.area, this.others = const [], this.wallSpecs = const {}, this.pillars = const []});

  final List<Pt> corners;
  final FloorArea? area;
  final List<FloorArea> others;
  final Map<int, WallSpec> wallSpecs;
  final List<Pillar> pillars;

  @override
  State<FloorAreaScreen> createState() => _FloorAreaScreenState();
}

class _FloorAreaScreenState extends State<FloorAreaScreen> {
  late List<Pt> _pts;
  late bool _free;
  int _sel = 2; // selected corner (free mode), starts bottom-right like the hi-fi
  bool _up = true;

  final _delta = TextEditingController();
  final _name = TextEditingController();
  final _x = TextEditingController(), _y = TextEditingController();
  final _w = TextEditingController(), _h = TextEditingController();
  String? _deltaErr, _xErr, _yErr, _wErr, _hErr, _problem;

  // Pinch zoom: scale and pan on top of the fitted plan.
  double _zoom = 1;
  Offset _pan = Offset.zero;

  // Gesture in progress
  double _zoomAtStart = 1;
  Offset _panAtStart = Offset.zero, _focalAtStart = Offset.zero;
  _Drag? _drag;

  /// Where the finger first touched. The scale gesture only starts after the finger has moved a bit,
  /// so hit-testing at that later point could miss the area or corner the user actually grabbed.
  Offset? _downAt;

  late final int _minX, _minY, _maxX, _maxY;

  @override
  void initState() {
    super.initState();
    final c = widget.corners;
    _minX = c.map((p) => p.x).reduce(math.min);
    _minY = c.map((p) => p.y).reduce(math.min);
    _maxX = c.map((p) => p.x).reduce(math.max);
    _maxY = c.map((p) => p.y).reduce(math.max);
    final a = widget.area;
    if (a != null) {
      _pts = [...a.points];
      _up = a.deltaMm >= 0;
      _delta.text = formatM(a.deltaMm.abs());
      _name.text = a.name;
    } else {
      final w = snap50(math.min(2000, (_maxX - _minX) / 3)), h = snap50(math.min(1500, (_maxY - _minY) / 3));
      final x0 = snap50((_minX + _maxX - w) / 2), y0 = snap50((_minY + _maxY - h) / 2);
      _pts = [Pt(x0, y0), Pt(x0 + w, y0), Pt(x0 + w, y0 + h), Pt(x0, y0 + h)];
      _delta.text = '0,15';
    }
    _free = !_isRect(_pts);
    _sel = math.min(2, _pts.length - 1);
    _syncFields();
  }

  @override
  void dispose() {
    for (final c in [_delta, _name, _x, _y, _w, _h]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- geometry helpers

  static bool _isRect(List<Pt> p) =>
      p.length == 4 && p[0].y == p[1].y && p[1].x == p[2].x && p[2].y == p[3].y && p[3].x == p[0].x && p[0].x < p[1].x && p[0].y < p[3].y;

  Rect get _bounds {
    final xs = _pts.map((p) => p.x), ys = _pts.map((p) => p.y);
    return Rect.fromLTRB(xs.reduce(math.min).toDouble(), ys.reduce(math.min).toDouble(), xs.reduce(math.max).toDouble(), ys.reduce(math.max).toDouble());
  }

  /// "D4 (kiri)" when a wall runs straight along the room's left edge, otherwise "tepi kiri".
  String _edgeName({required bool left}) {
    final c = widget.corners;
    for (var i = 0; i < c.length; i++) {
      final a = c[i], b = c[(i + 1) % c.length];
      if (left && a.x == _minX && b.x == _minX) return 'D${i + 1} (kiri)';
      if (!left && a.y == _minY && b.y == _minY) return 'D${i + 1} (atas)';
    }
    return left ? 'tepi kiri' : 'tepi atas';
  }

  Pt _clampToRoom(int x, int y) => Pt(x.clamp(_minX, _maxX), y.clamp(_minY, _maxY));

  PlanFit _fit(Size size) {
    final base = PlanFit(widget.corners, size, pad: 28);
    return PlanFit.raw(widget.corners, base.s * _zoom, base.ox * _zoom + _pan.dx, base.oy * _zoom + _pan.dy);
  }

  Pt _toMm(PlanFit f, Offset o) => Pt(((o.dx - f.ox) / f.s).round(), ((o.dy - f.oy) / f.s).round());

  List<Offset> _plusHandles(PlanFit f) {
    if (!_free) return const [];
    final n = _pts.length;
    final prev = (_sel - 1 + n) % n, next = (_sel + 1) % n;
    return [(f.o(_pts[prev]) + f.o(_pts[_sel])) / 2, (f.o(_pts[_sel]) + f.o(_pts[next])) / 2];
  }

  // ---------------------------------------------------------------- fields <-> points

  void _syncFields() {
    final b = _bounds;
    if (_free) {
      _x.text = formatM(_pts[_sel].x - _minX);
      _y.text = formatM(_pts[_sel].y - _minY);
    } else {
      _x.text = formatM(b.left.round() - _minX);
      _y.text = formatM(b.top.round() - _minY);
      _w.text = formatM(b.width.round());
      _h.text = formatM(b.height.round());
    }
    _xErr = _yErr = _wErr = _hErr = null;
    _check();
  }

  void _fromFields() {
    final x = checkMeters(_x.text, minMm: 0, maxMm: _maxX - _minX);
    final y = checkMeters(_y.text, minMm: 0, maxMm: _maxY - _minY);
    MeasureCheck? w, h;
    if (!_free) {
      w = checkMeters(_w.text, minMm: 100, maxMm: _maxX - _minX);
      h = checkMeters(_h.text, minMm: 100, maxMm: _maxY - _minY);
    }
    setState(() {
      _xErr = x.error;
      _yErr = y.error;
      _wErr = w?.error;
      _hErr = h?.error;
      if (!x.ok || !y.ok || (w != null && !w.ok) || (h != null && !h.ok)) return;
      final px = _minX + x.mm!, py = _minY + y.mm!;
      if (_free) {
        _pts[_sel] = Pt(px, py);
      } else {
        _pts = [Pt(px, py), Pt(px + w!.mm!, py), Pt(px + w.mm!, py + h!.mm!), Pt(px, py + h.mm!)];
      }
      _check();
    });
  }

  /// Every corner inside the room, and at least 3 corners.
  void _check() {
    _problem = _pts.every((p) => insidePolygon(p, widget.corners)) ? null : 'Area keluar dari ruangan. Geser ke dalam.';
  }

  // ---------------------------------------------------------------- gestures

  void _onScaleStart(ScaleStartDetails d, Size size) {
    _zoomAtStart = _zoom;
    _panAtStart = _pan;
    if (d.pointerCount >= 2) {
      _focalAtStart = d.localFocalPoint;
      _drag = const _Drag.zoom();
      return;
    }
    final f = _fit(size);
    final p = _downAt ?? d.localFocalPoint;
    _focalAtStart = p; // deltas count from the touch-down, so the first few px of the drag are not lost
    // Nearest corner within a finger's reach.
    var best = -1;
    var bestD = 26.0;
    for (var i = 0; i < _pts.length; i++) {
      final dd = (f.o(_pts[i]) - p).distance;
      if (dd < bestD) (best, bestD) = (i, dd);
    }
    if (best >= 0) {
      _drag = _Drag.corner(best, [..._pts]);
      if (_free) setState(() => _sel = best);
      return;
    }
    final path = Path()..addPolygon([for (final q in _pts) f.o(q)], true);
    _drag = path.contains(p) ? _Drag.area([..._pts]) : const _Drag.pan();
  }

  void _onScaleUpdate(ScaleUpdateDetails d, Size size) {
    final drag = _drag;
    if (drag == null) return;
    if (d.pointerCount >= 2 || drag.kind == _DragKind.zoom) {
      // Zoom around the fingers' midpoint, and follow it when both fingers move.
      if (drag.kind != _DragKind.zoom) {
        // A second finger joined a one-finger drag: switch to zooming from here.
        _zoomAtStart = _zoom / d.scale;
        _panAtStart = _pan;
        _focalAtStart = d.localFocalPoint;
        _drag = const _Drag.zoom();
      }
      final z = (_zoomAtStart * d.scale).clamp(1.0, 8.0);
      setState(() {
        _zoom = z;
        _pan = d.localFocalPoint - (_focalAtStart - _panAtStart) * (z / _zoomAtStart);
      });
      return;
    }
    final f = _fit(size);
    final delta = d.localFocalPoint - _focalAtStart;
    final dx = snap50(delta.dx / f.s), dy = snap50(delta.dy / f.s);
    setState(() {
      switch (drag.kind) {
        case _DragKind.pan:
          if (_zoom > 1) _pan = _panAtStart + delta;
        case _DragKind.area:
          final b = drag.start;
          final minDx = _minX - b.map((p) => p.x).reduce(math.min), maxDx = _maxX - b.map((p) => p.x).reduce(math.max);
          final minDy = _minY - b.map((p) => p.y).reduce(math.min), maxDy = _maxY - b.map((p) => p.y).reduce(math.max);
          final mx = dx.clamp(minDx, maxDx), my = dy.clamp(minDy, maxDy);
          _pts = [for (final p in b) Pt(p.x + mx, p.y + my)];
        case _DragKind.corner:
          final s = drag.start[drag.index];
          final moved = _clampToRoom(snap50(s.x + dx), snap50(s.y + dy));
          if (_free) {
            _pts[drag.index] = moved;
          } else {
            // Rectangle: the dragged corner moves, the opposite one stays.
            final o = drag.start[(drag.index + 2) % 4];
            final l = math.min(moved.x, o.x), r = math.max(moved.x, o.x);
            final t = math.min(moved.y, o.y), btm = math.max(moved.y, o.y);
            if (r - l >= 100 && btm - t >= 100) _pts = [Pt(l, t), Pt(r, t), Pt(r, btm), Pt(l, btm)];
          }
        case _DragKind.zoom:
          break;
      }
      _syncFields();
    });
  }

  void _onTapUp(TapUpDetails d, Size size) {
    final f = _fit(size);
    final hs = _plusHandles(f);
    for (var k = 0; k < hs.length; k++) {
      if ((hs[k] - d.localPosition).distance < 22) {
        // Insert a corner in the middle of that edge and select it.
        final n = _pts.length;
        final a = k == 0 ? (_sel - 1 + n) % n : _sel, b = (a + 1) % n;
        final mid = _toMm(f, (f.o(_pts[a]) + f.o(_pts[b])) / 2);
        setState(() {
          _pts.insert(a + 1, Pt(snap50(mid.x), snap50(mid.y)));
          _sel = a + 1;
          _syncFields();
        });
        return;
      }
    }
  }

  // ---------------------------------------------------------------- actions

  void _toFree() => setState(() {
    _free = true;
    _sel = 2;
    _syncFields();
  });

  void _toRect() => setState(() {
    final b = _bounds;
    _pts = [Pt(b.left.round(), b.top.round()), Pt(b.right.round(), b.top.round()), Pt(b.right.round(), b.bottom.round()), Pt(b.left.round(), b.bottom.round())];
    _free = false;
    _syncFields();
  });

  void _removeCorner() => setState(() {
    _pts.removeAt(_sel);
    _sel = _sel % _pts.length;
    _syncFields();
  });

  void _done() {
    final dl = checkMeters(_delta.text, minMm: 10, maxMm: 3000);
    setState(() {
      _deltaErr = dl.error;
      _check();
    });
    if (!dl.ok || _problem != null) return;
    Navigator.of(context).pop(FloorAreaEdit.saved(FloorArea(points: [..._pts], deltaMm: _up ? dl.mm! : -dl.mm!, name: _name.text.trim())));
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final area = areaMm2(_pts);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Area lantai'),
        actions: [
          if (widget.area != null)
            TextButton(
              onPressed: () => Navigator.of(context).pop(const FloorAreaEdit.deleted()),
              child: const Text(
                'Hapus',
                style: TextStyle(color: RsColors.danger, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _planBox(),
                  const SizedBox(height: 6),
                  Text(
                    _free ? 'Tarik sudut. Ketuk + untuk menambah sudut. Cubit untuk zoom.' : 'Geser area atau tarik sudutnya. Langkah 5 cm. Cubit untuk zoom.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: RsColors.ink2),
                  ),
                  if (_problem != null) ...[const SizedBox(height: 12), RsBannerInline(_problem!)],
                  const SizedBox(height: 16),
                  if (_free) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text('Sudut ${_sel + 1} dari ${_pts.length}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        ),
                        if (_pts.length > 3) RsLink('Hapus sudut', size: 15, color: RsColors.danger, onTap: _removeCorner),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: MeasureField(label: 'Dari ${_edgeName(left: true)}', controller: _x, error: _xErr, onChanged: (_) => _fromFields()),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: MeasureField(label: 'Dari ${_edgeName(left: false)}', controller: _y, error: _yErr, onChanged: (_) => _fromFields()),
                      ),
                    ],
                  ),
                  if (!_free) ...[
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: MeasureField(label: 'Panjang', controller: _w, error: _wErr, onChanged: (_) => _fromFields()),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: MeasureField(label: 'Lebar', controller: _h, error: _hErr, onChanged: (_) => _fromFields()),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  const Text('Beda tinggi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: RsSegmented(labels: const ['Naik', 'Turun'], active: _up ? 0 : 1, onTap: (i) => setState(() => _up = i == 0)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: MeasureField(
                          label: _up ? 'Lebih tinggi' : 'Lebih rendah',
                          controller: _delta,
                          error: _deltaErr,
                          onChanged: (_) => setState(() => _deltaErr = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _NameField(controller: _name),
                  const SizedBox(height: 16),
                  Text(
                    'Luas area ${formatArea(area)}',
                    style: const TextStyle(fontFamily: kMono, fontSize: 14, color: RsColors.ink2),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: RsLink(_free ? 'Kembali ke persegi' : 'Ubah bentuk (tambah sudut)', size: 15, onTap: _free ? _toRect : _toFree),
                  ),
                ],
              ),
            ),
            StackedFooter(
              children: [RsButton(label: 'Selesai', onPressed: _done)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _planBox() => Container(
    height: 300,
    clipBehavior: Clip.hardEdge,
    decoration: BoxDecoration(
      color: RsColors.surface,
      border: Border.all(color: RsColors.divider),
      borderRadius: BorderRadius.circular(RsSize.radius),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, 300);
        return Stack(
          children: [
            Listener(
              onPointerDown: (e) => _downAt = e.localPosition,
              child: GestureDetector(
                onScaleStart: (d) => _onScaleStart(d, size),
                onScaleUpdate: (d) => _onScaleUpdate(d, size),
                onScaleEnd: (_) => _drag = null,
                onTapUp: (d) => _onTapUp(d, size),
                child: CustomPaint(
                  key: const ValueKey('floor-area-plan'),
                  size: size,
                  painter: _AreaPainter(
                    fit: _fit(size),
                    corners: widget.corners,
                    pts: _pts,
                    others: widget.others,
                    specs: widget.wallSpecs,
                    pillars: widget.pillars,
                    deltaMm: _up ? 1 : -1,
                    deltaText: _delta.text,
                    sel: _free ? _sel : -1,
                    plus: _plusHandles(_fit(size)),
                  ),
                ),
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
                    onTap: () => setState(() {
                      _zoom = 1;
                      _pan = Offset.zero;
                    }),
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

class _NameField extends StatelessWidget {
  const _NameField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Nama area (boleh kosong)', style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          hintText: 'Contoh: Panggung depan',
          isDense: true,
          filled: true,
          fillColor: RsColors.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(RsSize.radius),
            borderSide: const BorderSide(color: RsColors.border, width: 2),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(RsSize.radius),
            borderSide: const BorderSide(color: RsColors.ink, width: 2),
          ),
        ),
      ),
    ],
  );
}

enum _DragKind { zoom, pan, area, corner }

class _Drag {
  const _Drag.zoom() : kind = _DragKind.zoom, index = -1, start = const [];
  const _Drag.pan() : kind = _DragKind.pan, index = -1, start = const [];
  const _Drag.area(this.start) : kind = _DragKind.area, index = -1;
  const _Drag.corner(this.index, this.start) : kind = _DragKind.corner;

  final _DragKind kind;
  final int index;
  final List<Pt> start;
}

class _AreaPainter extends CustomPainter {
  _AreaPainter({
    required this.fit,
    required this.corners,
    required this.pts,
    required this.others,
    required this.specs,
    required this.pillars,
    required this.deltaMm,
    required this.deltaText,
    required this.sel,
    required this.plus,
  });

  final PlanFit fit;
  final List<Pt> corners, pts;
  final List<FloorArea> others;
  final Map<int, WallSpec> specs;
  final List<Pillar> pillars;
  final int deltaMm;
  final String deltaText;
  final int sel;
  final List<Offset> plus;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(fit.path(), Paint()..color = RsColors.c50);
    for (final o in others) {
      paintFloorArea(canvas, fit, o);
    }
    for (var i = 0; i < corners.length; i++) {
      paintWall(canvas, fit.o(corners[i]), fit.o(corners[(i + 1) % corners.length]), specs[i]?.kind ?? WallKind.penuh, RsColors.ink);
    }
    for (final p in pillars) {
      paintPillar(canvas, fit, corners, p);
    }
    final mm = checkMeters(deltaText, minMm: 0).mm ?? 0;
    paintFloorArea(canvas, fit, FloorArea(points: pts, deltaMm: deltaMm * mm), selected: true);
    for (var i = 0; i < pts.length; i++) {
      final o = fit.o(pts[i]);
      final on = i == sel;
      canvas.drawCircle(o, on ? 9 : 7, Paint()..color = on ? RsColors.focus : RsColors.surface);
      canvas.drawCircle(
        o,
        on ? 9 : 7,
        Paint()
          ..color = RsColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final p in plus) {
      canvas.drawCircle(p, 8, Paint()..color = RsColors.surface);
      final g = Paint()
        ..color = RsColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(p, 8, g);
      canvas.drawLine(p - const Offset(4, 0), p + const Offset(4, 0), g);
      canvas.drawLine(p - const Offset(0, 4), p + const Offset(0, 4), g);
    }
  }

  @override
  bool shouldRepaint(_AreaPainter old) => true;
}
