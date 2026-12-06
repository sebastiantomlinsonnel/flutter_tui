/// The app shell: TuiApp, Scaffold, AppBar, StatusBar, snack bars and
/// dialogs.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/buttons.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/binding.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/navigator.dart';
import 'package:flutter_tui/src/widgets/overlay.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// The top of an app, like Flutter's `MaterialApp`: sets the window
/// [title] and [theme], and shows [home] in a [Navigator].
///
/// ```dart
/// Future<void> main() => runApp(const TuiApp(title: 'Notes', home: NotesPage()));
/// ```
class TuiApp extends StatelessWidget {
  /// The window title.
  final String title;

  /// The colours.
  final ThemeData theme;

  /// The first page.
  final Widget home;

  /// A key to reach the navigator from outside the tree.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Creates an app.
  const TuiApp({
    super.key,
    this.title = '',
    this.theme = const ThemeData(),
    required this.home,
    this.navigatorKey,
  });

  @override
  Widget build(BuildContext context) {
    Widget app = Overlay(
      child: ScaffoldMessenger(
        child: Navigator(key: navigatorKey, home: home),
      ),
    );
    final background = theme.background;
    if (background != null) app = ColoredBox(color: background, child: app);

    return Title(
      title: title,
      child: Theme(
        data: theme,
        child: DefaultTextStyle(
          style: TextStyle(color: theme.onBackground).merge(theme.textStyle),
          child: app,
        ),
      ),
    );
  }
}

/// Flutter's name for [TuiApp].
typedef MaterialApp = TuiApp;

/// A page layout: an [appBar] on top, the [body], and a [bottomBar]
/// (usually a [StatusBar]) at the bottom. Snack bars show above the
/// bottom bar.
class Scaffold extends StatelessWidget {
  /// The bar on top.
  final Widget? appBar;

  /// The page content.
  final Widget? body;

  /// The bar at the bottom.
  final Widget? bottomBar;

  /// The background colour (the theme's by default).
  final Color? backgroundColor;

  /// Creates a scaffold.
  const Scaffold({
    super.key,
    this.appBar,
    this.body,
    this.bottomBar,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final background = backgroundColor ?? Theme.of(context).background;
    final snack = ScaffoldMessenger._current(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?appBar,
        Expanded(child: body ?? const SizedBox.shrink()),
        if (snack != null) _SnackBarView(snack),
        ?bottomBar,
      ],
    );

    return background == null
        ? content
        : ColoredBox(color: background, child: content);
  }
}

/// A one-row bar for the top of a page, with a [title] and [actions].
class AppBar extends StatelessWidget {
  /// The title.
  final Widget? title;

  /// Shown before the title.
  final Widget? leading;

  /// Shown at the end, like buttons.
  final List<Widget> actions;

  /// Whether to put the title in the middle.
  final bool centerTitle;

  /// The background (the theme's bar colour by default).
  final Color? backgroundColor;

  /// The text colour (the theme's by default).
  final Color? foregroundColor;

  /// Creates an app bar.
  const AppBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const [],
    this.centerTitle = false,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: backgroundColor ?? theme.bar,
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foregroundColor ?? theme.onBar),
        child: Row(
          spacing: 1,
          children: [
            ?leading,
            Expanded(
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: foregroundColor ?? theme.heading,
                  fontWeight: FontWeight.bold,
                ),
                child: Align(
                  alignment: centerTitle
                      ? Alignment.center
                      : Alignment.centerLeft,
                  heightFactor: 1,
                  child: title ?? const SizedBox.shrink(),
                ),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// A one-row bar for the bottom of a page: [children] on the left and
/// [trailing] on the right. [KeyHint]s fit well here.
///
/// ```dart
/// StatusBar(children: [KeyHint('F2', 'Save'), KeyHint('Esc', 'Quit')],
///     trailing: [Text('Ln 4, Col 2')])
/// ```
class StatusBar extends StatelessWidget {
  /// Shown on the left.
  final List<Widget> children;

  /// Shown on the right.
  final List<Widget> trailing;

  /// The background (the theme's bar colour by default).
  final Color? backgroundColor;

  /// Creates a status bar.
  const StatusBar({
    super.key,
    this.children = const [],
    this.trailing = const [],
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: backgroundColor ?? theme.bar,
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: theme.onBar),
        child: Row(
          spacing: 2,
          children: [...children, const Spacer(), ...trailing],
        ),
      ),
    );
  }
}

/// A key and what it does, like `F2 Save`, for a [StatusBar].
class KeyHint extends StatelessWidget {
  /// The key, like `F2` or `Ctrl+S`.
  final String keys;

