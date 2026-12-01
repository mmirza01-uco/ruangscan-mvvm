import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/plan_draft.dart';

/// Data model, mirroring the Firestore plan in docs/rencana-mode-b2c-b2b.md:
/// workspaces/{wid} + members(role) + properties + rooms.

enum WorkspaceType { personal, org }

enum Role { owner, admin, surveyor }

extension RoleLabel on Role {
  String get label => switch (this) {
    Role.owner => 'Pemilik',
    Role.admin => 'Admin',
    Role.surveyor => 'Petugas',
  };

  /// Owners and admins may add properties from the phone while the web app is not built yet.
  bool get canManage => this != Role.surveyor;
}

class Workspace {
  const Workspace({required this.id, required this.name, required this.type, required this.members});

  final String id;
  final String name;
  final WorkspaceType type;

  /// email → membership
  final Map<String, Membership> members;

  bool get isPersonal => type == WorkspaceType.personal;

  Workspace copyWith({String? name, Map<String, Membership>? members}) =>
      Workspace(id: id, name: name ?? this.name, type: type, members: members ?? this.members);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'members': {for (final e in members.entries) e.key: e.value.toJson()},
  };

  factory Workspace.fromJson(Map<String, dynamic> j) => Workspace(
    id: j['id'] as String,
    name: j['name'] as String,
    type: WorkspaceType.values.byName(j['type'] as String),
    members: {for (final e in (j['members'] as Map<String, dynamic>).entries) e.key: Membership.fromJson(e.value as Map<String, dynamic>)},
  );
}

class Membership {
  const Membership({required this.role, this.assignedPropertyIds});

  final Role role;

  /// Surveyors see only these properties. Null = all.
  final List<String>? assignedPropertyIds;

  Map<String, dynamic> toJson() => {'role': role.name, 'assigned': assignedPropertyIds};

  factory Membership.fromJson(Map<String, dynamic> j) =>
      Membership(role: Role.values.byName(j['role'] as String), assignedPropertyIds: (j['assigned'] as List?)?.cast<String>());
}

class Property {
  const Property({required this.id, required this.workspaceId, required this.name, this.description = ''});

  final String id;
  final String workspaceId;
  final String name;
  final String description;

  Property copyWith({String? name, String? description}) =>
      Property(id: id, workspaceId: workspaceId, name: name ?? this.name, description: description ?? this.description);

  Map<String, dynamic> toJson() => {'id': id, 'workspaceId': workspaceId, 'name': name, 'description': description};

  factory Property.fromJson(Map<String, dynamic> j) =>
      Property(id: j['id'] as String, workspaceId: j['workspaceId'] as String, name: j['name'] as String, description: (j['description'] as String?) ?? '');
}

/// Room lifecycle, shown as a status chip (icon + text + colour, never colour alone).
enum RoomStatus { belum, draf, menunggu, mengunggah, terunggah, gagal }

extension RoomStatusInfo on RoomStatus {
  String get label => switch (this) {
    RoomStatus.belum => 'Belum diukur',
    RoomStatus.draf => 'Draf',
    RoomStatus.menunggu => 'Menunggu unggah',
    RoomStatus.mengunggah => 'Mengunggah',
    RoomStatus.terunggah => 'Terunggah',
    RoomStatus.gagal => 'Gagal unggah',
  };

  /// Counts toward "sudah diukur" on the home screen.
  bool get measured => this != RoomStatus.belum && this != RoomStatus.draf;

  /// Shown under the "Belum terunggah" tab.
  bool get notUploaded => this != RoomStatus.belum && this != RoomStatus.terunggah;
}

enum OpeningType { pintu, jendela, bukaan, ventilasi }

extension OpeningInfo on OpeningType {
  String get label => switch (this) {
    OpeningType.pintu => 'Pintu',
    OpeningType.jendela => 'Jendela',
    OpeningType.bukaan => 'Bukaan',
    OpeningType.ventilasi => 'Ventilasi',
  };

  /// Bottom and top above the floor when not measured, used by the 3D preview.
  (int, int) get spanMm => switch (this) {
    OpeningType.pintu => (0, 2100),
    OpeningType.jendela => (900, 2100),
    OpeningType.bukaan => (0, 2100),
    OpeningType.ventilasi => (2100, 2400),
  };

