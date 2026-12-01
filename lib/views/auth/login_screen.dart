import 'package:flutter/material.dart';

import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_error_banner.dart';
import 'package:ruangscan/views/widgets/rs_logo.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/views/auth/forgot_password_screen.dart';
import 'package:ruangscan/views/auth/signup_screen.dart';
import 'package:ruangscan/views/auth/validators.dart';

/// M01 Masuk.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;
  String? _formError;
  bool _loading = false;
  bool _googleLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = Validators.email(_email.text);
      _passwordError = _password.text.isEmpty ? 'Password wajib diisi.' : null;
      _formError = null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() => _loading = true);
    try {
      // The root switches to the home shell once a user is signed in.
      await context.read<SessionViewModel>().signIn(_email.text.trim(), _password.text);
    } on AuthException catch (e) {
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      _googleLoading = true;
      _formError = null;
    });
    try {
      // A new Google user has no workspace yet; the root then shows Jenis akun.
      await context.read<SessionViewModel>().signInWithGoogle();
    } on AuthCancelled {
      // Closed the picker: nothing to say.
    } on AuthException catch (e) {
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(RsSize.gutter, 48, RsSize.gutter, 24),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(alignment: Alignment.centerLeft, child: RsLogo(size: 44)),
                const SizedBox(height: 28),
                Text('Masuk ke RuangScan', style: t.headlineMedium),
                const SizedBox(height: 6),
                Text('Ukur ruangan di HP, edit denah di komputer.', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                const SizedBox(height: 40),
                if (_formError != null) ...[RsErrorBanner(_formError!), const SizedBox(height: 20)],
                RsTextField(
                  label: 'Email',
                  controller: _email,
                  hint: 'nama@email.com',
                  errorText: _emailError,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) => _emailError == null ? null : setState(() => _emailError = null),
                ),
                const SizedBox(height: 20),
                RsTextField(
                  label: 'Password',
                  controller: _password,
                  password: true,
                  errorText: _passwordError,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) => _passwordError == null ? null : setState(() => _passwordError = null),
                  labelAction: RsLink(
                    'Lupa password?',
                    size: 15,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: _email.text.trim()))),
                  ),
                ),
                const SizedBox(height: 32),
                RsButton(label: 'Masuk', loading: _loading, onPressed: _submit),
                const SizedBox(height: 16),
                RsButton(label: 'Masuk dengan Google', secondary: true, loading: _googleLoading, onPressed: _loading ? null : _google),
                const SizedBox(height: 40),
                const Divider(color: RsColors.divider, height: 1),
                const SizedBox(height: 24),
                Text('Belum punya akun?', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: RsLink(
                    'Daftar gratis',
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen()));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
