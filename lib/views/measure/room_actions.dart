import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/room_tile.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/preview/preview_screen.dart';
import 'package:ruangscan/views/measure/measure_flow.dart';
import 'package:ruangscan/views/measure/method_screen.dart';

/// Where tapping a room goes, by its status:
/// not measured → choose a method (M08); draft → resume measuring; anything else → preview (M11).
Future<void> openRoom(BuildContext context, Room room) {
  final nav = Navigator.of(context);
  switch (room.status) {
    case RoomStatus.belum:
      return nav.push(MaterialPageRoute(builder: (_) => MethodScreen(roomId: room.id)));
    case RoomStatus.draf:
      if (!room.hasPlan && room.shape == null) {
        return nav.push(MaterialPageRoute(builder: (_) => MethodScreen(roomId: room.id)));
      }
      return nav.push(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: room.id)));
    default:
      return nav.push(MaterialPageRoute(builder: (_) => PreviewScreen(roomId: room.id)));
  }
}

/// "Ukur ruangan baru": ask for the name, create the room, go to M08.
Future<void> newRoomFlow(BuildContext context, String propertyId) async {
  final name = await askName(context, title: 'Ruangan baru', label: 'Nama ruangan', hint: 'Contoh: Kelas XI-2', action: 'Lanjut');
  if (name == null || !context.mounted) return;
  final room = await context.read<RoomViewModel>().addRoom(propertyId, name);
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MethodScreen(roomId: room.id)));
}

/// Update: a new name for the room.
Future<void> renameRoomFlow(BuildContext context, Room r) async {
  final name = await askName(context, title: 'Ganti nama ruangan', label: 'Nama ruangan', initial: r.name);
  if (name == null || name == r.name || !context.mounted) return;
  await context.read<RoomViewModel>().renameRoom(r.id, name);
  if (context.mounted) showToast(context, 'Nama ruangan diganti.');
}

// ---------------------------------------------------------------------------------------------
// Board "Hapus ruangan": H02 menu, H03 confirm. Both actions always ask first.

/// H03. Returns true when the room was deleted.
Future<bool> confirmDeleteRoom(BuildContext context, Room r) async {
  final photos = r.photos.length;
  final ok = await confirmAction(
    context,
    title: 'Hapus ${r.name}?',
    body: [
      r.hasPlan ? 'Denah, ukuran${photos > 0 ? ', dan $photos foto' : ''} dihapus.' : 'Ruangan dihapus dari daftar.',
      if (r.status == RoomStatus.terunggah) 'Data yang sudah terunggah ikut hilang dari web app.',
      'Tidak bisa dibatalkan.',
    ].join(' '),
    action: 'Hapus ruangan',
  );
  if (!ok || !context.mounted) return false;
  await context.read<RoomViewModel>().deleteRoom(r.id);
  if (context.mounted) showToast(context, '${r.name} dihapus.');
  return true;
}

/// Returns true when the measurement was cleared.
Future<bool> confirmClearRoom(BuildContext context, Room r) async {
  final ok = await confirmAction(
    context,
    title: 'Hapus hasil ukur ${r.name}?',
    body: 'Ukuran, denah, dan foto dihapus. Ruangannya tetap ada dengan status Belum diukur.',
    action: 'Hapus hasil ukur',
  );
  if (!ok || !context.mounted) return false;
  await context.read<RoomViewModel>().clearRoom(r.id);
  if (context.mounted) showToast(context, 'Hasil ukur ${r.name} dihapus.');
  return true;
}

/// H02 / H04: the ⋮ menu on Pratinjau. Pops back to the list after either action.
Future<void> showRoomMenu(BuildContext context, Room r) async {
  final roomVm = context.read<RoomViewModel>();
  final canClear = roomVm.canClearRoom(r), canDelete = roomVm.canDeleteRoom(r);
  final pick = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: RsColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(RsSize.radius))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(r.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _MenuRow(
              icon: Icons.edit_outlined,
              title: 'Ganti nama',
              sub: 'Nama baru tampil di daftar dan web app.',
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            if (canClear)
              _MenuRow(
                icon: Icons.refresh,
                title: 'Hapus hasil ukur',
                sub: 'Ruangan tetap ada, kembali ke Belum diukur.',
                onTap: () => Navigator.of(ctx).pop('clear'),
              ),
            if (canDelete)
              _MenuRow(
                icon: Icons.delete_outline,
                title: 'Hapus ruangan',
                sub: 'Ruangan, denah, dan fotonya hilang.',
                color: RsColors.danger,
                onTap: () => Navigator.of(ctx).pop('delete'),
              ),
            if (!canDelete)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  r.status == RoomStatus.mengunggah
                      ? 'Sedang diunggah. Tunggu sampai selesai.'
                      : canClear
                      ? 'Menghapus ruangan hanya bisa oleh admin.'
                      : 'Sudah terunggah. Hanya admin yang bisa menghapus.',
                  style: const TextStyle(fontSize: 14, color: RsColors.ink2),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (pick == null || !context.mounted) return;
  if (pick == 'rename') return renameRoomFlow(context, r);
  final nav = Navigator.of(context);
  final done = pick == 'delete' ? await confirmDeleteRoom(context, r) : await confirmClearRoom(context, r);
  if (done) nav.pop();
}

Future<bool> confirmAction(BuildContext context, {required String title, required String body, required String action}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: RsColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
      title: Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
      content: Text(body, style: const TextStyle(fontSize: 16, color: RsColors.ink2)),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RsButton(label: action, danger: true, onPressed: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: 12),
            RsButton(label: 'Batal', secondary: true, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
        ),
      ],
    ),
  );
  return ok == true;
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.title, required this.sub, required this.onTap, this.color = RsColors.ink});

  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: RsColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A room row that opens the room on tap. Swipe left (always confirmed first):
/// pemilik/admin = H01 "Hapus" (the room goes); petugas = "Hapus ukur" on a room not uploaded yet
/// (the row stays, back to Belum diukur). Drafts open the measuring flow, not the preview, so the swipe
/// is the petugas' only way to clear one.
class SwipeRoomTile extends StatelessWidget {
  const SwipeRoomTile({super.key, required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return Consumer<RoomViewModel>(
      builder: (context, roomVm, _) {
        final tile = RoomTile(room: room, onTap: () => openRoom(context, room));
        final delete = roomVm.canDeleteRoom(room);
        if (!delete && !roomVm.canClearRoom(room)) return tile;
        return Dismissible(
          key: ValueKey('room-${room.id}'),
          direction: DismissDirection.endToStart,
          // Clearing keeps the row, so it never lets the Dismissible remove it.
          confirmDismiss: (_) async => delete ? confirmDeleteRoom(context, room) : (await confirmClearRoom(context, room)) && false,
          background: Container(
            color: delete ? RsColors.danger : RsColors.c700,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(delete ? Icons.delete_outline : Icons.refresh, color: Colors.white),
                const SizedBox(height: 4),
                Text(
                  delete ? 'Hapus' : 'Hapus ukur',
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          child: tile,
        );
      },
    );
  }
}
