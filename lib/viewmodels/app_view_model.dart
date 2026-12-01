import 'package:flutter/foundation.dart';

import 'package:ruangscan/repositories/settings_repository.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';

/// ViewModel for the app shell: start-up (loading, load error), onboarding (S01),
/// and the bottom tab of the home screen. The root screen picks what to show from it.
class AppViewModel extends ChangeNotifier {
  AppViewModel({required this.openStorage, required this.settings, required this.session, required this.rooms, required this.upload}) {
    session.addListener(_onSession);
  }

  /// Reads the phone's stored data into memory.
  final Future<void> Function() openStorage;
  final SettingsRepository settings;
  final SessionViewModel session;
  final RoomViewModel rooms;
  final UploadViewModel upload;

  bool ready = false;
  String? loadErrorCode;

  Future<void> init() async {
    try {
      await openStorage();
    } catch (_) {
      loadErrorCode = 'STORE_LOAD_FAILED';
      ready = true;
      notifyListeners();
      return;
    }
    loadErrorCode = null;
    await rooms.load();
    await session.restore();
    ready = true;
    notifyListeners();
    upload.start();
  }

  // ------------------------------------------------------------ onboarding (S01)

  bool get onboarded => settings.onboarded;

  Future<void> finishOnboarding() async {
    await settings.setOnboarded(true);
    notifyListeners();
  }

  Future<void> replayOnboarding() async {
    await settings.setOnboarded(false);
    notifyListeners();
  }

  // ------------------------------------------------------------ home tabs (0 Properti, 1 Unggah, 2 Profil)

  int homeTab = 0;

  /// Signing out (or deleting the account) starts the next user on the first tab.
  void _onSession() {
    if (session.user == null) homeTab = 0;
  }

  void goToTab(int i) {
    if (homeTab == i) return;
    homeTab = i;
    notifyListeners();
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }
}
