/// A file the app cannot read (FORMAT.md section 13). The UI shows it in the
/// "broken file" window (board `FileError`): which file, which line, what is
/// wrong. The file is never modified when this is thrown.
class FormatProblem implements Exception {
  FormatProblem({required this.file, required this.message, this.line});

  /// Shelf-relative path of the file (for example `ESP32/_book.md`).
  final String file;
  final String message;

  /// 1-based line when known.
  final int? line;

  FormatProblem withFile(String f) =>
      FormatProblem(file: f, message: message, line: line);

  @override
  String toString() =>
      'FormatProblem($file${line == null ? '' : ':$line'}: $message)';
}
