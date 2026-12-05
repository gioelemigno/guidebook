import 'package:flutter/material.dart';
import 'tokens.dart';

ThemeData buildTheme({GbAccent accent = GbAccent.boards}) {
  final scheme = ColorScheme.dark(
    primary: accent.main,
    onPrimary: accent.onMain,
    surface: GbColors.background,
    onSurface: GbColors.text,
    error: GbColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: GbColors.background,
    canvasColor: GbColors.background,
    fontFamily: GbFonts.text,
    dividerColor: GbColors.divider,
    splashFactory: InkRipple.splashFactory,
    textTheme: Typography.material2021().white.apply(
          fontFamily: GbFonts.text,
          bodyColor: GbColors.text,
          displayColor: GbColors.text,
        ),
    extensions: <ThemeExtension<dynamic>>[accent],
  );
}
