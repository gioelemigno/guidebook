import 'package:flutter/material.dart';

/// Colour tokens from DESIGN_BRIEF.md section 4 (dark theme only).
class GbColors {
  GbColors._();
  static const background = Color(0xFF14171A);
  static const backdrop = Color(0xFF0B0D0F); // sheet and dialog backdrop
  static const card = Color(0xFF1E2226);
  static const card2 = Color(0xFF262B30);
  static const infoCard = Color(0xFF1A1E21);
  static const divider = Color(0xFF2C3238);
  static const inputBorder = Color(0xFF343A40);
  static const dashed = Color(0xFF4A525A);
  static const text = Color(0xFFF1EFE8);
  static const muted = Color(0xFFA9AEB3);
  static const handbook = Color(0xFF7FB2F0);
  static const handbookTint = Color(0xFF1A2636);
  static const handbookStrong = Color(0xFF243A55);
  static const handbookSpine = Color(0xFF3C6FB0);
  static const annotation = Color(0xFFFFD25E);
  static const danger = Color(0xFFF08A80);
}

/// Accent of a shelf type (boards green, watches brass). Handbooks use blue.
@immutable
class GbAccent extends ThemeExtension<GbAccent> {
  const GbAccent({
    required this.main,
    required this.tint,
    required this.done,
    required this.doneText,
    required this.onMain,
  });

  final Color main;
  final Color tint;
  final Color done;
  final Color doneText;
  final Color onMain;

  static const boards = GbAccent(
    main: Color(0xFF5BD39A),
    tint: Color(0xFF17302A),
    done: Color(0xFF1F4A3A),
    doneText: Color(0xFF8FE8BD),
    onMain: Color(0xFF0B1F17),
  );
  static const watches = GbAccent(
    main: Color(0xFFD2A94F),
    tint: Color(0xFF2A2415),
    done: Color(0xFF4A3F1D),
    doneText: Color(0xFFE8CF8A),
    onMain: Color(0xFF1A1405),
  );
  static const coral = GbAccent(
    main: GbColors.danger,
    tint: Color(0xFF2E1B19),
    done: Color(0xFF4A2A27),
    doneText: Color(0xFFF5B5AE),
    onMain: Color(0xFF3A1511),
  );
  static const handbook = GbAccent(
    main: GbColors.handbook,
    tint: GbColors.handbookTint,
    done: GbColors.handbookStrong,
    doneText: GbColors.handbook,
    onMain: Color(0xFF0B1220),
  );

  @override
  GbAccent copyWith({Color? main, Color? tint, Color? done, Color? doneText, Color? onMain}) =>
      GbAccent(
        main: main ?? this.main,
        tint: tint ?? this.tint,
        done: done ?? this.done,
        doneText: doneText ?? this.doneText,
        onMain: onMain ?? this.onMain,
      );

  @override
  GbAccent lerp(ThemeExtension<GbAccent>? other, double t) {
    if (other is! GbAccent) return this;
    return GbAccent(
      main: Color.lerp(main, other.main, t)!,
      tint: Color.lerp(tint, other.tint, t)!,
      done: Color.lerp(done, other.done, t)!,
      doneText: Color.lerp(doneText, other.doneText, t)!,
      onMain: Color.lerp(onMain, other.onMain, t)!,
    );
  }
}

extension GbThemeX on BuildContext {
  GbAccent get accent => Theme.of(this).extension<GbAccent>() ?? GbAccent.boards;
}

/// Font families bundled in assets/fonts.
class GbFonts {
  GbFonts._();
  static const text = 'Inter';
  static const heading = 'SpaceGrotesk';
  static const mono = 'JetBrainsMono';
}

class GbText {
  GbText._();
  static const pageTitle = TextStyle(
      fontFamily: GbFonts.heading, fontSize: 30, fontWeight: FontWeight.w600,
      letterSpacing: -0.3, color: GbColors.text, height: 1.1);
  static const formTitle = TextStyle(
      fontFamily: GbFonts.heading, fontSize: 20, fontWeight: FontWeight.w600,
      color: GbColors.text);
  static const context = TextStyle(
      fontFamily: GbFonts.text, fontSize: 12, fontWeight: FontWeight.w500,
      color: GbColors.muted);
  static const subtitle = TextStyle(
      fontFamily: GbFonts.text, fontSize: 14, color: GbColors.muted);
  static const body = TextStyle(
      fontFamily: GbFonts.text, fontSize: 14, height: 1.5, color: GbColors.muted);
  static const rowTitle = TextStyle(
      fontFamily: GbFonts.text, fontSize: 15, fontWeight: FontWeight.w600,
      color: GbColors.text);
  static const rowSub = TextStyle(
      fontFamily: GbFonts.text, fontSize: 12, color: GbColors.muted);
  static const sectionLabel = TextStyle(
      fontFamily: GbFonts.text, fontSize: 12, fontWeight: FontWeight.w600,
      letterSpacing: 0.5, color: GbColors.muted);
  static const button = TextStyle(
      fontFamily: GbFonts.text, fontSize: 15, fontWeight: FontWeight.w600);
  static const mono = TextStyle(
      fontFamily: GbFonts.mono,
      fontSize: 13,
      color: GbColors.text,
      // no ligatures: "://" and "->" are shown as typed in code and paths
      fontFeatures: [FontFeature.disable('liga'), FontFeature.disable('calt')]);
}
