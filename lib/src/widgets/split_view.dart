/// Two panes side by side (or one above the other) with a divider that
/// can be dragged.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/buttons.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/gestures.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// Builds the divider; [dragging] is true while it is being dragged.
typedef SplitDividerBuilder =
    Widget Function(BuildContext context, bool dragging);

/// Shows [first] and [second] next to each other along [axis], split at
/// [fraction] of the room (the share [first] gets). Dragging the divider
/// calls [onChanged] with the new fraction; keep it in state and pass it
/// back.
///
/// ```dart
/// SplitView(
///   axis: Axis.horizontal,
///   fraction: split,
///   onChanged: (f) => setState(() => split = f),
///   first: const FilesPane(),
///   second: const EditorPane(),
/// )
/// ```
class SplitView extends StatefulWidget {
  /// Side by side ([Axis.horizontal]) or one above the other.
  final Axis axis;

  /// The share of the room [first] gets, 0 to 1.
  final double fraction;

  /// The left or top pane.
  final Widget first;

  /// The right or bottom pane.
  final Widget second;

  /// Called while the divider is dragged; null makes it fixed.
  final ValueChanged<double>? onChanged;

  /// Called when a drag ends.
  final ValueChanged<double>? onChangeEnd;

  /// The fewest cells [first] keeps.
  final int minFirst;

  /// The fewest cells [second] keeps.
  final int minSecond;

  /// Builds the divider (one cell thick); a line by default.
  final SplitDividerBuilder? divider;

  /// The default divider's colour.
  final Color? dividerColor;

  /// Creates a split view.
  const SplitView({
    super.key,
    required this.axis,
    required this.fraction,
    required this.first,
    required this.second,
    this.onChanged,
    this.onChangeEnd,
    this.minFirst = 1,
    this.minSecond = 1,
    this.divider,
    this.dividerColor,
  });

  @override
  State<SplitView> createState() => _SplitViewState();
}

class _SplitViewState extends State<SplitView> {
  bool _dragging = false;

  bool get _horizontal => widget.axis == Axis.horizontal;

  double _fractionAt(PointerEvent event, int room) {
    final render = context.findRenderObject();
    if (render == null || room <= 0) return widget.fraction;
    final local = render.globalToLocal(event.position);
    final at = _horizontal ? local.dx : local.dy;

    return (at / room).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final total = _horizontal ? constraints.maxWidth : constraints.maxHeight;
      final room = math.max(0, total - 1);
      final most = math.max(0, room - widget.minSecond);
      final least = math.min(widget.minFirst, most);
      final firstSize = (room * widget.fraction).round().clamp(least, most);
      final theme = Theme.of(context);
      final color = _dragging ? theme.focus : widget.dividerColor ?? theme.border;
      final divider =
          widget.divider?.call(context, _dragging) ??
          (_horizontal
              ? VerticalDivider(color: color)
              : Divider(color: color));
      final change = widget.onChanged;
      final handle = change == null
          ? divider
          : Listener(
              onPointerDown: (_) => setState(() => _dragging = true),
              onPointerMove: (event) => change(_fractionAt(event, room)),
              onPointerUp: (event) {
                setState(() => _dragging = false);
                widget.onChangeEnd?.call(_fractionAt(event, room));
              },
              child: divider,
            );

      return Flex(
        direction: widget.axis,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _horizontal ? firstSize : null,
            height: _horizontal ? null : firstSize,
            child: widget.first,
          ),
          SizedBox(
            width: _horizontal ? 1 : null,
            height: _horizontal ? null : 1,
            child: handle,
          ),
          Expanded(child: widget.second),
        ],
      );
    },
  );
}
