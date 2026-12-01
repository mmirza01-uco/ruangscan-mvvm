import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/measure/room_actions.dart';
import 'package:ruangscan/views/profile/profile_tab.dart';
import 'package:ruangscan/views/rooms/rooms_screen.dart';
import 'package:ruangscan/views/upload/upload_tab.dart';
import 'package:ruangscan/views/home/verify_banner.dart';

/// Signed-in home with three tabs: Properti, Unggah, Profil.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<AppViewModel, UploadViewModel>(
      builder: (context, appVm, uploadVm, _) {
        final tab = appVm.homeTab;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(index: tab, children: const [PropertiesTab(), UploadTab(), ProfileTab()]),
          ),
          bottomNavigationBar: _TabBar(tab: tab, pending: uploadVm.pendingCount, onTap: appVm.goToTab),
        );
      },
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tab, required this.pending, required this.onTap});

  final int tab;
  final int pending;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const items = [(Icons.apartment_outlined, 'Properti'), (Icons.upload_outlined, 'Unggah'), (Icons.person_outline, 'Profil')];
    return Container(
      decoration: const BoxDecoration(
        color: RsColors.surface,
        border: Border(top: BorderSide(color: RsColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == tab,
                  button: true,
                  label: items[i].$2,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: i == tab ? RsColors.primary : Colors.transparent, width: 3)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Badge(
                            isLabelVisible: i == 1 && pending > 0,
                            label: Text('$pending'),
                            backgroundColor: RsColors.warn,
                            child: Icon(items[i].$1, color: i == tab ? RsColors.primary : RsColors.ink2),
                          ),
                          const SizedBox(height: 4),
                          ExcludeSemantics(
                            child: Text(
                              items[i].$2,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: i == tab ? FontWeight.w600 : FontWeight.w500,
                                color: i == tab ? RsColors.primary : RsColors.ink2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------- M04 / M05

class PropertiesTab extends StatelessWidget {
  const PropertiesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<WorkspaceViewModel, UploadViewModel>(
      builder: (context, workspaceVm, uploadVm, _) {
        final ws = workspaceVm.current;
        if (ws == null) return const Center(child: Text('Belum ada workspace.'));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: WorkspaceChip(name: ws.name, role: workspaceVm.role!.label),
              ),
            ),
            const VerifyBanner(),
            if (!uploadVm.online) OfflineBanner(since: uploadVm.offlineSince),
            Expanded(child: ws.isPersonal ? const _PersonalHome() : const _OrgHome()),
          ],
        );
      },
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.since});

  final DateTime? since;

  @override
  Widget build(BuildContext context) {
    final t = since == null ? '' : ' sejak ${since!.hour.toString().padLeft(2, '0')}.${since!.minute.toString().padLeft(2, '0')}';
    return RsBanner(title: 'Offline$t', sub: 'Ukur tetap bisa. Unggah menunggu sinyal.');
  }
}

/// Workspace switcher chip: initial tile, name, role, chevron. Opens M06.
class WorkspaceChip extends StatelessWidget {
  const WorkspaceChip({super.key, required this.name, required this.role});

