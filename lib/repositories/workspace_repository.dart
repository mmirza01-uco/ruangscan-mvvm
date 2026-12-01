import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';

/// Model layer (MVVM): every read and write of workspaces goes through this interface.
/// ViewModels never touch the storage directly, so the local version below can be
/// swapped for a Firestore version without changing a single ViewModel or View.
abstract class WorkspaceRepository {
  /// Read: the workspaces this email is a member of.
  Future<List<Workspace>> forUser(String email);

  /// Create: a new workspace with [ownerEmail] as its owner.
  Future<Workspace> create({required String name, required WorkspaceType type, required String ownerEmail});

  /// Update: name or members.
  Future<void> update(Workspace workspace);

  /// Delete: the workspace with all its properties and rooms.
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
  Future<void> update(Workspace workspace) async {
    db.workspaces[workspace.id] = workspace;
    await db.flush();
  }

  @override
  Future<void> delete(String id) async {
    final props = db.properties.values.where((p) => p.workspaceId == id).map((p) => p.id).toSet();
    db.rooms.removeWhere((_, r) => props.contains(r.propertyId));
    db.properties.removeWhere((pid, _) => props.contains(pid));
    db.workspaces.remove(id);
    await db.flush();
  }
}
