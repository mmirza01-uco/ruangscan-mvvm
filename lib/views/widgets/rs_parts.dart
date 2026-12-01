import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/models/units.dart';
import 'package:ruangscan/views/theme/tokens.dart';

/// Status tag: icon + text + colour, never colour alone (hi-fi STATUS table).
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final RoomStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      RoomStatus.draf => (RsColors.subtle, RsColors.c700, Icons.edit_note),
      RoomStatus.menunggu => (RsColors.warnSoft, RsColors.warn, Icons.schedule),
      RoomStatus.mengunggah => (RsColors.subtle, RsColors.c800, Icons.upload),
      RoomStatus.terunggah => (RsColors.okSoft, RsColors.ok, Icons.check_circle_outline),
      RoomStatus.gagal => (RsColors.dangerSoft, RsColors.danger, Icons.error_outline),
      RoomStatus.belum => (RsColors.surface, RsColors.ink2, Icons.remove),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(2),
        border: status == RoomStatus.belum ? Border.all(color: RsColors.divider) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }
}

enum BannerKind { warn, danger, info }

/// Full-width tint with a hairline edge, no side stripe.
class RsBanner extends StatelessWidget {
  const RsBanner({super.key, required this.title, this.sub, this.kind = BannerKind.warn, this.icon = Icons.wifi_off, this.action});

  final String title;
  final String? sub;
  final BannerKind kind;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      BannerKind.warn => (RsColors.warnSoft, RsColors.warn),
      BannerKind.danger => (RsColors.dangerSoft, RsColors.danger),
      BannerKind.info => (RsColors.primarySoft, RsColors.primary),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: fg)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: RsColors.ink),
                ),
                if (sub != null) Text(sub!, style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Empty and error states: icon tile, title, body, optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.body, this.icon = Icons.inbox_outlined, this.action, this.footer});

  final String title;
  final String body;
  final IconData icon;
  final Widget? action;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: RsColors.subtle, borderRadius: BorderRadius.circular(RsSize.radius)),
            child: Icon(icon, size: 32, color: RsColors.ink),
          ),
          const SizedBox(height: 20),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: RsColors.ink2),
          ),
          if (action != null) ...[const SizedBox(height: 24), action!],
          if (footer != null) ...[const SizedBox(height: 16), footer!],
        ],
      ),
    );
  }
}

/// Full-width buttons stacked at the bottom, on the page colour with a hairline on top.
class StackedFooter extends StatelessWidget {
  const StackedFooter({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: RsColors.page,
      border: Border(top: BorderSide(color: RsColors.divider)),
    ),
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
    child: SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// Step heading for the measuring flow: title, segmented progress, "Langkah n dari 3".
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.title, required this.step, this.total = 3});

  final String title;
  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 23, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(child: Container(height: 4, color: i <= step ? RsColors.primary : RsColors.divider)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text('Langkah ${step + 1} dari $total', style: const TextStyle(fontSize: 14, color: RsColors.ink2)),
      ],
    );
  }
}

/// Footer pinned to the bottom with a hairline above (hi-fi footer()).
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.children, this.equal = false});

  final List<Widget> children;

  /// Two buttons of the same width (default: secondary 2 : primary 3, like the hi-fi).
  final bool equal;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: RsColors.page,
        border: Border(top: BorderSide(color: RsColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(flex: equal || children.length == 1 || i > 0 ? 3 : 2, child: children[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Measurement field: label above, number in mono, "m" suffix, decimal keyboard.
class MeasureField extends StatefulWidget {
  const MeasureField({
    super.key,
    required this.label,
    required this.controller,
    this.error,
    this.onChanged,
    this.autofocus = false,
    this.unit = 'm',
    this.helper,
    this.onSubmitted,
    this.onFocusChange,
  });

  final String label;
  final TextEditingController controller;
  final String? error;
  final String? helper;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String unit;

  /// M10b: tells the screen which field is active so the plan can highlight its wall.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MeasureField> createState() => _MeasureFieldState();
}

class _MeasureFieldState extends State<MeasureField> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focused == _focus.hasFocus) return;
      setState(() => _focused = _focus.hasFocus);
      widget.onFocusChange?.call(_focused);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final err = widget.error != null;
    final color = err ? RsColors.danger : (_focused ? RsColors.ink : RsColors.border);
    OutlineInputBorder b() => OutlineInputBorder(
      borderRadius: BorderRadius.circular(RsSize.radius),
      borderSide: BorderSide(color: color, width: 2),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: Theme.of(context).textTheme.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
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
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            textInputAction: TextInputAction.next,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: const TextStyle(fontFamily: kMono, fontSize: 18, color: RsColors.ink),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: RsColors.surface,
              hintText: '0,00',
              hintStyle: const TextStyle(fontFamily: kMono, fontSize: 18, color: RsColors.c300),
              // suffixIcon stays visible when the field is empty (suffixText does not).
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(widget.unit, style: const TextStyle(fontSize: 16, color: RsColors.ink2)),
              ),
              suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              enabledBorder: b(),
              focusedBorder: b(),
            ),
          ),
        ),
        if (err || widget.helper != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.error ?? widget.helper!,
            style: TextStyle(fontSize: 14, fontWeight: err ? FontWeight.w600 : FontWeight.w400, color: err ? RsColors.danger : RsColors.ink2),
          ),
        ],
      ],
    );
  }
}

