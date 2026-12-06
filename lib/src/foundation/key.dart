/// Keys that tell the framework which widget is which across rebuilds.
library;

/// Identifies a widget, so its state follows it when a list is reordered.
///
/// See also [GlobalKey] in the widgets library.
abstract class Key {
  /// Creates a [ValueKey] holding [value].
  const factory Key(String value) = ValueKey<String>;

  /// Lets subclasses be `const`.
  const Key.empty();
}

/// A key that only needs to be unique among its siblings.
abstract class LocalKey extends Key {
  /// Lets subclasses be `const`.
  const LocalKey() : super.empty();
}

/// A key that is equal to another with an equal [value].
class ValueKey<T> extends LocalKey {
  /// The value that identifies the widget.
  final T value;

  /// Creates a key from [value].
  const ValueKey(this.value);

  @override
  bool operator ==(Object other) =>
      other is ValueKey<T> && other.value == value;

  @override
  int get hashCode => Object.hash(T, value);

  @override
  String toString() => "[<'$value'>]";
}

/// A key that is equal to another holding the identical object.
class ObjectKey extends LocalKey {
  /// The object that identifies the widget.
  final Object? value;

  /// Creates a key from [value].
  const ObjectKey(this.value);

  @override
  bool operator ==(Object other) =>
      other is ObjectKey && identical(other.value, value);

  @override
  int get hashCode => identityHashCode(value);
}

/// A key that is only ever equal to itself.
class UniqueKey extends LocalKey {
  /// Creates a new, unique key.
  // ignore: prefer_const_constructors_in_immutables
  UniqueKey();

  @override
  String toString() => '[#${hashCode.toRadixString(16)}]';
}
