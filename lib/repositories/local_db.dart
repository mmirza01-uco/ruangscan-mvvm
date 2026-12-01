import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';

/// Where the JSON document lives. File on the phone, memory in tests.
abstract class JsonStore {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> data);
}

class FileJsonStore implements JsonStore {
  Future<File> _file() async => File('${(await getApplicationDocumentsDirectory()).path}/ruangscan.json');

  @override
  Future<Map<String, dynamic>?> read() async {
    final f = await _file();
    if (!await f.exists()) return null;
    return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
  }

  @override
  Future<void> write(Map<String, dynamic> data) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(f.path); // atomic: a crash mid-write never leaves half a file
  }
}

/// Browser test run (Flutter web in Brave): the same JSON document in the browser's local storage.
class PrefsJsonStore implements JsonStore {
  static const _key = 'ruangscan.json';

  @override
  Future<Map<String, dynamic>?> read() async {
    final s = (await SharedPreferences.getInstance()).getString(_key);
    return s == null ? null : jsonDecode(s) as Map<String, dynamic>;
  }

  @override
  Future<void> write(Map<String, dynamic> data) async => (await SharedPreferences.getInstance()).setString(_key, jsonEncode(data));
}

class MemoryJsonStore implements JsonStore {
  MemoryJsonStore([this.data]);

  Map<String, dynamic>? data;

  @override
  Future<Map<String, dynamic>?> read() async => data == null ? null : jsonDecode(jsonEncode(data)) as Map<String, dynamic>;

  @override
  Future<void> write(Map<String, dynamic> d) async => data = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
}

/// The whole local database: one JSON document, kept in memory, written after each change.
/// Stands in for Firestore until the Firebase project exists. Data stays on the phone until uploaded.
class LocalDb {
  LocalDb(this.store);

  final JsonStore store;

  final workspaces = <String, Workspace>{};
  final properties = <String, Property>{};
  final rooms = <String, Room>{};
  final settings = <String, dynamic>{};

  Future<void> load() async {
    final j = await store.read() ?? _seed();
    workspaces
      ..clear()
      ..addAll({for (final w in (j['workspaces'] as List)) (w['id'] as String): Workspace.fromJson(w as Map<String, dynamic>)});
    properties
      ..clear()
      ..addAll({for (final p in (j['properties'] as List)) (p['id'] as String): Property.fromJson(p as Map<String, dynamic>)});
    rooms
      ..clear()
      ..addAll({for (final r in (j['rooms'] as List)) (r['id'] as String): Room.fromJson(r as Map<String, dynamic>)});
    settings
      ..clear()
      ..addAll((j['settings'] as Map<String, dynamic>?) ?? {});
  }

  Future<void> flush() => store.write({
    'version': 1,
    'workspaces': [for (final w in workspaces.values) w.toJson()],
    'properties': [for (final p in properties.values) p.toJson()],
    'rooms': [for (final r in rooms.values) r.toJson()],
    'settings': settings,
  });

  static int _seq = 0;
  static String newId(String prefix) => '$prefix${DateTime.now().microsecondsSinceEpoch}${_seq++}';
}

/// Demo data for demo@ruangscan.id, matching the hi-fi screens (SMA Averos as the pilot).
Map<String, dynamic> _seed() {
  const demo = 'demo@ruangscan.id';
  Map<String, dynamic> room(String id, String pid, String name, {RoomStatus status = RoomStatus.belum, List<int>? rect, int? h}) {
    final corners = rect == null ? <Pt>[] : ShapeFactory.build(ShapeKind.rect, rect);
    return Room(
      id: id,
      propertyId: pid,
      name: name,
      status: status,
      shape: rect == null ? null : ShapeKind.rect,
      inputs: rect ?? const [],
      corners: corners,
      heightMm: h,
      openings: rect == null ? const [] : const [Opening(type: OpeningType.pintu, wall: 2, offsetMm: 6000, widthMm: 900)],
      updatedAt: DateTime(2026, 11, 20, 10, 12),
      uploadedAt: status == RoomStatus.terunggah ? DateTime(2026, 11, 20, 10, 12) : null,
    ).toJson();
  }

  return {
    'version': 1,
    'workspaces': [
      Workspace(
        id: 'ws-averos',
        name: 'SMA Averos',
        type: WorkspaceType.org,
        members: {
          demo: const Membership(role: Role.surveyor, assignedPropertyIds: ['p-a', 'p-b', 'p-c']),
        },
      ).toJson(),
      Workspace(
        id: 'ws-algebra',
        name: 'MTs Sains Algebra',
        type: WorkspaceType.org,
        members: {demo: const Membership(role: Role.admin)},
      ).toJson(),
      Workspace(
        id: 'ws-rumah-demo',
        name: 'Rumah saya',
        type: WorkspaceType.personal,
        members: {demo: const Membership(role: Role.owner)},
      ).toJson(),
    ],
    'properties': [
      const Property(id: 'p-a', workspaceId: 'ws-averos', name: 'Gedung A', description: 'Ruang kelas').toJson(),
      const Property(id: 'p-b', workspaceId: 'ws-averos', name: 'Gedung B', description: 'Laboratorium').toJson(),
      const Property(id: 'p-c', workspaceId: 'ws-averos', name: 'Gedung C', description: 'Kantor dan ruang guru').toJson(),
      const Property(id: 'p-mts', workspaceId: 'ws-algebra', name: 'Gedung utama', description: 'Ruang kelas').toJson(),
      const Property(id: 'p-rumah', workspaceId: 'ws-rumah-demo', name: 'Rumah Jl. Kenanga', description: 'Rumah tinggal').toJson(),
    ],
    'rooms': [
      room('r-x1', 'p-a', 'Kelas X-1', status: RoomStatus.terunggah, rect: [8000, 7200], h: 3200),
      room('r-x2', 'p-a', 'Kelas X-2', status: RoomStatus.terunggah, rect: [8000, 7000], h: 3200),
      room('r-xi1', 'p-a', 'Kelas XI-1', status: RoomStatus.draf, rect: [8000, 7000]),
      room('r-xi2', 'p-a', 'Kelas XI-2'),
      room('r-xi3', 'p-a', 'Kelas XI-3'),
      room('r-xii1', 'p-a', 'Kelas XII-1'),
      room('r-kim', 'p-b', 'Lab Kimia'),
      room('r-fis', 'p-b', 'Lab Fisika'),
      room('r-bio', 'p-b', 'Lab Biologi'),
      room('r-guru', 'p-c', 'Ruang guru'),
      room('r-ks', 'p-c', 'Ruang kepala sekolah'),
      room('r-mts1', 'p-mts', 'Kelas VII-A'),
      room('r-tamu', 'p-rumah', 'Ruang tamu', status: RoomStatus.terunggah, rect: [4000, 3500], h: 2800),
      room('r-kamar1', 'p-rumah', 'Kamar 1', status: RoomStatus.terunggah, rect: [3000, 3000], h: 2800),
      room('r-kamar2', 'p-rumah', 'Kamar 2', status: RoomStatus.draf, rect: [3000, 2800]),
      room('r-km', 'p-rumah', 'Kamar mandi'),
    ],
    'settings': <String, dynamic>{},
  };
}
