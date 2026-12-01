import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/views/measure/room_actions.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/views/profile/change_password_screen.dart';
import 'package:ruangscan/views/profile/delete_account_screen.dart';

/// A04 Profil: identity + verification tag, Akun (nama, password), Aplikasi, Keluar, Hapus akun.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<void> _rename(BuildContext context) async {
    final sessionVm = context.read<SessionViewModel>();
    final name = await askName(context, title: 'Ubah nama', sub: 'Tampil di daftar anggota dan riwayat ukur.', label: 'Nama', initial: sessionVm.user!.name);
    if (name == null || name == sessionVm.user!.name || !context.mounted) return;
    try {
      await sessionVm.updateName(name);
      if (context.mounted) showToast(context, 'Nama sudah diganti.');
    } on AuthException catch (e) {
      if (context.mounted) showToast(context, e.message);
    }
  }

  /// Update: rename the open workspace (owner and admin).
  Future<void> _renameWorkspace(BuildContext context) async {
    final workspaceVm = context.read<WorkspaceViewModel>();
    final ws = workspaceVm.current!;
    final name = await askName(context, title: 'Nama workspace', label: 'Nama', initial: ws.name);
    if (name == null || name == ws.name || !context.mounted) return;
    await workspaceVm.renameWorkspace(ws.id, name);
    if (context.mounted) showToast(context, 'Nama workspace diganti.');
  }

  /// Delete: the open workspace with everything in it (owner only).
  Future<void> _deleteWorkspace(BuildContext context) async {
    final workspaceVm = context.read<WorkspaceViewModel>();
    final ws = workspaceVm.current!;
    final ok = await confirmAction(
      context,
      title: 'Hapus ${ws.name}?',
      body: 'Semua properti, ruangan, denah, dan foto di workspace ini ikut dihapus. Tidak bisa dibatalkan.',
      action: 'Hapus workspace',
    );
    if (!ok || !context.mounted) return;
    await workspaceVm.deleteWorkspace(ws.id);
    if (context.mounted) showToast(context, '${ws.name} dihapus.');
  }

  Future<void> _signOut(BuildContext context) async {
    final sessionVm = context.read<SessionViewModel>();
    final pending = context.read<UploadViewModel>().pendingCount;
    if (pending > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
          title: const Text('Masih ada yang belum terkirim'),
          content: Text('$pending ruangan masih di antrean. Data tetap tersimpan di HP dan terkirim setelah kamu masuk lagi.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: RsColors.primary),
              child: const Text('Tetap keluar'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await sessionVm.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer4<AppViewModel, SessionViewModel, WorkspaceViewModel, UploadViewModel>(
      builder: (context, appVm, sessionVm, workspaceVm, uploadVm, _) {
        final u = sessionVm.user!;
        final google = u.method == SignInMethod.google;
        void open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Text('Profil', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            _IdentityCard(user: u, workspace: workspaceVm.current?.name, role: workspaceVm.role?.label),
            const SizedBox(height: 24),
            const _Section('Akun'),
            _Row(label: 'Nama', value: u.name, onTap: () => _rename(context)),
            if (google) const _Row(label: 'Masuk dengan', value: 'Google') else _Row(label: 'Ganti password', onTap: () => open(const ChangePasswordScreen())),
            if (workspaceVm.canManage && workspaceVm.current != null) ...[
              const SizedBox(height: 24),
              const _Section('Workspace'),
              _Row(label: 'Nama workspace', value: workspaceVm.current!.name, onTap: () => _renameWorkspace(context)),
              if (workspaceVm.role == Role.owner) _Row(label: 'Hapus workspace', onTap: () => _deleteWorkspace(context)),
            ],
            const SizedBox(height: 24),
            const _Section('Aplikasi'),
            Material(
              color: RsColors.surface,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                value: !uploadVm.online,
                activeThumbColor: RsColors.primary,
                onChanged: (v) => uploadVm.online = !v,
                title: const Text('Mode offline (uji)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                subtitle: const Text('Tahan unggah seolah tanpa sinyal.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
              ),
            ),
            const Divider(height: 1, color: RsColors.divider),
            _Row(label: 'Lihat pengenalan lagi', onTap: appVm.replayOnboarding),
            if (workspaceVm.role == Role.surveyor) ...[
              const SizedBox(height: 16),
              const Text('Sebagai petugas, kamu mengukur dan mengunggah. Admin yang merapikan denah.', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
            ],
            const SizedBox(height: 32),
            RsButton(label: 'Keluar', secondary: true, onPressed: () => _signOut(context)),
            const SizedBox(height: 20),
            Center(
              child: RsLink('Hapus akun', size: 15, color: RsColors.danger, onTap: () => open(const DeleteAccountScreen())),
            ),
            const SizedBox(height: 20),
            const Text(
              'RuangScan 1.0.0',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: RsColors.ink2),
            ),
          ],
        );
      },
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user, this.workspace, this.role});

  final AppUser user;
  final String? workspace;
  final String? role;

  @override
  Widget build(BuildContext context) {
    final ok = user.verified;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: RsColors.surface,
        border: Border.all(color: RsColors.divider),
        borderRadius: BorderRadius.circular(RsSize.radius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: RsColors.ink, borderRadius: BorderRadius.circular(RsSize.radius)),
            child: Text(
              user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(user.email, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                if (workspace != null) Text('$workspace, ${role ?? '-'}', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: ok ? RsColors.okSoft : RsColors.warnSoft, borderRadius: BorderRadius.circular(2)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(ok ? Icons.check_circle_outline : Icons.error_outline, size: 16, color: ok ? RsColors.ok : RsColors.warn),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          ok ? 'Email terverifikasi' : 'Belum diverifikasi',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ok ? RsColors.ok : RsColors.warn),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: RsColors.ink2),
    ),
  );
}

/// Settings row: label left, value right, chevron when it opens something.
class _Row extends StatelessWidget {
  const _Row({required this.label, this.value, this.onTap});

  final String label;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: RsColors.surface,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: RsColors.divider)),
        ),
        child: Row(
          children: [
            Flexible(
              flex: 3,
              child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                value ?? '',
                textAlign: TextAlign.end,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, color: RsColors.ink2),
              ),
            ),
            if (onTap != null) ...[const SizedBox(width: 4), const Icon(Icons.chevron_right, color: RsColors.ink2)],
          ],
        ),
      ),
    ),
  );
}
