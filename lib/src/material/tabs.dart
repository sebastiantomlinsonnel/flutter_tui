/// Tabs: TabController, TabBar, TabBarView and IndexedStack.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/pressable.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// Which tab is selected, shared by a [TabBar] and a [TabBarView].
class TabController extends ChangeNotifier {
  /// How many tabs.
  final int length;

  int _index;

  /// Creates a controller.
  TabController({required this.length, int initialIndex = 0})
    : _index = initialIndex;

  /// The selected tab.
  int get index => _index;

  set index(int value) {
    final clamped = value.clamp(0, length - 1);
    if (clamped == _index) return;
    _index = clamped;
    notifyListeners();
  }

  /// Selects tab [value] (no animation in a terminal).
  void animateTo(int value) => index = value;
}

/// Makes a [TabController] for the [TabBar] and [TabBarView] below it.
class DefaultTabController extends StatefulWidget {
  /// How many tabs.
  final int length;

  /// The first selected tab.
  final int initialIndex;

  /// The child.
  final Widget child;

  /// Creates a default tab controller.
  const DefaultTabController({
    super.key,
    required this.length,
    this.initialIndex = 0,
    required this.child,
  });

  /// The nearest controller above [context].
  static TabController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TabScope>()?.controller;

  /// The nearest controller above [context].
  static TabController of(BuildContext context) => maybeOf(context)!;

  @override
  State<DefaultTabController> createState() => _DefaultTabControllerState();
}

class _DefaultTabControllerState extends State<DefaultTabController> {
  late final TabController _controller = TabController(
    length: widget.length,
    initialIndex: widget.initialIndex,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _TabScope(controller: _controller, child: widget.child);
}

class _TabScope extends InheritedWidget {
  final TabController controller;

  const _TabScope({required this.controller, required super.child});

  @override
  bool updateShouldNotify(_TabScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// One tab's label.
class Tab extends StatelessWidget {
  /// The text.
  final String? text;

  /// A label widget instead of [text].
  final Widget? child;

  /// Creates a tab.
  const Tab({super.key, this.text, this.child});

  @override
  Widget build(BuildContext context) =>
      child ?? Text(text ?? '', softWrap: false);
}

/// A row of tabs. Click one, or focus the bar and use ←/→.
class TabBar extends StatelessWidget {
  /// The tabs (usually [Tab]s).
  final List<Widget> tabs;

  /// The selection; the [DefaultTabController] above when null.
  final TabController? controller;

  /// Called with the index of a tab when it is chosen.
  final ValueChanged<int>? onTap;

  /// Creates a tab bar.
  const TabBar({super.key, required this.tabs, this.controller, this.onTap});

  @override
  Widget build(BuildContext context) {
    final control = controller ?? DefaultTabController.of(context);
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: control,
      builder: (context, _) {
        void select(int i) {
          control.index = i;
          onTap?.call(i);
        }

        return Focus(
          onKeyEvent: (node, event) {
            if (event.isKey(LogicalKeyboardKey.arrowLeft)) {
              select((control.index - 1) % tabs.length);

              return KeyEventResult.handled;
            }
            if (event.isKey(LogicalKeyboardKey.arrowRight)) {
              select((control.index + 1) % tabs.length);

              return KeyEventResult.handled;
            }

            return KeyEventResult.ignored;
          },
          canRequestFocus: false,
          skipTraversal: true,
          child: Container(
            color: theme.bar,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Pressable(
                    onPressed: () => select(i),
                    builder: (context, focused) {
                      final selected = i == control.index;

                      return Container(
                        color: selected ? theme.primary : null,
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            color: selected ? theme.onPrimary : theme.onBar,
                            fontWeight: selected ? FontWeight.bold : null,
                            decoration: focused
                                ? TextDecoration.underline
                                : null,
                          ),
                          child: tabs[i],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows the child for the selected tab. The others keep their state.
class TabBarView extends StatelessWidget {
  /// One child per tab.
  final List<Widget> children;

  /// The selection; the [DefaultTabController] above when null.
  final TabController? controller;

  /// Creates a tab view.
  const TabBarView({super.key, required this.children, this.controller});

  @override
  Widget build(BuildContext context) {
    final control = controller ?? DefaultTabController.of(context);

    return ListenableBuilder(
      listenable: control,
      builder: (context, _) =>
          IndexedStack(index: control.index, children: children),
    );
  }
}

/// Shows only the child at [index]; the others stay alive, hidden.
class IndexedStack extends StatelessWidget {
  /// Which child to show.
  final int index;

  /// The children.
  final List<Widget> children;

  /// Creates an indexed stack.
  const IndexedStack({
    super.key,
    required this.index,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < children.length; i++)
        Offstage(offstage: i != index, child: children[i]),
    ],
  );
}
