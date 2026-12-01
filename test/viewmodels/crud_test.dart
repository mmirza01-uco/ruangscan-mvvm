import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/models.dart';

import '../helpers.dart';

/// CRUD through the ViewModels: each test checks the ViewModel state the Views read
/// and what the repositories wrote to storage.
void main() {
  const demo = 'demo@ruangscan.id';
  const pass = 'ruangscan123';

  group('PropertyRepository via WorkspaceViewModel', () {
    test('create, update and delete a property', () async {
      final (s, _, _) = await makeState();
      await s.session.signIn(demo, pass);
      await s.workspaces.switchWorkspace('ws-algebra'); // admin there

      final p = await s.workspaces.addProperty('Gedung baru', description: 'Lab komputer');
      expect(s.workspaces.properties.map((e) => e.name), contains('Gedung baru'));

      await s.workspaces.updateProperty(p.id, name: 'Gedung D');
      expect(s.workspaces.property(p.id).name, 'Gedung D');
      expect(s.workspaces.property(p.id).description, 'Lab komputer');
      expect(s.db.properties[p.id]!.name, 'Gedung D');

      await s.workspaces.deleteProperty(p.id);
      expect(s.workspaces.knowsProperty(p.id), isFalse);
      expect(s.db.properties.containsKey(p.id), isFalse);
    });

    test('deleting a property removes its rooms from storage and from RoomViewModel', () async {
      final (s, _, _) = await makeState();
      await s.session.signIn(demo, pass);
      await s.workspaces.switchWorkspace('ws-algebra');
      expect(s.rooms.rooms('p-mts'), isNotEmpty);

      await s.workspaces.deleteProperty('p-mts');
      await pumpEventQueue();
      expect(s.rooms.rooms('p-mts'), isEmpty);
      expect(s.db.rooms.values.where((r) => r.propertyId == 'p-mts'), isEmpty);
    });
  });

  group('WorkspaceRepository via WorkspaceViewModel', () {
    test('rename a workspace', () async {
      final (s, _, _) = await makeState();
      await s.session.signIn(demo, pass);
      await s.workspaces.renameWorkspace('ws-rumah-demo', 'Rumah Sorong');
      expect(s.workspaces.workspaces.firstWhere((w) => w.id == 'ws-rumah-demo').name, 'Rumah Sorong');
      expect(s.db.workspaces['ws-rumah-demo']!.name, 'Rumah Sorong');
    });

    test('delete the open workspace: its properties and rooms go, another workspace opens', () async {
      final (s, _, _) = await makeState();
      await s.session.signIn(demo, pass);
      await s.workspaces.switchWorkspace('ws-rumah-demo');

      await s.workspaces.deleteWorkspace('ws-rumah-demo');
      await pumpEventQueue();
      expect(s.workspaces.workspaces.map((w) => w.id), isNot(contains('ws-rumah-demo')));
      expect(s.workspaces.current, isNotNull);
      expect(s.db.properties.containsKey('p-rumah'), isFalse);
      expect(s.rooms.rooms('p-rumah'), isEmpty);
    });
  });

  group('RoomRepository via RoomViewModel', () {
    test('create, rename, save and delete a room', () async {
      final (s, _, _) = await makeState();
      await s.session.signIn(demo, pass);

      final r = await s.rooms.addRoom('p-a', 'Gudang');
      expect(s.rooms.room(r.id).status, RoomStatus.belum);

      await s.rooms.renameRoom(r.id, 'Gudang olahraga');
      expect(s.rooms.room(r.id).name, 'Gudang olahraga');
      expect(s.db.rooms[r.id]!.name, 'Gudang olahraga');

      await s.rooms.saveRoom(s.rooms.room(r.id).copyWith(heightMm: 3000));
      expect(s.db.rooms[r.id]!.heightMm, 3000);

      await s.rooms.deleteRoom(r.id);
      expect(s.rooms.find(r.id), isNull);
      expect(s.db.rooms.containsKey(r.id), isFalse);
    });
  });

  test('ViewModels notify their listeners (the Views) on every change', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn(demo, pass);
    var calls = 0;
    s.rooms.addListener(() => calls++);
    await s.rooms.addRoom('p-a', 'Gudang');
    expect(calls, greaterThan(0));
  });
}
