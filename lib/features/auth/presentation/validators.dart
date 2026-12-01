/// Form checks shared by Masuk and Daftar. Return null when valid, a message otherwise.
class Validators {
  Validators._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? name(String v) => v.trim().isEmpty ? 'Nama wajib diisi.' : null;

  static String? email(String v) {
    if (v.trim().isEmpty) return 'Email wajib diisi.';
    if (!_email.hasMatch(v.trim())) return 'Format email belum benar, contoh: nama@email.com';
    return null;
  }

  static String? password(String v) {
    if (v.isEmpty) return 'Password wajib diisi.';
    if (v.length < 8) return 'Minimal 8 karakter.';
    return null;
  }
}
