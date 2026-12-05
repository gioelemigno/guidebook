import 'package:flutter/material.dart';
import '../theme/tokens.dart';

/// The one 56 px Save pill, pinned at the bottom of forms with no gap under it.
class SavePill extends StatelessWidget {
  const SavePill({super.key, this.label = 'Save', required this.onPressed, this.trailingIcon, this.leadingIcon});
  final String label;
  final VoidCallback? onPressed;

  /// Optional icon after the label (the arrow of "Continue at step 3").
  final IconData? trailingIcon;

  /// Optional icon before the label (the plus of "Add step").
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final enabled = onPressed != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: SizedBox(
        height: 56,
        width: double.infinity,
        child: Material(
          color: enabled ? accent.main : GbColors.card2,
          borderRadius: BorderRadius.circular(28),
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onPressed,
            child: Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: 20, color: enabled ? accent.onMain : GbColors.muted),
                  const SizedBox(width: 10),
                ],
                Text(label,
                    style: GbText.button.copyWith(
                        fontSize: 17,
                        color: enabled ? accent.onMain : GbColors.muted)),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 10),
                  Icon(trailingIcon, size: 20, color: enabled ? accent.onMain : GbColors.muted),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dashed 52 px "add" button, radius 16, 15 px label, accent colour.
class DashedAddButton extends StatelessWidget {
  const DashedAddButton({super.key, required this.label, required this.onPressed, this.icon = Icons.add_rounded, this.neutral = false});

  /// Text colour instead of the accent (the quieter add buttons).
  final bool neutral;
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
          color: GbColors.dashed, radius: 16, strokeWidth: 1.5),
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: neutral ? GbColors.text : accent.main),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GbText.button.copyWith(color: neutral ? GbColors.text : accent.main)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius, required this.strokeWidth});
  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(strokeWidth / 2, strokeWidth / 2,
        size.width - strokeWidth, size.height - strokeWidth);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    const dash = 5.0, gap = 4.0;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter o) =>
      o.color != color || o.radius != radius || o.strokeWidth != strokeWidth;
}

/// Quiet underlined text link (for example "Restore the Guidebook guide").
class QuietLink extends StatelessWidget {
  const QuietLink({super.key, required this.label, required this.onPressed, this.accent = false});
  final String label;
  final VoidCallback? onPressed;

  /// Shelf accent colour without underline (the link under a primary button).
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(label,
                style: accent
                    ? GbText.button.copyWith(fontSize: 14, color: context.accent.main)
                    : GbText.button.copyWith(
                        fontSize: 14,
                        color: GbColors.muted,
                        decoration: TextDecoration.underline,
                        decorationColor: GbColors.muted)),
          ),
        ),
      ),
    );
  }
}

/// Chip for short options (selected = accent tint with accent border).
class GbChoiceChip extends StatelessWidget {
  const GbChoiceChip({super.key, required this.label, required this.selected, required this.onSelected, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? accent.tint : GbColors.card,
        shape: StadiumBorder(
            side: BorderSide(color: selected ? accent.main : GbColors.inputBorder)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onSelected,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: selected ? accent.main : GbColors.muted),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: GbText.button.copyWith(
                        fontSize: 14,
                        color: selected ? accent.main : GbColors.text)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Radio card (24 px radio, radius 16) for options with descriptions.
class RadioCard<T> extends StatelessWidget {
  const RadioCard({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.title,
    this.description,
    this.child,
    this.radioAtEnd = false,
    this.leading,
    this.idleColor = GbColors.card,
  });
  final T value;
  final T? groupValue;
  final ValueChanged<T> onChanged;
  final String title;
  final String? description;

  /// Shown inside the card under the text (the ways of a step).
  final Widget? child;

  /// Radio at the right (the step type boards) instead of at the left.
  final bool radioAtEnd;

  /// Icon tile before the text (the shelf type pickers).
  final Widget? leading;

  /// Fill of the card when not chosen (lighter inside dialogs).
  final Color idleColor;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final selected = value == groupValue;
    final radio = Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: radioAtEnd && !selected ? GbColors.text : null,
        border: radioAtEnd && !selected ? null : Border.all(color: selected ? (radioAtEnd ? GbColors.text : accent.main) : GbColors.dashed, width: 2),
      ),
      child: selected
          ? Center(child: Container(width: 12, height: 12, decoration: BoxDecoration(color: accent.main, shape: BoxShape.circle)))
          : null,
    );
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? accent.tint : idleColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? accent.main : Colors.transparent, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!radioAtEnd) ...[radio, const SizedBox(width: 14)],
                    if (leading != null) ...[leading!, const SizedBox(width: 12)],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: GbText.rowTitle),
                          if (description != null) ...[
                            const SizedBox(height: 3),
                            Text(description!, style: GbText.rowSub.copyWith(fontSize: radioAtEnd ? 12.5 : 13)),
                          ],
                        ],
                      ),
                    ),
                    if (radioAtEnd) ...[const SizedBox(width: 12), radio],
                  ],
                ),
                if (child != null)
                  Padding(padding: EdgeInsets.only(left: radioAtEnd ? 0 : 38), child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain list row on a card with title, optional subtitle and a chevron.
class NavRow extends StatelessWidget {
  const NavRow({super.key, required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GbColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              Icon(icon, size: 22, color: GbColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: GbText.rowTitle),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: GbText.rowSub),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 22, color: GbColors.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Info note on a slightly darker card.
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: GbColors.infoCard, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: GbColors.muted),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text,
                  style: GbText.body.copyWith(fontSize: 13, height: 1.45))),
        ],
      ),
    );
  }
}

