/// Keyboard focus: which widget gets the keys, and moving between widgets
/// with Tab, as in Flutter.
library;

import 'dart:async';

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';

/// Reacts to a key that reached [node].
typedef FocusOnKeyEventCallback = KeyEventResult Function(
  FocusNode node,
  KeyEvent event,
);

/// Something that can have keyboard focus. Make one in a `State`, pass it
/// to a widget's `focusNode`, and dispose it in `dispose`.
class FocusNode extends ChangeNotifier {
  /// A name for debugging.
  String? debugLabel;

  /// Called with keys that reach this node (it, or something inside it, is
  /// focused). Give back [KeyEventResult.handled] to stop them going
  /// further up.
  FocusOnKeyEventCallback? onKeyEvent;

  /// Called with text pasted while this node is focused (a tui addition:
  /// terminals deliver pastes separately from keys).
  void Function(String text)? onPaste;

  /// Whether Tab skips this node.
  bool skipTraversal;

  /// Whether this node can be focused at all.
  bool canRequestFocus;

  Element? _element;
  FocusNode? _parent;
  bool _disposed = false;

  /// Creates a focus node.
  FocusNode({
    this.debugLabel,
    this.onKeyEvent,
    this.onPaste,
    this.skipTraversal = false,
    this.canRequestFocus = true,
  });

  static FocusManager get _manager => FocusManager.instance;

  /// The widget this node belongs to, while it is in the tree.
  BuildContext? get context => _element;

  /// The node above this one.
  FocusNode? get parent => _parent;

  /// Whether a `Focus` widget in the tree is using this node.
  bool get attached => _element?.mounted ?? false;

  /// Whether this node itself has the focus.
  bool get hasPrimaryFocus => identical(_manager.primaryFocus, this);

  /// Whether this node or something inside it has the focus.
  bool get hasFocus {
    for (var node = _manager.primaryFocus; node != null; node = node._parent) {
      if (identical(node, this)) return true;
    }

    return false;
  }

  /// The nearest scope above this node.
  FocusScopeNode? get enclosingScope {
    for (var node = _parent; node != null; node = node._parent) {
      if (node is FocusScopeNode) return node;
    }

    return null;
  }

  /// Gives this node the focus (or [node], when given).
  void requestFocus([FocusNode? node]) {
    if (node != null) {
      node.requestFocus();

      return;
    }
    if (!canRequestFocus || _disposed) return;
    _manager._focus(this);
  }

  /// Takes the focus away from this node, giving it to its scope.
  void unfocus() {
    if (!hasFocus) return;
    final scope = enclosingScope ?? _manager.rootScope;
    if (identical(scope.focusedChild, this)) scope.focusedChild = null;
    _manager._focus(scope, remember: false);
  }

  /// Moves the focus to the next widget, as Tab does.
  bool nextFocus() => _manager.traverse(forward: true);

  /// Moves the focus to the previous widget, as Shift+Tab does.
  bool previousFocus() => _manager.traverse(forward: false);

  void _attach(Element element, FocusNode? parent) {
    _element = element;
    _parent = parent;
    if (identical(_manager._pending, this)) {
      _manager._pending = null;
      _manager._focus(this);
    }
  }

  void _detach() {
    final scope = enclosingScope;
    if (scope != null && identical(scope.focusedChild, this)) {
      scope.focusedChild = null;
    }
    // When this (or something inside it) had the focus, it falls back to
    // the scope.
    if (hasFocus) {
      _manager._primary = scope != null && scope.attached
          ? scope
          : _manager.rootScope;
    }
    _element = null;
  }

  @override
  void dispose() {
    _disposed = true;
    if (identical(_manager._pending, this)) _manager._pending = null;
    super.dispose();
  }

  @override
  String toString() =>
      'FocusNode(${debugLabel ?? ''}${hasPrimaryFocus ? ' PRIMARY' : ''})';
}

/// A node that groups others, like a page or a dialog. Tab moves between
/// the nodes inside one scope, and the scope remembers which of them was
/// focused last.
class FocusScopeNode extends FocusNode {
  /// The node inside this scope that was focused last.
  FocusNode? focusedChild;

  /// Creates a scope.
  FocusScopeNode({
    super.debugLabel,
    super.onKeyEvent,
    super.skipTraversal = true,
  });

  /// Focuses the node that was focused last in this scope, or the scope
  /// itself when there is none.
  @override
  void requestFocus([FocusNode? node]) {
    if (node != null) {
      node.requestFocus();

      return;
    }
    final last = focusedChild;
    if (last != null && last.attached && last.canRequestFocus) {
      last.requestFocus();

      return;
    }
    FocusNode._manager._focus(this, remember: false);
  }
}

