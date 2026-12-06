/// Drop-down lists and menu bars.
library;

import 'dart:async';

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/buttons.dart';
import 'package:flutter_tui/src/material/mnemonic.dart';
import 'package:flutter_tui/src/material/pressable.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/navigator.dart';
import 'package:flutter_tui/src/widgets/scroll.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// Moves the focus with ↑/↓ inside a popup.
KeyEventResult _arrows(FocusNode node, KeyEvent event) {
  if (event.isKey(LogicalKeyboardKey.arrowDown)) {
    FocusManager.instance.traverse(forward: true);

    return KeyEventResult.handled;
  }
  if (event.isKey(LogicalKeyboardKey.arrowUp)) {
    FocusManager.instance.traverse(forward: false);

    return KeyEventResult.handled;
  }

  return KeyEventResult.ignored;
}

/// The frame popups are drawn in.
Widget _popupFrame(BuildContext context, Widget child) {
  final theme = Theme.of(context);

  return Container(
    decoration: BoxDecoration(
      color: theme.surface,
      border: Border.all(style: theme.borderStyle, color: theme.border),
    ),
    child: DefaultTextStyle.merge(
      style: TextStyle(color: theme.onSurface),
      child: IntrinsicWidth(
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _arrows,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [child],
            ),
          ),
        ),
      ),
    ),
  );
}

/// One choice in a [DropdownButton].
class DropdownMenuItem<T> {
  /// The value it stands for.
  final T value;

  /// What it shows.
  final Widget child;

  /// Creates an item.
  const DropdownMenuItem({required this.value, required this.child});
}

/// Shows the chosen [value]; pressing it opens a list of [items] to pick
/// from (↑/↓ and Enter, or click).
///
/// ```dart
/// DropdownButton<String>(
///   value: format,
///   items: [for (final f in ['mp4', 'mkv']) DropdownMenuItem(value: f, child: Text(f))],
///   onChanged: (f) => setState(() => format = f!),
/// )
/// ```
class DropdownButton<T> extends StatelessWidget {
  /// The chosen value.
  final T? value;

  /// The choices.
  final List<DropdownMenuItem<T>> items;

  /// Called with the new choice; null disables it.
  final ValueChanged<T?>? onChanged;

  /// Shown when [value] is null.
  final Widget? hint;

  /// Whether to fill the width it is given.
  final bool isExpanded;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Creates a drop-down.
  const DropdownButton({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.isExpanded = false,
    this.focusNode,
    this.autofocus = false,
  });