  /// Windows and vents sit above the floor, so their height and sill can be typed.
  bool get raised => this == OpeningType.jendela || this == OpeningType.ventilasi;

  int get defaultWidthMm => switch (this) {
    OpeningType.jendela => 1200,
    OpeningType.ventilasi => 600,
    _ => 900,
  };
}

/// Which jamb holds the hinge, seen from inside the room facing the wall.
/// Walls run clockwise, so from inside the wall's start corner is on the left.
enum HingeSide { kiri, kanan }

enum DoorSwing { masuk, keluar }

class Opening {
  const Opening({
    required this.type,
    required this.wall,
    required this.offsetMm,
    required this.widthMm,
    this.hinge = HingeSide.kanan,
    this.swing = DoorSwing.masuk,
    this.sillMm,
    this.heightMm,
  });

  final OpeningType type;

  /// Wall index (0 = D1).
  final int wall;

  /// Distance from the wall's start corner (= the left end, seen from inside).
  final int offsetMm;
  final int widthMm;

  /// Doors only.
  final HingeSide hinge;
  final DoorSwing swing;

  /// Windows and vents: bottom edge above the floor, and the opening's own height. Null = the type's default.
  final int? sillMm;
  final int? heightMm;

  /// Bottom and top above the floor.
  (int, int) get span {
    final (b, t) = type.spanMm;
    final bottom = sillMm ?? b;
    return (bottom, bottom + (heightMm ?? t - b));
  }

  /// Distance from the right end of the wall, seen from inside.
  int rightGapMm(int wallMm) => wallMm - offsetMm - widthMm;

  Opening copyWith({int? offsetMm, int? widthMm, HingeSide? hinge, DoorSwing? swing, int? sillMm, int? heightMm}) => Opening(
    type: type,
    wall: wall,
    offsetMm: offsetMm ?? this.offsetMm,
    widthMm: widthMm ?? this.widthMm,
    hinge: hinge ?? this.hinge,
    swing: swing ?? this.swing,
    sillMm: sillMm ?? this.sillMm,
    heightMm: heightMm ?? this.heightMm,
  );

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'wall': wall,
    'offset': offsetMm,
    'width': widthMm,
    'hinge': hinge.name,
    'swing': swing.name,
    if (sillMm != null) 'sill': sillMm,
    if (heightMm != null) 'height': heightMm,
  };

  factory Opening.fromJson(Map<String, dynamic> j) => Opening(
    type: OpeningType.values.byName(j['type'] as String),
    wall: j['wall'] as int,
    offsetMm: j['offset'] as int,
    widthMm: j['width'] as int,
    hinge: HingeSide.values.asNameMap()[j['hinge']] ?? HingeSide.kanan,
    swing: DoorSwing.values.asNameMap()[j['swing']] ?? DoorSwing.masuk,
    sillMm: j['sill'] as int?,
    heightMm: j['height'] as int?,
  );
}

/// What stands on a wall line (balkon, teras). Penuh = floor to ceiling, as before.
enum WallKind { penuh, rendah, pagar, tanpa }

extension WallKindInfo on WallKind {
  String get label => switch (this) {
    WallKind.penuh => 'Penuh',
    WallKind.rendah => 'Rendah',
    WallKind.pagar => 'Pagar',
    WallKind.tanpa => 'Tanpa',
  };

  bool get hasHeight => this == WallKind.rendah || this == WallKind.pagar;

  int get defaultHeightMm => this == WallKind.pagar ? 1100 : 1000;
}

class WallSpec {
  const WallSpec(this.kind, [this.heightMm]);

  final WallKind kind;

  /// Rendah and pagar only: floor to top.
  final int? heightMm;

  Map<String, dynamic> toJson() => {'kind': kind.name, if (heightMm != null) 'height': heightMm};

  factory WallSpec.fromJson(Map<String, dynamic> j) => WallSpec(WallKind.values.asNameMap()[j['kind']] ?? WallKind.penuh, j['height'] as int?);
}

/// A column (tiang), placed against a wall like a door: [centerMm] along the wall from its left end
/// (seen from inside), [insetMm] into the room from the wall line (0 = against it).
class Pillar {
  const Pillar({required this.wall, required this.centerMm, this.insetMm = 0, this.widthMm = 300, this.depthMm = 300});

