import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:ruangscan/models/models.dart';

/// Whether the phone can reach the server. Local phase: switched by hand in Profil ("Mode offline")
/// so the offline flow can be shown and tested. The Firebase phase replaces this with a real check.
class NetworkStatus extends ValueNotifier<bool> {
  NetworkStatus({bool online = true}) : super(online);

  bool get online => value;
  set online(bool v) => value = v;
}

class UploadException implements Exception {
  const UploadException(this.message, {this.code = 'UPLOAD_FAILED'});

  final String message;
  final String code;
}

class OfflineException implements Exception {}

/// Sends one room (plan + photos) to the server.
abstract class Uploader {
  Future<void> upload(Room room, {required void Function(int sentBytes, int totalBytes) onProgress});
}

/// Stand-in for Firebase Storage + Firestore: checks the photos are still there, then pretends to send them.
class FakeUploader implements Uploader {
  FakeUploader(this.network, {this.step = const Duration(milliseconds: 350)});

  final NetworkStatus network;
  final Duration step;

  @override
  Future<void> upload(Room room, {required void Function(int, int) onProgress}) async {
    var total = 2000; // the plan itself, about 2 KB
    for (final e in room.photos.entries) {
      if (kIsWeb) {
        total += 200000; // browser test run: no file system to check, assume ~200 KB a photo
        continue;
      }
      final f = File(e.value);
      if (!f.existsSync()) {
        throw UploadException('Foto dinding D${e.key + 1} hilang.', code: 'PHOTO_MISSING');
      }
      total += f.lengthSync();
    }
    const ticks = 8;
    for (var i = 1; i <= ticks; i++) {
      if (!network.online) throw OfflineException();
      await Future<void>.delayed(step);
      onProgress((total * i / ticks).round(), total);
    }
  }
}