/// Tracks which node has the focus, and sends keys to it.
class FocusManager {
  /// The manager for the running app.
  static FocusManager instance = FocusManager();

  /// The scope at the top of the app.
  final FocusScopeNode rootScope = FocusScopeNode(debugLabel: 'Root');

  FocusNode? _primary;
  FocusNode? _pending;

  /// Called after the focus moves, with the newly focused node (the binding
  /// uses this to scroll it into view).
  void Function(FocusNode node)? onFocusChanged;

  /// The node that has the focus.
  FocusNode? get primaryFocus => _primary;

  void _focus(FocusNode node, {bool remember = true}) {
    if (!node.attached && !identical(node, rootScope)) {
      _pending = node;

      return;
    }
    final old = _primary;
    if (identical(old, node)) return;
    final changed = <FocusNode>{};
    for (var n = old; n != null; n = n._parent) {
      changed.add(n);
    }
    _primary = node;
    for (FocusNode? n = node; n != null; n = n._parent) {
      changed.add(n);
    }
    if (remember) {
      FocusNode child = node;
      for (
        var scope = node.enclosingScope;
        scope != null;
        scope = scope.enclosingScope
      ) {
        scope.focusedChild = child;
        child = scope;
      }
    }
    for (final n in changed) {
      if (!n._disposed) n.notifyListeners();
    }
    onFocusChanged?.call(node);
  }

  /// Sends [event] to [HardwareKeyboard] handlers, then to the focused node
  /// and each node above it, until one uses it. Tab and Shift+Tab move the
  /// focus when nobody uses them. Gives back whether anything used it.
  bool handleKeyEvent(KeyEvent event) {
    if (HardwareKeyboard.instance.dispatch(event)) return true;
    for (
      FocusNode? node = _primary ?? rootScope;
      node != null;
      node = node._parent
    ) {
      final result =
          node.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
      if (result == KeyEventResult.handled) return true;
      if (result == KeyEventResult.skipRemainingHandlers) break;
    }
    if (event.logicalKey == LogicalKeyboardKey.tab &&
        !event.isControlPressed &&
        !event.isAltPressed) {
      return traverse(forward: !event.isShiftPressed);
    }

    return false;
  }

  /// Gives pasted [text] to the nearest focused node that takes pastes.
  bool handlePaste(String text) {
    for (var node = _primary; node != null; node = node._parent) {
      final paste = node.onPaste;
      if (paste != null) {
        paste(text);

        return true;
      }
    }

    return false;
  }

  /// Moves the focus to the next (or previous) node in the current scope,
  /// in the order they appear in the tree, wrapping round.
  bool traverse({required bool forward}) {
    final current = _primary;
    final scope = current is FocusScopeNode
        ? current
        : current?.enclosingScope ?? rootScope;
    final nodes = traversalOrder(scope);
    if (nodes.isEmpty) return false;
    final index = current == null ? -1 : nodes.indexOf(current);
    final FocusNode next;
    if (index < 0) {
      next = forward ? nodes.first : nodes.last;
    } else {
      final count = nodes.length;
      next = nodes[(index + (forward ? 1 : count - 1)) % count];
    }
    next.requestFocus();

    return true;
  }

  /// The nodes Tab visits inside [scope], in tree order.
  List<FocusNode> traversalOrder(FocusScopeNode scope) {
    final found = <FocusNode>[];
    final start = scope._element;
    if (start == null) return found;

    void visit(Element element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is _FocusState) {
          final node = state._node;
          if (node is FocusScopeNode && !identical(node, scope)) return;
          if (node.canRequestFocus &&
              !node.skipTraversal &&
              node is! FocusScopeNode) {
            found.add(node);
          }
        }
      }
      element.visitChildren(visit);
    }

    visit(start);

    return found;
  }
}

/// Gives [child] a [FocusNode], so it (or something inside it) can take
/// keyboard focus and react to keys.
///
/// ```dart
/// Focus(
///   autofocus: true,
///   onKeyEvent: (node, event) {
///     if (event.isKey(LogicalKeyboardKey.enter)) { open(); return KeyEventResult.handled; }
///     return KeyEventResult.ignored;
///   },
///   child: const Text('Press Enter'),
/// )
/// ```
class Focus extends StatefulWidget {
  /// The widget below.
  final Widget child;

  /// The node to use; one is made (and disposed) for you when null.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown, if nothing else in this
  /// scope has it.
  final bool autofocus;

  /// Called with keys that reach this node.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// Called when this node gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  /// Whether this can be focused (when making the node for you).
  final bool canRequestFocus;

  /// Whether Tab skips this (when making the node for you).
  final bool skipTraversal;

