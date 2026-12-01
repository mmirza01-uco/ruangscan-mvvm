import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Taking a wall photo. An interface so tests (and the simulator, which has no camera) can use a stand-in.
abstract class PhotoService {
  /// Returns the saved file path, or null when the user backed out.
  /// Throws [CameraDeniedException] when camera permission is off.
  Future<String?> take({required String roomId, required int wall, bool fromGallery = false});

  /// Deletes saved photos (room deleted or its measurement cleared). Missing files are fine.
  Future<void> discard(Iterable<String> paths);
}

class CameraDeniedException implements Exception {}

class CameraUnavailableException implements Exception {}

/// Real photos through image_picker. Shrunk on the phone before saving (1600 px, quality 70),
/// so a wall photo is a few hundred KB instead of 3–5 MB: faster uploads on weak signal, less storage.
class DevicePhotoService implements PhotoService {
  final _picker = ImagePicker();

  @override
  Future<void> discard(Iterable<String> paths) async {
    if (kIsWeb) return; // browser test run: blob URLs go away with the tab
    for (final p in paths) {
      try {
        await File(p).delete();
      } catch (_) {
        // already gone
      }
    }
  }

  @override
  Future<String?> take({required String roomId, required int wall, bool fromGallery = false}) async {
    XFile? shot;
    try {
      shot = await _picker.pickImage(
        source: fromGallery ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 70,
      );
    } on PlatformException catch (e) {
      if (e.code == 'camera_access_denied' || e.code == 'photo_access_denied') throw CameraDeniedException();
      if (e.code == 'no_available_camera') throw CameraUnavailableException();
      rethrow;
    }
    if (shot == null) return null;
    if (kIsWeb) return shot.path; // browser test run: a blob: URL, kept for this tab only
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/photos');
    await dir.create(recursive: true);
    final path = '${dir.path}/${roomId}_D${wall + 1}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(shot.path).copy(path);
    return path;
  }
}
