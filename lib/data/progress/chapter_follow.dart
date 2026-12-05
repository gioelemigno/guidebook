import '../format/links.dart';
import '../model/model.dart';

/// One step of the chapter as the reader sees it: a single step, or the ways
/// (2a, 2b) of a "choose one" step.
class StepGroup {
  StepGroup(this.ways, this.chosenLetter);
  final List<Step> ways;

  /// The way the reader picked, null until they do. Always null for a single step.
  final String? chosenLetter;

  int get number => ways.first.number;
  bool get hasWays => ways.length > 1;

  /// The step to follow: the single step, or the chosen way.
  Step? get active {
    if (!hasWays) return ways.first;
    for (final w in ways) {
      if (w.letter == chosenLetter) return w;
    }
    return null;
  }
}

/// A screen of the step viewer: a step with no substeps, the opening page of a
/// step that has its own photos or text, or one substep.
class StepPage {
  const StepPage(this.step, this.sub);
  final Step step;
  final Substep? sub;

  String get label => sub == null ? step.label : step.substepLabel(sub!);
  String get title => sub == null ? step.title : sub!.title;
  List<MediaRef> get media => sub == null ? step.media : sub!.media;
  String get comment => sub == null ? step.comment : sub!.comment;
  Map<String, String> get fields => sub == null ? step.fields : sub!.fields;
}

/// What the reader has done in one chapter, and what comes next. Pure logic:
/// the marks come from the [ProgressStore], the steps from the chapter file.
class ChapterFollow {
  ChapterFollow(this.chapter, this.done, Map<int, String> chosen)
      : groups = [for (final g in chapter.groups) StepGroup(g, g.length > 1 ? chosen[g.first.number] : null)];

  final Chapter chapter;
  final Set<String> done;
  final List<StepGroup> groups;

  bool isSubDone(Step s, Substep u) => done.contains(s.substepLabel(u));

  /// A step is done when it was marked, or when all its substeps are.
  bool isStepDone(Step s) =>
      done.contains(s.label) || (s.substeps.isNotEmpty && s.substeps.every((u) => isSubDone(s, u)));

  bool isGroupDone(StepGroup g) => g.active != null && isStepDone(g.active!);

  int get total => groups.length;
  int get doneCount => groups.where(isGroupDone).length;

  /// Index of the first group not done, or null when everything is.
  int? get nextUp {
    for (var i = 0; i < groups.length; i++) {
      if (!isGroupDone(groups[i])) return i;
    }
    return null;
  }

  StepGroup? groupOfLabel(String label) {
    final n = int.tryParse(RegExp(r'^\d+').firstMatch(label)?.group(0) ?? '');
    for (final g in groups) {
      if (g.number == n) return g;
    }
    return null;
  }

  /// Screens of the viewer for [s].
  static List<StepPage> pages(Step s) {
    if (s.substeps.isEmpty) return [StepPage(s, null)];
    final hasOwn = s.media.isNotEmpty || s.comment.trim().isNotEmpty;
    return [if (hasOwn) StepPage(s, null), for (final u in s.substeps) StepPage(s, u)];
  }

  /// The first screen of [s] the reader has not finished.
  int firstOpenPage(Step s) {
    final p = pages(s);
    for (var i = 0; i < p.length; i++) {
      final sub = p[i].sub;
      if (sub == null) {
        if (s.substeps.isEmpty && !isStepDone(s)) return i;
      } else if (!isSubDone(s, sub)) {
        return i;
      }
    }
    return 0;
  }
}

/// Facts about a step for its row ("3 substeps · 2 photos · 1 video · code").
class StepFacts {
  StepFacts(Step s) {
    final all = [...s.media, for (final u in s.substeps) ...u.media];
    photos = all.where((m) => !m.isVideo).length;
    videos = all.where((m) => m.isVideo).length;
    substeps = s.substeps.length;
    final texts = [s.comment, for (final u in s.substeps) u.comment];
    hasCode = texts.any((t) => t.contains('```') || t.contains('~~~'));
    handbookLinks = [
      for (final t in texts)
        for (final l in LinkScanner.scan(t))
          if (!l.isExternal && l.pathPart.endsWith('_book.md')) l
    ].length;
  }
  late final int photos, videos, substeps, handbookLinks;
  late final bool hasCode;

  /// The plain parts, without the handbook link count.
  List<String> get parts => [
        if (substeps > 0) '$substeps ${substeps == 1 ? 'substep' : 'substeps'}',
        if (photos > 0) '$photos ${photos == 1 ? 'photo' : 'photos'}',
        if (videos > 0) '$videos ${videos == 1 ? 'video' : 'videos'}',
        if (hasCode) 'code',
      ];
}
