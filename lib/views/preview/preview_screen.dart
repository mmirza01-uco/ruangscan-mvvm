import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/models/geometry.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/room_3d.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/measure/measure_flow.dart';
import 'package:ruangscan/views/measure/room_actions.dart';

/// M11 Pratinjau: read-only 3D, size summary, and the next action for the room's status.
class PreviewScreen extends StatelessWidget {
  const PreviewScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    return Consumer3<WorkspaceViewModel, RoomViewModel, UploadViewModel>(
      builder: (context, workspaceVm, roomVm, uploadVm, _) {
        final r = roomVm.find(roomId);
        if (r == null) return const Scaffold(); // just deleted, the screen is closing
        if (!r.hasPlan) {
          return Scaffold(
            appBar: AppBar(title: Text('Pratinjau ${r.name}')),
            body: const Center(child: Text('Ruangan ini belum diukur.')),
          );
        }
        final b = boundsSize(r.corners);
        final doors = r.openings.where((o) => !o.type.raised).length;
        final windows = r.openings.where((o) => o.type == OpeningType.jendela).length;
        final vents = r.openings.where((o) => o.type == OpeningType.ventilasi).length;
        final missing = [
          if (r.heightMm == null) 'Tinggi plafon belum diisi.',
          if (r.missingPhotos.isNotEmpty) 'Foto ${r.missingPhotos.map((w) => 'D${w + 1}').join(', ')} belum ada.',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text('Pratinjau ${r.name}'),
            actions: [
              if (roomVm.canClearRoom(r) || roomVm.canDeleteRoom(r) || workspaceVm.role == Role.surveyor)
                IconButton(tooltip: 'Lainnya', icon: const Icon(Icons.more_vert), onPressed: () => showRoomMenu(context, r)),
            ],
          ),
          body: Column(
            children: [
              if (r.status == RoomStatus.gagal)
                RsBanner(kind: BannerKind.danger, icon: Icons.error_outline, title: 'Gagal unggah', sub: r.error ?? 'Coba lagi.'),
              if (r.status == RoomStatus.menunggu || r.status == RoomStatus.mengunggah)
                RsBanner(
                  kind: BannerKind.warn,
                  icon: Icons.schedule,
                  title: r.status == RoomStatus.mengunggah ? 'Sedang diunggah' : 'Di antrean unggah',
                  sub: uploadVm.online ? 'Terkirim sebentar lagi.' : 'Terkirim begitu ada sinyal.',
                ),
              if (r.status == RoomStatus.terunggah)
                RsBanner(
                  kind: BannerKind.info,
                  icon: Icons.check_circle_outline,
                  title: 'Terunggah${r.uploadedAt == null ? '' : ' pukul ${_hm(r.uploadedAt!)}'}',
                  sub: 'Admin bisa membukanya di web app.',
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  children: [
                    Room3DView(
                      corners: r.corners,
                      openings: r.openings,
                      heightMm: r.heightMm ?? 3000,
                      wallSpecs: r.wallSpecs,
                      pillars: r.pillars,
                      floorAreas: r.floorAreas,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      r.heightMm == null
                          ? 'Tinggi plafon belum diisi, model memakai 3,00 m. Geser untuk memutar.'
                          : 'Hanya untuk dilihat. Geser untuk memutar.',
                      style: const TextStyle(fontSize: 14, color: RsColors.ink2),
                    ),
                    if (r.source == MeasureSource.lidar) ...[
                      const SizedBox(height: 4),
                      const Text('Dari data pindaian LiDAR.', style: TextStyle(fontSize: 14, color: RsColors.ink2)),
                    ],
                    const SizedBox(height: 24),
                    const Text('Ringkasan ukuran', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    _Line('Panjang', formatMeters(b.w)),
                    _Line('Lebar', formatMeters(b.h)),
                    _Line('Tinggi plafon', r.heightMm == null ? 'Belum diisi' : formatMeters(r.heightMm!), mono: r.heightMm != null),
                    _Line('Luas lantai', formatArea(areaMm2(r.corners))),
                    if (r.corners.length > 4) _Line('Keliling', formatMeters(perimeterMm(r.corners))),
                    _Line('Pintu dan jendela', '$doors pintu, $windows jendela${vents > 0 ? ', $vents ventilasi' : ''}', mono: false),
                    if (r.pillars.isNotEmpty) _Line('Tiang', '${r.pillars.length} tiang', mono: false),
                    if (r.wallSpecs.values.any((w) => w.kind != WallKind.penuh))
                      _Line(
                        'Dinding tidak penuh',
                        [
                          for (final e in r.wallSpecs.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
                            if (e.value.kind != WallKind.penuh) 'D${e.key + 1} ${e.value.kind.label.toLowerCase()}',
                        ].join(', '),
                        mono: false,
                      ),
                    for (var i = 0; i < r.floorAreas.length; i++)
                      _Line(
                        r.floorAreas[i].name.isEmpty ? 'Area lantai ${i + 1}' : r.floorAreas[i].name,
                        '${r.floorAreas[i].deltaMm >= 0 ? '+' : '−'}${formatMeters(r.floorAreas[i].deltaMm.abs())}',
                      ),
                    _Line('Foto dinding', '${r.photos.length} dari ${r.corners.length}', mono: false),
                    if (missing.isNotEmpty && r.status == RoomStatus.draf) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: RsColors.warnSoft, borderRadius: BorderRadius.circular(RsSize.radius)),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline, color: RsColors.warn, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Belum bisa diunggah', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                                  for (final m in missing) Text(m, style: const TextStyle(fontSize: 15, color: RsColors.ink2)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              BottomBar(children: _actions(context, r, missing.isEmpty)),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _actions(BuildContext context, Room r, bool complete) {
    final uploadVm = context.read<UploadViewModel>();
    final appVm = context.read<AppViewModel>();
    final remeasure = RsButton(
      label: 'Ukur ulang',
      secondary: true,
      onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: r.id))),
    );
    switch (r.status) {
      case RoomStatus.menunggu:
      case RoomStatus.mengunggah:
        return [RsButton(label: 'Lihat antrean', secondary: true, onPressed: () => _toQueue(context, appVm))];
      case RoomStatus.terunggah:
        return [remeasure];
      case RoomStatus.gagal:
        return [
          RsButton(
            label: 'Ambil ulang',
            secondary: true,
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: r.id, startAtPhotos: true))),
          ),
          RsButton(label: 'Coba lagi', icon: Icons.refresh, onPressed: () => uploadVm.queueUpload(r)),
        ];
      default:
        if (!complete) {
          return [
            remeasure,
            RsButton(
              label: 'Lengkapi',
              onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: r.id, startAtPhotos: true))),
            ),
          ];
        }
        return [
          remeasure,
          RsButton(
            label: 'Unggah',
            icon: Icons.upload,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final nav = Navigator.of(context);
              await uploadVm.queueUpload(r);
              nav.pop();
              // S10: confirmation toast, with a shortcut to the queue.
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('${r.name} masuk antrean unggah'),
                    action: SnackBarAction(
                      label: 'Lihat',
                      textColor: Colors.white,
                      onPressed: () {
                        nav.popUntil((route) => route.isFirst);
                        appVm.goToTab(1);
                      },
                    ),
                  ),
                );
            },
          ),
        ];
    }
  }

  void _toQueue(BuildContext context, AppViewModel appVm) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    appVm.goToTab(1);
  }
}

String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.mono = true});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: RsColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 16, color: RsColors.ink2)),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, fontFamily: mono ? kMono : null),
          ),
        ],
      ),
    );
  }
}
