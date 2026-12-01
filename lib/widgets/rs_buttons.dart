import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Full-width buttons from the hi-fi. Primary = filled green, secondary = white with ink outline.
/// [loading] swaps the label for a spinner and blocks taps.
class RsButton extends StatelessWidget {
  const RsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.danger = false,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  /// White with a red outline: irreversible actions (A07 Hapus akun).
  final bool danger;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final outlined = secondary || danger;
    final fg = danger ? RsColors.danger : (secondary ? RsColors.ink : Colors.white);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius));
    const textStyle = TextStyle(fontFamily: 'IBM Plex Sans', fontSize: 16, fontWeight: FontWeight.w700);

    final child = loading
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );

    final style = outlined
        ? OutlinedButton.styleFrom(
            foregroundColor: fg,
            backgroundColor: RsColors.surface,
            side: BorderSide(color: fg, width: 2),
            shape: shape,
            textStyle: textStyle,
            minimumSize: const Size.fromHeight(RsSize.control),
          )
        : FilledButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: RsColors.primary,
            disabledBackgroundColor: loading ? RsColors.primary : RsColors.subtle,
            disabledForegroundColor: loading ? Colors.white : RsColors.muted,
            shape: shape,
            textStyle: textStyle,
            minimumSize: const Size.fromHeight(RsSize.control),
          );

    final tap = loading ? null : onPressed;
    return outlined ? OutlinedButton(onPressed: tap, style: style, child: child) : FilledButton(onPressed: tap, style: style, child: child);
  }
}

/// Underlined green text link ("Daftar gratis", "Lupa password?").
class RsLink extends StatelessWidget {
  const RsLink(this.label, {super.key, required this.onTap, this.size = 16, this.color = RsColors.primary});

  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RsSize.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w600,
            color: onTap == null ? RsColors.muted : color,
            decoration: TextDecoration.underline,
            decorationColor: onTap == null ? RsColors.muted : color,
          ),
        ),
      ),
    );
  }
}
