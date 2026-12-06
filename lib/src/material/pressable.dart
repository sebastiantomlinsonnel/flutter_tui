/// The shared behaviour of buttons and other things you can press.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/gestures.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';

/// Something that can be focused with Tab and pressed with Enter, Space or
/// a click. [builder] is told whether it has the focus, so it can look
/// different. Buttons, checkboxes and list tiles are built on this.
///
/// ```dart
/// Pressable(
///   onPressed: save,
///   builder: (context, focused) => Text(focused ? '> Save' : '  Save'),
/// )
/// ```
class Pressable extends StatefulWidget {
  /// Called when pressed. When null, it is disabled and can't be focused.
  final VoidCallback? onPressed;

  /// Called on a double click.
  final VoidCallback? onDoubleTap;

  /// Builds the look, given whether it is focused.
  final Widget Function(BuildContext context, bool focused) builder;

  /// The focus node; one is made for you when null.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Called when it gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  /// Gets keys first, for extra keys like arrows.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// Whether Space presses it (Enter always does).
  final bool pressOnSpace;

  /// Creates a pressable.
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.onDoubleTap,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.onKeyEvent,
    this.pressOnSpace = true,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  FocusNode? _own;

  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());

  bool get _enabled => widget.onPressed != null;

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final extra = widget.onKeyEvent?.call(node, event);
    if (extra != null && extra != KeyEventResult.ignored) return extra;
    final press = widget.onPressed;
    if (press == null) return KeyEventResult.ignored;
    if (event.isKey(LogicalKeyboardKey.enter) ||
        (widget.pressOnSpace && event.isKey(LogicalKeyboardKey.space))) {
      press();

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final node = _node..canRequestFocus = _enabled;

    return Focus(
      focusNode: node,
      autofocus: widget.autofocus,
      onFocusChange: widget.onFocusChange,
      onKeyEvent: _onKey,
      child: GestureDetector(
        onTapDown: _enabled ? (_) => node.requestFocus() : null,
        onTap: widget.onPressed,
        onDoubleTap: widget.onDoubleTap,
        child: Builder(
          builder: (context) =>
              widget.builder(context, Focus.of(context).hasFocus),
        ),
      ),
    );
  }
}