  /// A name for debugging.
  final String? debugLabel;

  final bool _scope;

  /// Creates a focus widget.
  const Focus({
    super.key,
    required this.child,
    this.focusNode,
    this.autofocus = false,
    this.onKeyEvent,
    this.onFocusChange,
    this.canRequestFocus = true,
    this.skipTraversal = false,
    this.debugLabel,
  }) : _scope = false;

  const Focus._scope({
    super.key,
    required this.child,
    this.focusNode,
    this.autofocus = false,
    this.onKeyEvent,
    this.debugLabel,
  }) : _scope = true,
       onFocusChange = null,
       canRequestFocus = true,
       skipTraversal = true;

  /// The nearest focus node above [context]. The widget rebuilds when that
  /// node gains or loses focus.
  static FocusNode of(BuildContext context) => maybeOf(context)!;

  /// The nearest focus node above [context], if any.
  static FocusNode? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FocusMarker>()?.node;

  @override
  State<Focus> createState() => _FocusState();
}

/// Groups the focusable widgets below it, as a page or dialog does.
class FocusScope extends Focus {
  /// Creates a scope.
  const FocusScope({
    super.key,
    required super.child,
    FocusScopeNode? node,
    super.autofocus,
    super.onKeyEvent,
    super.debugLabel,
  }) : super._scope(focusNode: node);

  /// The nearest scope above [context].
  static FocusScopeNode of(BuildContext context) {
    var node = Focus.maybeOf(context);
    while (node != null && node is! FocusScopeNode) {
      node = node._parent;
    }

    return node as FocusScopeNode? ?? FocusManager.instance.rootScope;
  }
}

class _FocusState extends State<Focus> {
  FocusNode? _own;
  late FocusNode _node;
  bool _hadFocus = false;

  @override
  void initState() {
    super.initState();
    _node = widget.focusNode ?? (_own = _makeNode());
    _configure();
    final root = FocusManager.instance.rootScope;
    final above = context.getInheritedWidgetOfExactType<_FocusMarker>()?.node;
    _node._attach(
      context as Element,
      above ?? (identical(_node, root) ? null : root),
    );
    _hadFocus = _node.hasFocus;
    _node.addListener(_changed);
    if (widget.autofocus) scheduleMicrotask(_autofocus);
  }

  FocusNode _makeNode() => widget._scope
      ? FocusScopeNode(debugLabel: widget.debugLabel)
      : FocusNode(
          debugLabel: widget.debugLabel,
          canRequestFocus: widget.canRequestFocus,
          skipTraversal: widget.skipTraversal,
        );

  void _configure() {
    final onKey = widget.onKeyEvent;
    if (onKey != null) _node.onKeyEvent = onKey;
    if (_own != null && !widget._scope) {
      _node
        ..canRequestFocus = widget.canRequestFocus
        ..skipTraversal = widget.skipTraversal;
    }
  }

  void _autofocus() {
    if (!mounted) return;
    final scope = _node.enclosingScope ?? FocusManager.instance.rootScope;
    final current = scope.focusedChild;
    final primary = FocusManager.instance.primaryFocus;
    final scopeBusy =
        current != null && current.attached && !identical(current, _node);
    final elsewhere =
        primary != null &&
        !identical(primary, scope) &&
        !_isInside(primary, scope);
    if (!scopeBusy && !elsewhere) _node.requestFocus();
  }

  static bool _isInside(FocusNode node, FocusScopeNode scope) {
    for (var n = node._parent; n != null; n = n._parent) {
      if (identical(n, scope)) return true;
    }

    return false;
  }

  void _changed() {
    final has = _node.hasFocus;
    if (has == _hadFocus) return;
    _hadFocus = has;
    widget.onFocusChange?.call(has);
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(Focus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      final parent = _node._parent;
      _node
        ..removeListener(_changed)
        .._detach();
      _own?.dispose();
      _own = null;
      _node = widget.focusNode ?? (_own = _makeNode());
      _node._attach(context as Element, parent);
      _node.addListener(_changed);
      _hadFocus = _node.hasFocus;
    }
    _configure();
  }

  @override
  void dispose() {
    _node
      ..removeListener(_changed)
      .._detach();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _FocusMarker(node: _node, hasFocus: _node.hasFocus, child: widget.child);
}

class _FocusMarker extends InheritedWidget {
  final FocusNode node;
  final bool hasFocus;

  const _FocusMarker({
    required this.node,
    required this.hasFocus,
    required super.child,
  });

  @override
  bool updateShouldNotify(_FocusMarker oldWidget) =>
      !identical(node, oldWidget.node) || hasFocus != oldWidget.hasFocus;
}
