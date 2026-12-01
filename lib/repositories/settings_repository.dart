import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/repositories/local_db.dart';

/// Model layer (MVVM): small app settings kept on the phone (onboarding seen, last session).
abstract class SettingsRepository {
  bool get onboarded;
  Future<void> setOnboarded(bool value);

  /// The signed-in user saved at the last sign-in, if any.
  AppUser? get savedUser;

  /// The workspace that was open last time.
  String? get lastWorkspaceId;

  Future<void> saveSession(AppUser user, {String? workspaceId});
  Future<void> clearSession();
}

class LocalSettingsRepository implements SettingsRepository {
  LocalSettingsRepository(this.db);

  final LocalDb db;

  Map<String, dynamic>? get _session => db.settings['session'] as Map<String, dynamic>?;

  @override
  bool get onboarded => db.settings['onboarded'] == true;

  @override
  Future<void> setOnboarded(bool value) async {
    db.settings['onboarded'] = value;
    await db.flush();
  }

  @override
  AppUser? get savedUser {
    final s = _session;
    return s == null ? null : AppUser(name: s['name'] as String, email: s['email'] as String);
  }

  @override
  String? get lastWorkspaceId => _session?['workspace'] as String?;

  @override
  Future<void> saveSession(AppUser user, {String? workspaceId}) async {
    db.settings['session'] = {'name': user.name, 'email': user.email, 'workspace': workspaceId ?? lastWorkspaceId};
    await db.flush();
  }

  @override
  Future<void> clearSession() async {
    db.settings.remove('session');
    await db.flush();
  }
}