  final int wall;
  final int centerMm;
  final int insetMm;

  /// Along the wall, and across it.
  final int widthMm;
  final int depthMm;

  int rightGapMm(int wallMm) => wallMm - centerMm;

  Pillar copyWith({int? centerMm, int? insetMm, int? widthMm, int? depthMm}) => Pillar(
    wall: wall,
    centerMm: centerMm ?? this.centerMm,
    insetMm: insetMm ?? this.insetMm,
    widthMm: widthMm ?? this.widthMm,
    depthMm: depthMm ?? this.depthMm,
  );

  Map<String, dynamic> toJson() => {'wall': wall, 'center': centerMm, 'inset': insetMm, 'width': widthMm, 'depth': depthMm};

  factory Pillar.fromJson(Map<String, dynamic> j) => Pillar(
    wall: j['wall'] as int,
    centerMm: j['center'] as int,
    insetMm: (j['inset'] as int?) ?? 0,
    widthMm: (j['width'] as int?) ?? 300,
    depthMm: (j['depth'] as int?) ?? 300,
  );
}

/// Part of the floor at another height (panggung, area turun). Points in plan mm, same frame as the corners.
class FloorArea {
  const FloorArea({required this.points, required this.deltaMm, this.name = ''});

  final List<Pt> points;

  /// + = higher than the rest of the floor, − = lower.
  final int deltaMm;
  final String name;

  FloorArea copyWith({List<Pt>? points, int? deltaMm, String? name}) =>
      FloorArea(points: points ?? this.points, deltaMm: deltaMm ?? this.deltaMm, name: name ?? this.name);

  Map<String, dynamic> toJson() => {
    'points': [for (final p in points) p.toJson()],
    'delta': deltaMm,
    'name': name,
  };

  factory FloorArea.fromJson(Map<String, dynamic> j) => FloorArea(
    points: [for (final p in (j['points'] as List)) Pt.fromJson(p as Map<String, dynamic>)],
    deltaMm: j['delta'] as int,
    name: (j['name'] as String?) ?? '',
  );
}

enum MeasureSource { manual, lidar }

class Room {
  const Room({
    required this.id,
    required this.propertyId,
    required this.name,
    this.status = RoomStatus.belum,
    this.shape,
    this.inputs = const [],
    this.turns = const [],
    this.corners = const [],
    this.openings = const [],
    this.wallSpecs = const {},
    this.pillars = const [],
    this.floorAreas = const [],
    this.plan,
    this.heightMm,
    this.photos = const {},
    this.source = MeasureSource.manual,
    this.updatedAt,
    this.uploadedAt,
    this.error,
  });

  final String id;
  final String propertyId;
  final String name;
  final RoomStatus status;

  /// How it was measured, kept so a draft can be resumed with the same numbers.
  final ShapeKind? shape;
  final List<int> inputs;
  final List<double> turns;

  final List<Pt> corners;
  final List<Opening> openings;

  /// Wall index → type. Missing = penuh.
  final Map<int, WallSpec> wallSpecs;
  final List<Pillar> pillars;
  final List<FloorArea> floorAreas;

  /// The plan editor's state (sketch, typed lengths and angles), so a draft resumes where it was.
  final PlanDraft? plan;
  final int? heightMm;

  /// Wall index → local photo path.
  final Map<int, String> photos;
  final MeasureSource source;
  final DateTime? updatedAt;
  final DateTime? uploadedAt;

  /// Why the last upload failed, in plain words.
  final String? error;

  bool get hasPlan => corners.length >= 3;

  /// Walls without a photo yet.
  List<int> get missingPhotos => [
    for (var i = 0; i < corners.length; i++)
      if (!photos.containsKey(i)) i,
  ];

  /// Everything needed before upload: plan, ceiling height, one photo per wall.
  bool get complete => hasPlan && heightMm != null && missingPhotos.isEmpty;

  /// "8,00 × 7,20 m", or a plain sentence when not measured.
  String get sizeLabel {
    if (!hasPlan) return 'Belum ada ukuran';
    final b = boundsSize(corners);
    String f(int mm) => (mm / 1000).toStringAsFixed(2).replaceAll('.', ',');
    return '${f(b.w)} × ${f(b.h)} m';
  }

