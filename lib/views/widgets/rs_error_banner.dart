import 'package:flutter/material.dart';

import 'package:ruangscan/views/theme/tokens.dart';

/// Form-level error (wrong password, email taken). Field errors sit under each field instead.
class RsErrorBanner extends StatelessWidget {
  const RsErrorBanner(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: RsColors.dangerSoft, borderRadius: BorderRadius.circular(RsSize.radius)),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: RsColors.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
