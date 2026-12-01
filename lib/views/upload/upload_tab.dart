import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/measure/measure_flow.dart';
import 'package:ruangscan/views/preview/preview_screen.dart';

/// M12 Antrean unggah: every room waiting, sending, failed, or sent in the last 24 hours.
class UploadTab extends StatelessWidget {
  const UploadTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<UploadViewModel>(
      builder: (context, uploadVm, _) {
        final items = uploadVm.uploadList;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text('Antrean unggah', style: Theme.of(context).textTheme.headlineMedium),
            ),
            if (!uploadVm.online)
              RsBanner(
                title: uploadVm.offlineSince == null ? 'Offline' : 'Offline sejak ${_hm(uploadVm.offlineSince!)}',
                sub: 'Ruangan terkirim begitu ada sinyal.',
              ),
            Expanded(
              child: items.isEmpty
                  ? const SingleChildScrollView(
                      child: EmptyState(
                        icon: Icons.cloud_done_outlined,
                        title: 'Antrean kosong',
                        body: 'Ruangan yang sudah diukur dan siap dikirim muncul di sini.',
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        for (final r in items) _QueueRow(room: r),
                        const SizedBox(height: 16),
                        const Text('Data ukur tersimpan di HP sampai terunggah.', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
                        const SizedBox(height: 12),
                        RsButton(
                          label: 'Unggah semua sekarang',
                          secondary: true,
                          icon: Icons.refresh,
                          onPressed: () {
                            if (!uploadVm.online) {
                              showToast(context, 'Masih offline. Unggah jalan sendiri begitu ada sinyal.');
                              return;
                            }
                            uploadVm.retryAll();
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    return Consumer2<WorkspaceViewModel, UploadViewModel>(
      builder: (context, workspaceVm, uploadVm, _) {
        final p = uploadVm.progress[room.id];
        final property = workspaceVm.property(room.propertyId);
        Widget sub;
        switch (room.status) {
          case RoomStatus.mengunggah:
            sub = Text(
              p == null ? 'Menyiapkan' : '${_mb(p.$1)} dari ${_mb(p.$2)} MB',
              style: const TextStyle(fontFamily: kMono, fontSize: 15, color: RsColors.ink2),
            );
          case RoomStatus.gagal:
            sub = Text(
              room.error ?? 'Gagal.',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.danger),
            );
          case RoomStatus.terunggah:
            sub = Text(
              room.uploadedAt == null ? 'Terkirim' : 'Pukul ${_hm(room.uploadedAt!)}',
              style: const TextStyle(fontFamily: kMono, fontSize: 15, color: RsColors.ink2),
            );
          default:
            sub = Text(uploadVm.online ? 'Antre' : 'Menunggu sinyal', style: const TextStyle(fontSize: 15, color: RsColors.ink2));
        }
        return InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PreviewScreen(roomId: room.id))),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: RsColors.divider)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiniPlan(room.corners),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              room.name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          StatusChip(room.status),
                        ],
                      ),
                      Text(property.name, style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(child: sub),
                          if (room.status == RoomStatus.gagal)
                            RsLink(
                              'Ambil ulang',
                              size: 15,
                              onTap: () {
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: room.id, startAtPhotos: true)));
                              },
                            ),
                        ],
                      ),
                      if (room.status == RoomStatus.mengunggah) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: p == null || p.$2 == 0 ? null : p.$1 / p.$2,
                            minHeight: 6,
                            color: RsColors.primary,
                            backgroundColor: RsColors.divider,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _mb(int bytes) => (bytes / 1e6).toStringAsFixed(1).replaceAll('.', ',');

String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';
