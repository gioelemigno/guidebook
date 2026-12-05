/// What a field or standard-chapter editor tells the screen that opened it:
/// the saved item, or that it was deleted.
class ItemResult<T> {
  const ItemResult.saved(T this.value) : deleted = false;
  const ItemResult.deleted()
      : value = null,
        deleted = true;
  final T? value;
  final bool deleted;
}
