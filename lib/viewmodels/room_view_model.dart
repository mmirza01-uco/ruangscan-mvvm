import 'package:flutter/foundation.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/room_repository.dart';
import 'package:ruangscan/services/photo_service.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';

/// ViewModel for rooms: the room list of a property (M07), the preview (M11/M12)
/// and the measuring flow (M10) read and save rooms here. Also decides who may
/// delete or clear a room (board "Hapus ruangan").
class RoomViewModel extends ChangeNotifier {
  RoomViewModel({required this.roomRepo, required this.photos, required this.workspaces}) {
    workspaces.addListener(_onWorkspaces);
  }

  final RoomRepository roomRepo;
  final PhotoService photos;
  final WorkspaceViewModel workspaces;

  final _rooms = <String, Room>{};
  int _seenRemovals = 0;

  /// At app start. An upload cut off by closing the app goes back in the queue.
  Future<void> load() async {
    _rooms.clear();
    for (final r in await roomRepo.all()) {
      _rooms[r.id] = r.status == RoomStatus.mengunggah ? r.copyWith(status: RoomStatus.menunggu) : r;
    }
    notifyListeners();
  }

  /// A property or workspace was deleted: its rooms are gone from storage, drop them here too
  /// and remove their photos from the phone.
  Future<void> _onWorkspaces() async {
    if (workspaces.removals == _seenRemovals) return;
    _seenRemovals = workspaces.removals;
    final kept = {for (final r in await roomRepo.all()) r.id};
    final gone = _rooms.values.where((r) => !kept.contains(r.id)).toList();
    if (gone.isEmpty) return;
    _rooms.removeWhere((id, _) => !kept.contains(id));
    notifyListeners();
    await photos.discard(gone.expand((r) => r.photos.values));
  }

  // ------------------------------------------------------------ read

  Iterable<Room> get all => _rooms.values;

  List<Room> rooms(String propertyId) => _rooms.values.where((r) => r.propertyId == propertyId).toList()..sort((a, b) => _byName(a.name, b.name));

  Room room(String id) => _rooms[id]!;
  Room? find(String id) => _rooms[id];

  // ------------------------------------------------------------ create / update

  Future<Room> addRoom(String propertyId, String name) async {
    final r = await roomRepo.add(propertyId: propertyId, name: name);
    _rooms[r.id] = r;
    notifyListeners();
    return r;
  }

  Future<void> renameRoom(String id, String name) => saveRoom(room(id).copyWith(name: name));

  Future<void> saveRoom(Room r) async {
    final saved = r.copyWith(updatedAt: DateTime.now());
    _rooms[r.id] = saved;
    notifyListeners();
    await roomRepo.save(saved);
  }

  // ------------------------------------------------------------ delete (board "Hapus ruangan")

  Role? _roleIn(Room r) => workspaces.roleForProperty(r.propertyId);

  /// Pemilik and admin (and Pribadi): any room not being sent right now.
  bool canDeleteRoom(Room r) {
    final role = _roleIn(r);
    return (role == Role.owner || role == Role.admin) && r.status != RoomStatus.mengunggah;
  }

  /// Back to "Belum diukur". Petugas only before upload (draf, waiting, failed).
  bool canClearRoom(Room r) {
    if (r.status == RoomStatus.belum || r.status == RoomStatus.mengunggah) return false;
    final role = _roleIn(r);
    if (role == Role.owner || role == Role.admin) return true;
    return role == Role.surveyor && r.status != RoomStatus.terunggah;
  }

  /// Removes the room with its plan and photos.
  Future<void> deleteRoom(String id) async {
    final r = _rooms.remove(id);
    notifyListeners();
    await roomRepo.delete(id);
    if (r != null) await photos.discard(r.photos.values);
  }

  /// Keeps the room in the list; measurement, plan and photos go.
  Future<void> clearRoom(String id) async {
    final r = _rooms[id]!;
    await photos.discard(r.photos.values);
    final empty = Room(id: r.id, propertyId: r.propertyId, name: r.name, updatedAt: DateTime.now());
    _rooms[id] = empty;
    notifyListeners();
    await roomRepo.save(empty);
  }

  @override
  void dispose() {
    workspaces.removeListener(_onWorkspaces);
    super.dispose();
  }
}

/// "Kelas X-2" before "Kelas X-10": compare digit runs as numbers.
int _byName(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final pa = re.allMatches(a).map((m) => m[0]!).toList(), pb = re.allMatches(b).map((m) => m[0]!).toList();
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final na = int.tryParse(pa[i]), nb = int.tryParse(pb[i]);
    final c = (na != null && nb != null) ? na.compareTo(nb) : pa[i].toLowerCase().compareTo(pb[i].toLowerCase());
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}
