import 'package:flutter/material.dart';

import 'package:ruangscan/views/theme/tokens.dart';

/// Radio card (M03 Jenis akun): white when off, soft green with green border when on.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.title, required this.description, required this.selected, required this.onTap});

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? RsColors.primarySoft : RsColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RsSize.radius),
          side: BorderSide(color: selected ? RsColors.primary : RsColors.border, width: 2),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RsSize.radius),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Radio(selected: selected),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(description, style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      margin: const EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: RsColors.surface,
        border: Border.all(color: selected ? RsColors.primary : RsColors.border, width: 2),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: RsColors.primary),
            )
          : null,
    );
  }
}
