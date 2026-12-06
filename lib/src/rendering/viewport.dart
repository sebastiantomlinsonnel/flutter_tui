/// Scrolling: a controller that holds the scroll position, and a viewport
/// that shows part of a bigger child.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/rendering/object.dart';

/// Rows (or columns) one turn of the mouse wheel scrolls.
const int wheelScrollLines = 3;

/// A read-only view of a scrollable's position, as in Flutter.
class ScrollPosition {
  final ScrollController _controller;

  ScrollPosition._(this._controller);

  /// How far it is scrolled.
  int get pixels => _controller.offset;

  /// The furthest it can scroll.
  int get maxScrollExtent => _controller.maxScrollExtent;

  /// The nearest it can scroll (always 0).
  int get minScrollExtent => 0;

  /// How much can be seen at once.
  int get viewportDimension => _controller.viewportDimension;

  /// Whether there is more than fits.
  bool get hasContent => maxScrollExtent > 0;
}

/// Controls and reports how far a scroll view is scrolled, in cells.
///
/// ```dart
/// final controller = ScrollController();
/// ListView(controller: controller, children: [...]);
/// controller.jumpTo(10);
/// ```
class ScrollController extends ChangeNotifier {
  int _offset;
  int _max = 0;
  int _viewport = 0;
  bool _laidOut = false;

  /// Creates a controller starting [initialScrollOffset] cells in.
  ScrollController({int initialScrollOffset = 0})
    : _offset = initialScrollOffset;

  /// How far it is scrolled.
  int get offset => _offset;

  /// The furthest it can scroll.
  int get maxScrollExtent => _max;

  /// How much can be seen at once.
  int get viewportDimension => _viewport;

  /// Whether a scroll view has used this controller yet.
  bool get hasClients => _laidOut;

  /// The position, Flutter style.
  ScrollPosition get position => ScrollPosition._(this);

  /// Scrolls to [value] (kept within range).
  void jumpTo(int value) {
    final clamped = math.max(0, _laidOut ? math.min(value, _max) : value);
    if (clamped == _offset) return;
    _offset = clamped;
    notifyListeners();
  }

  /// Scrolls to [value]. Terminals don't animate, so this jumps.
  Future<void> animateTo(int value, {Duration? duration, Object? curve}) {
    jumpTo(value);

    return Future<void>.value();
  }

  /// Scrolls by [delta] cells.
  void scrollBy(int delta) => jumpTo(_offset + delta);

  /// Scrolls the least needed so cells [start] to `start + extent` of the
  /// content can be seen.
  void ensureVisible(int start, int extent) {
    if (!_laidOut || _viewport <= 0) return;
    if (start < _offset) {
      jumpTo(start);
    } else if (start + extent > _offset + _viewport) {
      jumpTo(math.min(start, start + extent - _viewport));
    }
  }

  /// Called by viewports after layout with the scrollable range.
  void updateMetrics({required int maxScrollExtent, required int viewport}) {
    _laidOut = true;
    _max = math.max(0, maxScrollExtent);
    _viewport = viewport;
    if (_offset > _max) _offset = _max;
  }
}

/// Shows part of a child that may be bigger than itself, scrolled by a
/// [ScrollController]. Mouse wheel scrolls it.
class RenderViewport extends RenderBox with RenderObjectWithChildMixin {
  /// The scrolling direction.
  Axis axis;

  ScrollController _controller;

  /// Creates a viewport.
  RenderViewport({required this._controller, this.axis = Axis.vertical}) {
    _controller.addListener(markNeedsPaint);
  }

  /// The scroll position.
  ScrollController get controller => _controller;

  set controller(ScrollController value) {
    if (identical(value, _controller)) return;
    _controller.removeListener(markNeedsPaint);
    _controller = value;
    _controller.addListener(markNeedsPaint);
  }

  /// Stops listening to the controller.
  void dispose() => _controller.removeListener(markNeedsPaint);

  bool get _vertical => axis == Axis.vertical;

  @override
  void performLayout() {
    final only = child;
    if (only == null) {
      size = constraints.smallest;
      _controller.updateMetrics(maxScrollExtent: 0, viewport: 0);

      return;
    }
    only.layout(
      _vertical
          ? BoxConstraints(
              minWidth: constraints.minWidth,
              maxWidth: constraints.maxWidth,
            )
          : BoxConstraints(
              minHeight: constraints.minHeight,
              maxHeight: constraints.maxHeight,
            ),
    );
    size = constraints.constrain(only.size);
    final content = _vertical ? only.size.height : only.size.width;
    final view = _vertical ? size.height : size.width;
    _controller.updateMetrics(maxScrollExtent: content - view, viewport: view);
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final only = child;
    if (only == null) return;
    final scroll = _vertical
        ? Offset(0, -_controller.offset)
        : Offset(-_controller.offset, 0);
    canvas.clipRect(Rect.fromOffsetSize(offset, size), () {
      only.paintAt(canvas, offset + scroll);
    });
  }

  @override
  bool hitTest(List<RenderObject> result, Offset position) =>
      paintBounds.contains(position) && super.hitTest(result, position);

  @override
  bool handleEvent(PointerEvent event) {
    if (event.kind != PointerKind.scroll) return false;
    final before = _controller.offset;
    _controller.scrollBy(event.scrollDelta * wheelScrollLines);

    return _controller.offset != before;
  }

  @override
  void showOnScreen([Rect? rect]) {
    final target = rect ?? paintBounds;
    final view = paintBounds;
    var delta = 0;
    if (_vertical) {
      if (target.top < view.top) {
        delta = target.top - view.top;
      } else if (target.bottom > view.bottom) {
        delta = math.min(target.top - view.top, target.bottom - view.bottom);
      }
    } else {
      if (target.left < view.left) {
        delta = target.left - view.left;
      } else if (target.right > view.right) {
        delta = math.min(target.left - view.left, target.right - view.right);
      }
    }
    final before = _controller.offset;
    _controller.jumpTo(before + delta);
    final moved = _controller.offset - before;
    final shifted = target.shift(
      _vertical ? Offset(0, -moved) : Offset(-moved, 0),
    );
    parent?.showOnScreen(
      shifted.intersect(view).isEmpty ? view : shifted.intersect(view),
    );
  }
}

/// Lays out children of a fixed height one under another, for lazy lists:
/// it is as tall as [itemCount] items, but only has children for the
/// items from [firstIndex] on.
class RenderFixedExtentList extends RenderBox with ContainerRenderObjectMixin {
  /// How many items the whole list has.
  int itemCount;

  /// The height of each item.
  int itemExtent;

  /// The index of the first child.
  int firstIndex;

  /// Creates the list.
  RenderFixedExtentList({
    required this.itemCount,
    required this.itemExtent,
    this.firstIndex = 0,
  });

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      child.layout(
        BoxConstraints(
          minWidth: width < infinity ? width : 0,
          maxWidth: width,
          minHeight: itemExtent,
          maxHeight: itemExtent,
        ),
      );
      child.parentData.offset = Offset(0, (firstIndex + i) * itemExtent);
    }
    size = constraints.constrain(
      Size(width < infinity ? width : 0, itemCount * itemExtent),
    );
  }
}
