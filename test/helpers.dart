import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';
import 'package:ruangscan/services/photo_service.dart';
import 'package:ruangscan/services/uploader.dart';
import 'package:ruangscan/viewmodels/view_models.dart';

/// Returns a path without touching the disk (widget tests run on fake time, real file IO would hang).
class FakePhotoService implements PhotoService {
  int taken = 0;
  bool deny = false;
  final discarded = <String>[];

  @override
  Future<void> discard(Iterable<String> paths) async => discarded.addAll(paths);

  @override
  Future<String?> take({required String roomId, required int wall, bool fromGallery = false}) async {
    if (deny) throw CameraDeniedException();
    taken++;
    return '/fake/${roomId}_D${wall + 1}.jpg';
  }
}

/// Uploader that never touches files. [failWith] makes every upload fail with that message.
class StubUploader implements Uploader {
  StubUploader(this.network);

  final NetworkStatus network;
  String? failWith;
  int sent = 0;

  @override
  Future<void> upload(Room room, {required void Function(int, int) onProgress}) async {
    if (!network.online) throw OfflineException();
    if (failWith != null) throw UploadException(failWith!);
    onProgress(1000, 1000);
    sent++;
  }
}

/// All ViewModels on in-memory storage, onboarding already done.
Future<(ViewModels, MemoryJsonStore, StubUploader)> makeState({MemoryJsonStore? store, bool onboarded = true}) async {
  final mem = store ?? MemoryJsonStore();
  final net = NetworkStatus();
  final up = StubUploader(net);
  final s = ViewModels.local(store: mem, photos: FakePhotoService(), uploader: up, network: net);
  await s.app.init();
  if (onboarded && !s.app.onboarded) await s.app.finishOnboarding();
  return (s, mem, up);
}
