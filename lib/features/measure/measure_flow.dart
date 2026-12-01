import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'floor_area_screen.dart';
import 'plan_editor.dart';

import '../../app/app_state.dart';
import '../../core/geometry.dart';
import '../../core/models.dart';
import '../../core/plan_draft.dart';
import '../../core/units.dart';
import '../../data/photo_service.dart';
import '../../theme/tokens.dart';
import '../../widgets/plan_view.dart';
import '../../widgets/rs_buttons.dart';
import '../../widgets/rs_parts.dart';
import '../preview/preview_screen.dart';

enum _Step { start, sketch, plan, photos }

/// The manual measuring flow, two steps (hi-fi board "Denah bebas", 27 Nov 2026).
///   Step 1 "Denah ruangan": start from a template or draw the corners (E01, E02), then the plan is the
///   workplace: tap a wall, corner, door or column, and the panel below edits it (E03-E08).
///   Step 2 "Lantai, plafon, dan foto" (M10e, B04).
/// Everything is saved as a draft, so leaving never loses work (S09).
class MeasureFlow extends StatefulWidget {
  const MeasureFlow({super.key, required this.roomId, this.startAtPhotos = false});

  final String roomId;

  /// "Ambil ulang" from a failed upload jumps straight to the photos.
  final bool startAtPhotos;

  @override
  State<MeasureFlow> createState() => _MeasureFlowState();
}

class _MeasureFlowState extends State<MeasureFlow> {
  late Room _room;
  _Step _step = _Step.start;
  ShapeKind _shape = ShapeKind.rect;

  // Step 1
  PlanDraft? _plan;
  final List<Pt> _sketch = [];
  Sel? _sel;
  bool _dragging = false;
  bool _fromLeft = true;

  final _lenCtrl = TextEditingController();
  final _angleCtrl = TextEditingController();
  final _wallHeightCtrl = TextEditingController();
  final _offsetCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _insetCtrl = TextEditingController();
  final _depthCtrl = TextEditingController();
  final _sillCtrl = TextEditingController();
  final _openHeightCtrl = TextEditingController();
  String? _lenError, _angleError, _wallHeightError, _offsetError, _widthError, _insetError, _depthError, _sillError, _openHeightError;
  String? _itemProblem;

  List<Opening> _openings = [];
  Map<int, WallSpec> _wallSpecs = {};
  List<Pillar> _pillars = [];
  List<FloorArea> _floorAreas = [];

  // Step 2
  final _heightCtrl = TextEditingController();
  String? _heightError;
  Map<int, String> _photos = {};
  int? _busyWall;

  List<Pt> _corners = [];

  @override
  void initState() {
    super.initState();
    _room = AppScope.read(context).room(widget.roomId);
    _corners = _room.corners;
    _openings = [..._room.openings];
    _wallSpecs = {..._room.wallSpecs};
    _pillars = [..._room.pillars];
    _floorAreas = [..._room.floorAreas];
    _photos = {..._room.photos};
    if (_room.heightMm != null) _heightCtrl.text = fieldText(_room.heightMm!);
    _shape = _room.shape ?? ShapeKind.rect;
    if (_room.plan != null) {
      _plan = _room.plan;
      _step = _Step.plan;
    } else if (_room.hasPlan) {
      // Measured before the plan editor existed, or scanned: every wall counts as measured.
      _plan = PlanDraft.measured(_room.corners);
      _step = _Step.plan;
    }
    if (widget.startAtPhotos && _room.hasPlan) _step = _Step.photos;
  }

