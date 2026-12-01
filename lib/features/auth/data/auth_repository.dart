/// Auth contract. The screens only know this interface, so the fake below and the
/// Firebase version are interchangeable.
abstract class AuthRepository {
  Future<AppUser> signIn({required String email, required String password});
  Future<AppUser> signUp({required String name, required String email, required String password});

  /// Opens the Google account picker. Throws [AuthCancelled] when the user closes it.
  Future<AppUser> signInWithGoogle();
  Future<void> signOut();

  /// The signed-in user after an app restart, or null. [saved] is the session the
  /// app stored itself; Firebase ignores it because it keeps its own session.
  Future<AppUser?> restore(AppUser? saved);

  /// Sends a reset link. Never says whether the email exists (no account fishing).
  Future<void> sendPasswordReset(String email);
  Future<void> sendEmailVerification();

  /// Asks the server again whether the email is verified (after the user tapped the link).
  Future<AppUser> reload();
  Future<AppUser> updateName(String name);

  /// Checks [current] first, then sets [next].
  Future<void> changePassword({required String current, required String next});

  /// Confirms with [password] (email accounts) or the Google picker (Google accounts), then deletes.
  Future<void> deleteAccount({String? password});
}

enum SignInMethod { password, google }

class AppUser {
  const AppUser({required this.name, required this.email, this.verified = true, this.method = SignInMethod.password});

  final String name;
  final String email;
  final bool verified;
  final SignInMethod method;

  AppUser copyWith({String? name, bool? verified}) =>
      AppUser(name: name ?? this.name, email: email, verified: verified ?? this.verified, method: method);
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The user closed the Google picker. Not an error: the screen just stays as it was.
class AuthCancelled implements Exception {}

/// In-memory stand-in for Firebase Auth, used by the tests.
/// Demo account: demo@ruangscan.id (password in the test helpers).
class FakeAuthRepository implements AuthRepository {
  final _users = <String, ({String name, String password, bool verified})>{
    'demo@ruangscan.id': (name: 'Akun Demo', password: 'ruangscan123', verified: true),
  };

  static const _delay = Duration(milliseconds: 900);

  String? _current;
  final resetsSent = <String>[];
  int verificationsSent = 0;

  /// Tests set this to stand in for the Google picker (null = user cancels).
  AppUser? googleAccount;

  AppUser _user(String key) {
    final u = _users[key]!;
    return AppUser(name: u.name, email: key, verified: u.verified);
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) async {
    await Future<void>.delayed(_delay);
    final key = email.toLowerCase();
    final user = _users[key];
    if (user == null || user.password != password) {
      throw const AuthException('Email atau password salah.');
    }
    _current = key;
    return _user(key);
  }

  @override
  Future<AppUser> signUp({required String name, required String email, required String password}) async {
    await Future<void>.delayed(_delay);
    final key = email.toLowerCase();
    if (_users.containsKey(key)) {
      throw const AuthException('Email ini sudah terdaftar. Silakan masuk.');
    }
    _users[key] = (name: name, password: password, verified: false);
    _current = key;
    verificationsSent++;
    return _user(key);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    final g = googleAccount;
    if (g == null) throw AuthCancelled();
    _current = g.email.toLowerCase();
    return AppUser(name: g.name, email: g.email, method: SignInMethod.google);
  }

  @override
  Future<void> signOut() async => _current = null;

  @override
  Future<AppUser?> restore(AppUser? saved) async {
    if (saved != null) _current = saved.email.toLowerCase();
    return saved;
  }

  @override
  Future<void> sendPasswordReset(String email) async => resetsSent.add(email.toLowerCase());

  @override
  Future<void> sendEmailVerification() async => verificationsSent++;

  @override
  Future<AppUser> reload() async => _user(_current!);

  /// Test hook: the user tapped the link in the verification email.
  void markVerified(String email) {
    final u = _users[email.toLowerCase()]!;
    _users[email.toLowerCase()] = (name: u.name, password: u.password, verified: true);
  }

  @override
  Future<AppUser> updateName(String name) async {
    final u = _users[_current!]!;
    _users[_current!] = (name: name, password: u.password, verified: u.verified);
    return _user(_current!);
  }

  @override
  Future<void> changePassword({required String current, required String next}) async {
    final u = _users[_current!]!;
    if (u.password != current) throw const AuthException('Password sekarang salah.');
    _users[_current!] = (name: u.name, password: next, verified: u.verified);
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final u = _users[_current];
    if (u != null && password != null && u.password != password) throw const AuthException('Password salah.');
    _users.remove(_current);
    _current = null;
  }
}
