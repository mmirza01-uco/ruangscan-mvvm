import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';

/// Model layer (MVVM): CRUD for rooms, including their measured plan and photos.
abstract class RoomRepository {
  /// Read: every room on this phone (the upload queue spans all workspaces).
  Future<List<Room>> all();

  /// Read: the rooms of one property.
  Future<List<Room>> byProperty(String propertyId);

  /// Create: an empty room, not measured yet.
  Future<Room> add({required String propertyId, required String name});

  /// Update: name, measurement, photos, status.
  Future<void> save(Room room);

  /// Delete.
  Future<void> delete(String id);
}

class LocalRoomRepository implements RoomRepository {
  LocalRoomRepository(this.db);

  final LocalDb db;

  @override
  Future<List<Room>> all() async => db.rooms.values.toList();

  @override
  Future<List<Room>> byProperty(String propertyId) async => db.rooms.values.where((r) => r.propertyId == propertyId).toList();

  @override
  Future<Room> add({required String propertyId, required String name}) async {
    final r = Room(id: LocalDb.newId('r-'), propertyId: propertyId, name: name, updatedAt: DateTime.now());
    db.rooms[r.id] = r;
    await db.flush();
    return r;
  }

  @override
  Future<void> save(Room room) async {
    db.rooms[room.id] = room;
    await db.flush();
  }

  @override
  Future<void> delete(String id) async {
    db.rooms.remove(id);
    await db.flush();
  }
}
