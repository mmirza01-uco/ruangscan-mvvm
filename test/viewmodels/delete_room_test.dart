import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/models.dart';

import '../helpers.dart';

void main() {
  test('petugas: only clear a room not uploaded yet, never delete', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn('demo@ruangscan.id', 'ruangscan123'); // petugas at SMA Averos
    expect(s.rooms.canDeleteRoom(s.rooms.room('r-xi1')), isFalse);
    expect(s.rooms.canClearRoom(s.rooms.room('r-xi1')), isTrue); // draf
    expect(s.rooms.canClearRoom(s.rooms.room('r-x1')), isFalse); // terunggah
    expect(s.rooms.canClearRoom(s.rooms.room('r-xi2')), isFalse); // nothing measured yet
  });

  test('pemilik (Pribadi) and admin may delete; not while uploading', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn('demo@ruangscan.id', 'ruangscan123');
    expect(s.rooms.canDeleteRoom(s.rooms.room('r-tamu')), isTrue); // pemilik, Pribadi
    expect(s.rooms.canDeleteRoom(s.rooms.room('r-mts1')), isTrue); // admin at MTs
    expect(s.rooms.canClearRoom(s.rooms.room('r-tamu')), isTrue); // even uploaded
    await s.rooms.saveRoom(s.rooms.room('r-tamu').copyWith(status: RoomStatus.mengunggah));
    expect(s.rooms.canDeleteRoom(s.rooms.room('r-tamu')), isFalse);
  });

  test('delete removes the room and its photos; clear keeps it as Belum diukur', () async {
    final (s, _, _) = await makeState();
    final photos = s.rooms.photos as FakePhotoService;
    await s.session.signIn('demo@ruangscan.id', 'ruangscan123');
    await s.rooms.saveRoom(s.rooms.room('r-kamar2').copyWith(photos: {0: '/fake/k2_D1.jpg'}));
    await s.rooms.saveRoom(s.rooms.room('r-tamu').copyWith(photos: {0: '/fake/tamu_D1.jpg'}));

    await s.rooms.clearRoom('r-kamar2');
    final k2 = s.rooms.room('r-kamar2');
    expect(k2.status, RoomStatus.belum);
    expect(k2.corners, isEmpty);
    expect(k2.name, 'Kamar 2');
    expect(photos.discarded, contains('/fake/k2_D1.jpg'));

    await s.rooms.deleteRoom('r-tamu');
    expect(s.rooms.rooms('p-rumah').map((r) => r.id), isNot(contains('r-tamu')));
    expect(s.db.rooms.containsKey('r-tamu'), isFalse);
    expect(photos.discarded, contains('/fake/tamu_D1.jpg'));
  });
}
