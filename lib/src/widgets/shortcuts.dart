/// Keyboard shortcuts for part of the app.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';

/// Runs a callback when a shortcut is pressed while something inside
/// [child] has the focus (and didn't use the key itself).
///
/// ```dart
/// CallbackShortcuts(
///   bindings: {
///     const SingleActivator(LogicalKeyboardKey.keyS, control: true): save,
///     const SingleActivator(LogicalKeyboardKey.f1): showHelp,
///   },
///   child: const Editor(),
/// )
/// ```
///
/// Wrap the whole page to make shortcuts work everywhere on it.
class CallbackShortcuts extends StatelessWidget {
  /// The shortcuts and what they do.
  final Map<ShortcutActivator, VoidCallback> bindings;

  /// The part of the app the shortcuts work in.
  final Widget child;

  /// Creates the shortcuts.
  const CallbackShortcuts({
    super.key,
    required this.bindings,
    required this.child,
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    for (final MapEntry(key: activator, value: callback) in bindings.entries) {
      if (activator.accepts(event)) {
        callback();

        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: child,
  );
}
