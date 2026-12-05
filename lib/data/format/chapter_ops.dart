import '../model/chapter.dart';

/// Result of an edit: the new chapter plus how headings changed, so links and
/// progress marks can follow (FORMAT.md sections 4, 5, 9).
class StepEdit {
  StepEdit(this.chapter, this.headingMap, this.labelMap);
  final Chapter chapter;

  /// old heading text -> new heading text, for steps and substeps that still
  /// exist and whose heading changed. Used to rewrite `#anchor` links.
  final Map<String, String> headingMap;

  /// old step/substep label ("2a", "2a.1") -> new label. Used to move progress.
  final Map<String, String> labelMap;
}

/// Pure edit operations on a [Chapter]. Each returns a renumbered chapter
/// ("Numbers are consecutive. The app renumbers headings and links on add,
/// delete, reorder").
class ChapterOps {
  ChapterOps._();

  /// Step field names changed in the shelf type ([renames]: old -> new): the
  /// rows of every step and substep follow. A row is left alone when its new
  /// name is already used in the same step, so no value is lost.
  static Chapter renameStepFields(Chapter c, Map<String, String> renames) {
    Map<String, String> map(Map<String, String> f) {
      if (!f.keys.any(renames.containsKey)) return f;
      final out = <String, String>{};
      for (final e in f.entries) {
        final n = renames[e.key];
        // Taken by a row that is not itself renamed: keep this one as it is.
        final blocked = n == null || (f.containsKey(n) && !renames.containsKey(n)) || out.containsKey(n);
        out[blocked ? e.key : n] = e.value;
      }
      return out;
    }

    return c.copyWith(steps: [
      for (final s in c.steps)
        s.copyWith(fields: map(s.fields), substeps: [for (final u in s.substeps) u.copyWith(fields: map(u.fields))]),
    ]);
  }

  /// Renumbers: groups of adjacent equal numbers become steps 1..n; a group of
  /// several is lettered a, b, c; a way alone keeps its letter; substeps are
  /// numbered 1..k inside their step.
  static Chapter renumber(Chapter c) {
    final out = <Step>[];
    var n = 0;
    for (final g in c.groups) {
      n++;
      final lettered = g.length > 1 || g.any((s) => s.letter != null);
      for (var i = 0; i < g.length; i++) {
        final s = g[i];
        out.add(s.copyWith(
          number: n,
          letter: lettered ? String.fromCharCode(97 + i) : null,
          substeps: [
            for (var k = 0; k < s.substeps.length; k++) s.substeps[k].copyWith(number: k + 1)
          ],
        ));
      }
    }
    return c.copyWith(steps: out);
  }

  /// Compares [before] and [after] by node id.
  static StepEdit diff(Chapter before, Chapter after) {
    final oldH = <int, String>{}, oldL = <int, String>{};
    for (final s in before.steps) {
      oldH[s.id] = s.heading;
      oldL[s.id] = s.label;
      for (final u in s.substeps) {
        oldH[u.id] = s.substepHeading(u);
        oldL[u.id] = s.substepLabel(u);
      }
    }
    final hm = <String, String>{}, lm = <String, String>{};
    void see(int id, String h, String l) {
      final oh = oldH[id], ol = oldL[id];
      if (oh != null && oh != h) hm[oh] = h;
      if (ol != null && ol != l) lm[ol] = l;
    }

    for (final s in after.steps) {
      see(s.id, s.heading, s.label);
      for (final u in s.substeps) {
        see(u.id, s.substepHeading(u), s.substepLabel(u));
      }
    }
    return StepEdit(after, hm, lm);
  }

  /// Adds a single step after group [afterGroup] (-1 = at the start).
  static Chapter addStep(Chapter c, {int afterGroup = -1, String title = ''}) {
    final g = c.groups;
    final at = (afterGroup + 1).clamp(0, g.length);
    g.insert(at, [Step(number: -1, title: title)]);
    return renumber(c.copyWith(steps: g.expand((e) => e).toList()));
  }

  /// Removes the whole step (every way) at [group].
  static Chapter removeGroup(Chapter c, int group) {
    final g = c.groups..removeAt(group);
    return renumber(c.copyWith(steps: g.expand((e) => e).toList()));
  }

  /// Removes one way; the last way removed deletes the step.
  static Chapter removeStep(Chapter c, int stepId) =>
      renumber(c.copyWith(steps: c.steps.where((s) => s.id != stepId).toList()));

  /// Moves a whole step (all its ways) from group [from] to position [to].
  static Chapter moveGroup(Chapter c, int from, int to) {
    final g = c.groups;
    final item = g.removeAt(from);
    g.insert(to.clamp(0, g.length), item);
    return renumber(c.copyWith(steps: g.expand((e) => e).toList()));
  }

  /// Single step -> ways: "3" becomes "3a" and an empty "3b" is added.
  /// Adding to a step that already has ways adds the next letter.
  static Chapter addWay(Chapter c, int stepId, {String title = ''}) {
    final steps = [...c.steps];
    final i = steps.indexWhere((s) => s.id == stepId);
    if (i < 0) return c;
    final num = steps[i].number;
    var last = i;
    while (last + 1 < steps.length && steps[last + 1].number == num) {
      last++;
    }
    steps[i] = steps[i].copyWith(letter: steps[i].letter ?? 'a');
    steps.insert(last + 1, Step(number: num, letter: 'z', title: title));
    return renumber(c.copyWith(steps: steps));
  }

  /// Back to a single step: keeps way [stepId], removes the other ways of its
  /// step and the letter ("3a" becomes "3").
  static Chapter keepWay(Chapter c, int stepId) {
    final keep = c.steps.firstWhere((s) => s.id == stepId);
    return renumber(c.copyWith(steps: [
      for (final s in c.steps)
        if (s.number != keep.number)
          s
        else if (s.id == stepId)
          s.copyWith(letter: null)
    ]));
  }

  static Chapter addSubstep(Chapter c, int stepId, {int? at, String title = ''}) =>
      renumber(c.copyWith(steps: [
        for (final s in c.steps)
          if (s.id == stepId)
            s.copyWith(substeps: [...s.substeps]
              ..insert((at ?? s.substeps.length).clamp(0, s.substeps.length),
                  Substep(number: -1, title: title)))
          else
            s
      ]));

  static Chapter removeSubstep(Chapter c, int substepId) =>
      renumber(c.copyWith(steps: [
        for (final s in c.steps)
          s.copyWith(substeps: s.substeps.where((u) => u.id != substepId).toList())
      ]));

  static Chapter moveSubstep(Chapter c, int stepId, int from, int to) =>
      renumber(c.copyWith(steps: [
        for (final s in c.steps)
          if (s.id == stepId)
            () {
              final l = [...s.substeps];
              final it = l.removeAt(from);
              l.insert(to.clamp(0, l.length), it);
              return s.copyWith(substeps: l);
            }()
          else
            s
      ]));

  /// Replaces a step (same id) and returns the chapter unchanged in order.
  static Chapter updateStep(Chapter c, Step step) =>
      c.copyWith(steps: [for (final s in c.steps) s.id == step.id ? step : s]);
}
