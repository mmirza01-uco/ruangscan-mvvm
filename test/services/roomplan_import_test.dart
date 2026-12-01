import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/services/measure_methods.dart';
import 'package:ruangscan/services/roomplan_import.dart';

void main() {
  final sample = jsonDecode(File('assets/samples/roomplan_kelas.json').readAsStringSync()) as Map<String, dynamic>;

  test('sample scan becomes an 8 × 7,2 m room within scan noise', () {
    final r = const RoomPlanImporter().parse(sample);
    expect(r.corners.length, 4);
    final b = boundsSize(r.corners);
    expect(b.w, closeTo(8000, 30));
    expect(b.h, closeTo(7200, 30));
    expect(r.heightMm, 3210);
  });

  test('door lands on the bottom wall, window on the top wall', () {
    final r = const RoomPlanImporter().parse(sample);
    final door = r.openings.firstWhere((o) => o.type == OpeningType.pintu);
    final window = r.openings.firstWhere((o) => o.type == OpeningType.jendela);
    expect(wallSide(r.corners, door.wall), 'bawah');
    expect(wallSide(r.corners, window.wall), 'atas');
    expect(door.widthMm, 900);
    expect(window.widthMm, 1600);
    for (final o in r.openings) {
      expect(o.offsetMm + o.widthMm, lessThanOrEqualTo(wallLength(r.corners, o.wall) + 30));
    }
  });

  test('LiDAR method fills a room as a draft without photos', () async {
    final m = LidarMethod();
    const room = Room(id: 'r1', propertyId: 'p1', name: 'Kelas');
    final filled = m.apply(room, sample);
    expect(filled.status, RoomStatus.draf);
    expect(filled.source, MeasureSource.lidar);
    expect(filled.hasPlan, isTrue);
    expect(filled.missingPhotos.length, 4);
  });
}
