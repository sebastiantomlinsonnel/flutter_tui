/// Buttons, checkboxes, switches, radios and list tiles.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/pressable.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

Widget _label(Widget child, TextStyle style, Color? background) => Container(
  color: background,
  padding: const EdgeInsets.symmetric(horizontal: 1),
  child: DefaultTextStyle.merge(style: style, child: child),
);

/// A flat button: accent-coloured text that fills in when focused.
///
/// ```dart
/// TextButton(onPressed: save, child: const Text('Save'))
/// ```
class TextButton extends StatelessWidget {
  /// Called when pressed; null disables the button.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a text button.
  const TextButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Pressable(
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, focused) => _label(
        child,
        onPressed == null
            ? TextStyle(color: theme.muted)
            : focused
            ? TextStyle(color: theme.onPrimary, fontWeight: FontWeight.bold)
            : TextStyle(color: theme.focus),
        focused ? theme.primary : null,
      ),
    );
  }
}

/// A solid button.
class ElevatedButton extends StatelessWidget {
  /// Called when pressed; null disables the button.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a solid button.
  const ElevatedButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Pressable(
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, focused) => _label(
        child,
        TextStyle(
          color: onPressed == null
              ? theme.muted
              : focused
              ? theme.onPrimary
              : theme.onButton,
          fontWeight: focused ? FontWeight.bold : null,
        ),
        focused ? theme.primary : theme.button,
      ),
    );
  }
}

/// Flutter's other name for a solid button.
typedef FilledButton = ElevatedButton;

TextStyle _markStyle(ThemeData theme, bool focused, bool enabled) => TextStyle(
  color: !enabled
      ? theme.muted
      : focused
      ? theme.focus
      : null,
  fontWeight: focused ? FontWeight.bold : null,
);

/// A tick box: `[x]` or `[ ]`.
class Checkbox extends StatelessWidget {
  /// Whether it is ticked.
  final bool value;

  /// Called with the new value; null disables it.
  final ValueChanged<bool>? onChanged;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a checkbox.
  const Checkbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = onChanged;

    return Pressable(
      onPressed: change == null ? null : () => change(!value),
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, focused) => Text(
        value ? '[x]' : '[ ]',
        style: _markStyle(theme, focused, change != null),
      ),
    );
  }
}

/// An on/off switch.
class Switch extends StatelessWidget {
  /// Whether it is on.
  final bool value;

  /// Called with the new value; null disables it.
  final ValueChanged<bool>? onChanged;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a switch.
  const Switch({
    super.key,
    required this.value,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = onChanged;

    return Pressable(
      onPressed: change == null ? null : () => change(!value),
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, focused) => Text.rich(
        TextSpan(
          style: _markStyle(theme, focused, change != null),
          children: [
            TextSpan(
              text: value ? '━━●' : '●━━',
              style: TextStyle(color: value ? theme.success : theme.muted),
            ),
            TextSpan(text: value ? ' On ' : ' Off'),
          ],
        ),
      ),
    );
  }
}

/// One of a group of choices: `(•)` when [value] is [groupValue].
class Radio<T> extends StatelessWidget {
  /// The value this radio stands for.
  final T value;

  /// The value currently chosen in the group.
  final T? groupValue;

  /// Called with [value] when chosen; null disables it.
  final ValueChanged<T?>? onChanged;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a radio.
  const Radio({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = onChanged;

    return Pressable(
      onPressed: change == null ? null : () => change(value),
      focusNode: focusNode,
      autofocus: autofocus,
      builder: (context, focused) => Text(
        value == groupValue ? '(•)' : '( )',
        style: _markStyle(theme, focused, change != null),
      ),
    );
  }
}

/// A row in a list: optional [leading] and [trailing] widgets around a
/// [title] and [subtitle]. Focusable and pressable when [onTap] is set.
///
/// ```dart
/// ListTile(
///   leading: const Text('📄'),
///   title: Text(file.name),
///   subtitle: Text(file.path),
///   onTap: () => open(file),
/// )
/// ```
class ListTile extends StatelessWidget {
  /// Shown at the start.
  final Widget? leading;

  /// The main text.
  final Widget? title;

  /// Smaller text under the title.
  final Widget? subtitle;

  /// Shown at the end.
  final Widget? trailing;

  /// Called when pressed.
  final VoidCallback? onTap;

  /// Whether it is the selected item (highlighted even when not focused).
  final bool selected;

  /// Whether it can be used.
  final bool enabled;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Called when it gains or loses focus.
  final ValueChanged<bool>? onFocusChange;

  /// Space around the content.
  final EdgeInsets contentPadding;

  /// Creates a list tile.
  const ListTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 1),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tap = enabled ? onTap : null;