  final String name;
  final String role;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Workspace $name, $role. Ketuk untuk pindah.',
      child: InkWell(
        onTap: () => showWorkspaceSheet(context),
        borderRadius: BorderRadius.circular(RsSize.radius),
        child: Container(
          height: 40,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
          decoration: BoxDecoration(
            color: RsColors.surface,
            border: Border.all(color: RsColors.border),
            borderRadius: BorderRadius.circular(RsSize.radius),
          ),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Initial(name, size: 24),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Text(role, style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
                const SizedBox(width: 6),
                const Icon(Icons.keyboard_arrow_down, size: 18, color: RsColors.ink2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial(this.name, {this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: RsColors.ink, borderRadius: BorderRadius.circular(2)),
      child: Text(
        name.characters.first.toUpperCase(),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.45),
      ),
    );
  }
}

class _OrgHome extends StatelessWidget {
  const _OrgHome();

  @override
  Widget build(BuildContext context) {
    return Consumer2<WorkspaceViewModel, RoomViewModel>(
      builder: (context, workspaceVm, roomVm, _) {
        final props = workspaceVm.properties;
        final surveyor = workspaceVm.role == Role.surveyor;
        if (props.isEmpty) {
          return SingleChildScrollView(
            child: surveyor
                ? const EmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'Belum ada tugas',
                    body: 'Admin belum menugaskan properti kepadamu. Hubungi admin workspace.',
                  )
                : EmptyState(
                    icon: Icons.apartment_outlined,
                    title: 'Belum ada properti',
                    body: 'Tambahkan gedung pertama, lalu ukur ruangannya. Admin juga bisa menambahkannya lewat web app.',
                    action: RsButton(label: 'Tambah properti', icon: Icons.add, onPressed: () => addPropertyFlow(context)),
                  ),
          );
        }
        final rooms = [for (final p in props) ...roomVm.rooms(p.id)];
        final done = rooms.where((r) => r.status.measured).length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('Properti', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(
              surveyor ? '${props.length} properti ditugaskan kepadamu.' : '${props.length} properti di workspace ini.',
              style: const TextStyle(fontSize: 16, color: RsColors.ink2),
            ),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$done', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1)),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('dari ${rooms.length} ruangan sudah diukur', style: const TextStyle(fontSize: 16, color: RsColors.ink2)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Progress(rooms.isEmpty ? 0 : done / rooms.length),
            const SizedBox(height: 24),
            const Divider(height: 1, color: RsColors.divider),
            for (final p in props) _PropertyRow(property: p),
            if (!surveyor) ...[
              const SizedBox(height: 20),
              RsButton(label: 'Tambah properti', secondary: true, icon: Icons.add, onPressed: () => addPropertyFlow(context)),
            ],
          ],
        );
      },
    );
  }
}

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    return Consumer<RoomViewModel>(
      builder: (context, roomVm, _) {
        final rooms = roomVm.rooms(property.id);
        final done = rooms.where((r) => r.status.measured).length;
        return InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RoomsScreen(propertyId: property.id))),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: RsColors.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(property.name, style: Theme.of(context).textTheme.titleLarge),
                      if (property.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(property.description, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                      ],
                    ],
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$done/${rooms.length}', style: const TextStyle(fontFamily: kMono, fontSize: 16)),
                      const SizedBox(height: 6),
                      _Progress(rooms.isEmpty ? 0 : done / rooms.length, height: 4),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right, color: RsColors.ink2),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.value, {this.height = 6});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(value: value, minHeight: height, color: RsColors.primary, backgroundColor: RsColors.divider),
    );
  }
}

class _PersonalHome extends StatelessWidget {
  const _PersonalHome();

