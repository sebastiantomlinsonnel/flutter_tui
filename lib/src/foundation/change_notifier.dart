/// Objects that tell listeners when they change, as in Flutter.
library;

/// A function with no arguments and no result.
typedef VoidCallback = void Function();

/// A function that is given a value.
typedef ValueChanged<T> = void Function(T value);

/// Something you can listen to for changes.
abstract class Listenable {
  /// Lets subclasses be `const`.
  const Listenable();

  /// Merges several listenables into one that fires when any of them does.
  factory Listenable.merge(Iterable<Listenable?> listenables) =
      _MergingListenable;

  /// Calls [listener] after every change.
  void addListener(VoidCallback listener);

  /// Stops calling [listener].
  void removeListener(VoidCallback listener);
}

/// A [Listenable] that also has a current [value].
abstract class ValueListenable<T> extends Listenable {
  /// Lets subclasses be `const`.
  const ValueListenable();

  /// The current value.
  T get value;
}

/// A [Listenable] you can extend or mix in, and call [notifyListeners] on.
mixin class ChangeNotifier implements Listenable {
  List<VoidCallback> _listeners = [];
  bool _disposed = false;

  /// Whether anything is listening.
  bool get hasListeners => _listeners.isNotEmpty;

  @override
  void addListener(VoidCallback listener) {
    assert(!_disposed, 'A $runtimeType was used after being disposed.');
    _listeners = [..._listeners, listener];
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners = [..._listeners]..remove(listener);
  }

  /// Calls every listener.
  void notifyListeners() {
    for (final listener in _listeners) {
      listener();
    }
  }

  /// Drops every listener. The object must not be used afterwards.
  void dispose() {
    _listeners = [];
    _disposed = true;
  }
}

/// Holds one [value] and tells listeners when it changes.
class ValueNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  T _value;

  /// Creates a notifier starting at [value].
  ValueNotifier(this._value);

  @override
  T get value => _value;

  set value(T newValue) {
    if (newValue == _value) return;
    _value = newValue;
    notifyListeners();
  }

  @override
  String toString() => 'ValueNotifier($value)';
}

class _MergingListenable extends Listenable {
  final Iterable<Listenable?> _children;

  _MergingListenable(this._children);

  @override
  void addListener(VoidCallback listener) {
    for (final child in _children) {
      child?.addListener(listener);
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    for (final child in _children) {
      child?.removeListener(listener);
    }
  }
}
