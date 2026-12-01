import 'package:flutter/foundation.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/services/uploader.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';

/// ViewModel for the upload queue (tab Unggah, M12) and the offline banner:
/// sends waiting rooms one by one while online, keeps progress, retries failures.
class UploadViewModel extends ChangeNotifier {
  UploadViewModel({required this.rooms, required this.uploader, required this.network}) {
    rooms.addListener(notifyListeners);
    network.addListener(_onNetwork);
  }

  final RoomViewModel rooms;
  final Uploader uploader;
  final NetworkStatus network;

  /// roomId → (sent, total) bytes while uploading.
  final progress = <String, (int, int)>{};
  bool _pumping = false;

  bool get online => network.online;

  /// "Mode offline (uji)" in the profile: hold uploads as if there were no signal.
  set online(bool v) => network.online = v;

  /// When the phone went offline, for the banner ("Offline sejak 10.42").
  DateTime? offlineSince;

  /// Rooms of this user's workspaces that are queued, uploading, failed, or sent in the last 24 hours.
  List<Room> get uploadList {
    const order = {RoomStatus.mengunggah: 0, RoomStatus.gagal: 1, RoomStatus.menunggu: 2, RoomStatus.terunggah: 3};
    final today = DateTime.now().subtract(const Duration(hours: 24));
    return rooms.all
        .where((r) => rooms.workspaces.knowsProperty(r.propertyId))
        .where(
          (r) =>
              r.status == RoomStatus.menunggu ||
              r.status == RoomStatus.mengunggah ||
              r.status == RoomStatus.gagal ||
              (r.status == RoomStatus.terunggah && (r.uploadedAt?.isAfter(today) ?? false)),
        )
        .toList()
      ..sort((a, b) {
        final c = order[a.status]!.compareTo(order[b.status]!);
        return c != 0 ? c : (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0));
      });
  }

  int get pendingCount => rooms.all.where((r) => r.status == RoomStatus.menunggu || r.status == RoomStatus.mengunggah).length;

  /// Called once at app start: sends whatever was left in the queue.
  void start() => _pump();

  Future<void> queueUpload(Room r) async {
    await rooms.saveRoom(r.copyWith(status: RoomStatus.menunggu, clearError: true));
    _pump();
  }

  /// "Unggah semua sekarang": failed rooms go back in line too.
  Future<void> retryAll() async {
    for (final r in rooms.all.where((r) => r.status == RoomStatus.gagal).toList()) {
      await rooms.saveRoom(r.copyWith(status: RoomStatus.menunggu, clearError: true));
    }
    _pump();
  }

  void _onNetwork() {
    offlineSince = network.online ? null : DateTime.now();
    notifyListeners();
    if (network.online) _pump();
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (network.online) {
        final next = rooms.all.where((r) => r.status == RoomStatus.menunggu).firstOrNull;
        if (next == null) break;
        await rooms.saveRoom(next.copyWith(status: RoomStatus.mengunggah));
        try {
          await uploader.upload(
            next,
            onProgress: (sent, total) {
              progress[next.id] = (sent, total);
              notifyListeners();
            },
          );
          await _set(next.id, (r) => r.copyWith(status: RoomStatus.terunggah, uploadedAt: DateTime.now(), clearError: true));
        } on OfflineException {
          await _set(next.id, (r) => r.copyWith(status: RoomStatus.menunggu));
        } on UploadException catch (e) {
          await _set(next.id, (r) => r.copyWith(status: RoomStatus.gagal, error: e.message));
        } finally {
          progress.remove(next.id);
        }
      }
    } finally {
      _pumping = false;
    }
  }

  /// Updates the room if it still exists (it may have been deleted while sending).
  Future<void> _set(String id, Room Function(Room) change) async {
    final r = rooms.find(id);
    if (r != null) await rooms.saveRoom(change(r));
  }

  @override
  void dispose() {
    rooms.removeListener(notifyListeners);
    network.removeListener(_onNetwork);
    super.dispose();
  }
}
