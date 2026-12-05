import 'package:meta/meta.dart';

/// Content of `_book.md` (FORMAT.md section 3). Same for books and handbooks.
@immutable
class BookMeta {
  const BookMeta({
    this.handbook = false,
    this.chapters = const [],
    this.cover,
    this.details = const {},
    this.intro = '',
  });
  final bool handbook;

  /// Chapter order: names without `.md`.
  final List<String> chapters;
  final String? cover;

  /// Field name -> text. Keys that are not fields of the shelf type are shown
  /// read-only under "Other details" and kept in the file.
  final Map<String, String> details;

  /// Text below the front matter (handbook landing text). Read-only: the app
  /// keeps it untouched when it saves the front matter.
  final String intro;

  BookMeta copyWith({bool? handbook, List<String>? chapters, Object? cover = _keep, Map<String, String>? details}) =>
      BookMeta(
        handbook: handbook ?? this.handbook,
        chapters: chapters ?? this.chapters,
        cover: identical(cover, _keep) ? this.cover : cover as String?,
        details: details ?? this.details,
        intro: intro,
      );
}

const Object _keep = Object();

/// A book or handbook folder as listed on a shelf.
@immutable
class BookSummary {
  const BookSummary({required this.name, required this.handbook});
  final String name;
  final bool handbook;
}
