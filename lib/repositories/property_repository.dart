import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';

/// Model layer (MVVM): CRUD for properties (a building, a house) inside a workspace.
abstract class PropertyRepository {
  /// Read: the properties of one workspace.
  Future<List<Property>> byWorkspace(String workspaceId);

  /// Create.
  Future<Property> add({required String workspaceId, required String name, String description});

  /// Update: name or description.
  Future<void> update(Property property);

  /// Delete: the property with all its rooms.
  Future<void> delete(String id);
}

class LocalPropertyRepository implements PropertyRepository {
  LocalPropertyRepository(this.db);

  final LocalDb db;

  @override
  Future<List<Property>> byWorkspace(String workspaceId) async => db.properties.values.where((p) => p.workspaceId == workspaceId).toList();

  @override
  Future<Property> add({required String workspaceId, required String name, String description = ''}) async {
    final p = Property(id: LocalDb.newId('p-'), workspaceId: workspaceId, name: name, description: description);
    db.properties[p.id] = p;
    await db.flush();
    return p;
  }

  @override
  Future<void> update(Property property) async {
    db.properties[property.id] = property;
    await db.flush();
  }

  @override
  Future<void> delete(String id) async {
    db.rooms.removeWhere((_, r) => r.propertyId == id);
    db.properties.remove(id);
    await db.flush();
  }
}
