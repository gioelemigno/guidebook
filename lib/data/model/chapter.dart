import 'package:meta/meta.dart';

/// One media item of a step or substep: `![alt](media/img-0001.jpg)`.
@immutable
class MediaRef {
  const MediaRef(this.path, {this.alt = ''});
  final String path;
  final String alt;

  bool get isVideo => path.toLowerCase().endsWith('.mp4');

  @override
  bool operator ==(Object other) => other is MediaRef && other.path == path && other.alt == alt;
  @override
  int get hashCode => Object.hash(path, alt);
}

int _nextId = 0;

/// Stable in-memory identity so edits (retitle, renumber, move) can be traced
/// back to the step they started from. Never written to files.
int newNodeId() => ++_nextId;

/// A substep: `### 2a.1 Title`, the last level.
@immutable
class Substep {
  Substep({
    int? id,
    required this.number,
    this.title = '',
    this.media = const [],
    this.fields = const {},
    this.comment = '',
  }) : id = id ?? newNodeId();

  final int id;

  /// Position inside the step (the `1` of `2a.1`).
  final int number;
  final String title;
  final List<MediaRef> media;

  /// Filled step fields (name -> value), in file order. See [StepFieldDef].
  final Map<String, String> fields;

  /// Markdown comment, kept as written.
  final String comment;

  Substep copyWith({int? number, String? title, List<MediaRef>? media, Map<String, String>? fields, String? comment}) =>
      Substep(
          id: id,
          number: number ?? this.number,
          title: title ?? this.title,
          media: media ?? this.media,
          fields: fields ?? this.fields,
          comment: comment ?? this.comment);
}

/// A step: `## 2a Title`. [letter] is set for ways ("2a", "2b").
@immutable
class Step {
  Step({
    int? id,
    required this.number,
    this.letter,
    this.title = '',
    this.media = const [],
    this.fields = const {},
    this.comment = '',
    this.substeps = const [],
  }) : id = id ?? newNodeId();

  final int id;
  final int number;
  final String? letter;
  final String title;
  final List<MediaRef> media;

  /// Filled step fields (name -> value), in file order. See [StepFieldDef].
  final Map<String, String> fields;
  final String comment;
  final List<Substep> substeps;

  /// "2" or "2a".
  String get label => '$number${letter ?? ''}';

  /// Substep label, "2a.1".
  String substepLabel(Substep s) => '$label.${s.number}';

  /// Exact heading text, used as the link anchor ("2a Use the Boards Manager").
  String get heading => title.isEmpty ? label : '$label $title';

  String substepHeading(Substep s) {
    final l = substepLabel(s);
    return s.title.isEmpty ? l : '$l ${s.title}';
  }

  Step copyWith({
    int? number,
    Object? letter = _keep,
    String? title,
    List<MediaRef>? media,
    Map<String, String>? fields,
    String? comment,
    List<Substep>? substeps,
  }) =>
      Step(
          id: id,
          number: number ?? this.number,
          letter: identical(letter, _keep) ? this.letter : letter as String?,
          title: title ?? this.title,
          media: media ?? this.media,
          fields: fields ?? this.fields,
          comment: comment ?? this.comment,
          substeps: substeps ?? this.substeps);
}

const Object _keep = Object();

/// A chapter file: optional introduction, then steps.
@immutable
class Chapter {
  const Chapter({this.intro = '', this.steps = const []});
  final String intro;
  final List<Step> steps;

  Chapter copyWith({String? intro, List<Step>? steps}) =>
      Chapter(intro: intro ?? this.intro, steps: steps ?? this.steps);

  /// Steps grouped by number: ways of one step sit in one group.
  List<List<Step>> get groups {
    final out = <List<Step>>[];
    for (final s in steps) {
      if (out.isNotEmpty && out.last.first.number == s.number) {
        out.last.add(s);
      } else {
        out.add([s]);
      }
    }
    return out;
  }

  /// Every media path used by the chapter.
  Iterable<String> get mediaPaths sync* {
    for (final s in steps) {
      for (final m in s.media) {
        yield m.path;
      }
      for (final u in s.substeps) {
        for (final m in u.media) {
          yield m.path;
        }
      }
    }
  }
}