  @override
  void dispose() {
    for (final c in [
      _lenCtrl,
      _angleCtrl,
      _wallHeightCtrl,
      _offsetCtrl,
      _widthCtrl,
      _insetCtrl,
      _depthCtrl,
      _sillCtrl,
      _openHeightCtrl,
      _heightCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  AppState get _app => AppScope.read(context);

  PlanSolution get _sol => _plan!.solve();
  List<Pt> get _c => _sol.corners;

  bool get _hasInput => _room.hasPlan || _plan != null || _sketch.isNotEmpty;

  Room _draft() => _room.copyWith(
    status: RoomStatus.draf,
    shape: _shape,
    corners: _plan?.solve().corners ?? _corners,
    plan: _plan,
    openings: _openings,
    wallSpecs: _wallSpecs,
    pillars: _pillars,
    floorAreas: _floorAreas,
    heightMm: checkMeters(_heightCtrl.text, minMm: 1500, maxMm: 10000, oddAboveMm: 6000).mm ?? _room.heightMm,
    photos: _photos,
  );

  Future<void> _saveDraft() async {
    _room = _draft();
    await _app.saveRoom(_room);
  }

  // ------------------------------------------------------------------ leaving (S09)

  Future<void> _leave() async {
    if (!_hasInput) {
      Navigator.of(context).pop();
      return;
    }
    final save = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: RsColors.page,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(RsSize.radius))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Keluar dari pengukuran?', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text(
                'Yang sudah diisi tersimpan sebagai draf. Lanjutkan kapan saja dari daftar ruangan.',
                style: TextStyle(fontSize: 16, color: RsColors.ink2, height: 1.4),
              ),
              const SizedBox(height: 20),
              RsButton(label: 'Simpan draf dan keluar', onPressed: () => Navigator.of(ctx).pop(true)),
              const SizedBox(height: 12),
              RsButton(label: 'Lanjut mengukur', secondary: true, onPressed: () => Navigator.of(ctx).pop(false)),
            ],
          ),
        ),
      ),
    );
    if (save != true || !mounted) return;
    await _saveDraft();
    if (mounted) Navigator.of(context).pop();
  }

  void _back() {
    switch (_step) {
      case _Step.start:
        _leave();
      case _Step.sketch:
        setState(() => _step = _Step.start);
      case _Step.plan:
        if (_sel != null) return _select(null);
        _saveDraft();
        setState(() => _step = _Step.start);
      case _Step.photos:
        setState(() => _step = _Step.plan);
    }
  }

  // ------------------------------------------------------------------ step 1: start and sketch (E01, E02)

  Future<void> _useShape() async {
    if (_plan != null && _plan!.lengths.any((l) => l != null)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
          title: const Text('Ganti bentuk?'),
          content: const Text('Ukuran yang sudah diisi di denah ini akan dihapus.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: RsColors.primary),
              child: const Text('Ganti bentuk'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    if (_shape == ShapeKind.custom) {
      setState(() {
        _sketch.clear();
        _step = _Step.sketch;
      });
      return;
    }
    final t = ShapeFactory.of(_shape);
    _newPlan(PlanDraft.fromSketch([for (final p in t.preview) Pt(p.x * 100, p.y * 100)]));
  }

  void _newPlan(PlanDraft d) {
    // Doors and walls types drawn on a different outline would land on the wrong wall.
    if (_plan == null || _plan!.n != d.n) {
      _openings = [];
      _wallSpecs = {};
      _pillars = [];
    }
    setState(() {
      _plan = d;
      _sel = null;
      _step = _Step.plan;
    });
    _saveDraft();
  }

  void _closeSketch() {
    if (_sketch.length < 3) return showToast(context, 'Ketuk minimal 3 sudut.');
    _newPlan(PlanDraft.fromSketch(_sketch));
  }

  // ------------------------------------------------------------------ step 1: selection and editing

  static String _deg(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1).replaceAll('.', ',');

  static String _names(Iterable<int> walls) => walls.map((w) => 'D${w + 1}').join(', ');

  void _select(Sel? s) {
    FocusScope.of(context).unfocus();
    setState(() {
      _sel = s;
      _lenError = _angleError = _wallHeightError = _offsetError = _widthError = _insetError = _depthError = _sillError = _openHeightError = null;
      _itemProblem = null;
      if (s == null) return;
      final p = _plan!;
      switch (s.kind) {
        case SelKind.wall:
          _lenCtrl.text = p.lengths[s.i] == null ? '' : fieldText(p.lengths[s.i]!);
          _angleCtrl.text = _deg(p.angle((s.i + 1) % p.n));
          final spec = _wallSpecs[s.i];
          _wallHeightCtrl.text = spec?.heightMm == null ? '' : formatM(spec!.heightMm!);
        case SelKind.corner:
          _angleCtrl.text = _deg(p.angle(s.i));
        case SelKind.opening:
          _fromLeft = true;
          final o = _openings[s.i];
          _offsetCtrl.text = formatM(o.offsetMm);
          _widthCtrl.text = formatM(o.widthMm);
          final (b, t) = o.span;
          _sillCtrl.text = formatM(b);
          _openHeightCtrl.text = formatM(t - b);
        case SelKind.pillar:
          _fromLeft = true;
          final pl = _pillars[s.i];
          _offsetCtrl.text = formatM(pl.centerMm - pl.widthMm ~/ 2);
          _insetCtrl.text = formatM(pl.insetMm);
          _widthCtrl.text = formatM(pl.widthMm);
          _depthCtrl.text = formatM(pl.depthMm);
      }
    });
    _saveDraft();
  }

  void _setLength(int i, String raw) {
    final t = raw.trim();
    setState(() {
      if (t.isEmpty) {
        _plan!.lengths[i] = null;
        _lenError = null;
      } else {
        final c = checkMeters(t);
        _lenError = c.error;
        if (c.ok) _plan!.lengths[i] = c.mm;
      }
      _plan!.acceptGap = false;
    });
  }

  void _setAngle(int corner, String raw) {
    final v = double.tryParse(raw.trim().replaceAll(',', '.'));
    setState(() {
      if (v == null || v <= 0 || v >= 360) {
        _angleError = 'Isi sudut 1 sampai 359.';
        return;
      }
      _angleError = null;
      _plan!.angles[corner] = v;
      _plan!.acceptGap = false;
    });
  }

  void _setWallKind(int wall, WallKind k) {
    setState(() {
      if (k == WallKind.penuh) {
        _wallSpecs.remove(wall);
      } else {
        final keep = _wallSpecs[wall]?.kind.hasHeight == true && k.hasHeight ? _wallSpecs[wall]!.heightMm : null;
        _wallSpecs[wall] = WallSpec(k, k.hasHeight ? keep ?? k.defaultHeightMm : null);
      }
      final spec = _wallSpecs[wall];
      _wallHeightCtrl.text = spec?.heightMm == null ? '' : formatM(spec!.heightMm!);
      _wallHeightError = null;
    });
    _saveDraft();
  }

  void _setWallHeight(int wall, String raw) {
    final h = checkMeters(raw, minMm: 300, maxMm: 3000);
    setState(() => _wallHeightError = h.error);
    if (!h.ok) return;
    _wallSpecs[wall] = WallSpec(_wallSpecs[wall]!.kind, h.mm);
  }

  /// Tiles under "Tambah di dinding ini": drop it in the middle of the wall, then select it.
  void _addItem(int wall, OpeningType? type) {
    final len = wallLength(_c, wall);
    if (type == null) {
      if (len < 300) return showToast(context, 'D${wall + 1} terlalu pendek untuk tiang.');
      setState(() => _pillars.add(Pillar(wall: wall, centerMm: snap50(len / 2), widthMm: 300, depthMm: 300)));
      return _select((kind: SelKind.pillar, i: _pillars.length - 1));
    }
    final width = type.defaultWidthMm;
    final taken = [for (final x in _openings.where((x) => x.wall == wall)) (x.offsetMm, x.offsetMm + x.widthMm)];
    final at = placeOpening(len, width, taken);
    if (at == null) {
      return showToast(context, width > len ? '${type.label} lebih lebar dari D${wall + 1}.' : 'Tidak ada tempat kosong di D${wall + 1}.');
    }
    setState(() => _openings.add(Opening(type: type, wall: wall, offsetMm: at, widthMm: width)));
    _select((kind: SelKind.opening, i: _openings.length - 1));
  }

  void _moveOpening(int i, int offset) {
    setState(() {
      _openings[i] = _openings[i].copyWith(offsetMm: offset);
      if (_sel?.kind == SelKind.opening && _sel!.i == i) {
        _offsetCtrl.text = formatM(_fromLeft ? offset : _openings[i].rightGapMm(wallLength(_c, _openings[i].wall)));
        _offsetError = _itemProblem = null;
      }
    });
  }

  void _movePillar(int i, int center) {
    setState(() {
      final p = _pillars[i] = _pillars[i].copyWith(centerMm: center);
      if (_sel?.kind == SelKind.pillar && _sel!.i == i) {
        final len = wallLength(_c, p.wall);
        _offsetCtrl.text = formatM(_fromLeft ? center - p.widthMm ~/ 2 : len - center - p.widthMm ~/ 2);
        _offsetError = _itemProblem = null;
      }
    });
  }

  void _openingFrom(bool left) {
    final o = _openings[_sel!.i];
    setState(() {
      _fromLeft = left;
      _offsetCtrl.text = formatM(left ? o.offsetMm : o.rightGapMm(wallLength(_c, o.wall)));
      _offsetError = null;
    });
  }

  /// Applies the typed numbers. Keeps the last good position while they don't fit.
  void _applyOpening() {
    final i = _sel!.i;
    final o = _openings[i];
    final len = wallLength(_c, o.wall);
    final gap = checkMeters(_offsetCtrl.text, minMm: 0, maxMm: len);
    final wid = checkMeters(_widthCtrl.text, minMm: 100, maxMm: 20000);
    final sill = o.type.raised ? checkMeters(_sillCtrl.text, minMm: 0, maxMm: 6000) : null;
    final tall = o.type.raised ? checkMeters(_openHeightCtrl.text, minMm: 100, maxMm: 6000) : null;
    String? problem;
    if (gap.ok && wid.ok && (sill?.ok ?? true) && (tall?.ok ?? true)) {
      final left = _fromLeft ? gap.mm! : len - gap.mm! - wid.mm!;
      final moved = o.copyWith(offsetMm: left, widthMm: wid.mm!, sillMm: sill?.mm, heightMm: tall?.mm);
      final clash = [
        for (var j = 0; j < _openings.length; j++)
          if (j != i && _openings[j].wall == o.wall) _openings[j],
      ].where((x) => moved.offsetMm < x.offsetMm + x.widthMm && x.offsetMm < moved.offsetMm + moved.widthMm);
      if (left < 0 || left + wid.mm! > len) {
        problem = '${o.type.label} melewati ujung dinding. Panjang D${o.wall + 1} ${formatMeters(len)}.';
      } else if (clash.isNotEmpty) {
        problem = 'Menumpuk dengan ${clash.first.type.label.toLowerCase()} lain di D${o.wall + 1}.';
      } else {
        _openings[i] = moved;
      }
    }
    setState(() {
      _offsetError = gap.error;
      _widthError = wid.error;
      _sillError = sill?.error;
      _openHeightError = tall?.error;
      _itemProblem = problem;
    });
  }

  void _setDoor({HingeSide? hinge, DoorSwing? swing}) {
    final i = _sel!.i;
    setState(() => _openings[i] = _openings[i].copyWith(hinge: hinge, swing: swing));
    _saveDraft();
  }

  void _pillarFrom(bool left) {
    final p = _pillars[_sel!.i];
    final len = wallLength(_c, p.wall);
    setState(() {
      _fromLeft = left;
      _offsetCtrl.text = formatM(left ? p.centerMm - p.widthMm ~/ 2 : len - p.centerMm - p.widthMm ~/ 2);
      _offsetError = null;
    });
  }

  /// Distance is measured to the column's near face (a corner column = 0), stored as its centre.
  void _applyPillar() {
    final i = _sel!.i;
    final p = _pillars[i];
    final len = wallLength(_c, p.wall);
    final gap = checkMeters(_offsetCtrl.text, minMm: 0, maxMm: len);
    final ins = checkMeters(_insetCtrl.text, minMm: 0, maxMm: 100000);
    final wid = checkMeters(_widthCtrl.text, minMm: 50, maxMm: 3000);
    final dep = checkMeters(_depthCtrl.text, minMm: 50, maxMm: 3000);
    String? problem;
    if (gap.ok && ins.ok && wid.ok && dep.ok) {
      final center = _fromLeft ? gap.mm! + wid.mm! ~/ 2 : len - gap.mm! - wid.mm! ~/ 2;
      final moved = p.copyWith(centerMm: center, insetMm: ins.mm, widthMm: wid.mm, depthMm: dep.mm);
      final foot = pillarFootprint(_c, moved.wall, moved.centerMm, moved.insetMm, moved.widthMm, moved.depthMm);
      if (center - wid.mm! ~/ 2 < 0 || center + wid.mm! ~/ 2 > len) {
        problem = 'Tiang melewati ujung dinding. Panjang D${p.wall + 1} ${formatMeters(len)}.';
      } else if (!foot.every((q) => insidePolygon(q, _c))) {
        problem = 'Tiang keluar dari ruangan. Periksa jarak dari dinding.';
      } else {
        _pillars[i] = moved;
      }
    }
    setState(() {
      _offsetError = gap.error;
      _insetError = ins.error;
      _widthError = wid.error;
      _depthError = dep.error;
      _itemProblem = problem;
    });
  }

  void _removeSelected() {
    final s = _sel!;
    setState(() {
      if (s.kind == SelKind.opening) _openings.removeAt(s.i);
      if (s.kind == SelKind.pillar) _pillars.removeAt(s.i);
    });
    _select(null);
  }

  /// "Lanjut": the plan must close. Doors and columns are kept inside their (maybe re-measured) walls.
  void _toPhotos() {
    final sol = _sol;
    if (!sol.ready) {
      return showToast(
        context,
        sol.problem ??
            (sol.todo.isNotEmpty ? 'Ukur dulu ${_names(sol.todo)}.' : 'Ukuran belum menutup. Ukur ulang, atau pilih Tetap simpan dengan selisih.'),
      );
    }
    final c = sol.corners;
    _corners = c;
    _openings = [
      for (final o in _openings)
        if (o.wall < c.length && o.widthMm <= wallLength(c, o.wall)) o.copyWith(offsetMm: o.offsetMm.clamp(0, wallLength(c, o.wall) - o.widthMm)),
    ];
    _pillars = [
      for (final p in _pillars)
        if (p.wall < c.length && p.widthMm <= wallLength(c, p.wall))
          p.copyWith(centerMm: p.centerMm.clamp(p.widthMm ~/ 2, wallLength(c, p.wall) - p.widthMm ~/ 2)),
    ];
    // A floor area only survives a re-measure if it still fits inside the room.
    _floorAreas = _floorAreas.where((f) => f.points.every((q) => insidePolygon(q, c))).toList();
    _saveDraft();
    setState(() {
      _sel = null;
      _step = _Step.photos;
    });
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Kembali', onPressed: _back),
          title: Text('Ukur ${_room.name}'),
          actions: [
            TextButton(
              onPressed: _leave,
              child: const Text(
                'Batal',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: RsColors.primary),
              ),
            ),
          ],
        ),
        body: switch (_step) {
          _Step.start => _startStep(),
          _Step.sketch => _sketchStep(),
          _Step.plan => _planStep(),
          _Step.photos => _photosStep(),
        },
      ),
    );
  }

  Widget _page({required List<Widget> children, required List<Widget> footer, bool equalFooter = false}) {
    return Column(
      children: [
        Expanded(
          // Keyed by step so each step starts at the top instead of inheriting the last scroll position.
          child: ListView(key: ValueKey(_step), padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: children),
        ),
        BottomBar(equal: equalFooter, children: footer),
      ],
    );
  }

  // E01
  Widget _startStep() {
    return _page(
      children: [
        const StepHeader(title: 'Denah ruangan', step: 0, total: 2),
        const SizedBox(height: 20),
        const Text('Mulai dari bentuk', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Bentuk apa pun bisa diubah nanti di denah.', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
        const SizedBox(height: 16),
        for (final t in ShapeFactory.templates) ...[
          _ShapeCard(template: t, selected: t.kind == _shape, onTap: () => setState(() => _shape = t.kind)),
          const SizedBox(height: 12),
        ],
      ],
      footer: [RsButton(label: _shape == ShapeKind.custom ? 'Mulai menggambar' : 'Lanjut', onPressed: _useShape)],
    );
  }

  // E02
  Widget _sketchStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ketuk tiap sudut ruangan, searah jarum jam.', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              SizedBox(height: 2),
              Text('Garis lurus atau miring 45°. Panjang dan sudut diisi nanti.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: SketchCanvas(points: _sketch, onAdd: (p) => setState(() => _sketch.add(p)), onClose: _closeSketch),
          ),
        ),
        Text(
          _sketch.length >= 3 ? '${_sketch.length} sudut. Ketuk titik pertama untuk menutup.' : '${_sketch.length} sudut',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: RsColors.ink2),
        ),
        const SizedBox(height: 8),
        BottomBar(
          equal: true,
          children: [
            RsButton(label: 'Urungkan', secondary: true, icon: Icons.undo, onPressed: _sketch.isEmpty ? null : () => setState(_sketch.removeLast)),
            RsButton(label: 'Tutup ruangan', onPressed: _sketch.length >= 3 ? _closeSketch : null),
          ],
        ),
      ],
    );
  }

  // E03-E08: the plan is the workplace, the panel below edits what is selected.
  Widget _planStep() {
    final sol = _sol;
    final s = _sel;
    return LayoutBuilder(
      builder: (context, box) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: StepHeader(title: 'Denah ruangan', step: 0, total: 2),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: PlanEditor(
                  solution: sol,
                  openings: _openings,
                  pillars: _pillars,
                  wallSpecs: _wallSpecs,
                  selected: s,
                  fromLeft: _fromLeft,
                  onSelect: _select,
                  onMoveOpening: _moveOpening,
                  onMovePillar: _movePillar,
                  onDrag: (on) {
                    setState(() => _dragging = on);
                    if (!on) _saveDraft();
                  },
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.58),
              child: Container(
                decoration: const BoxDecoration(
                  color: RsColors.surface,
                  border: Border(top: BorderSide(color: RsColors.divider)),
                ),
                child: SingleChildScrollView(
                  key: ValueKey(s),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: _dragging ? _dragStrip() : _panel(sol, s),
                ),
              ),
            ),
            if (s == null)
              BottomBar(
                children: [RsButton(label: 'Lanjut', onPressed: _toPhotos)],
              ),
          ],
        );
      },
    );
  }

  Widget _panel(PlanSolution sol, Sel? s) => switch (s?.kind) {
    null => _overviewPanel(sol),
    SelKind.wall => _wallPanel(sol, s!.i),
    SelKind.corner => _cornerPanel(sol, s!.i),
    SelKind.opening => _openingPanel(s!.i),
    SelKind.pillar => _pillarPanel(s!.i),
  };

  Widget _dragStrip() {
    final s = _sel!;
    final what = s.kind == SelKind.opening ? _openings[s.i].type.label.toLowerCase() : 'tiang';
    final wall = s.kind == SelKind.opening ? _openings[s.i].wall : _pillars[s.i].wall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Menggeser $what di D${wall + 1}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Langkah 5 cm. Lepas untuk mengetik angka persis.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
      ],
    );
  }

  Widget _head(String title, {String? sub, List<Widget> actions = const []}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                if (sub != null) Text(sub, style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
              ],
            ),
          ),
          ...actions,
          IconButton(tooltip: 'Tutup', icon: const Icon(Icons.close), onPressed: () => _select(null)),
        ],
      ),
    );
  }

  static const _label = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);

  Widget _chip(String text, bool on, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(text),
      selected: on,
      showCheckmark: on,
      checkmarkColor: RsColors.primary,
      selectedColor: RsColors.primarySoft,
      backgroundColor: RsColors.surface,
      side: BorderSide(color: on ? RsColors.primary : RsColors.border, width: on ? 2 : 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
      labelStyle: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: RsColors.ink),
      onSelected: (_) => onTap(),
    );
  }

  // E03 / E08: nothing selected.
  Widget _overviewPanel(PlanSolution sol) {
    final n = _plan!.n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${sol.measuredCount} dari $n dinding diukur', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        if (sol.todo.isNotEmpty) Text('Masih perlu diukur: ${_names(sol.todo)}.', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
        if (sol.computed.isNotEmpty && sol.problem == null)
          Text('${_names(sol.computed)} dihitung dari yang lain.', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
        if (sol.problem != null) ...[const SizedBox(height: 10), RsBannerInline(sol.problem!)],
        if (sol.bigGap) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: RsColors.warnSoft,
              border: Border(bottom: BorderSide(color: RsColors.warn)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, size: 20, color: RsColors.warn),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ukuran tidak menutup, selisih ${formatMeters(sol.gapMm)}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        sol.acceptGap
                            ? 'Disimpan dengan selisih. Ukur ulang kapan saja.'
                            : 'Ukur ulang dinding yang ditandai kuning (${_names(sol.warnWalls)}). Selisih sampai 5 cm diratakan otomatis.',
                        style: const TextStyle(fontSize: 14, color: RsColors.ink2),
                      ),
                      const SizedBox(height: 8),
                      RsLink(
                        sol.acceptGap ? 'Batalkan, ukur ulang' : 'Tetap simpan dengan selisih',
                        size: 15,
                        onTap: () {
                          setState(() => _plan!.acceptGap = !_plan!.acceptGap);
                          _saveDraft();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        const Text(
          'Ketuk dinding untuk mengukur, sudut untuk mengubah sudutnya. Cubit dua jari untuk zoom.',
          style: TextStyle(fontSize: 14, color: RsColors.ink2),
        ),
        const SizedBox(height: 8),
        RsLink('Ganti bentuk', size: 15, onTap: () => setState(() => _step = _Step.start)),
      ],
    );
  }

  // E04: a wall. Length, angle to the next wall, type, and what to add on it.
  Widget _wallPanel(PlanSolution sol, int i) {
    final n = _plan!.n;
    final next = (i + 1) % n;
    final side = wallSide(_c, i);
    final helper = switch (sol.states[i]) {
      WallState.computed => 'Dihitung ${formatMeters(sol.lengths[i])}. Isi kalau diukur juga.',
      WallState.todo => 'Belum diukur.',
      WallState.measured => null,
    };
    final wk = _wallSpecs[i]?.kind ?? WallKind.penuh;
    final check = checkMeters(_lenCtrl.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(
          'Dinding D${i + 1}',
          sub: side == 'miring' ? null : 'Dinding $side',
          actions: [
            IconButton(
              tooltip: 'Dinding sebelumnya',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _select((kind: SelKind.wall, i: (i - 1 + n) % n)),
            ),
            IconButton(tooltip: 'Dinding berikutnya', icon: const Icon(Icons.chevron_right), onPressed: () => _select((kind: SelKind.wall, i: next))),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MeasureField(
                label: 'Panjang',
                controller: _lenCtrl,
                error: _lenError,
                helper: helper,
                autofocus: sol.states[i] == WallState.todo,
                onChanged: (v) => _setLength(i, v),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: next == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sudut ke D${next + 1}', style: _label),
                        const SizedBox(height: 14),
                        Text(
                          '${_deg(sol.angles[0])}°, dihitung',
                          style: const TextStyle(fontFamily: kMono, fontSize: 15, color: RsColors.ink2),
                        ),
                      ],
                    )
                  : MeasureField(
                      label: 'Sudut ke D${next + 1}',
                      controller: _angleCtrl,
                      unit: '°',
                      error: _angleError,
                      onChanged: (v) => _setAngle(next, v),
                    ),
            ),
          ],
        ),
        if (check case MeasureCheck(mm: final mm?, suggestionMm: final sug?)) ...[
          const SizedBox(height: 10),
          SuggestionBox(
            typedMm: mm,
            suggestMm: sug,
            onUse: () {
              _lenCtrl.text = fieldText(sug);
              _setLength(i, _lenCtrl.text);
            },
          ),
        ],
        const SizedBox(height: 16),
        const Text('Jenis dinding', style: _label),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final k in WallKind.values) _chip(k.label, k == wk, () => _setWallKind(i, k))]),
        if (wk.hasHeight) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MeasureField(
                  label: 'Tinggi ${wk.label.toLowerCase()}',
                  controller: _wallHeightCtrl,
                  error: _wallHeightError,
                  helper: 'Dari lantai sampai atas.',
                  onChanged: (v) => _setWallHeight(i, v),
                ),
              ),
              const SizedBox(width: 14),
              const Spacer(),
            ],
          ),
        ],
        const SizedBox(height: 18),
        const Text('Tambah di dinding ini', style: _label),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (icon, label, type) in [
              (Icons.door_front_door_outlined, 'Pintu', OpeningType.pintu),
              (Icons.window_outlined, 'Jendela', OpeningType.jendela),
              (Icons.air, 'Ventilasi', OpeningType.ventilasi),
              (Icons.crop_portrait, 'Bukaan', OpeningType.bukaan),
              (Icons.view_column_outlined, 'Tiang', null),
            ]) ...[
              if (label != 'Pintu') const SizedBox(width: 6),
              Expanded(
                child: _AddTile(icon: icon, label: label, onTap: () => _addItem(i, type)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  // E07: a corner. Corner 0 closes the room, so its angle is computed.
  Widget _cornerPanel(PlanSolution sol, int i) {
    final n = _plan!.n;
    final title = 'Sudut D${(i - 1 + n) % n + 1} dan D${i + 1}';
    if (i == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _head(title),
          Text('Sudut ini dihitung dari sudut-sudut lain: ${_deg(sol.angles[0])}°.', style: const TextStyle(fontSize: 15)),
          const SizedBox(height: 4),
          const Text('Kalau salah, ubah sudut yang lain.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
        ],
      );
    }
    final a = _plan!.angle(i);
    void pick(double v) {
      _angleCtrl.text = _deg(v);
      _setAngle(i, _angleCtrl.text);
      _saveDraft();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(title, sub: 'Diukur di dalam ruangan.'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in [90.0, 135.0, 270.0]) _chip('${v.round()}°', a == v, () => pick(v)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: MeasureField(label: 'Sudut', controller: _angleCtrl, unit: '°', error: _angleError, onChanged: (v) => _setAngle(i, v)),
            ),
            const SizedBox(width: 14),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Kebanyakan sudut 90°. Ubah hanya kalau dindingnya jelas miring. Sudut dalam ke luar (seperti bentuk L) 270°.',
          style: TextStyle(fontSize: 14, color: RsColors.ink2),
        ),
      ],
    );
  }

  // E06: a door, window, vent or opening.
  Widget _openingPanel(int i) {
    final o = _openings[i];
    final len = wallLength(_c, o.wall);
    final other = _fromLeft ? o.rightGapMm(len) : o.offsetMm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(
          '${o.type.label} di D${o.wall + 1}',
          sub: 'Geser di denah, atau ketik di sini.',
          actions: [
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 4),
              child: RsLink('Hapus', size: 15, color: RsColors.danger, onTap: _removeSelected),
            ),
          ],
        ),
        const Text('Ukur dari', style: _label),
        const SizedBox(height: 8),
        RsSegmented(labels: const ['Sisi kiri', 'Sisi kanan'], active: _fromLeft ? 0 : 1, onTap: (k) => _openingFrom(k == 0)),
        const SizedBox(height: 6),
        const Text('Kiri dan kanan dilihat dari dalam ruangan, menghadap dinding.', style: TextStyle(fontSize: 13, color: RsColors.ink2)),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MeasureField(
                label: 'Jarak sisi ${_fromLeft ? 'kiri' : 'kanan'}',
                controller: _offsetCtrl,
                error: _offsetError,
                helper: 'Sisi ${_fromLeft ? 'kanan' : 'kiri'} jadi ${formatMeters(other)}.',
                onChanged: (_) => _applyOpening(),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: MeasureField(label: 'Lebar', controller: _widthCtrl, error: _widthError, onChanged: (_) => _applyOpening()),
            ),
          ],
        ),
        if (o.type.raised) ...[
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: MeasureField(label: 'Dari lantai', controller: _sillCtrl, error: _sillError, onChanged: (_) => _applyOpening()),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: MeasureField(label: 'Tinggi', controller: _openHeightCtrl, error: _openHeightError, onChanged: (_) => _applyOpening()),
              ),
            ],
          ),
        ],
        if (_itemProblem != null) ...[const SizedBox(height: 12), RsBannerInline(_itemProblem!)],
        if (o.type == OpeningType.pintu) ...[
          const SizedBox(height: 16),
          const Text('Engsel', style: _label),
          const SizedBox(height: 8),
          RsSegmented(
            labels: const ['Kiri', 'Kanan'],
            active: o.hinge.index,
            onTap: (k) => _setDoor(hinge: HingeSide.values[k]),
          ),
          const SizedBox(height: 14),
          const Text('Membuka', style: _label),
          const SizedBox(height: 8),
          RsSegmented(
            labels: const ['Ke dalam', 'Ke luar'],
            active: o.swing.index,
            onTap: (k) => _setDoor(swing: DoorSwing.values[k]),
          ),
        ],
      ],
    );
  }

  // B03 in the panel: a column against a wall.
  Widget _pillarPanel(int i) {
    final p = _pillars[i];
    final len = wallLength(_c, p.wall);
    final half = p.widthMm ~/ 2;
    final other = _fromLeft ? len - p.centerMm - half : p.centerMm - half;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(
          'Tiang di D${p.wall + 1}',
          sub: 'Geser di denah, atau ketik di sini.',
          actions: [
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 4),
              child: RsLink('Hapus', size: 15, color: RsColors.danger, onTap: _removeSelected),
            ),
          ],
        ),
        const Text('Ukur dari', style: _label),
        const SizedBox(height: 8),
        RsSegmented(labels: const ['Sisi kiri', 'Sisi kanan'], active: _fromLeft ? 0 : 1, onTap: (k) => _pillarFrom(k == 0)),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MeasureField(
                label: 'Jarak sisi ${_fromLeft ? 'kiri' : 'kanan'}',
                controller: _offsetCtrl,
                error: _offsetError,
                helper: 'Ke tepi tiang. Sisi ${_fromLeft ? 'kanan' : 'kiri'} jadi ${formatMeters(other)}.',
                onChanged: (_) => _applyPillar(),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: MeasureField(
                label: 'Jarak dari D${p.wall + 1}',
                controller: _insetCtrl,
                error: _insetError,
                helper: '0 = menempel.',
                onChanged: (_) => _applyPillar(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MeasureField(label: 'Lebar', controller: _widthCtrl, error: _widthError, onChanged: (_) => _applyPillar()),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: MeasureField(label: 'Tebal', controller: _depthCtrl, error: _depthError, onChanged: (_) => _applyPillar()),
            ),
          ],
        ),
        if (_itemProblem != null) ...[const SizedBox(height: 12), RsBannerInline(_itemProblem!)],
        const SizedBox(height: 10),
        const Text('Tiang di sudut? Isi jarak sisi 0.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
      ],
    );
  }

  // ------------------------------------------------------------------ step 3: floor areas, height and photos

  Future<void> _openFloorArea(int? i) async {
    final res = await Navigator.of(context).push<FloorAreaEdit>(
      MaterialPageRoute(
        builder: (_) => FloorAreaScreen(
          corners: _corners,
          area: i == null ? null : _floorAreas[i],
          others: [
            for (var j = 0; j < _floorAreas.length; j++)
              if (j != i) _floorAreas[j],
          ],
          wallSpecs: _wallSpecs,
          pillars: _pillars,
        ),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      if (res.deleted && i != null) {
        _floorAreas.removeAt(i);
      } else if (res.area != null) {
        i == null ? _floorAreas.add(res.area!) : _floorAreas[i] = res.area!;
      }
    });
    _saveDraft();
  }

  Widget _floorRow(int i) {
    final f = _floorAreas[i];
    final b = boundsSize(f.points);
    final sign = f.deltaMm >= 0 ? '+' : '−';
    return InkWell(
      onTap: () => _openFloorArea(i),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: RsColors.divider)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 32,
              decoration: BoxDecoration(
                color: RsColors.primarySoft,
                border: Border.all(color: RsColors.primary, width: 1.5),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.name.isEmpty ? 'Area ${i + 1}' : f.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(
                    '${formatM(b.w)} × ${formatM(b.h)} m${f.points.length > 4 ? ', ${f.points.length} sudut' : ''}',
                    style: const TextStyle(fontFamily: kMono, fontSize: 13, color: RsColors.ink2),
                  ),
                ],
              ),
            ),
            Text(
              '$sign${formatMeters(f.deltaMm.abs())}',
              style: const TextStyle(fontFamily: kMono, fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.primary),
            ),
            const Icon(Icons.chevron_right, color: RsColors.ink2),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ step 3: height and photos

  Future<void> _takePhoto(int wall, {bool gallery = false}) async {
    setState(() => _busyWall = wall);
    try {
      final path = await _app.photos.take(roomId: _room.id, wall: wall, fromGallery: gallery);
      if (path != null) {
        setState(() => _photos[wall] = path);
        await _saveDraft();
      }
    } on CameraDeniedException {
      if (!mounted) return;
      final skip = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CameraDeniedScreen()));
      if (skip == false && mounted) await _takePhoto(wall);
    } on CameraUnavailableException {
      if (!mounted) return;
      showToast(context, 'Kamera tidak tersedia di perangkat ini. Pilih dari galeri.');
      if (!gallery) await _takePhoto(wall, gallery: true);
    } finally {
      if (mounted) setState(() => _busyWall = null);
    }
  }

  Future<void> _finish() async {
    final h = checkMeters(_heightCtrl.text, minMm: 1500, maxMm: 10000, oddAboveMm: 6000);
    setState(() => _heightError = h.error);
    if (!h.ok) return;
    await _saveDraft();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PreviewScreen(roomId: _room.id)));
  }

  // M10e
  Widget _photosStep() {
    final h = checkMeters(_heightCtrl.text, minMm: 1500, maxMm: 10000, oddAboveMm: 6000);
    return _page(
      children: [
        const StepHeader(title: 'Lantai, plafon, dan foto', step: 1, total: 2),
        const SizedBox(height: 20),
        MeasureField(
          label: 'Tinggi plafon',
          controller: _heightCtrl,
          error: _heightError,
          autofocus: _heightCtrl.text.isEmpty,
          onChanged: (_) => setState(() => _heightError = null),
        ),
        if (h.suggestionMm != null && h.mm != null) ...[
          const SizedBox(height: 8),
          SuggestionBox(
            typedMm: h.mm!,
            suggestMm: h.suggestionMm!,
            onUse: () => setState(() {
              _heightCtrl.text = fieldText(h.suggestionMm!);
              _heightError = null;
            }),
          ),
        ],
        const SizedBox(height: 28),
        // B04: floor areas at another height. None = a flat floor.
        const Text('Lantai', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Ada bagian yang lebih tinggi atau rendah?', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
        const SizedBox(height: 8),
        for (var i = 0; i < _floorAreas.length; i++) _floorRow(i),
        const SizedBox(height: 12),
        RsButton(label: 'Tambah area lantai', secondary: true, icon: Icons.add, onPressed: () => _openFloorArea(null)),
        const SizedBox(height: 28),
        const Text('Foto tiap dinding', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          'Minimal 1 foto per dinding. ${_photos.length} dari ${_corners.length} sudah ada.',
          style: const TextStyle(fontSize: 15, color: RsColors.ink2),
        ),
        const SizedBox(height: 12),
        // The plan with wall numbers, so the user knows which wall each photo is for. Tap a wall to photograph it.
        PlanView(
          key: const Key('photo-plan'),
          corners: _corners,
          openings: _openings,
          wallSpecs: _wallSpecs,
          pillars: _pillars,
          floorAreas: _floorAreas,
          numbered: true,
          doneWalls: _photos.keys.toSet(),
          activeWall: List.generate(_corners.length, (i) => i).where((w) => !_photos.containsKey(w)).firstOrNull,
          showArea: false,
          height: 200,
          onWallTap: _busyWall == null ? (w) => _takePhoto(w) : null,
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 16,
          crossAxisSpacing: 14,
          childAspectRatio: 0.98,
          children: [for (var i = 0; i < _corners.length; i++) _photoTile(i)],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: RsLink(
            'Pilih foto dari galeri',
            size: 15,
            onTap: () {
              // Fills the first wall still without a photo.
              final next = List.generate(_corners.length, (i) => i).where((w) => !_photos.containsKey(w)).firstOrNull ?? 0;
              _takePhoto(next, gallery: true);
            },
          ),
        ),
        const SizedBox(height: 20),
        const Divider(height: 1, color: RsColors.divider),
        const SizedBox(height: 14),
        for (final (label, value) in [('Luas lantai', formatArea(areaMm2(_corners))), ('Keliling', formatMeters(perimeterMm(_corners)))])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                ),
                Text(value, style: const TextStyle(fontFamily: kMono, fontSize: 15)),
              ],
            ),
          ),
      ],
      footer: [RsButton(label: 'Simpan dan lihat pratinjau', onPressed: _finish)],
    );
  }

  Widget _photoTile(int i) {
    final path = _photos[i];
    final busy = _busyWall == i;
    final label = 'Dinding D${i + 1}';
    if (path == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: 'Foto $label',
              child: InkWell(
                onTap: busy ? null : () => _takePhoto(i),
                borderRadius: BorderRadius.circular(RsSize.radius),
                child: CustomPaint(
                  painter: _DashedBorder(),
                  child: Center(
                    child: busy
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: RsColors.primary))
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.photo_camera_outlined, size: 28, color: RsColors.primary),
                              const SizedBox(height: 8),
                              Text(
                                'Foto D${i + 1}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.primary),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.ink2),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(RsSize.radius),
                child: kIsWeb
                    ? Image.network(
                        path,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(color: RsColors.c200),
                      )
                    : Image.file(
                        File(path),
                        fit: BoxFit.cover,
                        cacheWidth: 400,
                        errorBuilder: (_, _, _) => Container(color: RsColors.c200),
                      ),
              ),
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: RsColors.surface, borderRadius: BorderRadius.circular(2)),
                  child: const Icon(Icons.check, size: 18, color: RsColors.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
            RsLink('Ganti', size: 15, onTap: () => _takePhoto(i)),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------- small parts

/// Inline problem message (shape does not close, opening past the wall end).
class RsBannerInline extends StatelessWidget {
  const RsBannerInline(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: RsColors.dangerSoft, borderRadius: BorderRadius.circular(RsSize.radius)),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 20, color: RsColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapeCard extends StatelessWidget {
  const _ShapeCard({required this.template, required this.selected, required this.onTap});

  final ShapeTemplate template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? RsColors.primarySoft : RsColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RsSize.radius),
          side: BorderSide(color: selected ? RsColors.primary : RsColors.border, width: 2),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? RsColors.primary : RsColors.border),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(template.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(template.need, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 80,
                  height: 60,
                  child: template.preview.isEmpty
                      ? const Icon(Icons.polyline_outlined, size: 40, color: RsColors.ink2)
                      : CustomPaint(painter: _OutlinePainter(template.preview)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  _OutlinePainter(this.pts);

  final List<Pt> pts;

  @override
  void paint(Canvas canvas, Size size) {
    final b = boundsSize(pts);
    final s = (size.height - 8) / b.h < (size.width - 8) / b.w ? (size.height - 8) / b.h : (size.width - 8) / b.w;
    final ox = (size.width - b.w * s) / 2, oy = (size.height - b.h * s) / 2;
    final path = Path()..moveTo(ox + pts.first.x * s, oy + pts.first.y * s);
    for (final p in pts.skip(1)) {
      path.lineTo(ox + p.x * s, oy + p.y * s);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = RsColors.surface);
    canvas.drawPath(
      path,
      Paint()
        ..color = RsColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => false;
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = RsColors.primary
      ..strokeWidth = 2;
    final r = (Offset.zero & size).deflate(1);
    for (final (a, b) in [(r.topLeft, r.topRight), (r.topRight, r.bottomRight), (r.bottomRight, r.bottomLeft), (r.bottomLeft, r.topLeft)]) {
      final len = (b - a).distance;
      for (var t = 0.0; t < len; t += 11) {
        canvas.drawLine(Offset.lerp(a, b, t / len)!, Offset.lerp(a, b, (t + 6).clamp(0, len) / len)!, p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}

/// S07 Izin kamera ditolak. Pops `true` to skip photos for now, `false` to try again.
class CameraDeniedScreen extends StatelessWidget {
  const CameraDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foto dinding')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: RsColors.subtle, borderRadius: BorderRadius.circular(RsSize.radius)),
                  child: const Icon(Icons.no_photography_outlined, size: 28),
                ),
              ),
              const SizedBox(height: 24),
              const Text('Izin kamera dibutuhkan', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              const Text(
                'RuangScan memakai kamera hanya untuk memotret dinding. Buka Pengaturan HP, pilih RuangScan, lalu nyalakan Kamera.',
                style: TextStyle(fontSize: 16, height: 1.5, color: RsColors.ink2),
              ),
              const Spacer(),
              RsButton(label: 'Sudah, coba lagi', onPressed: () => Navigator.of(context).pop(false)),
              const SizedBox(height: 12),
              RsButton(label: 'Lewati foto dulu', secondary: true, onPressed: () => Navigator.of(context).pop(true)),
              const SizedBox(height: 12),
              const Text(
                'Foto bisa ditambah nanti, sebelum unggah.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: RsColors.ink2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tile under "Tambah di dinding ini" (hi-fi E04).
class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tambah ${label.toLowerCase()}',
      child: Material(
        color: RsColors.surface,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: RsColors.border),
          borderRadius: BorderRadius.circular(RsSize.radius),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(icon, size: 24, color: RsColors.ink),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
