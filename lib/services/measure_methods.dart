import 'package:flutter/services.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/services/roomplan_import.dart';

/// Strategy pattern: each way of getting a room's plan is one [MeasureMethod].
/// The method screen (M08) only asks "are you available?"; adding a new method later
/// (e.g. importing an old floor plan) does not touch the screens.
abstract class MeasureMethod {
  const MeasureMethod();

  String get name;
  MeasureSource get source;
  Future<bool> isAvailable();
}

/// Tape measure or laser + photos. Works on every phone; the main path.
class ManualMethod extends MeasureMethod {
  const ManualMethod();

  @override
  String get name => 'Ukur manual dan foto';

  @override
  MeasureSource get source => MeasureSource.manual;

  @override
  Future<bool> isAvailable() async => true;
}

/// Apple RoomPlan through a platform channel. The Swift side is not written yet
/// (no LiDAR device to test on), so the channel reports "not available" and the
/// sample scan stands in for a real one.
class LidarMethod extends MeasureMethod {
  LidarMethod({MethodChannel? channel, this.importer = const RoomPlanImporter()}) : _channel = channel ?? const MethodChannel('ruangscan/roomplan');

  final MethodChannel _channel;
  final RoomPlanImporter importer;

  @override
  String get name => 'Pindai otomatis (LiDAR)';

  @override
  MeasureSource get source => MeasureSource.lidar;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Fills a room from the bundled sample scan. Photos are still taken by hand afterwards.
  Future<Room> fromSample(Room room) async => apply(room, await RoomPlanImporter.loadSample());

  Room apply(Room room, Map<String, dynamic> scan) {
    final r = importer.parse(scan);
    return room.copyWith(
      status: RoomStatus.draf,
      source: MeasureSource.lidar,
      corners: r.corners,
      openings: r.openings,
      heightMm: r.heightMm,
      photos: const {},
    );
  }
}
