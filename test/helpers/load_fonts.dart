import 'dart:io';

import 'package:flutter/services.dart';

/// flutter_test draws every font as boxes unless fonts are loaded; widget
/// tests that check layout call this once so text has real metrics.
Future<void> loadAppFonts() async {
  const families = {
    'Inter': ['inter-400', 'inter-500', 'inter-600'],
    'SpaceGrotesk': ['space-grotesk-500', 'space-grotesk-600', 'space-grotesk-700'],
    'JetBrainsMono': ['jetbrains-mono-400', 'jetbrains-mono-500'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      loader.addFont(File('assets/fonts/$f.ttf').readAsBytes().then((b) => ByteData.view(Uint8List.fromList(b).buffer)));
    }
    await loader.load();
  }
  // Material icons come from the Flutter SDK (without them icons are squares).
  final root = Platform.environment['FLUTTER_ROOT'];
  final icons = root == null ? null : File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons != null && icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(icons.readAsBytes().then((b) => ByteData.view(Uint8List.fromList(b).buffer)));
    await loader.load();
  }
}
