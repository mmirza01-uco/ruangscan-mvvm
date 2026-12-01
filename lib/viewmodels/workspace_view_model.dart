import 'package:flutter/foundation.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/property_repository.dart';
import 'package:ruangscan/repositories/settings_repository.dart';
import 'package:ruangscan/repositories/workspace_repository.dart';

/// Free personal plan: one property (state S13).
class QuotaException implements Exception {}

/// A09: the user owns an organization that still has other members.
class OwnerBlockedException implements Exception {
  const OwnerBlockedException(this.orgName, this.others);

  final String orgName;
  final int others;
}

/// ViewModel for workspaces and their properties: which workspace is open, the
/// signed-in user's role in it, and CRUD for workspaces and properties.
/// Used by the home tab (M04/M05), the workspace sheet (M06) and the profile.
class WorkspaceViewModel extends ChangeNotifier {
  WorkspaceViewModel({required this.workspaceRepo, required this.propertyRepo, required this.settings});

  final WorkspaceRepository workspaceRepo;
  final PropertyRepository propertyRepo;
  final SettingsRepository settings;

  String? _email;
  List<Workspace> _workspaces = [];
  Workspace? _current;

  /// Properties of every workspace the user belongs to, by id.
  final _properties = <String, Property>{};

  /// Goes up whenever properties or workspaces are deleted, so the room list knows to reload.
  int removals = 0;

  List<Workspace> get workspaces => List.unmodifiable(_workspaces);
  Workspace? get current => _current;

  Membership? get membership => _current?.members[_email];
  Role? get role => membership?.role;

  /// Owner and admin manage properties; surveyors only measure.
  bool get canManage => role == Role.owner || role == Role.admin;

  /// Properties of the open workspace. Surveyors only see the ones assigned to them.
  List<Property> get properties {
    final all = _properties.values.where((p) => p.workspaceId == _current?.id).toList();
    final assigned = membership?.assignedPropertyIds;
    return assigned == null ? all : all.where((p) => assigned.contains(p.id)).toList();
  }

  Property property(String id) => _properties[id]!;
  bool knowsProperty(String id) => _properties.containsKey(id);

  /// The user's role in the workspace that owns [propertyId].
  Role? roleForProperty(String propertyId) {
    final wid = _properties[propertyId]?.workspaceId;
    return _workspaces.where((w) => w.id == wid).firstOrNull?.members[_email]?.role;
  }

  // ------------------------------------------------------------ loading (called by SessionViewModel)

  Future<void> loadFor(String email) async {
    _email = email.toLowerCase();
    _workspaces = await workspaceRepo.forUser(_email!);
    final last = settings.lastWorkspaceId;
    _current = _workspaces.where((w) => w.id == last).firstOrNull ?? _workspaces.firstOrNull;
    _properties.clear();
    for (final w in _workspaces) {
      for (final p in await propertyRepo.byWorkspace(w.id)) {
        _properties[p.id] = p;
      }
    }
    notifyListeners();
  }

  void clear() {
    _email = null;
    _workspaces = [];
    _current = null;
    _properties.clear();
    notifyListeners();
  }

  // ------------------------------------------------------------ workspaces (CRUD)

  Future<void> switchWorkspace(String id) async {
    _current = _workspaces.firstWhere((w) => w.id == id);
    final user = settings.savedUser;
    if (user != null) await settings.saveSession(user, workspaceId: id);
    notifyListeners();
  }

  Future<Workspace> createWorkspace(String name, WorkspaceType type) async {
    final ws = await workspaceRepo.create(name: name, type: type, ownerEmail: _email!);
    _workspaces = [..._workspaces, ws];
    _current = ws;
    notifyListeners();
    return ws;
  }

  Future<void> createOrg(String name) async {
    final ws = await createWorkspace(name, WorkspaceType.org);
    await switchWorkspace(ws.id);
  }

  Future<void> renameWorkspace(String id, String name) async {
    final ws = _workspaces.firstWhere((w) => w.id == id).copyWith(name: name);
    await workspaceRepo.update(ws);
    _workspaces = [for (final w in _workspaces) w.id == id ? ws : w];
    if (_current?.id == id) _current = ws;
    notifyListeners();
  }

  /// Owner only. Removes the workspace with its properties and rooms, then opens another one.
  Future<void> deleteWorkspace(String id) async {
    await workspaceRepo.delete(id);
    _workspaces = _workspaces.where((w) => w.id != id).toList();
    _properties.removeWhere((_, p) => p.workspaceId == id);
    if (_current?.id == id) _current = _workspaces.firstOrNull;
    removals++;
    notifyListeners();
  }

  // ------------------------------------------------------------ properties (CRUD)

  Future<Property> addProperty(String name, {String description = ''}) async {
    if (_current!.isPersonal && properties.isNotEmpty) throw QuotaException();
    final p = await propertyRepo.add(workspaceId: _current!.id, name: name, description: description);
    _properties[p.id] = p;
    notifyListeners();
    return p;
  }

  Future<void> updateProperty(String id, {required String name, String? description}) async {
    final p = _properties[id]!.copyWith(name: name, description: description);
    await propertyRepo.update(p);
    _properties[id] = p;
    notifyListeners();
  }

  /// Removes the property with all its rooms.
  Future<void> deleteProperty(String id) async {
    await propertyRepo.delete(id);
    _properties.remove(id);
    removals++;
    notifyListeners();
  }

  // ------------------------------------------------------------ account deletion (A07-A09)

  /// The org (with other members) that blocks deleting this account, if any.
  OwnerBlockedException? get deleteBlocker {
    for (final w in _workspaces) {
      if (w.members[_email]?.role == Role.owner && w.members.length > 1) {
        return OwnerBlockedException(w.name, w.members.length - 1);
      }
    }
    return null;
  }

  /// After the account is deleted: workspaces it owned alone go, the others just lose the member.
  Future<void> removeAccountData() async {
    for (final w in _workspaces) {
      if (w.members[_email]?.role == Role.owner && w.members.length == 1) {
        await workspaceRepo.delete(w.id);
      } else {
        await workspaceRepo.update(w.copyWith(members: Map.of(w.members)..remove(_email)));
      }
    }
    removals++;
    clear();
  }
}
