import 'package:flutter/foundation.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/repositories/settings_repository.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';

/// ViewModel for the signed-in user: sign in/up/out, Google, email verification,
/// and the account screens (A01-A10). After a sign-in it asks [workspaces] to load.
class SessionViewModel extends ChangeNotifier {
  SessionViewModel({required this.auth, required this.settings, required this.workspaces});

  final AuthRepository auth;
  final SettingsRepository settings;
  final WorkspaceViewModel workspaces;

  AppUser? _user;
  AppUser? get user => _user;

  /// After an app restart: the session Firebase (or the fake) still has.
  Future<void> restore() async {
    try {
      _user = await auth.restore(settings.savedUser);
    } catch (_) {
      _user = null; // can't confirm the session: show sign-in instead of guessing
    }
    if (_user != null) await workspaces.loadFor(_user!.email);
    notifyListeners();
  }

  Future<void> signIn(String email, String password) => _enter(auth.signIn(email: email, password: password));

  /// Google sign-in. A brand-new Google user has no workspace yet; the root screen sends them to M03.
  Future<void> signInWithGoogle() => _enter(auth.signInWithGoogle());

  /// Sign-up creates the account; the first workspace comes from M03 Jenis akun.
  Future<AppUser> signUp({required String name, required String email, required String password}) => auth.signUp(name: name, email: email, password: password);

  /// M03: the first workspace, personal ("Rumah saya") or an organization.
  Future<void> startWith(AppUser u, {required WorkspaceType type, String? orgName}) async {
    _user = u;
    await workspaces.loadFor(u.email);
    final ws = await workspaces.createWorkspace(type == WorkspaceType.org ? orgName! : 'Rumah saya', type);
    await settings.saveSession(u, workspaceId: ws.id);
    notifyListeners();
  }

  Future<void> _enter(Future<AppUser> signingIn) async {
    _user = await signingIn;
    await settings.saveSession(_user!);
    await workspaces.loadFor(_user!.email);
    notifyListeners();
  }

  Future<void> signOut() async {
    await auth.signOut();
    await _forget();
  }

  Future<void> _forget() async {
    verifyBannerHidden = false;
    _user = null;
    await settings.clearSession();
    workspaces.clear();
    notifyListeners();
  }

  // ------------------------------------------------------------ email verification

  /// The "verifikasi email" banner was closed for this app session.
  bool verifyBannerHidden = false;

  bool get showVerifyBanner => _user != null && !_user!.verified && !verifyBannerHidden;

  void hideVerifyBanner() {
    verifyBannerHidden = true;
    notifyListeners();
  }

  Future<void> resendVerification() => auth.sendEmailVerification();

  /// Returns true when the email is now verified.
  Future<bool> checkVerified() async {
    _user = await auth.reload();
    notifyListeners();
    return _user!.verified;
  }

  // ------------------------------------------------------------ account (A01-A10)

  Future<void> sendPasswordReset(String email) => auth.sendPasswordReset(email);

  Future<void> updateName(String name) async {
    _user = await auth.updateName(name);
    await settings.saveSession(_user!, workspaceId: workspaces.current?.id);
    notifyListeners();
  }

  Future<void> changePassword({required String current, required String next}) => auth.changePassword(current: current, next: next);

  /// A07/A08: confirm, delete the account, then remove what it owned on this phone.
  Future<void> deleteAccount({String? password}) async {
    final blocker = workspaces.deleteBlocker;
    if (blocker != null) throw blocker;
    await auth.deleteAccount(password: password);
    await workspaces.removeAccountData();
    await _forget();
  }
}