/// "72 m? Mungkin maksudnya 7,20 m." A suggestion, never a block (state S08).
class SuggestionBox extends StatelessWidget {
  const SuggestionBox({super.key, required this.typedMm, required this.suggestMm, required this.onUse});

  final int typedMm;
  final int suggestMm;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final typed = formatM(typedMm).replaceAll(RegExp(r',?0+$'), '');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: RsColors.warnSoft, borderRadius: BorderRadius.circular(RsSize.radius)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: RsColors.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$typed m? Mungkin maksudnya ${formatMeters(suggestMm)}.', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                const Text('Angka tetap boleh dipakai.', style: TextStyle(fontSize: 15, color: RsColors.ink2)),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onUse,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RsColors.ink,
                    side: const BorderSide(color: RsColors.ink, width: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text('Pakai ${formatM(suggestMm)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark toast at the bottom (state S10), with an optional action.
void showToast(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: action == null ? null : SnackBarAction(label: action, textColor: Colors.white, onPressed: onAction ?? () {}),
      ),
    );
}

/// Short text prompt in a bottom sheet (new room name, new property name). Returns null on cancel.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String action = 'Simpan',
  String? initial,
  String? sub,
}) {
  final ctrl = TextEditingController(text: initial);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: RsColors.page,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(RsSize.radius))),
    builder: (ctx) {
      String? error;
      return StatefulBuilder(
        builder: (ctx, setS) {
          void submit() {
            final v = ctrl.text.trim();
            if (v.isEmpty) return setS(() => error = '$label wajib diisi.');
            Navigator.of(ctx).pop(v);
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
                if (sub != null) ...[const SizedBox(height: 4), Text(sub, style: const TextStyle(fontSize: 15, color: RsColors.ink2))],
                const SizedBox(height: 20),
                Text(label, style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => submit(),
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: hint,
                    errorText: error,
                    isDense: true,
                    filled: true,
                    fillColor: RsColors.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(RsSize.radius),
                      borderSide: const BorderSide(color: RsColors.border, width: 2),
                    ),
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
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: RsColors.primary,
                    minimumSize: const Size.fromHeight(RsSize.control),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RsSize.radius)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  child: Text(action),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Radio-style choice in one row (hi-fi `segmented`). active = -1 selects nothing.
class RsSegmented extends StatelessWidget {
  const RsSegmented({super.key, required this.labels, required this.active, required this.onTap});

  final List<String> labels;
  final int active;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              selected: i == active,
              button: true,
              child: InkWell(
                onTap: () => onTap(i),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: i == active ? RsColors.primarySoft : RsColors.surface,
                    border: Border.all(color: i == active ? RsColors.primary : RsColors.border, width: i == active ? 2 : 1),
                    borderRadius: BorderRadius.horizontal(
                      left: i == 0 ? const Radius.circular(RsSize.radius) : Radius.zero,
                      right: i == labels.length - 1 ? const Radius.circular(RsSize.radius) : Radius.zero,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        i == active ? Icons.radio_button_checked : Icons.radio_button_off,
                        size: 18,
                        color: i == active ? RsColors.primary : RsColors.border,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          labels[i],
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: i == active ? FontWeight.w700 : FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