  /// What it does.
  final String label;

  /// Creates a hint.
  const KeyHint(this.keys, this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: keys,
            style: TextStyle(color: theme.heading, fontWeight: FontWeight.bold),
          ),
          TextSpan(text: ' $label'),
        ],
      ),
      softWrap: false,
    );
  }
}

/// A short message shown at the bottom of the [Scaffold] for a while.
class SnackBar {
  /// The message.
  final Widget content;

  /// How long it stays.
  final Duration duration;

  /// The background (the theme's primary colour by default).
  final Color? backgroundColor;

  /// Creates a snack bar.
  const SnackBar({
    required this.content,
    this.duration = const Duration(seconds: 4),
    this.backgroundColor,
  });
}

class _SnackBarView extends StatelessWidget {
  final SnackBar bar;

  const _SnackBarView(this.bar);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: bar.backgroundColor ?? theme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: theme.onPrimary),
        child: bar.content,
      ),
    );
  }
}

/// Shows [SnackBar]s in the [Scaffold]s below it. `TuiApp` makes one.
///
/// ```dart
/// ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
/// ```
class ScaffoldMessenger extends StatefulWidget {
  /// The child.
  final Widget child;

  /// Creates a messenger.
  const ScaffoldMessenger({super.key, required this.child});

  /// The nearest messenger above [context].
  static ScaffoldMessengerState of(BuildContext context) {
    final state = context.findAncestorStateOfType<ScaffoldMessengerState>();
    if (state == null) throw StateError('No ScaffoldMessenger. Use TuiApp.');

    return state;
  }

  static SnackBar? _current(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SnackScope>()?.bar;

  @override
  State<ScaffoldMessenger> createState() => ScaffoldMessengerState();
}

/// The state of a [ScaffoldMessenger].
class ScaffoldMessengerState extends State<ScaffoldMessenger> {
  SnackBar? _bar;
  Timer? _timer;

  /// Shows [snackBar], replacing any that is showing.
  void showSnackBar(SnackBar snackBar) {
    _timer?.cancel();
    setState(() => _bar = snackBar);
    _timer = Timer(snackBar.duration, hideCurrentSnackBar);
  }

  /// Hides the snack bar.
  void hideCurrentSnackBar() {
    _timer?.cancel();
    if (mounted && _bar != null) setState(() => _bar = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SnackScope(bar: _bar, child: widget.child);
}

class _SnackScope extends InheritedWidget {
  final SnackBar? bar;

  const _SnackScope({required this.bar, required super.child});

  @override
  bool updateShouldNotify(_SnackScope oldWidget) =>
      !identical(bar, oldWidget.bar);
}

/// A framed box for a dialog, sized to its content (up to [maxWidth]).
class Dialog extends StatelessWidget {
  /// The content.
  final Widget child;

  /// Text set into the top border.
  final String? title;

  /// The widest it may be.
  final int maxWidth;

  /// Creates a dialog box.
  const Dialog({
    super.key,
    required this.child,
    this.title,
    this.maxWidth = 72,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: math.max(10, math.min(maxWidth, screen.width - 4)),
        maxHeight: math.max(3, screen.height - 2),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: theme.surface,
          border: Border.all(style: theme.borderStyle, color: theme.focus),
          title: title,
          titleStyle: TextStyle(
            color: theme.heading,
            fontWeight: FontWeight.bold,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: theme.onSurface),
          child: child,
        ),
      ),
    );
  }
}

/// A dialog with a [title], some [content] and a row of [actions]
/// (usually [TextButton]s). Show it with `showDialog`.
class AlertDialog extends StatelessWidget {
  /// The heading.
  final Widget? title;

  /// The message or form.
  final Widget? content;

  /// The buttons, at the bottom right.
  final List<Widget> actions;

  /// Where the buttons go.
  final MainAxisAlignment actionsAlignment;

  /// Creates an alert dialog.
  const AlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
    this.actionsAlignment = MainAxisAlignment.end,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              DefaultTextStyle.merge(
                style: TextStyle(
                  color: theme.heading,
                  fontWeight: FontWeight.bold,
                ),
                child: title!,
              ),
            if (title != null && content != null) const SizedBox(height: 1),
            ?content,
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 1),
              Row(
                mainAxisAlignment: actionsAlignment,
                spacing: 1,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shows a simple message box with an OK button.
Future<void> showMessage(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        autofocus: true,
        onPressed: () => Navigator.pop<void>(context),
        child: const Text('OK'),
      ),
    ],
  ),
);

/// Asks a yes/no question; completes with true for yes.
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String yes = 'Yes',
  String no = 'No',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(no),
          ),
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;
