import 'package:flutter/material.dart';
import '../theme/tokens.dart';

/// Centred confirm dialog (Cancel / Delete). Resolves true when confirmed.
/// Used for every delete; there is never a delete button in a form body.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String cancelLabel = 'Cancel',
  String confirmLabel = 'Delete',
  bool destructive = true,

  /// With [destructive] false: a quiet button (accent tint) instead of the
  /// strong accent one, for actions that lose state but delete nothing.
  bool soft = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: GbColors.backdrop.withValues(alpha: 0.85),
    builder: (ctx) => Dialog(
      backgroundColor: GbColors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: GbText.formTitle),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message, style: GbText.body),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: DialogButton(
                  label: cancelLabel,
                  background: GbColors.background,
                  foreground: GbColors.text,
                  border: GbColors.inputBorder,
                  onTap: () => Navigator.of(ctx).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DialogButton(
                  label: confirmLabel,
                  background: destructive ? GbColors.danger : (soft ? ctx.accent.done : ctx.accent.main),
                  foreground: destructive ? const Color(0xFF3A1511) : (soft ? ctx.accent.doneText : ctx.accent.onMain),
                  onTap: () => Navigator.of(ctx).pop(true),
                ),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// The card of every centred dialog: rounded, 24 px side margin, dimmed
/// backdrop. [builder] gives its content (title, text, buttons).
Future<T?> showCardDialog<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) =>
    showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierColor: GbColors.backdrop.withValues(alpha: 0.85),
      builder: (ctx) => Dialog(
        backgroundColor: GbColors.card,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(padding: const EdgeInsets.all(20), child: SingleChildScrollView(child: builder(ctx))),
      ),
    );

/// A message with one OK button (a file that cannot be imported, for example).
Future<void> showNoticeDialog(BuildContext context, {required String title, required String message}) =>
    showCardDialog<void>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: GbText.formTitle),
        const SizedBox(height: 8),
        Text(message, style: GbText.body),
        const SizedBox(height: 20),
        DialogButton(label: 'OK', background: ctx.accent.main, foreground: ctx.accent.onMain, onTap: () => Navigator.of(ctx).pop()),
      ]),
    );

/// "Discard your changes?" (Keep editing / Discard), asked once when leaving a
/// form with unsaved changes.
Future<bool> showDiscardDialog(BuildContext context) => showConfirmDialog(
      context,
      title: 'Discard your changes?',
      cancelLabel: 'Keep editing',
      confirmLabel: 'Discard',
    );

/// 48 px pill button of the dialogs.
class DialogButton extends StatelessWidget {
  const DialogButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.border,
  });
  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: StadiumBorder(
          side: border == null ? BorderSide.none : BorderSide(color: border!)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
              child: Text(label, style: GbText.button.copyWith(color: foreground))),
        ),
      ),
    );
  }
}
