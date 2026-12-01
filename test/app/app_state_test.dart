import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/viewmodels/app_state.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';

import '../helpers.dart';

Room completeRoom(Room r) => r.copyWith(
  status: RoomStatus.draf,
  shape: ShapeKind.rect,
  inputs: [8000, 7200],
  corners: ShapeFactory.build(ShapeKind.rect, [8000, 7200]),
  heightMm: 3200,
  photos: {0: '/a', 1: '/b', 2: '/c', 3: '/d'},
);

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('demo surveyor sees only the three assigned properties', () async {
    final (s, _, _) = await makeState();
    await s.signIn('demo@ruangscan.id', 'ruangscan123');
    expect(s.current!.name, 'SMA Averos');
    expect(s.role, Role.surveyor);
    expect(s.properties.map((p) => p.name), ['Gedung A', 'Gedung B', 'Gedung C']);
    expect(s.workspaces.length, 3);
  });

  test('personal plan allows one property (S13)', () async {
    final (s, _, _) = await makeState();
    final u = await s.signUp(name: 'Siti', email: 'siti@email.com', password: 'rahasia123');
    await s.startWith(u, type: WorkspaceType.personal);
    expect(s.current!.isPersonal, isTrue);
    await s.addProperty('Rumah Jl. Kenanga');
    expect(() => s.addProperty('Kontrakan'), throwsA(isA<QuotaException>()));
  });

  test('queued room uploads when online, waits when offline', () async {
    final (s, _, up) = await makeState();
    await s.signIn('demo@ruangscan.id', 'ruangscan123');
    final r = s.room('r-xi2');

    s.network.online = false;
    await s.queueUpload(completeRoom(r));
    await settle();
    expect(s.room(r.id).status, RoomStatus.menunggu);
    expect(s.offlineSince, isNotNull);

    s.network.online = true;
    await settle();
    await settle();
    expect(s.room(r.id).status, RoomStatus.terunggah);
    expect(up.sent, 1);
  });

  test('a failed upload keeps the reason and can be retried', () async {
    final (s, _, up) = await makeState();
    await s.signIn('demo@ruangscan.id', 'ruangscan123');
    up.failWith = 'Foto dinding D2 hilang.';
    await s.queueUpload(completeRoom(s.room('r-xi3')));
    await settle();
    expect(s.room('r-xi3').status, RoomStatus.gagal);
    expect(s.room('r-xi3').error, 'Foto dinding D2 hilang.');

    up.failWith = null;
    await s.retryAll();
    await settle();
    await settle();
    expect(s.room('r-xi3').status, RoomStatus.terunggah);
    expect(s.room('r-xi3').error, isNull);
  });

  test('data and session survive a restart; a cut-off upload goes back in the queue', () async {
    final (s, mem, _) = await makeState();
    await s.signIn('demo@ruangscan.id', 'ruangscan123');
    final added = await s.addRoom('p-a', 'Gudang');
    await s.saveRoom(added.copyWith(status: RoomStatus.mengunggah));

    final s2 = AppState.local(store: mem, photos: FakePhotoService(), uploader: StubUploader(s.network)..failWith = 'x', network: s.network);
    s.network.online = false; // keep the queue still while checking
    await s2.init();
    expect(s2.user!.email, 'demo@ruangscan.id');
    expect(s2.room(added.id).name, 'Gudang');
    expect(s2.room(added.id).status, RoomStatus.menunggu);
  });

  test('switching workspace remembers the choice', () async {
    final (s, mem, _) = await makeState();
    await s.signIn('demo@ruangscan.id', 'ruangscan123');
    await s.switchWorkspace('ws-rumah-demo');
    final s2 = AppState.local(store: mem, photos: FakePhotoService(), network: s.network);
    await s2.init();
    expect(s2.current!.id, 'ws-rumah-demo');
  });
}
