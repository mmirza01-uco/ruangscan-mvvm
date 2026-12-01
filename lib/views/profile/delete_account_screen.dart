import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_error_banner.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/widgets/rs_text_field.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

/// A07 Hapus akun (password), A08 (Google), A09 blocked while the user owns an org with other members.
/// On success the root shows Masuk with the toast "Akun sudah dihapus." (A10).
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _password = TextEditingController();
  String? _passwordError, _formError;
  bool _loading = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete({required bool google}) async {
    FocusScope.of(context).unfocus();
    if (!google) {
      setState(() => _passwordError = _password.text.isEmpty ? 'Tulis password untuk konfirmasi.' : null);
      if (_passwordError != null) return;
    }
    setState(() {
      _loading = true;
      _formError = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await context.read<SessionViewModel>().deleteAccount(password: google ? null : _password.text);
      nav.popUntil((r) => r.isFirst);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Akun sudah dihapus.')));
    } on AuthCancelled {
      // Closed the Google picker: stay here, nothing deleted.
    } on AuthException catch (e) {
      setState(() => e.message == 'Password salah.' ? _passwordError = e.message : _formError = e.message);
    } on OwnerBlockedException {
      setState(() {}); // the blocked view takes over
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<SessionViewModel, WorkspaceViewModel>(
      builder: (context, sessionVm, workspaceVm, _) {
        final u = sessionVm.user;
        if (u == null) return const Scaffold();
        final blocker = workspaceVm.deleteBlocker;
        return Scaffold(
          appBar: AppBar(title: const Text('Hapus akun')),
          body: SafeArea(child: blocker != null ? _blocked(blocker) : _confirm(workspaceVm, u)),
        );
      },
    );
  }

  Widget _blocked(OwnerBlockedException b) => Column(
    children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 24),
          child: EmptyState(
            icon: Icons.lock_outline,
            title: 'Serahkan organisasi dulu',
            body:
                'Kamu pemilik ${b.orgName}, yang masih punya ${b.others} anggota lain. '
                'Jadikan salah satu admin sebagai pemilik di web app, lalu hapus akunmu di sini.',
            footer: const Text(
              'ruangscan.id → Anggota',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.primary),
            ),
          ),
        ),
      ),
      StackedFooter(
        children: [RsButton(label: 'Kembali ke Profil', secondary: true, onPressed: () => Navigator.of(context).pop())],
      ),
    ],
  );

  Widget _confirm(WorkspaceViewModel workspaceVm, AppUser u) {
    final google = u.method == SignInMethod.google;
    final personal = workspaceVm.workspaces
        .where((w) => w.members.length == 1 && w.members[u.email.toLowerCase()]?.role == Role.owner)
        .map((w) => '“${w.name}”')
        .toList();
    final lost = [
      'Akun ${u.email} dan cara masuknya.',
      if (personal.isNotEmpty) 'Workspace ${personal.join(', ')} beserta properti, ruangan, dan foto di dalamnya.',
      'Antrean yang belum terunggah di HP ini.',
    ];
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(RsSize.gutter, 24, RsSize.gutter, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Hapus akun permanen?', style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                const Text('Yang hilang dan tidak bisa dikembalikan:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                for (final l in lost)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.close, size: 18, color: RsColors.danger),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(l, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Keanggotaan di organisasi lain ikut dicabut, tapi data organisasinya tetap ada.',
                  style: TextStyle(fontSize: 15, color: RsColors.ink2),
                ),
                const SizedBox(height: 28),
                if (_formError != null) ...[RsErrorBanner(_formError!), const SizedBox(height: 20)],
                if (google)
                  const Text(
                    'Akun ini masuk dengan Google. Setelah menekan tombol, pilih akun Google yang sama untuk konfirmasi.',
                    style: TextStyle(fontSize: 15, color: RsColors.ink2),
                  )
                else
                  RsTextField(
                    label: 'Tulis password untuk konfirmasi',
                    controller: _password,
                    password: true,
                    errorText: _passwordError,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onChanged: (_) => _passwordError == null ? null : setState(() => _passwordError = null),
                  ),
              ],
            ),
          ),
        ),
        StackedFooter(
          children: [
            RsButton(
              label: google ? 'Konfirmasi dengan Google' : 'Hapus akun permanen',
              danger: true,
              loading: _loading,
              onPressed: () => _delete(google: google),
            ),
            const SizedBox(height: 8),
            Center(child: RsLink('Batal', onTap: _loading ? null : () => Navigator.of(context).pop())),
          ],
        ),
      ],
    );
  }
}