  Future<void> _open(BuildContext context) async {
    final render = context.findRenderObject();
    if (render == null) return;
    final chosen = await Navigator.of(context).push(
      PopupRoute<DropdownMenuItem<T>>(
        anchor: render.paintBounds,
        builder: (popup) => _popupFrame(
          popup,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in items)
                ListTile(
                  title: item.child,
                  selected: item.value == value,
                  autofocus: item.value == value,
                  onTap: () => Navigator.pop(popup, item),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) onChanged?.call(chosen.value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = onChanged;
    Widget? shown;
    for (final item in items) {
      if (item.value == value) shown = item.child;
    }

    return Builder(
      builder: (context) => Pressable(
        onPressed: change == null ? null : () => unawaited(_open(context)),
        focusNode: focusNode,
        autofocus: autofocus,
        onKeyEvent: (node, event) {
          if (change != null &&
              (event.isKey(LogicalKeyboardKey.arrowDown, alt: true))) {
            unawaited(_open(context));

            return KeyEventResult.handled;
          }

          return KeyEventResult.ignored;
        },
        builder: (context, focused) => Container(
          color: focused ? theme.selection : theme.field,
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: change == null
                  ? theme.muted
                  : focused
                  ? theme.onSelection
                  : theme.onField,
            ),
            child: Row(
              mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
              spacing: 1,
              children: [
                if (isExpanded)
                  Expanded(child: shown ?? hint ?? const SizedBox.shrink())
                else
                  shown ?? hint ?? const SizedBox.shrink(),
                const Text('▾'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [child]; a `Text('&Save')` label shows its `&` letter underlined.
Widget _label(Widget child, {TextStyle? style}) {
  if (child is Text) {
    final text = child.data;
    if (text != null && text.contains('&')) {
      return MnemonicText(text, style: child.style?.merge(style) ?? style);
    }
  }

  return child;
}

/// The `&` letter of a `Text` label (or, for menus, its first letter).
String? _mnemonicOfWidget(Widget child, {bool firstLetter = false}) {
  if (child is! Text) return null;
  final text = child.data;
  if (text == null || text.isEmpty) return null;
  final marked = mnemonicOf(text);
  if (marked != null || !firstLetter) return marked;

  return text[0].toLowerCase();
}

/// A menu item: a label, an optional [shortcut] shown on the right, and
/// what to do when chosen. Write the label as `Text('&Save')` to underline
/// S and let typing it pick the item while the menu is open.
///
/// Inside a [MenuBar], the [shortcut] also works as a keyboard shortcut
/// while the menu bar's page is showing.
class MenuItemButton extends StatelessWidget {
  /// Called when chosen; null disables it.
  final VoidCallback? onPressed;

  /// The shortcut, shown on the right.
  final ShortcutActivator? shortcut;

  /// Text shown on the right instead of [shortcut]'s own label, for keys
  /// handled elsewhere (like `Tab` in an editor).
  final String? shortcutLabel;

  /// Shown before the label, like a tick.
  final Widget? leadingIcon;

  /// The label.
  final Widget child;

  /// Whether to take the focus when the menu opens.
  final bool autofocus;

  /// Creates a menu item.
  const MenuItemButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.shortcut,
    this.shortcutLabel,
    this.leadingIcon,
    this.autofocus = false,
  });

  /// The letter that picks it while its menu is open.
  String? get mnemonic => _mnemonicOfWidget(child);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final press = onPressed;
    final keys = shortcutLabel ?? shortcut?.label;

    return ListTile(
      enabled: press != null,
      autofocus: autofocus,
      leading: leadingIcon,
      title: _label(child),
      trailing: keys == null
          ? null
          : Text(keys, style: TextStyle(color: theme.muted)),
      onTap: press == null
          ? null
          : () {
              Navigator.maybePop<Object?>(context);
              press();
            },
    );
  }
}

/// A menu item with a tick that shows [value], like "Word wrap".
class CheckboxMenuButton extends MenuItemButton {
  /// Whether it is ticked.
  final bool? value;

  /// Called with the new value when chosen; null disables it.
  final ValueChanged<bool?>? onChanged;

  /// Creates a ticked menu item.
  CheckboxMenuButton({
    super.key,
    required this.value,
    required this.onChanged,
    required super.child,
    super.shortcut,
    super.shortcutLabel,
  }) : super(
         onPressed: onChanged == null
             ? null
             : () => onChanged(!(value ?? false)),
         leadingIcon: Text(value ?? false ? '✓' : ' '),
       );
}

/// A menu in a [MenuBar]: its label, and the [menuChildren] (usually
/// [MenuItemButton]s and [MenuDivider]s) shown when it opens.
class SubmenuButton extends StatelessWidget {
  /// The label, like `Text('&File')`. Alt plus its `&` letter (or its first
  /// letter) opens it.
  final Widget child;

  /// The items.
  final List<Widget> menuChildren;

  /// Creates a menu.
  const SubmenuButton({
    super.key,
    required this.child,
    required this.menuChildren,
  });

  /// The letter Alt opens this menu with.
  String? get mnemonic => _mnemonicOfWidget(child, firstLetter: true);

  @override
  Widget build(BuildContext context) {
    final bar = context.findAncestorStateOfType<_MenuBarState>();

    return bar?._buildButton(context, this) ?? _label(child);
  }
}

/// A row of menus, usually at the top of a page. F10 opens the first;
/// Alt plus a menu's `&` letter opens that one; ←/→ move between open
/// menus; Esc closes. [trailing] shows at the right end.
///
/// ```dart
/// MenuBar(children: [
///   SubmenuButton(child: const Text('&File'), menuChildren: [
///     MenuItemButton(
///       shortcut: const SingleActivator(LogicalKeyboardKey.keyS, control: true),
///       onPressed: save,
///       child: const Text('&Save'),
///     ),
///   ]),
/// ])
/// ```
class MenuBar extends StatefulWidget {
  /// The menus.
  final List<SubmenuButton> children;

  /// Shown at the right end of the bar, like the file name.
  final Widget? trailing;

  /// Creates a menu bar.
  const MenuBar({super.key, required this.children, this.trailing});

  @override
  State<MenuBar> createState() => _MenuBarState();
}

class _MenuBarState extends State<MenuBar> {
  final List<BuildContext?> _buttons = [];
  final List<FocusNode> _nodes = [];
  int? _open;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Whether this bar's page is the one being used (no dialog over it).
  bool get _active {
    final mine = FocusScope.of(context);
    for (
      var node = FocusManager.instance.primaryFocus;
      node != null;
      node = node.parent
    ) {
      if (identical(node, mine)) return true;
    }

    return false;
  }

  bool _onKey(KeyEvent event) {
    if (!mounted || _open != null || !_active) return false;
    if (event.isKey(LogicalKeyboardKey.f10)) {
      unawaited(openMenu(0));

      return true;
    }
    if (event.isAltPressed && !event.isControlPressed) {
      final letter = event.logicalKey.keyLabel.toLowerCase();
      for (var i = 0; i < widget.children.length; i++) {
        if (widget.children[i].mnemonic == letter) {
          unawaited(openMenu(i));

          return true;
        }
      }
    }
    for (final menu in widget.children) {
      for (final item in menu.menuChildren) {
        final press = item is MenuItemButton ? item.onPressed : null;
        final keys = item is MenuItemButton ? item.shortcut : null;
        if (press != null && keys != null && keys.accepts(event)) {
          press();

          return true;
        }
      }
    }

    return false;
  }

  /// Opens menu [index] (from a click on the bar, say).
  Future<void> openMenu(int index) async {
    if (index >= _buttons.length) return;
    final button = _buttons[index];
    final render = button?.findRenderObject();
    if (button == null || render == null) return;
    setState(() => _open = index);
    var next = -1;
    final items = widget.children[index].menuChildren;
    final anyLeading = items.any(
      (item) => item is MenuItemButton && item.leadingIcon != null,
    );
    final first = _firstEnabled(index);
    await Navigator.of(context).push(
      PopupRoute<void>(
        anchor: render.paintBounds,
        builder: (popup) => Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, event) {
            final count = widget.children.length;
            if (event.isKey(LogicalKeyboardKey.arrowLeft)) {
              next = (index - 1 + count) % count;
            } else if (event.isKey(LogicalKeyboardKey.arrowRight)) {
              next = (index + 1) % count;
            } else if (event.isKey(LogicalKeyboardKey.f10)) {
              // F10 closes, as it opened.
            } else if (event.isAltPressed && !event.isControlPressed) {
              final letter = event.logicalKey.keyLabel.toLowerCase();
              final other = widget.children.indexWhere(
                (menu) => menu.mnemonic == letter,
              );
              if (other < 0 || other == index) return KeyEventResult.handled;
              next = other;
            } else {
              final typed = event.character?.toLowerCase();
              if (typed == null || event.isControlPressed) {
                return KeyEventResult.ignored;
              }
              for (final item in items) {
                final press = item is MenuItemButton ? item.onPressed : null;
                if (press != null &&
                    (item as MenuItemButton).mnemonic == typed) {
                  Navigator.pop<void>(popup);
                  press();

                  return KeyEventResult.handled;
                }
              }

              return KeyEventResult.ignored;
            }
            Navigator.pop<void>(popup);

            return KeyEventResult.handled;
          },
          child: _popupFrame(
            popup,
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, item) in items.indexed)
                  item is MenuItemButton
                      ? MenuItemButton(
                          onPressed: item.onPressed,
                          shortcut: item.shortcut,
                          shortcutLabel: item.shortcutLabel,
                          leadingIcon:
                              item.leadingIcon ??
                              (anyLeading ? const Text(' ') : null),
                          autofocus: i == first,
                          child: item.child,
                        )
                      : item,
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _open = null);
    if (next >= 0) await openMenu(next);
  }

  int _firstEnabled(int menu) {
    final items = widget.children[menu].menuChildren;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item is MenuItemButton && item.onPressed != null) return i;
    }

    return -1;
  }

  Widget _buildButton(BuildContext context, SubmenuButton menu) {
    final index = widget.children.indexOf(menu);
    while (_buttons.length <= index) {
      _buttons.add(null);
      _nodes.add(FocusNode(skipTraversal: true));
    }
    if (index >= 0) _buttons[index] = context;
    final theme = Theme.of(context);

    return Pressable(
      onPressed: index < 0 ? null : () => unawaited(openMenu(index)),
      focusNode: index < 0 ? null : _nodes[index],
      builder: (context, focused) {
        final open = _open == index;

        return Container(
          color: open || focused ? theme.primary : null,
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: open || focused ? theme.onPrimary : theme.onBar,
            ),
            child: _label(menu.child),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trailing = widget.trailing;

    return Container(
      color: theme.bar,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: theme.onBar),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, event) {
            if (event.isKey(LogicalKeyboardKey.arrowRight)) {
              FocusManager.instance.traverse(forward: true);

              return KeyEventResult.handled;
            }
            if (event.isKey(LogicalKeyboardKey.arrowLeft)) {
              FocusManager.instance.traverse(forward: false);

              return KeyEventResult.handled;
            }

            return KeyEventResult.ignored;
          },
          child: Row(
            children: [
              ...widget.children,
              const Spacer(),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(right: 1),
                  child: trailing,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A divider line for menus.
class MenuDivider extends StatelessWidget {
  /// Creates a menu divider.
  const MenuDivider({super.key});

  @override
  Widget build(BuildContext context) => const Divider();
}
