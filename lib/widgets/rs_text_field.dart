import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Field from the hi-fi: label above, 48 px box, constant 2 px border,
/// yellow outer ring on focus, red border + message on error.
class RsTextField extends StatefulWidget {
  const RsTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.labelAction,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final String? errorText;
  final Widget? labelAction; // e.g. "Lupa password?" on the right of the label
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final TextCapitalization textCapitalization;

  @override
  State<RsTextField> createState() => _RsTextFieldState();
}

class _RsTextFieldState extends State<RsTextField> {
  final _focus = FocusNode();
  bool _focused = false;
  bool _obscured = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null;
    final borderColor = hasError ? RsColors.danger : (_focused ? RsColors.ink : RsColors.border);
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(RsSize.radius),
      borderSide: BorderSide(color: c, width: 2),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: Theme.of(context).textTheme.labelLarge)),
            if (widget.labelAction != null) widget.labelAction!,
          ],
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(RsSize.radius + 2),
            boxShadow: _focused ? const [BoxShadow(color: RsColors.focus, spreadRadius: 4)] : const [],
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            autofocus: widget.autofocus,
            obscureText: widget.password && _obscured,
            enableSuggestions: !widget.password,
            autocorrect: !widget.password,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.autofillHints,
            onSubmitted: widget.onSubmitted,
            onChanged: widget.onChanged,
            style: const TextStyle(fontSize: 16, color: RsColors.ink),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: RsColors.surface,
              hintText: widget.hint,
              hintStyle: const TextStyle(fontSize: 15, color: RsColors.ink2),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              enabledBorder: border(borderColor),
              focusedBorder: border(borderColor),
              suffixIcon: widget.password ? _toggle() : null,
            ),
          ),
        ),
        if (hasError || widget.helper != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              if (hasError) ...[const Icon(Icons.error_outline, size: 16, color: RsColors.danger), const SizedBox(width: 6)],
              Expanded(
                child: Text(
                  widget.errorText ?? widget.helper!,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: hasError ? FontWeight.w600 : FontWeight.w400,
                    color: hasError ? RsColors.danger : RsColors.ink2,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _toggle() {
    return TextButton.icon(
      onPressed: () => setState(() => _obscured = !_obscured),
      style: TextButton.styleFrom(foregroundColor: RsColors.primary, padding: const EdgeInsets.symmetric(horizontal: 12)),
      icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
      label: Text(_obscured ? 'Lihat' : 'Tutup', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
    );
  }
}
