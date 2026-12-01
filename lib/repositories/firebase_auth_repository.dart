import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/repositories/google_config.dart';

/// Real accounts on Firebase Authentication: email + password, and Google.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance {
    // Reset and verification emails go out in Indonesian.
    _auth.setLanguageCode('id');
  }

  final FirebaseAuth _auth;
  Future<void>? _googleReady;

  User get _me {
    final u = _auth.currentUser;
    if (u == null) throw const AuthException('Sesi sudah berakhir. Silakan masuk lagi.');
    return u;
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseAuthException catch (e) {
      throw AuthException(messageFor(e.code));
    }
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) => _guard(() async {
    final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
    return _toAppUser(cred.user!);
  });

  @override
  Future<AppUser> signUp({required String name, required String email, required String password}) => _guard(() async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    await cred.user!.updateDisplayName(name);
    try {
      await cred.user!.sendEmailVerification();
    } catch (_) {
      // The banner on the home screen offers "Kirim ulang", so a failed first send is not fatal.
    }
    return AppUser(name: name, email: cred.user!.email ?? email, verified: false);
  });

  // ---------------------------------------------------------------- Google

  Future<AuthCredential> _googleCredential() async {
    final g = GoogleSignIn.instance;
    _googleReady ??= g.initialize(clientId: GoogleConfig.iosClientId, serverClientId: GoogleConfig.webClientId);
    await _googleReady;
    try {
      final account = await g.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthException('Google tidak mengirim data akun. Coba lagi.');
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw AuthCancelled();
      throw AuthException('Masuk dengan Google gagal. Coba lagi. (Kode: ${e.code.name})');
    }
  }

  @override
  Future<AppUser> signInWithGoogle() => _guard(() async {
    // Browser test run: Firebase's own Google popup (the google_sign_in picker is phone-only).
    final cred = kIsWeb ? await _webPopup(() => _auth.signInWithPopup(GoogleAuthProvider())) : await _auth.signInWithCredential(await _googleCredential());
    return _toAppUser(cred.user!);
  });

  /// Closing the popup counts as cancelling, like closing the picker on the phone.
  Future<UserCredential> _webPopup(Future<UserCredential> Function() open) async {
    try {
      return await open();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') throw AuthCancelled();
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleReady != null) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<AppUser?> restore(AppUser? saved) async {
    // The first event tells us whether Firebase still has a session on this phone.
    final u = await _auth.authStateChanges().first;
    return u == null ? null : _toAppUser(u);
  }

  // ---------------------------------------------------------------- account

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Same answer whether or not the email has an account.
      if (e.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> sendEmailVerification() => _guard(() => _me.sendEmailVerification());

  @override
  Future<AppUser> reload() => _guard(() async {
    await _me.reload();
    return _toAppUser(_auth.currentUser!);
  });

  @override
  Future<AppUser> updateName(String name) => _guard(() async {
    await _me.updateDisplayName(name);
    await _me.reload();
    return _toAppUser(_auth.currentUser!);
  });

  @override
  Future<void> changePassword({required String current, required String next}) => _guard(() async {
    final u = _me;
    try {
      await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: current));
    } on FirebaseAuthException catch (e) {
      if (_wrongPassword(e.code)) throw const AuthException('Password sekarang salah.');
      rethrow;
    }
    await u.updatePassword(next);
  });

  @override
  Future<void> deleteAccount({String? password}) => _guard(() async {
    final u = _me;
    try {
      if (password != null) {
        await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: password));
      } else if (kIsWeb) {
        await _webPopup(() => u.reauthenticateWithPopup(GoogleAuthProvider()));
      } else {
        await u.reauthenticateWithCredential(await _googleCredential());
      }
    } on FirebaseAuthException catch (e) {
      if (_wrongPassword(e.code)) throw const AuthException('Password salah.');
      if (e.code == 'user-mismatch') throw const AuthException('Pilih akun Google yang sama dengan akun ini.');
      rethrow;
    }
    await u.delete();
    if (_googleReady != null) await GoogleSignIn.instance.signOut();
  });

  static bool _wrongPassword(String code) => code == 'wrong-password' || code == 'invalid-credential' || code == 'invalid-login-credentials';

  AppUser _toAppUser(User u) {
    final email = u.email ?? '';
    final name = (u.displayName ?? '').trim();
    final google = u.providerData.any((p) => p.providerId == 'google.com');
    final hasPassword = u.providerData.any((p) => p.providerId == 'password');
    return AppUser(
      name: name.isEmpty ? email.split('@').first : name,
      email: email,
      verified: u.emailVerified,
      method: google && !hasPassword ? SignInMethod.google : SignInMethod.password,
    );
  }

  /// Firebase error codes in plain Indonesian.
  static String messageFor(String code) => switch (code) {
    'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-login-credentials' => 'Email atau password salah.',
    'email-already-in-use' => 'Email ini sudah terdaftar. Silakan masuk.',
    'invalid-email' => 'Format email tidak valid.',
    'weak-password' => 'Password terlalu lemah. Pakai minimal 8 karakter.',
    'user-disabled' => 'Akun ini dinonaktifkan. Hubungi admin.',
    'too-many-requests' => 'Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.',
    'network-request-failed' => 'Tidak ada koneksi internet. Periksa sinyal lalu coba lagi.',
    'requires-recent-login' => 'Demi keamanan, keluar lalu masuk lagi, kemudian ulangi.',
    'account-exists-with-different-credential' => 'Email ini sudah terdaftar dengan password. Masuk dengan email dan password.',
    _ => 'Ada masalah. Coba lagi. (Kode: $code)',
  };
}