    Widget content(bool focused) {
      final style = TextStyle(
        color: !enabled
            ? theme.muted
            : focused
            ? theme.onSelection
            : selected
            ? theme.focus
            : null,
        fontWeight: selected ? FontWeight.bold : null,
      );

      return Container(
        color: focused
            ? theme.selection
            : selected
            ? const Color.grey(6)
            : null,
        padding: contentPadding,
        child: DefaultTextStyle.merge(
          style: style,
          child: Row(
            spacing: 1,
            children: [
              ?leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    title ?? const SizedBox.shrink(),
                    if (subtitle != null)
                      DefaultTextStyle.merge(
                        style: TextStyle(
                          color: focused ? theme.onSelection : theme.muted,
                          fontWeight: FontWeight.normal,
                        ),
                        child: subtitle!,
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      );
    }

    if (tap == null && focusNode == null) return content(false);

    return Pressable(
      onPressed: tap,
      focusNode: focusNode,
      autofocus: autofocus,
      onFocusChange: onFocusChange,
      builder: (context, focused) => content(focused),
    );
  }
}

/// A list tile with a [Checkbox] at the start; pressing it toggles.
class CheckboxListTile extends StatelessWidget {
  /// Whether it is ticked.
  final bool value;

  /// Called with the new value.
  final ValueChanged<bool>? onChanged;

  /// The main text.
  final Widget? title;

  /// Smaller text under the title.
  final Widget? subtitle;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates the tile.
  const CheckboxListTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final change = onChanged;

    return ListTile(
      leading: Text(value ? '[x]' : '[ ]'),
      title: title,
      subtitle: subtitle,
      autofocus: autofocus,
      enabled: change != null,
      onTap: change == null ? null : () => change(!value),
    );
  }
}

/// A list tile with a [Switch] at the end; pressing it toggles.
class SwitchListTile extends StatelessWidget {
  /// Whether it is on.
  final bool value;

  /// Called with the new value.
  final ValueChanged<bool>? onChanged;

  /// The main text.
  final Widget? title;

  /// Smaller text under the title.
  final Widget? subtitle;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates the tile.
  const SwitchListTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = onChanged;

    return ListTile(
      title: title,
      subtitle: subtitle,
      autofocus: autofocus,
      enabled: change != null,
      trailing: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: value ? '━━●' : '●━━',
              style: TextStyle(color: value ? theme.success : theme.muted),
            ),
            TextSpan(text: value ? ' On ' : ' Off'),
          ],
        ),
      ),
      onTap: change == null ? null : () => change(!value),
    );
  }
}

/// A list tile with a [Radio] at the start; pressing it chooses [value].
class RadioListTile<T> extends StatelessWidget {
  /// The value this tile stands for.
  final T value;

  /// The value currently chosen.
  final T? groupValue;

  /// Called with [value] when chosen.
  final ValueChanged<T?>? onChanged;

  /// The main text.
  final Widget? title;

  /// Smaller text under the title.
  final Widget? subtitle;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates the tile.
  const RadioListTile({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final change = onChanged;

    return ListTile(
      leading: Text(value == groupValue ? '(•)' : '( )'),
      title: title,
      subtitle: subtitle,
      autofocus: autofocus,
      enabled: change != null,
      onTap: change == null ? null : () => change(value),
    );
  }
}

/// A horizontal line.
class Divider extends StatelessWidget {
  /// The line colour (the theme's border colour by default).
  final Color? color;

  /// Space before the line.
  final int indent;

  /// Space after the line.
  final int endIndent;

  /// Creates a divider.
  const Divider({super.key, this.color, this.indent = 0, this.endIndent = 0});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color ?? Theme.of(context).border);

    return Padding(
      padding: EdgeInsets.only(left: indent, right: endIndent),
      child: SizedBox(
        height: 1,
        child: CustomPaint(
          size: const Size(infinity, 1),
          painter: _LinePainter('─', style, Axis.horizontal),
        ),
      ),
    );
  }
}

/// A vertical line.
class VerticalDivider extends StatelessWidget {
  /// The line colour (the theme's border colour by default).
  final Color? color;

  /// Creates a vertical divider.
  const VerticalDivider({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color ?? Theme.of(context).border);

    return SizedBox(
      width: 1,
      child: CustomPaint(
        size: const Size(1, infinity),
        painter: _LinePainter('│', style, Axis.vertical),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final String glyph;
  final TextStyle style;
  final Axis axis;

  const _LinePainter(this.glyph, this.style, this.axis);

  @override
  void paint(Canvas canvas, Size size) {
    if (axis == Axis.horizontal) {
      canvas.drawText(Offset.zero, glyph * size.width, style);
    } else {
      for (var y = 0; y < size.height; y++) {
        canvas.drawText(Offset(0, y), glyph, style);
      }
    }
  }
}
