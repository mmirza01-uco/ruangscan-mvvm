import 'package:flutter/material.dart';

import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_error_banner.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/views/auth/account_type_screen.dart';
import 'package:ruangscan/views/auth/validators.dart';

/// M02 Daftar.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _formError;
  bool _agreed = false;
  bool _agreeError = false;
  bool _loading = false;
  bool _googleLoading = false;

  Future<void> _google() async {
    setState(() {
      _googleLoading = true;
      _formError = null;
    });
    final nav = Navigator.of(context);
    try {
      await context.read<SessionViewModel>().signInWithGoogle();
      // Back to the root: it shows Jenis akun for a new account, home for an existing one.
      nav.popUntil((r) => r.isFirst);
    } on AuthCancelled {
      // Closed the picker.
    } on AuthException catch (e) {
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _nameError = Validators.name(_name.text);
      _emailError = Validators.email(_email.text);
      _passwordError = Validators.password(_password.text);
      _agreeError = !_agreed;
      _formError = null;
    });
    if (_nameError != null || _emailError != null || _passwordError != null || _agreeError) return;

    setState(() => _loading = true);
    try {
      final user = await context.read<SessionViewModel>().signUp(name: _name.text.trim(), email: _email.text.trim(), password: _password.text);
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => AccountTypeScreen(user: user)));
    } on AuthException catch (e) {
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Buat akun', style: t.headlineMedium),
                const SizedBox(height: 6),
                Text('Gratis. Akun yang sama dipakai di HP dan di web.', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                const SizedBox(height: 28),
                if (_formError != null) ...[RsErrorBanner(_formError!), const SizedBox(height: 20)],
                RsTextField(
                  label: 'Nama',
                  controller: _name,
                  errorText: _nameError,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
                ),
                const SizedBox(height: 20),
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
                  helper: 'Minimal 8 karakter.',
                  errorText: _passwordError,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: (_) => _passwordError == null ? null : setState(() => _passwordError = null),
                ),
                const SizedBox(height: 24),
                _AgreeBox(
                  value: _agreed,
                  error: _agreeError,
                  onChanged: (v) => setState(() {
                    _agreed = v;
                    _agreeError = false;
                  }),
                  onOpenPolicy: () => ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(const SnackBar(content: Text('Halaman kebijakan privasi menyusul.'))),
                ),
                const SizedBox(height: 28),
                RsButton(label: 'Buat akun', loading: _loading, onPressed: _submit),
                const SizedBox(height: 16),
                RsButton(label: 'Daftar dengan Google', secondary: true, loading: _googleLoading, onPressed: _loading ? null : _google),
                const SizedBox(height: 32),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text('Sudah punya akun?', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
                    RsLink('Masuk', onTap: () => Navigator.of(context).pop()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Square checkbox from the hi-fi, with the policy link under the label.
class _AgreeBox extends StatelessWidget {
  const _AgreeBox({required this.value, required this.error, required this.onChanged, required this.onOpenPolicy});

  final bool value;
  final bool error;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenPolicy;

  @override
  Widget build(BuildContext context) {
    final edge = error ? RsColors.danger : (value ? RsColors.primary : RsColors.border);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => onChanged(!value),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: value ? RsColors.primary : RsColors.surface,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: edge, width: 2),
                ),
                child: value ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Saya setuju dengan syarat dan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: RsColors.ink),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 36),
          child: RsLink('kebijakan privasi', size: 15, onTap: onOpenPolicy),
        ),
        if (error)
          const Padding(
            padding: EdgeInsets.only(left: 36, top: 4),
            child: Text(
              'Centang dulu untuk melanjutkan.',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: RsColors.danger),
            ),
          ),
      ],
    );
  }
}
