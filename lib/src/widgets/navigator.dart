/// Pages, dialogs and popups: the Navigator and its routes.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/foundation/key.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/binding.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';

/// One screen (or dialog, or popup) in a [Navigator]'s stack. Pushing a
/// route gives back a future that completes with the value it is popped
/// with.
abstract class Route<T> {
  final Completer<T?> _popped = Completer<T?>();

  /// The focus scope of this route: Tab stays inside it, and it remembers
  /// what was focused when another route covers it.
  final FocusScopeNode focusScopeNode = FocusScopeNode(debugLabel: 'Route');

  /// The navigator this route is in.
  NavigatorState? navigator;

  /// Whether this route hides the routes under it completely.
  bool get opaque => true;

  /// Builds the route's content.
  Widget buildPage(BuildContext context);

  /// Completes with the result when this route is popped.
  Future<T?> get popped => _popped.future;

  /// Whether this is the top route.
  bool get isCurrent => navigator?._history.lastOrNull == this;

  /// Called after the route has left the screen.
  void dispose() => focusScopeNode.dispose();
}

/// A full-screen page.
///
/// ```dart
/// Navigator.of(context).push(PageRoute(builder: (context) => const Settings()));
/// ```
class PageRoute<T> extends Route<T> {
  /// Builds the page.
  final WidgetBuilder builder;

  /// Creates a page route.
  PageRoute({required this.builder});

  @override
  Widget buildPage(BuildContext context) => builder(context);
}

/// Flutter's name for [PageRoute].
typedef MaterialPageRoute<T> = PageRoute<T>;

/// A dialog in the middle of the screen, over a dimmed copy of what was
/// there. Esc closes it; so does clicking outside when
/// [barrierDismissible].
class DialogRoute<T> extends Route<T> {
  /// Builds the dialog.
  final WidgetBuilder builder;

  /// Whether clicking outside closes it.
  final bool barrierDismissible;

  /// Where the dialog sits on screen.
  final Alignment alignment;

  /// Whether what is underneath is dimmed.
  final bool dim;

  /// Creates a dialog route.
  DialogRoute({
    required this.builder,
    this.barrierDismissible = true,
    this.alignment = Alignment.center,
    this.dim = true,
  });

  @override
  bool get opaque => false;

  @override
  Widget buildPage(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ModalBarrier(
        dim: dim,
        onDismiss: barrierDismissible ? () => navigator?.pop<T>() : null,
      ),
      Align(
        alignment: alignment,
        child: Builder(builder: builder),
      ),
    ],
  );
}

/// A popup (like a menu or a dropdown list) placed next to [anchor], a
/// rectangle on screen. Esc or clicking outside closes it.
class PopupRoute<T> extends Route<T> {
  /// Builds the popup.
  final WidgetBuilder builder;

  /// What the popup opens from; it goes below it, or above when there's
  /// no room.
  final Rect anchor;

  /// Creates a popup route.
  PopupRoute({required this.builder, required this.anchor});

  @override
  bool get opaque => false;

  @override
  Widget buildPage(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ModalBarrier(dim: false, onDismiss: () => navigator?.pop<T>()),
      _PopupLayout(
        anchor: anchor,
        child: Builder(builder: builder),
      ),
    ],
  );
}

/// Covers everything under it: dims it and stops clicks reaching it.
class ModalBarrier extends LeafRenderObjectWidget {
  /// Whether to dim what is underneath.
  final bool dim;

  /// Called when clicked.
  final VoidCallback? onDismiss;

  /// Creates a barrier.
  const ModalBarrier({super.key, this.dim = true, this.onDismiss});

  @override
  _RenderBarrier createRenderObject(BuildContext context) =>
      _RenderBarrier(dim, onDismiss);

  @override
  void updateRenderObject(BuildContext context, _RenderBarrier renderObject) {
    renderObject
      ..dim = dim
      ..onDismiss = onDismiss;
  }
}

class _RenderBarrier extends RenderBox {
  bool dim;
  VoidCallback? onDismiss;

  _RenderBarrier(this.dim, this.onDismiss);

  @override
  void performLayout() => size = constraints.biggest;

  @override
  void paint(Canvas canvas, Offset offset) {
    if (dim) {
      canvas.restyle(
        Rect.fromOffsetSize(offset, size),
        const TextStyle(fontWeight: FontWeight.light),
      );
    }
  }

  @override
  bool handleEvent(PointerEvent event) {
    if (event.kind == PointerKind.down) onDismiss?.call();

    return true;
  }
}

class _PopupLayout extends SingleChildRenderObjectWidget {
  final Rect anchor;

  const _PopupLayout({required this.anchor, super.child});

  @override
  _RenderPopupLayout createRenderObject(BuildContext context) =>
      _RenderPopupLayout(anchor);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopupLayout renderObject,
  ) {
    renderObject.anchor = anchor;
  }
}

class _RenderPopupLayout extends RenderBox with RenderObjectWithChildMixin {
  Rect anchor;

  _RenderPopupLayout(this.anchor);

