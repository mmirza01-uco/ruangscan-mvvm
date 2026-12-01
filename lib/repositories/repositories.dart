import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';

/// Repository pattern: screens and AppState only see these interfaces.
/// The local versions below are swapped for Firestore versions once the Firebase project exists;
/// nothing above this layer changes.

abstract class WorkspaceRepository {
  Future<List<Workspace>> forUser(String email);
  Future<Workspace> create({required String name, required WorkspaceType type, required String ownerEmail});
  Future<List<Property>> properties(String workspaceId);
  Future<Property> addProperty({required String workspaceId, required String name, String description});
}

abstract class RoomRepository {
  Future<List<Room>> byProperty(String propertyId);
  Future<List<Room>> all();
  Future<Room> add({required String propertyId, required String name});
  Future<void> save(Room room);
  Future<void> delete(String id);
}

class LocalWorkspaceRepository implements WorkspaceRepository {
  LocalWorkspaceRepository(this.db);

  final LocalDb db;

  @override
  Future<List<Workspace>> forUser(String email) async => db.workspaces.values.where((w) => w.members.containsKey(email.toLowerCase())).toList();

  @override
  Future<Workspace> create({required String name, required WorkspaceType type, required String ownerEmail}) async {
    final w = Workspace(
      id: LocalDb.newId('ws-'),
      name: name,
      type: type,
      members: {ownerEmail.toLowerCase(): const Membership(role: Role.owner)},
    );
    db.workspaces[w.id] = w;
    await db.flush();
    return w;
  }

  @override
  Future<List<Property>> properties(String workspaceId) async => db.properties.values.where((p) => p.workspaceId == workspaceId).toList();

  @override
  Future<Property> addProperty({required String workspaceId, required String name, String description = ''}) async {
    final p = Property(id: LocalDb.newId('p-'), workspaceId: workspaceId, name: name, description: description);
    db.properties[p.id] = p;
    await db.flush();
    return p;
  }
}

class LocalRoomRepository implements RoomRepository {
  LocalRoomRepository(this.db);

  final LocalDb db;

  @override
  Future<List<Room>> byProperty(String propertyId) async => db.rooms.values.where((r) => r.propertyId == propertyId).toList();

  @override
  Future<List<Room>> all() async => db.rooms.values.toList();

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
