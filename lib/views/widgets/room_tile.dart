import 'package:flutter/material.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/plan_view.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';

/// Flat list row: the room's outline, name, size (mono), status chip, chevron.
class RoomTile extends StatelessWidget {
  const RoomTile({super.key, required this.room, required this.onTap});

  final Room room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: RsColors.divider)),
        ),
        child: Row(
          children: [
            MiniPlan(room.corners),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    room.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    room.sizeLabel,
                    style: room.hasPlan
                        ? const TextStyle(fontFamily: kMono, fontSize: 14, color: RsColors.ink2)
                        : const TextStyle(fontSize: 14, color: RsColors.ink2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusChip(room.status),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: RsColors.ink2),
          ],
        ),
      ),
    );
  }
}
