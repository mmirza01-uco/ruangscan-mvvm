import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/services/measure_methods.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';
import 'package:ruangscan/views/preview/preview_screen.dart';
import 'package:ruangscan/views/measure/measure_flow.dart';

/// M08 Pilih cara mengukur. Each option is a [MeasureMethod] (Strategy pattern):
/// manual is always there; LiDAR only on phones that have the sensor.
class MethodScreen extends StatefulWidget {
  const MethodScreen({super.key, required this.roomId});

  final String roomId;

  @override
  State<MethodScreen> createState() => _MethodScreenState();
}

class _MethodScreenState extends State<MethodScreen> {
  final _methods = <MeasureMethod>[const ManualMethod(), LidarMethod()];
  bool? _lidar;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _methods[1].isAvailable().then((v) => mounted ? setState(() => _lidar = v) : null);
  }

  Future<void> _start() async {
    await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => MeasureFlow(roomId: widget.roomId)));
  }

  /// No LiDAR phone available: load the bundled sample scan so the LiDAR path can still be shown.
  Future<void> _sample() async {
    setState(() => _importing = true);
    final roomVm = context.read<RoomViewModel>();
    try {
      final room = await (_methods[1] as LidarMethod).fromSample(roomVm.room(widget.roomId));
      await roomVm.saveRoom(room);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PreviewScreen(roomId: widget.roomId)));
    } catch (e) {
      if (mounted) showToast(context, 'Data contoh tidak terbaca.');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RoomViewModel>(
      builder: (context, roomVm, _) {
        final room = roomVm.room(widget.roomId);
        return Scaffold(
          appBar: AppBar(title: Text('Ukur ${room.name}')),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  children: [
                    const Text('Pilih cara mengukur', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    _MethodCard(
                      title: 'Ukur manual dan foto',
                      body: 'Pilih bentuk ruangan, isi ukuran dinding, lalu foto tiap dinding. Pakai meteran atau laser ukur. Sekitar 5 menit.',
                      selected: true,
                    ),
                    const SizedBox(height: 16),
                    _MethodCard(
                      title: 'Pindai otomatis (LiDAR)',
                      body: _lidar == true ? 'Arahkan HP ke tiap sudut ruangan.' : 'Hanya iPhone dan iPad Pro yang punya LiDAR. HP ini tidak punya.',
                      selected: false,
                      disabled: _lidar != true,
                    ),
                    if (_lidar != true)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _importing
                              ? const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                                )
                              : RsLink('Coba dengan data contoh pindaian', size: 15, onTap: _sample),
                        ),
                      ),
                    const SizedBox(height: 28),
                    const Text('Sebelum mulai', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    for (final t in ['Meteran atau laser ukur', 'Ruangan cukup terang untuk foto', 'Baterai di atas 20%'])
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: RsColors.divider)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check, color: RsColors.primary),
                            const SizedBox(width: 12),
                            Expanded(child: Text(t, style: const TextStyle(fontSize: 16))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              BottomBar(
                children: [RsButton(label: 'Mulai ukur manual', icon: Icons.straighten, onPressed: _start)],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({required this.title, required this.body, required this.selected, this.disabled = false});

  final String title;
  final String body;
  final bool selected;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: disabled ? RsColors.subtle : (selected ? RsColors.primarySoft : RsColors.surface),
        borderRadius: BorderRadius.circular(RsSize.radius),
        border: Border.all(color: disabled ? RsColors.divider : (selected ? RsColors.primary : RsColors.border), width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          disabled
              ? const Icon(Icons.lock_outline, color: RsColors.muted)
              : Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? RsColors.primary : RsColors.border),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: disabled ? RsColors.muted : RsColors.ink),
                ),
                const SizedBox(height: 6),
                Text(body, style: TextStyle(fontSize: 15, height: 1.4, color: disabled ? RsColors.muted : RsColors.ink2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
