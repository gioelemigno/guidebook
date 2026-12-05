import 'package:flutter/material.dart';
import '../theme/tokens.dart';

/// 44 px round icon button, card background (design: gear, pencil, share...).
class GbIconButton extends StatelessWidget {
  const GbIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = GbColors.text,
    this.filled = true,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: filled ? GbColors.card : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: color),
          ),
        ),
      ),
    );
  }
}

/// Library top bar: no back arrow, title 30 px, one icon at the right.
class LibraryTopBar extends StatelessWidget {
  const LibraryTopBar({super.key, required this.title, required this.subtitle, this.action});
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GbText.pageTitle),
                const SizedBox(height: 4),
                Text(subtitle, style: GbText.subtitle),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Page top bar: back arrow at the left, context line above a 30 px title,
/// at most two icons at the right.
class PageTopBar extends StatelessWidget {
  const PageTopBar({
    super.key,
    required this.title,
    this.context_,
    this.contextAccent = false,
    this.actions = const [],
    this.onBack,
  });
  final String title;
  final String? context_;
  final bool contextAccent;
  /// At most two icons (checked in build).
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    assert(actions.length <= 2, 'Page top bar allows at most two icons');
    final accent = context.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GbIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                label: 'Back',
                filled: false,
                onPressed: onBack ?? () => Navigator.maybePop(context),
              ),
              const Spacer(),
              for (final a in actions) ...[a, const SizedBox(width: 4)],
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context_ != null)
                  Text(context_!,
                      style: GbText.context.copyWith(
                          color: contextAccent ? accent.main : GbColors.muted,
                          fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(title, style: GbText.pageTitle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Form top bar: close X at the left, compact 20 px title with an optional
/// 12 px context line, optional actions (step-type chip, red trash) at the right.
class FormTopBar extends StatelessWidget {
  const FormTopBar({
    super.key,
    required this.title,
    this.context_,
    this.onClose,
    this.onDelete,
    this.trailing,
  });
  final String title;
  final String? context_;
  final VoidCallback? onClose;

  /// When set, a small red trash icon is shown at the far right.
  final VoidCallback? onDelete;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Row(
        children: [
          GbIconButton(
            icon: Icons.close_rounded,
            label: 'Close',
            filled: false,
            onPressed: onClose ?? () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context_ != null) Text(context_!, style: GbText.context),
                Text(title, style: GbText.formTitle),
              ],
            ),
          ),
          ?trailing,
          if (onDelete != null)
            GbIconButton(
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              color: GbColors.danger,
              filled: false,
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
