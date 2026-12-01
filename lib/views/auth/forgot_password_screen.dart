import 'dart:async';

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_error_banner.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/views/auth/validators.dart';

/// A01 Lupa password (email form) and A02 Link terkirim (check your inbox, resend after 60 s).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = ''});

  final String email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const wait = 60;

  late final _email = TextEditingController(text: widget.email);
  String? _emailError;
  String? _formError;
  bool _loading = false;
  bool _sent = false;
  int _left = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _emailError = Validators.email(_email.text);
      _formError = null;
    });
    if (_emailError != null) return;
    setState(() => _loading = true);
    try {
      await context.read<SessionViewModel>().sendPasswordReset(_email.text.trim());
      if (!mounted) return;
      if (_sent) showToast(context, 'Link reset dikirim ulang.');
      setState(() => _sent = true);
      _startTimer();
    } on AuthException catch (e) {
      setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _left = wait);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa password')),
      body: SafeArea(child: _sent ? _sentView() : _form()),
    );
  }

  Widget _form() {
    final t = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(RsSize.gutter, 28, RsSize.gutter, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reset password', style: t.headlineMedium),
          const SizedBox(height: 6),
          Text('Tulis email akunmu. Kami kirim link untuk membuat password baru.', style: t.bodyLarge?.copyWith(color: RsColors.ink2)),
          const SizedBox(height: 32),
          if (_formError != null) ...[RsErrorBanner(_formError!), const SizedBox(height: 20)],
          RsTextField(
            label: 'Email',
            controller: _email,
            hint: 'nama@email.com',
            errorText: _emailError,
            autofocus: widget.email.isEmpty,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.send,
            autofillHints: const [AutofillHints.email],
            onSubmitted: (_) => _send(),
            onChanged: (_) => _emailError == null ? null : setState(() => _emailError = null),
          ),
          const SizedBox(height: 32),
          RsButton(label: 'Kirim link reset', loading: _loading, onPressed: _send),
          const SizedBox(height: 40),
          Text('Daftar dengan Google? Kamu tidak punya password. Masuk saja dengan Google.', style: t.bodyMedium?.copyWith(color: RsColors.ink2, fontSize: 15)),
        ],
      ),
    );
  }

  Widget _sentView() {
    final mm = _left ~/ 60, ss = (_left % 60).toString().padLeft(2, '0');
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(RsSize.gutter, 48, RsSize.gutter, 24),
            child: EmptyState(
              icon: Icons.mail_outline,
              title: 'Cek email kamu',
              body:
                  'Kalau ${_email.text.trim()} terdaftar, link reset sudah dikirim. '
                  'Buka link itu, buat password baru, lalu masuk lagi di sini.',
              footer: const Text(
                'Tidak ada? Cek folder Spam atau Promosi.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: RsColors.ink2),
              ),
            ),
          ),
        ),
        StackedFooter(
          children: [
            _ResendButton(label: _left > 0 ? 'Kirim ulang ($mm:$ss)' : 'Kirim ulang', loading: _loading, onPressed: _left > 0 ? null : _send),
            const SizedBox(height: 12),
            RsButton(label: 'Kembali ke Masuk', onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ],
    );
  }
}

/// Grey and inactive while the countdown runs, outlined once it can be tapped.
class _ResendButton extends StatelessWidget {
  const _ResendButton({required this.label, required this.onPressed, this.loading = false});

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (onPressed == null) {
      return FilledButton(
        onPressed: null,
        style: FilledButton.styleFrom(
          disabledBackgroundColor: RsColors.subtle,
          disabledForegroundColor: RsColors.muted,
          minimumSize: const Size.fromHeight(RsSize.control),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
          textStyle: const TextStyle(fontFamily: 'IBM Plex Sans', fontSize: 16, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      );
    }
    return RsButton(label: label, secondary: true, loading: loading, onPressed: onPressed);
  }
}
