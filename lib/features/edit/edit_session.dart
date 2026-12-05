import '../../app/media_picker.dart';
import '../../data/data.dart';

/// The chapter being edited, kept in memory until the person saves.
///
/// Screens below the one that created the session (step editor, substep
/// editor, step type) change [chapter] and return; only the screen that
/// *owns* the session calls [commit] (writes the file, moves links and
/// progress) or [cancel] (removes media that were added and never used).
class ChapterEditSession {
  ChapterEditSession(this.repo, this.book, this.name, Chapter chapter, {this.handbook = false})
      : before = chapter,
        _chapter = chapter;

  final ShelfRepository repo;
  final String book;

  /// The chapter belongs to a handbook (blue instead of the shelf's colour).
  final bool handbook;

  /// File name of the chapter without `.md` (changes when it is renamed).
  String name;

  /// The chapter as it was when editing began.
  final Chapter before;
  Chapter _chapter;
  bool _changed = false;

  /// Media files copied into the book during this session.
  final Set<String> added = {};

  /// Length of videos added in this session (the file does not tell it).
  final Map<String, Duration> durations = {};

  Chapter get chapter => _chapter;
  bool get changed => _changed;

  void set(Chapter c) {
    _chapter = c;
    _changed = true;
  }

  Step? step(int id) {
    for (final s in _chapter.steps) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Replaces a step that is in the chapter (same id), keeping order.
  void updateStep(Step s) => set(ChapterOps.updateStep(_chapter, s));

  /// Replaces a substep inside its step.
  void updateSubstep(int stepId, Substep u) {
    final s = step(stepId);
    if (s == null) return;
    updateStep(s.copyWith(substeps: [for (final x in s.substeps) x.id == u.id ? u : x]));
  }

  /// Copies a picked photo or video into the book and remembers it.
  Future<MediaRef> addMedia(PickedMedia m) async {
    final path = await repo.addMedia(book, m.bytes, video: m.isVideo, ext: m.ext);
    added.add(path);
    if (m.duration != null) durations[path] = m.duration!;
    return MediaRef(path);
  }

  /// Saves the chapter. Media added and then dropped again are removed.
  Future<void> commit() async {
    await repo.saveChapter(book, name, _chapter, before: before);
    final used = _chapter.mediaPaths.toSet();
    for (final p in added) {
      if (!used.contains(p)) await repo.discardMedia(book, p);
    }
  }

  /// Leaves without saving: media added in this session that the original
  /// chapter did not use are removed.
  Future<void> cancel() async {
    final kept = before.mediaPaths.toSet();
    for (final p in added) {
      if (!kept.contains(p)) await repo.discardMedia(book, p);
    }
  }
}
