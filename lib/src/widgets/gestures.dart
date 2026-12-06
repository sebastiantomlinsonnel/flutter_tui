/// Mouse input: taps, double taps, drags and the wheel.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/widgets/framework.dart';

export 'package:flutter_tui/src/rendering/object.dart'
    show PointerEvent, PointerKind;

/// Where a tap or drag happened.
class TapDownDetails {
  /// The position on screen.
  final Offset globalPosition;

  /// The position inside the widget.
  final Offset localPosition;

  /// Creates the details.
  const TapDownDetails({
    required this.globalPosition,
    required this.localPosition,
  });
}

/// Where a drag moved to.
class DragUpdateDetails {
  /// The position on screen.
  final Offset globalPosition;

  /// The position inside the widget.
  final Offset localPosition;

  /// How far it moved since the last update.
  final Offset delta;

  /// Creates the details.
  const DragUpdateDetails({
    required this.globalPosition,
    required this.localPosition,
    required this.delta,
  });
}

/// Reports raw mouse events on its child.
class Listener extends SingleChildRenderObjectWidget {
  /// A button went down.
  final ValueChanged<PointerEvent>? onPointerDown;

  /// A button came up.
  final ValueChanged<PointerEvent>? onPointerUp;

  /// The mouse moved with a button down.
  final ValueChanged<PointerEvent>? onPointerMove;

  /// The wheel turned.
  final ValueChanged<PointerEvent>? onPointerSignal;

  /// Creates a listener.
  const Listener({
    super.key,
    this.onPointerDown,
    this.onPointerUp,
    this.onPointerMove,
    this.onPointerSignal,
    super.child,
  });

  bool _handle(PointerEvent event) {
    final callback = switch (event.kind) {
      PointerKind.down => onPointerDown,
      PointerKind.up => onPointerUp,
      PointerKind.move => onPointerMove,
      PointerKind.scroll => onPointerSignal,
    };
    if (callback == null) return false;
    callback(event);

    return true;
  }

  @override
  RenderPointerListener createRenderObject(BuildContext context) =>
      RenderPointerListener(onPointer: _handle);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPointerListener renderObject,
  ) {
    renderObject.onPointer = _handle;
  }
}

/// Reacts to clicks and drags on its child.
///
/// ```dart
/// GestureDetector(onTap: () => setState(() => count++), child: Text('Click me'))
/// ```
class GestureDetector extends StatefulWidget {
  /// The child.
  final Widget? child;

  /// A left click (button down and up inside the widget).
  final VoidCallback? onTap;

  /// The left button went down.
  final ValueChanged<TapDownDetails>? onTapDown;

  /// A left double click.
  final VoidCallback? onDoubleTap;

  /// A right click.
  final VoidCallback? onSecondaryTap;

  /// A drag started.
  final ValueChanged<TapDownDetails>? onPanStart;

  /// A drag moved.
  final ValueChanged<DragUpdateDetails>? onPanUpdate;

  /// A drag ended.
  final VoidCallback? onPanEnd;

  /// Creates a gesture detector.
  const GestureDetector({
    super.key,
    this.child,
    this.onTap,
    this.onTapDown,
    this.onDoubleTap,
    this.onSecondaryTap,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
  });

  @override
  State<GestureDetector> createState() => _GestureDetectorState();
}

class _GestureDetectorState extends State<GestureDetector> {
  RenderPointerListener? _render;
  bool _pressed = false;
  Offset? _last;

  bool get _wantsTaps =>
      widget.onTap != null ||
      widget.onTapDown != null ||
      widget.onDoubleTap != null;

  bool get _wantsPan =>
      widget.onPanStart != null ||
      widget.onPanUpdate != null ||
      widget.onPanEnd != null;

  bool _handle(PointerEvent event) {
    final render = _render;
    if (render == null) return false;
    final local = render.globalToLocal(event.position);
    switch (event.kind) {
      case PointerKind.down when event.button == 2:
        final secondary = widget.onSecondaryTap;
        if (secondary == null) return false;
        secondary();

        return true;
      case PointerKind.down when event.button == 0:
        if (!_wantsTaps && !_wantsPan) return false;
        _pressed = true;
        _last = event.position;
        final details = TapDownDetails(
          globalPosition: event.position,
          localPosition: local,
        );
        widget.onTapDown?.call(details);
        widget.onPanStart?.call(details);
        if (event.clicks == 2) widget.onDoubleTap?.call();

        return true;
      case PointerKind.move:
        if (!_pressed || !_wantsPan) return false;
        final last = _last ?? event.position;
        _last = event.position;
        widget.onPanUpdate?.call(
          DragUpdateDetails(
            globalPosition: event.position,
            localPosition: local,
            delta: event.position - last,
          ),
        );

        return true;
      case PointerKind.up:
        if (!_pressed) return false;
        _pressed = false;
        widget.onPanEnd?.call();
        if (render.paintBounds.contains(event.position) &&
            (event.clicks < 2 || widget.onDoubleTap == null)) {
          widget.onTap?.call();
        }

        return true;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) => _GestureListener(
    onPointer: _handle,
    onCreated: (render) => _render = render,
    child: widget.child,
  );
}

class _GestureListener extends SingleChildRenderObjectWidget {
  final bool Function(PointerEvent event) onPointer;
  final void Function(RenderPointerListener render) onCreated;

  const _GestureListener({
    required this.onPointer,
    required this.onCreated,
    super.child,
  });

  @override
  RenderPointerListener createRenderObject(BuildContext context) {
    final render = RenderPointerListener(onPointer: onPointer);
    onCreated(render);

    return render;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPointerListener renderObject,
  ) {
    renderObject.onPointer = onPointer;
    onCreated(renderObject);
  }
}
