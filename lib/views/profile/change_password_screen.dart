import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_error_banner.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/views/auth/forgot_password_screen.dart';
import 'package:ruangscan/views/auth/validators.dart';

/// A06 Ganti password: current password first, then the new one. Success = toast on Profil (A06b).
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  String? _currentError, _nextError, _formError;
  bool _loading = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _currentError = _current.text.isEmpty ? 'Password sekarang wajib diisi.' : null;
      _nextError = Validators.password(_next.text) ?? (_next.text == _current.text ? 'Password baru harus beda dari yang sekarang.' : null);
      _formError = null;
    });
    if (_currentError != null || _nextError != null) return;
    setState(() => _loading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<SessionViewModel>().changePassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Password sudah diganti.')));
    } on AuthException catch (e) {
      setState(() => e.message == 'Password sekarang salah.' ? _currentError = e.message : _formError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.select<SessionViewModel, String>((vm) => vm.user?.email ?? '');
    return Scaffold(
      appBar: AppBar(title: const Text('Ganti password')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(RsSize.gutter, 24, RsSize.gutter, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Untuk keamanan, tulis password yang sekarang dulu.', style: TextStyle(fontSize: 16, color: RsColors.ink2)),
                    const SizedBox(height: 28),
                    if (_formError != null) ...[RsErrorBanner(_formError!), const SizedBox(height: 20)],
                    RsTextField(
                      label: 'Password sekarang',
                      controller: _current,
                      password: true,
                      errorText: _currentError,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.password],
                      onChanged: (_) => _currentError == null ? null : setState(() => _currentError = null),
                    ),
                    const SizedBox(height: 20),
                    RsTextField(
                      label: 'Password baru',
                      controller: _next,
                      password: true,
                      helper: 'Minimal 8 karakter.',
                      errorText: _nextError,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onSubmitted: (_) => _save(),
                      onChanged: (_) => _nextError == null ? null : setState(() => _nextError = null),
                    ),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: RsLink(
                        'Lupa password sekarang?',
                        size: 15,
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: email)));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            StackedFooter(
              children: [RsButton(label: 'Simpan password baru', loading: _loading, onPressed: _save)],
            ),
          ],
        ),
      ),
    );
  }
}