  Room copyWith({
    String? name,
    RoomStatus? status,
    ShapeKind? shape,
    List<int>? inputs,
    List<double>? turns,
    List<Pt>? corners,
    List<Opening>? openings,
    Map<int, WallSpec>? wallSpecs,
    List<Pillar>? pillars,
    List<FloorArea>? floorAreas,
    PlanDraft? plan,
    int? heightMm,
    Map<int, String>? photos,
    MeasureSource? source,
    DateTime? updatedAt,
    DateTime? uploadedAt,
    String? error,
    bool clearError = false,
  }) => Room(
    id: id,
    propertyId: propertyId,
    name: name ?? this.name,
    status: status ?? this.status,
    shape: shape ?? this.shape,
    inputs: inputs ?? this.inputs,
    turns: turns ?? this.turns,
    corners: corners ?? this.corners,
    openings: openings ?? this.openings,
    wallSpecs: wallSpecs ?? this.wallSpecs,
    pillars: pillars ?? this.pillars,
    floorAreas: floorAreas ?? this.floorAreas,
    plan: plan ?? this.plan,
    heightMm: heightMm ?? this.heightMm,
    photos: photos ?? this.photos,
    source: source ?? this.source,
    updatedAt: updatedAt ?? this.updatedAt,
    uploadedAt: uploadedAt ?? this.uploadedAt,
    error: clearError ? null : (error ?? this.error),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'propertyId': propertyId,
    'name': name,
    'status': status.name,
    'shape': shape?.name,
    'inputs': inputs,
    'turns': turns,
    'corners': [for (final c in corners) c.toJson()],
    'openings': [for (final o in openings) o.toJson()],
    'wallSpecs': {for (final e in wallSpecs.entries) '${e.key}': e.value.toJson()},
    'pillars': [for (final p in pillars) p.toJson()],
    'floorAreas': [for (final f in floorAreas) f.toJson()],
    'plan': plan?.toJson(),
    'heightMm': heightMm,
    'photos': {for (final e in photos.entries) '${e.key}': e.value},
    'source': source.name,
    'updatedAt': updatedAt?.toIso8601String(),
    'uploadedAt': uploadedAt?.toIso8601String(),
    'error': error,
  };

  factory Room.fromJson(Map<String, dynamic> j) => Room(
    id: j['id'] as String,
    propertyId: j['propertyId'] as String,
    name: j['name'] as String,
    status: RoomStatus.values.byName(j['status'] as String),
    shape: j['shape'] == null ? null : ShapeKind.values.byName(j['shape'] as String),
    inputs: (j['inputs'] as List? ?? const []).cast<int>(),
    turns: [for (final t in (j['turns'] as List? ?? const [])) (t as num).toDouble()],
    corners: [for (final c in (j['corners'] as List? ?? const [])) Pt.fromJson(c as Map<String, dynamic>)],
    openings: [for (final o in (j['openings'] as List? ?? const [])) Opening.fromJson(o as Map<String, dynamic>)],
    wallSpecs: {for (final e in ((j['wallSpecs'] as Map?) ?? const {}).entries) int.parse(e.key as String): WallSpec.fromJson(e.value as Map<String, dynamic>)},
    pillars: [for (final p in (j['pillars'] as List? ?? const [])) Pillar.fromJson(p as Map<String, dynamic>)],
    floorAreas: [for (final f in (j['floorAreas'] as List? ?? const [])) FloorArea.fromJson(f as Map<String, dynamic>)],
    plan: j['plan'] == null ? null : PlanDraft.fromJson(j['plan'] as Map<String, dynamic>),
    heightMm: j['heightMm'] as int?,
    photos: {for (final e in ((j['photos'] as Map?) ?? const {}).entries) int.parse(e.key as String): e.value as String},
    source: MeasureSource.values.byName((j['source'] as String?) ?? 'manual'),
    updatedAt: j['updatedAt'] == null ? null : DateTime.parse(j['updatedAt'] as String),
    uploadedAt: j['uploadedAt'] == null ? null : DateTime.parse(j['uploadedAt'] as String),
    error: j['error'] as String?,
  );
}
