import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/home/home_shell.dart';
import 'package:ruangscan/views/measure/room_actions.dart';

/// M07 Daftar ruangan of one property, with search and three filters. S04 when empty.
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key, required this.propertyId});

  final String propertyId;

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  final _search = TextEditingController();
  int _filter = 0;

  static const _filters = ['Semua', 'Perlu diukur', 'Belum terunggah'];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _keep(Room r) {
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty && !r.name.toLowerCase().contains(q)) return false;
    return switch (_filter) {
      1 => r.status == RoomStatus.belum || r.status == RoomStatus.draf,
      2 => r.status.notUploaded,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<WorkspaceViewModel, RoomViewModel, UploadViewModel>(
      builder: (context, workspaceVm, roomVm, uploadVm, _) {
        // Just deleted: this screen is on its way out, draw nothing.
        if (!workspaceVm.knowsProperty(widget.propertyId)) return const Scaffold();
        final p = workspaceVm.property(widget.propertyId);
        final all = roomVm.rooms(p.id);
        final rooms = all.where(_keep).toList();
        return Scaffold(
          appBar: AppBar(
            actions: [
              if (workspaceVm.canManage)
                PopupMenuButton<String>(
                  tooltip: 'Menu properti',
                  onSelected: (v) => v == 'rename' ? renamePropertyFlow(context, p) : deletePropertyFlow(context, p, all.length),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Ubah nama properti')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Hapus properti', style: TextStyle(color: RsColors.danger)),
                    ),
                  ],
                ),
            ],
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name),
                Text(
                  '${p.description.isEmpty ? '' : '${p.description}, '}${all.length} ruangan',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: RsColors.ink2),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              if (!uploadVm.online) OfflineBanner(since: uploadVm.offlineSince),
              Expanded(
                child: all.isEmpty
                    ? SingleChildScrollView(
                        child: EmptyState(
                          icon: Icons.square_foot,
                          title: 'Belum ada ruangan',
                          body: 'Ruangan yang kamu ukur muncul di sini.',
                          action: RsButton(label: 'Ukur ruangan pertama', icon: Icons.straighten, onPressed: () => newRoomFlow(context, p.id)),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        children: [
                          TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(fontSize: 16),
                            decoration: InputDecoration(
                              hintText: 'Cari ruangan',
                              hintStyle: const TextStyle(color: RsColors.ink2),
                              prefixIcon: const Icon(Icons.search, color: RsColors.ink2),
                              isDense: true,
                              filled: true,
                              fillColor: RsColors.surface,
                              contentPadding: const EdgeInsets.symmetric(vertical: 13),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(RsSize.radius),
                                borderSide: const BorderSide(color: RsColors.border, width: 2),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(RsSize.radius),
                                borderSide: const BorderSide(color: RsColors.ink, width: 2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _Tabs(labels: _filters, active: _filter, onTap: (i) => setState(() => _filter = i)),
                          if (rooms.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 32),
                              child: Text(
                                'Tidak ada ruangan yang cocok.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: RsColors.ink2),
                              ),
                            ),
                          for (final r in rooms) SwipeRoomTile(room: r),
                        ],
                      ),
              ),
              if (all.isNotEmpty)
                BottomBar(
                  children: [RsButton(label: 'Ukur ruangan baru', icon: Icons.straighten, onPressed: () => newRoomFlow(context, p.id))],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Text tabs with a green underline on the active one.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.active, required this.onTap});

  final List<String> labels;
  final int active;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: RsColors.divider)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              InkWell(
                onTap: () => onTap(i),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                  margin: const EdgeInsets.only(right: 24),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: i == active ? RsColors.primary : Colors.transparent, width: 3)),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: i == active ? FontWeight.w700 : FontWeight.w500,
                      color: i == active ? RsColors.ink : RsColors.ink2,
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