  @override
  void performLayout() {
    size = constraints.biggest;
    final only = child;
    if (only == null) return;
    final below = size.height - anchor.bottom;
    final above = anchor.top;
    only.layout(
      BoxConstraints(
        maxWidth: size.width,
        maxHeight: math.max(1, math.max(below, above)),
      ),
    );
    final h = only.size.height;
    final y = h <= below || below >= above ? anchor.bottom : anchor.top - h;
    final x = math.max(0, math.min(anchor.left, size.width - only.size.width));
    only.parentData.offset = Offset(x, math.max(0, y));
  }
}

/// A stack of routes (pages, dialogs, popups); the top one gets the keys.
/// `TuiApp` makes one for you.
class Navigator extends StatefulWidget {
  /// The first page.
  final Widget? home;

  /// The first route (instead of [home]).
  final Route<Object?>? initialRoute;

  /// Creates a navigator.
  const Navigator({super.key, this.home, this.initialRoute})
    : assert(
        home != null || initialRoute != null,
        'Give a home or initialRoute.',
      );

  /// The nearest navigator above [context].
  static NavigatorState of(BuildContext context) {
    final state = context.findAncestorStateOfType<NavigatorState>();
    if (state == null) {
      throw StateError('No Navigator above this context. Use TuiApp.');
    }

    return state;
  }

  /// The nearest navigator above [context], if any.
  static NavigatorState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<NavigatorState>();

  /// Shows [route] on top.
  static Future<T?> push<T>(BuildContext context, Route<T> route) =>
      of(context).push(route);

  /// Closes the top route, giving it [result].
  static void pop<T>(BuildContext context, [T? result]) =>
      of(context).pop<T>(result);

  /// Closes the top route unless it is the only one.
  static bool maybePop<T>(BuildContext context, [T? result]) =>
      of(context).maybePop<T>(result);

  /// Whether there is a route to go back to.
  static bool canPop(BuildContext context) =>
      maybeOf(context)?.canPop() ?? false;

  @override
  State<Navigator> createState() => NavigatorState();
}

/// The state of a [Navigator]: push and pop routes with it.
class NavigatorState extends State<Navigator> {
  final List<Route<Object?>> _history = [];

  @override
  void initState() {
    super.initState();
    final first =
        widget.initialRoute ?? PageRoute<Object?>(builder: (_) => widget.home!);
    first.navigator = this;
    _history.add(first);
    first.focusScopeNode.requestFocus();
  }

  /// Whether there is a route to go back to.
  bool canPop() => _history.length > 1;

  /// Shows [route] on top, and completes with its result when popped.
  Future<T?> push<T>(Route<T> route) {
    route.navigator = this;
    setState(() => _history.add(route));
    route.focusScopeNode.requestFocus();

    return route.popped;
  }

  /// Replaces the top route with [route].
  Future<T?> pushReplacement<T>(Route<T> route) {
    final old = _history.removeLast();
    _finish(old, null);

    return push(route);
  }

  /// Closes the top route, giving it [result]. Popping the last route
  /// quits the app.
  void pop<T>([T? result]) {
    if (_history.length <= 1) {
      unawaited(SystemNavigator.pop());

      return;
    }
    final route = _history.removeLast();
    setState(() {});
    _history.last.focusScopeNode.requestFocus();
    _finish(route, result);
  }

  /// Closes the top route unless it is the only one; gives back whether it
  /// did.
  bool maybePop<T>([T? result]) {
    if (!canPop()) return false;
    pop<T>(result);

    return true;
  }

  /// Pops routes until [predicate] is true for the top one.
  void popUntil(bool Function(Route<Object?> route) predicate) {
    while (_history.length > 1 && !predicate(_history.last)) {
      pop<Object?>();
    }
  }

  void _finish(Route<Object?> route, Object? result) {
    if (!route._popped.isCompleted) route._popped.complete(result);
    TuiBinding.maybeInstance?.addPostFrameCallback(route.dispose);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.isKey(LogicalKeyboardKey.escape) && maybePop<Object?>()) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    var lastOpaque = 0;
    for (var i = 0; i < _history.length; i++) {
      if (_history[i].opaque) lastOpaque = i;
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < _history.length; i++)
            Offstage(
              key: ObjectKey(_history[i]),
              offstage: i < lastOpaque,
              child: FocusScope(
                node: _history[i].focusScopeNode,
                child: Builder(builder: _history[i].buildPage),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows a dialog built by [builder] and completes with the value it is
/// popped with (`Navigator.pop(context, value)`), or null when dismissed.
///
/// ```dart
/// final ok = await showDialog<bool>(
///   context: context,
///   builder: (context) => AlertDialog(
///     title: const Text('Delete?'),
///     actions: [
///       TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
///       TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
///     ],
///   ),
/// );
/// ```
Future<T?> showDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Alignment alignment = Alignment.center,
  bool dim = true,
}) => Navigator.of(context).push<T>(
  DialogRoute<T>(
    builder: builder,
    barrierDismissible: barrierDismissible,
    alignment: alignment,
    dim: dim,
  ),
);
