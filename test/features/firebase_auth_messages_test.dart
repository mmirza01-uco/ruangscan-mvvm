import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/features/auth/data/firebase_auth_repository.dart';

void main() {
  test('Firebase error codes become plain Indonesian messages', () {
    expect(FirebaseAuthRepository.messageFor('invalid-credential'), 'Email atau password salah.');
    expect(FirebaseAuthRepository.messageFor('wrong-password'), 'Email atau password salah.');
    expect(FirebaseAuthRepository.messageFor('email-already-in-use'), 'Email ini sudah terdaftar. Silakan masuk.');
    expect(FirebaseAuthRepository.messageFor('network-request-failed'), contains('koneksi'));
    expect(FirebaseAuthRepository.messageFor('something-new'), contains('Kode: something-new'));
  });
}