  @override
  Widget build(BuildContext context) {
    return Consumer2<WorkspaceViewModel, RoomViewModel>(
      builder: (context, workspaceVm, roomVm, _) {
        if (workspaceVm.properties.isEmpty) {
          return SingleChildScrollView(
            child: EmptyState(
              icon: Icons.home_outlined,
              title: 'Belum ada properti',
              body: 'Tambahkan rumah atau kontrakanmu, lalu ukur ruangannya satu per satu.',
              action: RsButton(label: 'Tambah properti', icon: Icons.add, onPressed: () => addPropertyFlow(context)),
            ),
          );
        }
        final p = workspaceVm.properties.first;
        final rooms = roomVm.rooms(p.id);
        final area = rooms.where((r) => r.hasPlan).fold<double>(0, (a, r) => a + areaMm2(r.corners));
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  Text(p.name, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(fontSize: 16, color: RsColors.ink2),
                      children: [
                        TextSpan(text: '${rooms.length} ruangan, luas lantai '),
                        TextSpan(
                          text: formatArea(area),
                          style: const TextStyle(fontFamily: kMono, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (rooms.isEmpty) const EmptyState(icon: Icons.square_foot, title: 'Belum ada ruangan', body: 'Ruangan yang kamu ukur muncul di sini.'),
                  for (final r in rooms) SwipeRoomTile(room: r),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Paket gratis: 1 properti.', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
                      ),
                      RsLink('Tambah properti', size: 15, onTap: () => addPropertyFlow(context)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('Edit denah di komputer: ruangscan.id', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
                ],
              ),
            ),
            BottomBar(
              children: [RsButton(label: 'Ukur ruangan baru', icon: Icons.straighten, onPressed: () => newRoomFlow(context, p.id))],
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------- flows and sheets

Future<void> addPropertyFlow(BuildContext context) async {
  final workspaceVm = context.read<WorkspaceViewModel>();
  if (workspaceVm.current!.isPersonal && workspaceVm.properties.isNotEmpty) return showQuotaSheet(context);
  final name = await askName(
    context,
    title: 'Tambah properti',
    label: 'Nama properti',
    hint: workspaceVm.current!.isPersonal ? 'Contoh: Rumah Jl. Kenanga' : 'Contoh: Gedung A',
  );
  if (name == null) return;
  try {
    await workspaceVm.addProperty(name);
  } on QuotaException {
    if (context.mounted) await showQuotaSheet(context);
  }
}

/// Update: rename a property (owner and admin).
Future<void> renamePropertyFlow(BuildContext context, Property p) async {
  final name = await askName(context, title: 'Ubah nama properti', label: 'Nama properti', initial: p.name);
  if (name == null || name == p.name || !context.mounted) return;
  await context.read<WorkspaceViewModel>().updateProperty(p.id, name: name);
  if (context.mounted) showToast(context, 'Nama properti diganti.');
}

/// Delete: a property with all its rooms (owner and admin). Leaves the room list first.
Future<void> deletePropertyFlow(BuildContext context, Property p, int rooms) async {
  final ok = await confirmAction(
    context,
    title: 'Hapus ${p.name}?',
    body: '${rooms > 0 ? 'Semua $rooms ruangan di dalamnya, beserta denah dan fotonya, ikut dihapus. ' : ''}Tidak bisa dibatalkan.',
    action: 'Hapus properti',
  );
  if (!ok || !context.mounted) return;
  final workspaceVm = context.read<WorkspaceViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  Navigator.of(context).popUntil((route) => route.isFirst);
  await workspaceVm.deleteProperty(p.id);
  messenger.showSnackBar(SnackBar(content: Text('${p.name} dihapus.')));
}

Future<void> _sheet(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: RsColors.page,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(RsSize.radius))),
  builder: (ctx) => SafeArea(
    child: Padding(padding: const EdgeInsets.only(top: 24), child: builder(ctx)),
  ),
);

/// M06 Pilih workspace.
Future<void> showWorkspaceSheet(BuildContext context) => _sheet(context, (ctx) {
  final sessionVm = context.read<SessionViewModel>();
  final workspaceVm = context.read<WorkspaceViewModel>();
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Text('Pilih workspace', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
      ),
      for (final w in workspaceVm.workspaces)
        Material(
          color: w.id == workspaceVm.current?.id ? RsColors.primarySoft : Colors.transparent,
          child: InkWell(
            onTap: () async {
              Navigator.of(ctx).pop();
              await workspaceVm.switchWorkspace(w.id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: RsColors.divider)),
              ),
              child: Row(
                children: [
                  _Initial(w.name),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(w.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(
                          '${w.isPersonal ? 'Pribadi' : 'Organisasi'}, ${w.members[sessionVm.user!.email.toLowerCase()]!.role.label}',
                          style: const TextStyle(fontSize: 15, color: RsColors.ink2),
                        ),
                      ],
                    ),
                  ),
                  if (w.id == workspaceVm.current?.id) const Icon(Icons.check, color: RsColors.primary),
                ],
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: RsButton(
          label: 'Buat workspace organisasi',
          secondary: true,
          icon: Icons.add,
          onPressed: () async {
            Navigator.of(ctx).pop();
            await _createOrg(context);
          },
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Text(
          'Diundang? Buka link dari email undangan.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: RsColors.ink2),
        ),
      ),
    ],
  );
});

Future<void> _createOrg(BuildContext context) async {
  final name = await askName(context, title: 'Buat organisasi', label: 'Nama organisasi', hint: 'Contoh: SMA Averos', action: 'Buat');
  if (name != null && context.mounted) await context.read<WorkspaceViewModel>().createOrg(name);
}

/// S13 Kuota gratis: one property on the free personal plan.
Future<void> showQuotaSheet(BuildContext context) => _sheet(context, (ctx) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Paket gratis: 1 properti', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('Untuk menambah properti kedua, pilih:', style: TextStyle(fontSize: 16, color: RsColors.ink2)),
        const SizedBox(height: 16),
        const _ChoiceCard(icon: Icons.schedule, title: 'Pro', body: 'Properti tanpa batas, ekspor tanpa watermark. Segera hadir.'),
        const SizedBox(height: 12),
        _ChoiceCard(
          icon: Icons.groups_outlined,
          title: 'Buat organisasi',
          body: 'Untuk tim: petugas lapangan dan banyak gedung.',
          onTap: () async {
            Navigator.of(ctx).pop();
            await _createOrg(context);
          },
        ),
        const SizedBox(height: 20),
        RsButton(label: 'Nanti saja', secondary: true, onPressed: () => Navigator.of(ctx).pop()),
      ],
    ),
  );
});

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.icon, required this.title, required this.body, this.onTap});

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Material(
      color: off ? RsColors.subtle : RsColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RsSize.radius),
        side: BorderSide(color: off ? RsColors.divider : RsColors.border, width: 2),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: off ? RsColors.muted : RsColors.ink),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: off ? RsColors.muted : RsColors.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(body, style: TextStyle(fontSize: 15, color: off ? RsColors.muted : RsColors.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
