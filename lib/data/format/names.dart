/// Name rules for shelves, books and chapters (FORMAT.md section 2).
enum NameProblemKind { empty, forbiddenCharacters, leadingDot, tooLong, alreadyUsed }

class NameProblem {
  const NameProblem(this.kind, {this.characters = const []});
  final NameProblemKind kind;

  /// For [NameProblemKind.forbiddenCharacters]: the offending characters.
  final List<String> characters;

  /// Text shown under the field (boards `NewChapterError`, `NewBookError`).
  String get message {
    switch (kind) {
      case NameProblemKind.empty:
        return 'Enter a name';
      case NameProblemKind.forbiddenCharacters:
        return "These characters can't be used: ${characters.join(' ')}";
      case NameProblemKind.leadingDot:
        return "A name can't start with a dot";
      case NameProblemKind.tooLong:
        return 'Use at most ${Names.maxLength} characters';
      case NameProblemKind.alreadyUsed:
        return 'Already used';
    }
  }
}

class Names {
  Names._();

  static const maxLength = 80;
  static const forbidden = r'/\:*?"<>|#%^[]';

  /// Returns the first problem with [name] or null when it is acceptable.
  /// [existing] are the sibling names (compared ignoring case); pass the
  /// current name of the thing being renamed in [except].
  static NameProblem? validate(String name,
      {Iterable<String> existing = const [], String? except}) {
    final n = name.trim();
    if (n.isEmpty) return const NameProblem(NameProblemKind.empty);
    final bad = <String>[];
    for (final ch in n.split('')) {
      if (forbidden.contains(ch) && !bad.contains(ch)) bad.add(ch);
    }
    if (bad.isNotEmpty) {
      return NameProblem(NameProblemKind.forbiddenCharacters, characters: bad);
    }
    if (n.startsWith('.')) return const NameProblem(NameProblemKind.leadingDot);
    if (n.length > maxLength) return const NameProblem(NameProblemKind.tooLong);
    final low = n.toLowerCase();
    final skip = except?.toLowerCase();
    for (final e in existing) {
      final l = e.toLowerCase();
      if (l == skip) continue;
      if (l == low) return const NameProblem(NameProblemKind.alreadyUsed);
    }
    return null;
  }

  /// "ESP32" -> "ESP32 (2)", then "(3)" ... until it is unused (import clash,
  /// "Keep both").
  static String uniqueName(String base, Iterable<String> existing) {
    final used = existing.map((e) => e.toLowerCase()).toSet();
    if (!used.contains(base.toLowerCase())) return base;
    for (var i = 2;; i++) {
      final c = '$base ($i)';
      if (!used.contains(c.toLowerCase())) return c;
    }
  }
}
