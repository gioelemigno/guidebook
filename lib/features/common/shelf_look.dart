import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/data.dart';

/// Colours and icon of a shelf type (`accent:` and `icon:` of type.yaml).
class ShelfLook {
  const ShelfLook(this.accent, this.icon);
  final GbAccent accent;
  final IconData icon;

  factory ShelfLook.of(ShelfType? t) =>
      ShelfLook(accentFor(t?.accent), iconFor(t?.icon));

  static GbAccent accentFor(String? name) => switch (name) {
        'brass' => GbAccent.watches,
        'blue' => GbAccent.handbook,
        'coral' => GbAccent.coral,
        _ => GbAccent.boards,
      };

  /// The colours a type can have (the four circles of the type editor), by `accent:` name.
  static const accents = ['green', 'brass', 'blue', 'coral'];

  /// The icons a type can have, by `icon:` name.
  static const icons = ['chip', 'watch', 'phone', 'book'];

  static IconData iconFor(String? name) => switch (name) {
        'chip' => Icons.memory_rounded,
        'watch' => Icons.wb_sunny_outlined,
        'phone' || 'app' => Icons.smartphone_rounded,
        _ => Icons.menu_book_outlined,
      };

  /// Wraps [child] so `context.accent` is this shelf type's accent.
  Widget scope(Widget child) => Theme(
        data: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          fontFamily: GbFonts.text,
          scaffoldBackgroundColor: GbColors.background,
          colorScheme: ColorScheme.dark(
              primary: accent.main, onPrimary: accent.onMain, surface: GbColors.background),
          extensions: [accent],
        ),
        child: child,
      );
}

/// A darker shade used for alternate book spines.
Color darker(Color c, [double by = 0.14]) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness - by).clamp(0.0, 1.0)).toColor();
}
