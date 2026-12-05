/// What an editing screen tells the screen that opened it.
class EditOutcome {
  const EditOutcome({this.saved = false, this.deleted = false, this.renamedTo});

  /// The chapter file was written.
  final bool saved;

  /// The step, substep or chapter was deleted.
  final bool deleted;

  /// The chapter has a new file name.
  final String? renamedTo;

  static const none = EditOutcome();
}
