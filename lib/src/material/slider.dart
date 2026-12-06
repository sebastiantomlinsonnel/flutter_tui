/// A slider for picking a number in a range.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// Picks a [value] between [min] and [max]: ←/→ step, PgUp/PgDn take big
/// steps, Home/End go to the ends, and a click or drag sets it.
///
/// With [divisions] the value snaps to that many equal steps.
///
/// ```dart
/// Slider(value: volume, max: 100, divisions: 20,
///        onChanged: (v) => setState(() => volume = v))
/// ```
class Slider extends StatefulWidget {
  /// The value.
  final double value;

  /// The smallest value.
  final double min;

  /// The biggest value.
  final double max;

  /// How many steps the range has (null for 20 keyboard steps and any
  /// value by mouse).
  final int? divisions;

  /// Called with a new value; null disables the slider.
  final ValueChanged<double>? onChanged;

  /// Called when a drag ends.
  final ValueChanged<double>? onChangeEnd;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// The filled part's colour (the theme's focus colour by default).
  final Color? activeColor;

  /// Creates a slider.
  const Slider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.onChangeEnd,
    this.focusNode,
    this.autofocus = false,
    this.activeColor,
  });

  @override
  State<Slider> createState() => _SliderState();
}

class _SliderState extends State<Slider> {
  FocusNode? _ownNode;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  double get _step =>
      (widget.max - widget.min) / (widget.divisions ?? 20);

  double _snap(double value) {
    final clamped = value.clamp(widget.min, widget.max);
    final steps = widget.divisions;
    if (steps == null || steps <= 0) return clamped;
    final size = (widget.max - widget.min) / steps;

    return widget.min + ((clamped - widget.min) / size).round() * size;
  }

  void _set(double value) {
    final change = widget.onChanged;
    if (change == null) return;
    final next = _snap(value);
    if (next != widget.value) change(next);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (widget.onChanged == null) return KeyEventResult.ignored;
    if (event.isControlPressed || event.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final value = widget.value;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _set(value - _step);
      case LogicalKeyboardKey.arrowRight:
        _set(value + _step);
      case LogicalKeyboardKey.pageDown:
        _set(value - (widget.max - widget.min) / 10);
      case LogicalKeyboardKey.pageUp:
        _set(value + (widget.max - widget.min) / 10);
      case LogicalKeyboardKey.home:
        _set(widget.min);
      case LogicalKeyboardKey.end:
        _set(widget.max);
      default:
        return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Focus(
      focusNode: _node,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      onFocusChange: (_) => setState(() {}),
      child: _SliderTrack(
        fraction: widget.max == widget.min
            ? 0
            : (widget.value - widget.min) / (widget.max - widget.min),
        focused: _node.hasFocus,
        enabled: widget.onChanged != null,
        active: TextStyle(color: widget.activeColor ?? theme.focus),
        inactive: TextStyle(color: theme.border),
        knob: TextStyle(
          color: _node.hasFocus ? theme.focus : theme.onSurface,
          fontWeight: FontWeight.bold,
        ),
        onPick: (fraction, {required bool done}) {
          _node.requestFocus();
          final value = widget.min + fraction * (widget.max - widget.min);
          _set(value);
          if (done) widget.onChangeEnd?.call(_snap(value));
        },
      ),
    );
  }
}

typedef _Pick = void Function(double fraction, {required bool done});

class _SliderTrack extends LeafRenderObjectWidget {
  final double fraction;
  final bool focused;
  final bool enabled;
  final TextStyle active;
  final TextStyle inactive;
  final TextStyle knob;
  final _Pick onPick;

  const _SliderTrack({
    required this.fraction,
    required this.focused,
    required this.enabled,
    required this.active,
    required this.inactive,
    required this.knob,
    required this.onPick,
  });

  @override
  _RenderSliderTrack createRenderObject(BuildContext context) =>
      _RenderSliderTrack()..update(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliderTrack renderObject,
  ) => renderObject.update(this);
}

class _RenderSliderTrack extends RenderBox {
  _SliderTrack? _widget;

  void update(_SliderTrack widget) {
    _widget = widget;
    markNeedsPaint();
  }

  @override
  void performLayout() {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : 20;
    size = constraints.constrain(Size(width, 1));
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final w = _widget;
    if (w == null || size.width <= 0) return;
    final knobAt = (w.fraction.clamp(0, 1) * (size.width - 1)).round();
    canvas
      ..drawText(offset, '━' * knobAt, w.active)
      ..drawText(
        Offset(offset.dx + knobAt + 1, offset.dy),
        '─' * math.max(0, size.width - knobAt - 1),
        w.inactive,
      )
      ..drawText(Offset(offset.dx + knobAt, offset.dy), '●', w.knob);
  }

  @override
  bool handleEvent(PointerEvent event) {
    final w = _widget;
    if (w == null || !w.enabled) return false;
    if (event.kind == PointerKind.scroll) return false;
    final local = globalToLocal(event.position);
    final fraction = size.width <= 1
        ? 0.0
        : (local.dx / (size.width - 1)).clamp(0.0, 1.0);
    w.onPick(fraction, done: event.kind == PointerKind.up);

    return true;
  }
}
