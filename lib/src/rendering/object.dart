/// The render tree: objects that size themselves and paint cells.
library;

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';

/// What a parent stores on each child: where it put it, plus layout hints.
class ParentData {
  /// Where the child sits, relative to the parent's top-left.
  Offset offset = Offset.zero;
}

/// The kinds of mouse event.
enum PointerKind {
  /// A button went down.
  down,

  /// A button came up.
  up,

  /// The mouse moved with a button held.
  move,

  /// The wheel turned.
  scroll,
}

/// A mouse event, in screen cells.
class PointerEvent {
  /// What happened.
  final PointerKind kind;

  /// Where, on screen.
  final Offset position;

  /// Which button: 0 left, 1 middle, 2 right.
  final int button;

  /// For [PointerKind.scroll]: rows to scroll, positive is down.
  final int scrollDelta;

  /// 1 for a single click, 2 for a double click, and so on.
  final int clicks;

  /// Whether Shift was held.
  final bool shift;

  /// Whether Ctrl was held.
  final bool control;

  /// Whether Alt was held.
  final bool alt;

  /// Creates a pointer event.
  const PointerEvent(
    this.kind,
    this.position, {
    this.button = 0,
    this.scrollDelta = 0,
    this.clicks = 1,
    this.shift = false,
    this.control = false,
    this.alt = false,
  });
}

/// Something that can size itself within constraints and paint itself.
///
/// The framework lays out and paints the whole tree every frame (terminals
/// are small), so render objects don't track what needs redoing; they ask
/// for a new frame with [markNeedsPaint] when something changes.
abstract class RenderObject {
  /// Called when any render object wants a new frame. Set by the binding.
  static void Function()? onNeedsFrame;

  /// Counts frames, so hit testing only finds objects painted this frame.
  static int frame = 0;

  /// The render object this one is inside.
  RenderObject? parent;

  /// Data the parent keeps about this child (see [setupParentData]).
  ParentData parentData = ParentData();

  BoxConstraints _constraints = const BoxConstraints();

  /// The size worked out by the last layout.
  Size size = Size.zero;

  Offset _paintOffset = Offset.zero;
  int _paintedFrame = -1;

  /// The constraints from the last layout.
  BoxConstraints get constraints => _constraints;

  /// Where this was painted on screen, last frame.
  Rect get paintBounds => Rect.fromOffsetSize(_paintOffset, size);

  /// Whether this was painted in the latest frame.
  bool get wasPainted => _paintedFrame == frame;

  /// Works out [size] within [constraints], laying out any children.
  void layout(BoxConstraints constraints) {
    _constraints = constraints;
    performLayout();
    size = constraints.constrain(size);
  }

  /// Sets [size] (and lays out and places children). Read [constraints].
  void performLayout();

  /// Paints this with its top-left at [offset] on screen. Call this to
  /// paint a child; override [paint] to draw.
  void paintAt(Canvas canvas, Offset offset) {
    _paintOffset = offset;
    _paintedFrame = frame;
    paint(canvas, offset);
  }

  /// Draws this object and its children. [offset] is this object's top-left
  /// on screen; paint a child with
  /// `child.paintAt(canvas, offset + child.parentData.offset)`.
  void paint(Canvas canvas, Offset offset) {
    visitChildren(
      (child) => child.paintAt(canvas, offset + child.parentData.offset),
    );
  }

  /// Calls [visitor] for each child, in paint order.
  void visitChildren(void Function(RenderObject child) visitor) {}

  /// Gives [child] the right kind of [ParentData].
  void setupParentData(RenderObject child) {
    child.parentData = ParentData();
  }

  /// Makes [child] a child of this.
  void adoptChild(RenderObject child) {
    child.parent = this;
    setupParentData(child);
  }

  /// Asks for a new layout.
  void markNeedsLayout() => onNeedsFrame?.call();

  /// Asks for a repaint.
  void markNeedsPaint() => onNeedsFrame?.call();

  /// Adds this and any children under [position] to [result], deepest
  /// first, and gives back whether anything was hit.
  bool hitTest(List<RenderObject> result, Offset position) {
    if (!wasPainted || !paintBounds.contains(position)) return false;
    final children = <RenderObject>[];
    visitChildren(children.add);
    for (final child in children.reversed) {
      if (child.hitTest(result, position)) break;
    }
    result.add(this);

    return true;
  }

  /// Reacts to a mouse event that hit this object, and gives back whether
  /// it used it. Events go to the deepest object first, then outwards until
  /// one uses it.
  bool handleEvent(PointerEvent event) => false;

  /// Scrolls any viewports around this so that [rect] (on screen; this
  /// object's area by default) can be seen.
  void showOnScreen([Rect? rect]) => parent?.showOnScreen(rect ?? paintBounds);

  /// Turns a position inside this object into a screen position.
  Offset localToGlobal(Offset local) => _paintOffset + local;

  /// Turns a screen position into one inside this object.
  Offset globalToLocal(Offset global) => global - _paintOffset;
}

/// The usual kind of render object: a rectangle. (In this toolkit every
/// render object is a box; the name matches Flutter.)
abstract class RenderBox extends RenderObject {}

/// A render object with at most one child.
mixin RenderObjectWithChildMixin on RenderObject {
  RenderObject? _child;

  /// The child.
  RenderObject? get child => _child;

  set child(RenderObject? value) {
    if (identical(value, _child)) {
      if (value != null) setupParentData(value);

      return;
    }
    _child = value;
    if (value != null) adoptChild(value);
  }

  @override
  void visitChildren(void Function(RenderObject child) visitor) {
    final only = _child;
    if (only != null) visitor(only);
  }
}

/// A render object with a list of children.
mixin ContainerRenderObjectMixin on RenderObject {
  List<RenderObject> _children = const [];

  /// The children, in paint order.
  List<RenderObject> get children => _children;

  set children(List<RenderObject> value) {
    _children = value;
    value.forEach(adoptChild);
  }

  @override
  void visitChildren(void Function(RenderObject child) visitor) {
    _children.forEach(visitor);
  }
}
