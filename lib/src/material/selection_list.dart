/// A focusable list with a picked row: the building block of pickers,
/// file lists, page lists and output panes.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/foundation/key.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/gestures.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// Builds row [index]; [selected] is the picked row and [focused] says
/// whether the list has the focus.
typedef SelectionItemBuilder =
    Widget Function(
      BuildContext context,
      int index,
      bool selected,
      bool focused,
    );

/// A list of one-row items with one picked row, moved with ↑/↓, PgUp/PgDn,
/// Home/End, the wheel or a click. Enter or a double-click activates the
/// picked row.
///
/// The parent owns [selected] and changes it in [onSelect], like a
/// controlled `Radio`. Rows are drawn by [itemBuilder]; [SelectionList.row]
/// gives the usual look.
///
/// ```dart
/// SelectionList(
///   itemCount: files.length,
///   selected: picked,
///   onSelect: (i) => setState(() => picked = i),
///   onActivate: open,
///   itemBuilder: (context, i, selected, focused) =>
///       SelectionList.row(context, files[i], selected: selected, focused: focused),
/// )
/// ```
class SelectionList extends StatefulWidget {
  /// How many rows.
  final int itemCount;

  /// The picked row (-1 or anything out of range for none).
  final int selected;

  /// Called when the picked row should change.
  final ValueChanged<int>? onSelect;

  /// Called with the picked row on Enter or a double-click.
  final ValueChanged<int>? onActivate;

  /// Builds each row.
  final SelectionItemBuilder itemBuilder;

  /// Shown when there are no rows.
  final Widget? empty;

  /// The focus node.
  final FocusNode? focusNode;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Whether Tab skips it.
  final bool skipTraversal;

  /// Gets keys before the list does.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// The most rows it takes when its height isn't fixed by its parent.
  final int? maxHeight;

  /// The fewest rows it takes when its height isn't fixed.
  final int minHeight;

  /// Whether the wheel moves the picked row (otherwise it only scrolls).
  final bool wheelMovesSelection;

  /// Whether a single click activates (as well as picks) a row.
  final bool activateOnClick;

  /// Called when the focus comes or goes.
  final ValueChanged<bool>? onFocusChange;

  /// Creates a list.
  const SelectionList({
    super.key,
    required this.itemCount,
    required this.selected,
    required this.itemBuilder,
    this.onSelect,
    this.onActivate,
    this.empty,
    this.focusNode,
    this.autofocus = false,
    this.skipTraversal = false,
    this.onKeyEvent,
    this.maxHeight,
    this.minHeight = 1,
    this.wheelMovesSelection = true,
    this.activateOnClick = false,
    this.onFocusChange,
  });

  /// The usual row: [text] with a dim [detail] after it, highlighted when
  /// [selected] ([focused] picks the strong highlight).
  static Widget row(
    BuildContext context,
    String text, {
    String? detail,
    bool selected = false,
    bool focused = false,
    TextStyle? style,
    int? textWidth,
  }) {
    final theme = Theme.of(context);
    final back = selected
        ? (focused ? theme.primary : theme.selectionInactive)
        : null;
    final fore = selected
        ? (focused ? theme.onPrimary : theme.onSelectionInactive)
        : null;
    final main = Text(
      text,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: fore).merge(selected ? null : style),
    );

    return Container(
      color: back,
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Row(
        spacing: 2,
        children: [
          if (detail == null)
            Expanded(child: main)
          else if (textWidth != null)
            SizedBox(width: textWidth, child: main)
          else
            Flexible(flex: 2, child: main),
          if (detail != null)
            Expanded(
              child: Text(
                detail,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fore ?? theme.muted),
              ),
            ),
        ],
      ),
    );
  }

  @override
  State<SelectionList> createState() => _SelectionListState();
}

class _SelectionListState extends State<SelectionList> {
  FocusNode? _ownNode;
  int _top = 0;
  int _rows = 1;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  void _select(int index) {
    final count = widget.itemCount;
    if (count == 0) return;
    final picked = index.clamp(0, count - 1);
    if (picked != widget.selected) widget.onSelect?.call(picked);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final extra = widget.onKeyEvent?.call(node, event);
    if (extra != null && extra != KeyEventResult.ignored) return extra;
    if (event.isControlPressed || event.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final at = widget.selected;
    final page = math.max(1, _rows - 1);
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        if (at <= 0) return KeyEventResult.ignored;
        _select(at - 1);
      case LogicalKeyboardKey.arrowDown:
        if (at >= widget.itemCount - 1) return KeyEventResult.ignored;
        _select(at + 1);
      case LogicalKeyboardKey.pageUp:
        _select(at - page);
      case LogicalKeyboardKey.pageDown:
        _select(at + page);
      case LogicalKeyboardKey.home:
        _select(0);
      case LogicalKeyboardKey.end:
        _select(widget.itemCount - 1);
      case LogicalKeyboardKey.enter:
        final activate = widget.onActivate;
        if (activate == null || at < 0 || at >= widget.itemCount) {
          return KeyEventResult.ignored;
        }
        activate(at);
      default:
        return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  void _wheel(PointerEvent event) {
    if (widget.wheelMovesSelection) {
      _select(widget.selected + event.scrollDelta);
    } else {
      setState(() {
        _top = (_top + event.scrollDelta * 3).clamp(
          0,
          math.max(0, widget.itemCount - _rows),
        );
      });
    }
  }

  void _click(int index, PointerEvent event) {
    if (event.button != 0) return;
    _node.requestFocus();
    _select(index);
    if (event.clicks >= 2 || widget.activateOnClick) {
      widget.onActivate?.call(index);
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    autofocus: widget.autofocus,
    skipTraversal: widget.skipTraversal,
    onKeyEvent: _onKey,
    onFocusChange: (focused) {
      setState(() {});
      widget.onFocusChange?.call(focused);
    },
    child: LayoutBuilder(
      builder: (context, constraints) {
        final count = widget.itemCount;
        final rows = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : math.max(
                widget.minHeight,
                math.min(count, widget.maxHeight ?? count),
              );
        _rows = math.max(1, rows);
        if (count == 0) {
          return SizedBox(
            height: rows,
            child: widget.empty ?? const SizedBox.shrink(),
          );
        }
        final at = widget.selected;
        if (widget.wheelMovesSelection || at >= 0) {
          if (at >= 0 && at < _top) _top = at;
          if (at >= _top + _rows) _top = at - _rows + 1;
        }
        _top = _top.clamp(0, math.max(0, count - _rows));
        final focused = _node.hasFocus;

        return Listener(
          onPointerSignal: _wheel,
          child: SizedBox(
            height: rows,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = _top; i < math.min(count, _top + _rows); i++)
                  Listener(
                    key: ValueKey(i),
                    onPointerDown: (event) => _click(i, event),
                    child: SizedBox(
                      height: 1,
                      child: widget.itemBuilder(context, i, i == at, focused),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
