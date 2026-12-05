import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/library/library_screen.dart';
import 'services.dart';

/// Root widget. Dark theme only (DESIGN_BRIEF.md section 4). Needs an
/// [AppScope] above it.
class GuidebookApp extends StatelessWidget {
  const GuidebookApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        title: 'Guidebook',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        darkTheme: buildTheme(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(settings.textSize.scale)),
          child: child!,
        ),
        home: const LibraryScreen(),
      ),
    );
  }
}
