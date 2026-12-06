/// Text input: TextField, from a one-line box to a full code editor with
/// word wrap, line numbers, markers and suggestions.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/text_editing_behavior.dart';
import 'package:flutter_tui/src/material/text_editing_controller.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/terminal/text_width.dart';
import 'package:flutter_tui/src/text/completion.dart';
import 'package:flutter_tui/src/text/document.dart';
import 'package:flutter_tui/src/text/pos.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/binding.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/gestures.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/overlay.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

export 'package:flutter_tui/src/material/text_editing_behavior.dart';
export 'package:flutter_tui/src/material/text_editing_controller.dart'
    show TextEditingController;

/// Labels and hints for a [TextField].
class InputDecoration {
  /// A label shown to the left of the field.
  final String? labelText;

  /// How wide the label column is (the label's own width when null).
  final int? labelWidth;

  /// Grey text shown while the field is empty.
  final String? hintText;

  /// Whether to give the field the theme's field background.
  final bool filled;

  /// Creates a decoration.
  const InputDecoration({
    this.labelText,
    this.labelWidth,
    this.hintText,
    this.filled = true,
  });
}

/// Extra looks for one line of a multi-line [TextField]: a [marker] in the
/// gutter (like `✗` for a problem), a [background], and a style for its
/// line number.
class LineDecoration {
  /// One character shown just left of the text.
  final String? marker;

  /// The marker's style.
  final TextStyle? markerStyle;

  /// The background of the whole line.
  final Color? background;

  /// The style of the line number.
  final TextStyle? numberStyle;

  /// Creates a line decoration.
  const LineDecoration({
    this.marker,
    this.markerStyle,
    this.background,
    this.numberStyle,
  });
}

/// Gives the decoration for [line], or null for none.
typedef LineDecorationBuilder = LineDecoration? Function(int line);

/// Gives what can be typed at [at], or null for nothing.
typedef CompletionBuilder = Completion? Function(Pos at);

/// A text box. One line by default; set [maxLines] to null for a
/// multi-line editor (with [showLineNumbers] it makes a code editor).
///
/// Keys: arrows (Shift selects, Ctrl jumps words), Home/End, PgUp/PgDn,
/// Backspace/Delete (Ctrl for words), Ctrl+A select all, Ctrl+C/X/V copy,
/// cut and paste, Ctrl+Z/Y undo and redo. The mouse places the cursor,
/// drags to select, double-clicks to select a word and triple-clicks to
/// select a line.
///
/// For code, add an [editingBehavior] (like [CodeEditingBehavior]) and
/// [completions] for a suggestion list under the cursor (Ctrl+Space opens
/// it; ↑/↓ pick, Tab or Enter take one, Esc closes).
///
/// ```dart
/// final name = TextEditingController();
/// TextField(controller: name, decoration: const InputDecoration(labelText: 'Name'))
/// ```
class TextField extends StatefulWidget {
  /// The text; one is made for you when null.
  final TextEditingController? controller;

  /// The focus node.
  final FocusNode? focusNode;

  /// Label and hint.
  final InputDecoration decoration;

  /// The text style.
  final TextStyle? style;

  /// Shows `•` instead of the text, for passwords.
  final bool obscureText;

  /// How many rows: 1 for a one-line box, null to fill the room given.
  final int? maxLines;

  /// Whether the text can't be changed.
  final bool readOnly;

  /// Whether to take the focus when first shown.
  final bool autofocus;

  /// Called after each change, with the new text.
  final ValueChanged<String>? onChanged;

  /// Called when Enter is pressed in a one-line box.
  final ValueChanged<String>? onSubmitted;

  /// Whether to show line numbers (multi-line).
  final bool showLineNumbers;

  /// What Tab types in a multi-line editor; null lets Tab move the focus.
  /// Ignored when an [editingBehavior] handles Tab.
  final String? tabText;

  /// Gets keys before the field does.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// Whether long lines wrap onto more rows (multi-line).
  final bool wordWrap;

  /// How many columns apart tab stops are.
  final int tabSize;

  /// Markers and backgrounds for lines (multi-line).
  final LineDecorationBuilder? lineDecorations;

  /// Whether the cursor's line gets a background (when nothing is
  /// selected).
  final bool highlightCurrentLine;

  /// Whether leading spaces show indent guides, every [indentSize]
  /// columns.
  final bool indentGuides;

  /// How wide one indent is, for [indentGuides].
  final int indentSize;

  /// Changes how typing, Enter, Backspace and Tab edit (multi-line).
  final TextEditingBehavior? editingBehavior;

  /// What can be typed at the cursor, for the suggestion list.
  final CompletionBuilder? completions;

  /// Whether the suggestion list opens by itself while typing (after two
  /// characters of a word, or right after a `.`).
  final bool autoSuggest;

  /// Creates a text field.
  const TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.style,
    this.obscureText = false,
    this.maxLines = 1,
    this.readOnly = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.showLineNumbers = false,
    this.tabText = '\t',
    this.onKeyEvent,
    this.wordWrap = false,
    this.tabSize = TAB_SIZE,
    this.lineDecorations,
    this.highlightCurrentLine = false,
    this.indentGuides = false,
    this.indentSize = 4,
    this.editingBehavior,
    this.completions,
    this.autoSuggest = true,
  });

  @override
  State<TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<TextField> {
  TextEditingController? _ownController;
  FocusNode? _ownNode;
  _RenderEditable? _render;
  int? _goalX;

  int _clickUnit = 1;
  (Pos, Pos)? _clickRange;

  Completion? _completion;
  int _picked = 0;
  OverlayEntry? _popup;
  Pos? _suggestedAt;
  bool _suggestForced = false;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  bool get _multiline => widget.maxLines != 1;

  @override
  void initState() {
    super.initState();
    _node
      ..onPaste = _paste
      ..addListener(_focusChanged);
    _controller.attachSuggestions(_suggestFromController, _refresh);
  }

  void _focusChanged() {
    if (!_node.hasFocus) _closeSuggestions();
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(TextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.focusNode ?? _ownNode;
    if (!identical(old, _node)) old?.removeListener(_focusChanged);
    _node
      ..onPaste = _paste
      ..removeListener(_focusChanged)
      ..addListener(_focusChanged);
    final oldController = oldWidget.controller ?? _ownController;
    if (!identical(oldController, _controller)) {
      oldController?.attachSuggestions(null, null);
      _closeSuggestions();
    }
    _controller.attachSuggestions(_suggestFromController, _refresh);
    _popup?.markNeedsBuild();
  }

  @override
  void dispose() {
    _closeSuggestions();
    _node.removeListener(_focusChanged);
    _controller.attachSuggestions(null, null);
    _ownController?.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _changed(String before) {
    final now = _controller.text;
    if (now != before) widget.onChanged?.call(now);
  }

  void _edit(void Function(TextEditingController c) change) {
    if (widget.readOnly) return;
    final before = _controller.text;
    change(_controller);
    _goalX = null;
    _changed(before);
  }

  void _paste(String text) {
    final clean = normalizeNewlines(text);
    _closeSuggestions();
    _edit((c) => c.insert(_multiline ? clean : clean.replaceAll('\n', ' ')));
  }

  Future<void> _pasteFromClipboard() async {
    final binding = TuiBinding.maybeInstance;
    if (binding == null) return;
    final text = await binding.clipboard.read();
    if (mounted) _paste(text);
  }

  void _copy(String text) => TuiBinding.maybeInstance?.clipboard.write(text);

  // ------------------------------------------------------------ suggestions

  bool _suggestFromController({required bool force}) => _suggest(force: force);

  bool _suggest({required bool force}) {
    final get = widget.completions;
    if (get == null) return false;
    final at = _controller.cursor;
    _suggestedAt = at;
    _suggestForced = force;
    final found = get(at);
    if (found == null || found.suggestions.isEmpty) {
      _closeSuggestions();

      return false;
    }
    final typed = at.column - found.start;
    final line = _controller.document.lines[at.line];
    final afterDot =
        found.start > 0 &&
        found.start <= line.length &&
        line[found.start - 1] == '.';
    if (!force && typed < 2 && !afterDot) {
      _closeSuggestions();

      return false;
    }
    final before = _completion;
    final kept = before != null && before.suggestions.isNotEmpty
        ? before
              .suggestions[_picked.clamp(0, before.suggestions.length - 1)]
              .text
        : null;
    _completion = found;
    final again = found.suggestions.indexWhere((s) => s.text == kept);
    _picked = again < 0 ? 0 : again;
    final popup = _popup;
    if (popup != null && popup.mounted) {
      popup.markNeedsBuild();
    } else {
      final overlay = Overlay.maybeOf(context);
      if (overlay == null) return true;
      final entry = OverlayEntry(builder: _buildPopup);
      _popup = entry;
      overlay.insert(entry);
    }

    return true;
  }

  void _refresh() {
    if (_controller.cursor != _suggestedAt) return;
    _suggest(force: _suggestForced);
  }

  void _closeSuggestions() {
    _completion = null;
    _popup?.remove();
    _popup = null;
  }

  void _movePick(int step) {
    final count = _completion?.suggestions.length ?? 0;
    if (count == 0) return;
    _picked = (_picked + step) % count;
    if (_picked < 0) _picked += count;
    _popup?.markNeedsBuild();
  }

  void _accept(int index) {
    final found = _completion;
    if (found == null || index >= found.suggestions.length) return;
    final at = _controller.cursor;
    final start = Pos(at.line, math.min(found.start, at.column));
    _closeSuggestions();
    _edit((c) => c.edit(start, at, found.suggestions[index].text));
  }

  Widget _buildPopup(BuildContext context) {
    final found = _completion;
    final render = _render;
    if (found == null || render == null) return const SizedBox.shrink();

    return _SuggestionPopup(
      render: render,
      completion: found,
      picked: _picked,
      shift: _controller.cursor.column - found.start,
      onPick: _accept,
      onWheel: _movePick,
    );
  }

  KeyEventResult? _onSuggestionKey(KeyEvent event) {
    if (_completion == null) return null;
    if (event.isControlPressed || event.isAltPressed) return null;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp && !event.isShiftPressed) {
      _movePick(-1);
    } else if (key == LogicalKeyboardKey.arrowDown && !event.isShiftPressed) {
      _movePick(1);
    } else if (key == LogicalKeyboardKey.escape) {
      _closeSuggestions();
    } else if ((key == LogicalKeyboardKey.tab && !event.isShiftPressed) ||
        (key == LogicalKeyboardKey.enter && !event.isShiftPressed)) {
      _accept(_picked);
    } else {
      return null;
    }

    return KeyEventResult.handled;
  }

  // ------------------------------------------------------------ keys

  int get _pageRows => _render?.pageRows ?? 1;

  Pos _rowMove(Pos at, int rows) {
    final render = _render;
    if (render == null) return at;
    final x = _goalX ??= render.xInRow(at);

    return render.moveRows(at, rows, x);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final extra = widget.onKeyEvent?.call(node, event);
    if (extra != null && extra != KeyEventResult.ignored) return extra;
    final popupKey = _onSuggestionKey(event);
    if (popupKey != null) return popupKey;

    final result = _handleKey(event);
    if (result == KeyEventResult.handled && widget.completions != null) {
      final typed =
          event.character != null || event.isKey(LogicalKeyboardKey.backspace);
      final forced = event.isKey(LogicalKeyboardKey.space, control: true);
      if (forced) {
        // _handleKey already asked.
      } else if (typed &&
          widget.autoSuggest &&
          !event.isBurst &&
          !widget.readOnly) {
        _suggest(force: false);
      } else {
        _closeSuggestions();
      }
    }

    return result;
  }

  KeyEventResult _handleKey(KeyEvent event) {
    final c = _controller;
    final doc = c.document;
    final at = c.cursor;
    final shift = event.isShiftPressed;
    final ctrl = event.isControlPressed;
    final typed = event.character;
    final behavior = event.isBurst || !_multiline
        ? null
        : widget.editingBehavior;

    if (typed != null && !event.isAltPressed) {
      if (widget.readOnly) return KeyEventResult.ignored;
      _edit((c) {
        if (behavior == null || !behavior.insertCharacter(c, typed)) {
          c.insert(typed);
        }
      });

      return KeyEventResult.handled;
    }

    void move(Pos to, {bool keepGoal = false}) {
      if (!keepGoal) _goalX = null;
      c.moveCursor(to, extend: shift);
    }

    final key = event.logicalKey;
    if (ctrl && !event.isAltPressed) {
      if (key == LogicalKeyboardKey.space && widget.completions != null) {
        _suggest(force: true);

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyA) {
        c.selectAll();

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyC) {
        if (c.hasSelection) {
          _copy(c.selectedText);
        } else if (_multiline) {
          _copy('${doc.lines[at.line]}\n');
        } else {
          return KeyEventResult.ignored;
        }

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyX && !widget.readOnly) {
        if (c.hasSelection) {
          _copy(c.selectedText);
          _edit((c) => c.replaceSelection(''));
        } else if (_multiline) {
          _copy('${doc.lines[at.line]}\n');
          _edit((c) {
            c.selection = Selection(
              Pos(at.line, 0),
              at.line + 1 < doc.lineCount ? Pos(at.line + 1, 0) : doc.end,
            );
            c.replaceSelection('');
          });
        }

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyV && !widget.readOnly) {
        unawaited(_pasteFromClipboard());

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyZ && !widget.readOnly) {
        final before = c.text;
        if (shift ? c.redo() : c.undo()) _changed(before);

        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyY && !widget.readOnly) {
        final before = c.text;
        if (c.redo()) _changed(before);

        return KeyEventResult.handled;
      }
    }

    switch (key) {
      case LogicalKeyboardKey.enter when !_multiline:
        final submit = widget.onSubmitted;
        if (submit == null) return KeyEventResult.ignored;
        submit(c.text);
      case LogicalKeyboardKey.enter when !ctrl && !event.isAltPressed:
        if (widget.readOnly) return KeyEventResult.ignored;
        _edit((c) {
          if (behavior != null && behavior.insertNewline(c)) return;
          if (event.isBurst) {
            c.insert('\n');

            return;
          }
          final line = doc.lines[at.line];
          final indent = RegExp(r'^[ \t]*').firstMatch(line)![0]!;
          c.insert(
            '\n${indent.substring(0, math.min(indent.length, at.column))}',
          );
        });
      case LogicalKeyboardKey.tab when _multiline && !ctrl:
        if (widget.readOnly) return KeyEventResult.ignored;
        if (behavior != null) {
          var used = false;
          _edit((c) => used = behavior.indent(c, outdent: shift));
          if (used) return KeyEventResult.handled;
        }
        final tab = widget.tabText;
        if (tab == null || shift) return KeyEventResult.ignored;
        _edit((c) => c.insert(tab));
      case LogicalKeyboardKey.backspace:
        _edit((c) {
          final word = ctrl || event.isAltPressed;
          if (!word && behavior != null && behavior.deleteBackward(c)) return;
          c.deleteBackward(word: word);
        });
      case LogicalKeyboardKey.delete when !shift:
        _edit((c) => c.deleteForward(word: ctrl || event.isAltPressed));
      case LogicalKeyboardKey.arrowLeft:
        if (c.hasSelection && !shift) {
          final (start, _) = c.selectionRange;
          move(start);
        } else {
          move(ctrl ? c.wordBefore(at) : c.charBefore(at));
        }
      case LogicalKeyboardKey.arrowRight:
        if (c.hasSelection && !shift) {
          final (_, end) = c.selectionRange;
          move(end);
        } else {
          move(ctrl ? c.wordAfter(at) : c.charAfter(at));
        }
      case LogicalKeyboardKey.arrowUp when _multiline && ctrl:
        c.scrollBy(-1);
      case LogicalKeyboardKey.arrowDown when _multiline && ctrl:
        c.scrollBy(1);
      case LogicalKeyboardKey.arrowUp when _multiline:
        move(_rowMove(at, -1), keepGoal: true);
      case LogicalKeyboardKey.arrowDown when _multiline:
        move(_rowMove(at, 1), keepGoal: true);
      case LogicalKeyboardKey.pageUp when _multiline:
        c.scrollBy(-_pageRows);
        move(_rowMove(at, -_pageRows), keepGoal: true);
      case LogicalKeyboardKey.pageDown when _multiline:
        c.scrollBy(_pageRows);
        move(_rowMove(at, _pageRows), keepGoal: true);
      case LogicalKeyboardKey.home:
        if (ctrl) {
          move(const Pos(0, 0));
        } else {
          final (rowStart, _) = _render?.rowRangeAt(at) ?? (0, 0);
          if (rowStart > 0) {
            move(Pos(at.line, rowStart));
          } else {
            final line = doc.lines[at.line];
            final first = line.length - line.trimLeft().length;
            move(Pos(at.line, at.column == first ? 0 : first));
          }
        }
      case LogicalKeyboardKey.end:
        if (ctrl) {
          move(doc.end);
        } else {
          final line = doc.lines[at.line];
          final (_, rowEnd) = _render?.rowRangeAt(at) ?? (0, line.length);
          move(
            Pos(
              at.line,
              rowEnd < line.length ? prevBoundary(line, rowEnd) : line.length,
            ),
          );
        }
      default:
        return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  // ------------------------------------------------------------ mouse

  void _pointerDown(PointerEvent event) {
    if (event.button != 0) return;
    _node.requestFocus();
    _closeSuggestions();
    final render = _render;
    if (render == null) return;
    _goalX = null;
    final c = _controller;
    final at = render.positionAt(render.globalToLocal(event.position));
    _clickUnit = math.min(event.clicks, 3);
    if (_clickUnit >= 3) {
      c.selectLineAt(at.line);
    } else if (_clickUnit == 2) {
      c.selectWordAt(at);
    } else {
      c.moveCursor(at, extend: event.shift);
    }
    _clickRange = c.selectionRange;
  }

  void _pointerMove(PointerEvent event) {
    final render = _render;
    final range = _clickRange;
    if (render == null || range == null) return;
    final c = _controller;
    final at = render.positionAt(render.globalToLocal(event.position));
    if (_clickUnit == 1) {
      c.moveCursor(at, extend: true);

      return;
    }
    final (Pos from, Pos to) = _clickUnit == 2
        ? c.wordAround(at)
        : (
            Pos(at.line, 0),
            at.line + 1 < c.document.lineCount
                ? Pos(at.line + 1, 0)
                : Pos(at.line, c.document.lines[at.line].length),
          );
    if (from < range.$1) {
      c.select(range.$2, from);
    } else {
      c.select(range.$1, to > range.$2 ? to : range.$2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final decoration = widget.decoration;
    final focused = _node.hasFocus;
    Widget field = Focus(
      focusNode: _node,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: Builder(
        builder: (context) {
          final hasFocus = Focus.of(context).hasFocus;

          return Listener(
            onPointerDown: _pointerDown,
            onPointerMove: _pointerMove,
            child: _Editable(
              controller: _controller,
              context: context,
              style: DefaultTextStyle.of(context)
                  .merge(
                    TextStyle(
                      color: theme.onField,
                      backgroundColor: decoration.filled ? theme.field : null,
                    ),
                  )
                  .merge(widget.style),
              focused: hasFocus,
              obscure: widget.obscureText,
              maxLines: widget.maxLines,
              hint: decoration.hintText,
              hintStyle: TextStyle(color: theme.muted),
              lineNumbers: widget.showLineNumbers,
              gutterStyle: TextStyle(color: theme.gutter),
              currentGutterStyle: TextStyle(color: theme.gutterCurrent),
              selectionStyle: TextStyle(
                backgroundColor: hasFocus
                    ? theme.selection
                    : theme.selectionInactive,
                color: hasFocus ? theme.onSelection : theme.onSelectionInactive,
              ),
              wordWrap: widget.wordWrap && _multiline,
              tabSize: widget.tabSize,
              decorations: widget.lineDecorations,
              currentLine: widget.highlightCurrentLine
                  ? theme.currentLine
                  : null,
              indentGuides: widget.indentGuides
                  ? TextStyle(color: theme.indentGuide)
                  : null,
              indentSize: widget.indentSize,
              onCreated: (render) => _render = render,
            ),
          );
        },
      ),
    );
    final label = decoration.labelText;
    if (label != null) {
      final width = decoration.labelWidth ?? textWidth(label) + 1;
      field = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: width,
            child: Text(
              label,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: focused ? theme.focus : null,
                fontWeight: focused ? FontWeight.bold : null,
              ),
            ),
          ),
          Expanded(child: field),
        ],
      );
    }

    return field;
  }
}

/// The display column of code unit [column] in [line] (tabs expanded).
int xOfColumn(String line, int column, {int tabSize = TAB_SIZE}) =>
    _xBetween(line, 0, column, tabSize);

/// The code unit in [line] at display column [x] (tabs expanded).
int columnAtX(String line, int x, {int tabSize = TAB_SIZE}) =>
    _columnAt(line, 0, line.length, x, tabSize);

int _xBetween(String line, int from, int to, int tabSize) {
  var x = 0;
  var at = from;
  for (final cluster in clustersOf(line.substring(from))) {
    if (at >= to) break;
    x += clusterWidthAt(cluster, x, tabSize: tabSize);
    at += cluster.length;
  }

  return x;
}

int _columnAt(String line, int from, int end, int x, int tabSize) {
  var used = 0;
  var at = from;
  for (final cluster in clustersOf(line.substring(from, end))) {
    final w = clusterWidthAt(cluster, used, tabSize: tabSize);
    if (used + w > x) {
      return x - used > w ~/ 2 ? at + cluster.length : at;
    }
    used += w;
    at += cluster.length;
  }

  return at;
}

/// Splits [line] into rows of at most [width] columns for word wrap, and
/// gives back where each row starts (the first is always 0). Rows break
/// after a space or tab when there is one; a word longer than a row is
/// broken wherever it has to be.
List<int> wrapLineStarts(String line, int width, {int tabSize = TAB_SIZE}) {
  if (width < 2 || line.isEmpty) return const [0];
  final starts = clusterStarts(line);
  final count = starts.length - 1;
  final rows = <int>[0];
  var rowStart = 0;
  var breakAt = -1;
  var x = 0;
  var i = 0;
  while (i < count) {
    final cluster = line.substring(starts[i], starts[i + 1]);
    final size = clusterWidthAt(cluster, x, tabSize: tabSize);
    if (x + size > width && i > rowStart) {
      final at = breakAt > rowStart ? breakAt : i;
      rows.add(starts[at]);
      rowStart = at;
      breakAt = -1;
      x = 0;
      i = at;
      continue;
    }
    x += size;
    i++;
    if (cluster == ' ' || cluster == '\t') breakAt = i;
  }

  return rows;
}

class _Editable extends LeafRenderObjectWidget {
  final TextEditingController controller;
  final BuildContext context;
  final TextStyle style;
  final bool focused;
  final bool obscure;
  final int? maxLines;
  final String? hint;
  final TextStyle hintStyle;
  final bool lineNumbers;
  final TextStyle gutterStyle;
  final TextStyle currentGutterStyle;
  final TextStyle selectionStyle;
  final bool wordWrap;
  final int tabSize;
  final LineDecorationBuilder? decorations;
  final Color? currentLine;
  final TextStyle? indentGuides;
  final int indentSize;
  final void Function(_RenderEditable render) onCreated;

  const _Editable({
    required this.controller,
    required this.context,
    required this.style,
    required this.focused,
    required this.obscure,
    required this.maxLines,
    required this.hint,
    required this.hintStyle,
    required this.lineNumbers,
    required this.gutterStyle,
    required this.currentGutterStyle,
    required this.selectionStyle,
    required this.wordWrap,
    required this.tabSize,
    required this.decorations,
    required this.currentLine,
    required this.indentGuides,
    required this.indentSize,
    required this.onCreated,
  });

  @override
  _RenderEditable createRenderObject(BuildContext context) {
    final render = _RenderEditable(controller);
    updateRenderObject(context, render);

    return render;
  }

  @override
  void updateRenderObject(BuildContext context, _RenderEditable renderObject) {
    renderObject
      ..controller = controller
      ..buildContext = this.context
      ..style = style
      ..focused = focused
      ..obscure = obscure
      ..maxLines = maxLines
      ..hint = hint
      ..hintStyle = hintStyle
      ..lineNumbers = lineNumbers
      ..gutterStyle = gutterStyle
      ..currentGutterStyle = currentGutterStyle
      ..selectionStyle = selectionStyle
      ..wordWrap = wordWrap
      ..tabSize = tabSize
      ..decorations = decorations
      ..currentLine = currentLine
      ..indentGuides = indentGuides
      ..indentSize = indentSize;
    onCreated(renderObject);
  }

  @override
  void didUnmountRenderObject(_RenderEditable renderObject) =>
      renderObject.controller = null;
}

class _RenderEditable extends RenderBox {
  TextEditingController? _controller;
  BuildContext? buildContext;
  TextStyle style = TextStyle.none;
  bool focused = false;
  bool obscure = false;
  int? maxLines = 1;
  String? hint;
  TextStyle hintStyle = TextStyle.none;
  bool lineNumbers = false;
  TextStyle gutterStyle = TextStyle.none;
  TextStyle currentGutterStyle = TextStyle.none;
  TextStyle selectionStyle = TextStyle.none;
  bool wordWrap = false;
  int tabSize = TAB_SIZE;
  LineDecorationBuilder? decorations;
  Color? currentLine;
  TextStyle? indentGuides;
  int indentSize = 4;

  int _topLine = 0;
  int _topRow = 0;
  int _left = 0;
  Selection? _followed;
  int _followedVersion = -1;
  int _followedWidth = -1;

  /// Where the caret was painted, inside this box.
  Offset? caretLocal;

  final Map<int, List<int>> _wraps = {};
  int _wrapVersion = -1;
  int _wrapWidth = -1;
  int _wrapTab = -1;

  _RenderEditable(TextEditingController controller) {
    this.controller = controller;
  }

  set controller(TextEditingController? value) {
    if (identical(value, _controller)) return;
    _controller?.removeListener(markNeedsPaint);
    _controller = value;
    value?.addListener(markNeedsPaint);
  }

  Document get _doc => _controller!.document;

  int get _gutter {
    if (lineNumbers) return math.max(3, '${_doc.lineCount}'.length) + 2;

    return decorations == null ? 0 : 2;
  }

  int get _textWidth => math.max(1, size.width - _gutter);

  int get _wrapColumns => math.max(2, _textWidth - 1);

  int get pageRows => math.max(1, size.height - 1);

  /// Where the caret is on screen, if it was painted.
  Offset? get caretGlobal {
    final local = caretLocal;

    return local == null ? null : localToGlobal(local);
  }

  // ------------------------------------------------------------ rows

  List<int> _rowStarts(int line) {
    if (!wordWrap) return const [0];
    final width = _wrapColumns;
    if (_doc.version != _wrapVersion ||
        width != _wrapWidth ||
        tabSize != _wrapTab) {
      _wraps.clear();
      _wrapVersion = _doc.version;
      _wrapWidth = width;
      _wrapTab = tabSize;
    }

    return _wraps[line] ??= wrapLineStarts(
      _doc.lines[line],
      width,
      tabSize: tabSize,
    );
  }

  int _rowOf(Pos p) {
    final starts = _rowStarts(p.line);
    var row = starts.length - 1;
    while (row > 0 && starts[row] > p.column) {
      row--;
    }

    return row;
  }

  (int, int) _rowRange(int line, int row) {
    final starts = _rowStarts(line);
    final end = row + 1 < starts.length
        ? starts[row + 1]
        : _doc.lines[line].length;

    return (starts[row], end);
  }

  /// The columns of the wrap row [at] is on.
  (int, int) rowRangeAt(Pos at) => _rowRange(at.line, _rowOf(at));

  /// The display column of [at] within its row.
  int xInRow(Pos at) {
    final (start, _) = rowRangeAt(at);

    return _xBetween(_doc.lines[at.line], start, at.column, tabSize);
  }

  /// Moves [delta] rows from ([line], [row]); gives back where it got to
  /// and how many rows it really moved.
  (int, int, int) _step(int line, int row, int delta) {
    if (!wordWrap) {
      final target = (line + delta).clamp(0, _doc.lineCount - 1);

      return (target, 0, (target - line).abs());
    }
    var moved = 0;
    while (delta > 0) {
      if (row + 1 < _rowStarts(line).length) {
        row++;
      } else if (line + 1 < _doc.lineCount) {
        line++;
        row = 0;
      } else {
        break;
      }
      delta--;
      moved++;
    }
    while (delta < 0) {
      if (row > 0) {
        row--;
      } else if (line > 0) {
        line--;
        row = _rowStarts(line).length - 1;
      } else {
        break;
      }
      delta++;
      moved++;
    }

    return (line, row, moved);
  }

  int _clampedColumn(String text, int line, int row, int column, int end) {
    if (row + 1 < _rowStarts(line).length && column >= end) {
      return prevBoundary(text, end);
    }

    return column;
  }

  /// Where the cursor goes moving [delta] rows from [at], keeping display
  /// column [goalX].
  Pos moveRows(Pos at, int delta, int goalX) {
    final (line, row, moved) = _step(at.line, _rowOf(at), delta);
    if (moved == 0 && delta != 0) {
      return delta < 0 ? const Pos(0, 0) : _doc.end;
    }
    final text = _doc.lines[line];
    final (start, end) = _rowRange(line, row);
    final column = _columnAt(text, start, end, goalX, tabSize);

    return Pos(line, _clampedColumn(text, line, row, column, end));
  }

  void _clampTop() {
    if (_topLine >= _doc.lineCount) {
      _topLine = _doc.lineCount - 1;
      _topRow = 0;
    }
    _topLine = math.max(0, _topLine);
    final rows = _rowStarts(_topLine).length;
    if (_topRow >= rows) _topRow = rows - 1;
  }

  void _scrollRows(int delta) {
    _clampTop();
    final (line, row, _) = _step(_topLine, _topRow, delta);
    _topLine = line;
    _topRow = row;
    if (delta > 0) {
      // Don't scroll past the point where the last row is at the bottom.
      final last = _doc.lineCount - 1;
      final (endLine, endRow, _) = _step(
        last,
        _rowStarts(last).length - 1,
        -(math.max(1, size.height) - 1),
      );
      if (_topLine > endLine || (_topLine == endLine && _topRow > endRow)) {
        _topLine = endLine;
        _topRow = endRow;
      }
    }
  }

  bool _isBefore(int l1, int r1, int l2, int r2) =>
      l1 < l2 || (l1 == l2 && r1 < r2);

  bool _isShown(int line, int row) {
    var l = _topLine;
    var r = _topRow;
    for (var i = 0; i < math.max(1, size.height); i++) {
      if (l == line && r == row) return true;
      final (nl, nr, moved) = _step(l, r, 1);
      if (moved == 0) return false;
      l = nl;
      r = nr;
    }

    return false;
  }

  @override
  void performLayout() {
    final rows = maxLines;
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : 20;
    size = Size(width, size.height);
    int height;
    if (rows != null) {
      height = rows;
    } else if (constraints.hasBoundedHeight) {
      height = constraints.maxHeight;
    } else if (_controller == null) {
      height = 1;
    } else {
      height = 0;
      for (var line = 0; line < _doc.lineCount; line++) {
        height += _rowStarts(line).length;
      }
    }
    size = constraints.constrain(Size(width, height));
    _follow();
  }

  /// Scrolls so the cursor can be seen when it or the text changed, and
  /// takes any scroll requests from the controller.
  void _follow() {
    final c = _controller;
    if (c == null) return;
    _clampTop();
    final scroll = c.takeScroll();
    if (scroll != 0) _scrollRows(scroll);
    final selection = c.selection;
    final reveal = c.takeReveal();
    if (reveal != null) {
      final (line, centre) = reveal;
      _topLine = line.clamp(0, _doc.lineCount - 1);
      _topRow = 0;
      if (centre) _scrollRows(-(size.height ~/ 2));
      _followed = selection;
      _followedVersion = _doc.version;
      _followedWidth = size.width;

      return;
    }
    if (identical(selection, _followed) &&
        _doc.version == _followedVersion &&
        size.width == _followedWidth) {
      return;
    }
    _followed = selection;
    _followedVersion = _doc.version;
    _followedWidth = size.width;
    final at = selection.cursor;
    final row = _rowOf(at);
    if (_isBefore(at.line, row, _topLine, _topRow)) {
      _topLine = at.line;
      _topRow = row;
    } else if (!_isShown(at.line, row)) {
      final (line, top, _) = _step(
        at.line,
        row,
        -(math.max(1, size.height) - 1),
      );
      _topLine = line;
      _topRow = top;
    }
    if (wordWrap) {
      _left = 0;
    } else {
      final x = xInRow(at);
      final cols = _textWidth;
      if (x < _left) _left = x;
      if (x >= _left + cols) _left = x - cols + 1;
    }
  }

  /// The text position under [local] (a point inside this box). Points
  /// above or below scroll one row that way, for drag selection.
  Pos positionAt(Offset local) {
    var dy = local.dy;
    if (maxLines != 1 && dy < 0) {
      _scrollRows(-1);
      dy = 0;
    } else if (maxLines != 1 && dy >= size.height) {
      _scrollRows(1);
      dy = size.height - 1;
    }
    _clampTop();
    final (line, row, moved) = _step(_topLine, _topRow, math.max(0, dy));
    if (moved < dy) return _doc.end;
    final text = _doc.lines[line];
    final (start, end) = _rowRange(line, row);
    final x = math.max(0, local.dx - _gutter + (wordWrap ? 0 : _left));
    final column = _columnAt(text, start, end, x, tabSize);

    return Pos(line, _clampedColumn(text, line, row, column, end));
  }

  @override
  bool handleEvent(PointerEvent event) {
    if (event.kind != PointerKind.scroll || maxLines == 1) return false;
    final line = _topLine;
    final row = _topRow;
    _scrollRows(event.scrollDelta * 3);

    return line != _topLine || row != _topRow;
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final c = _controller;
    final context = buildContext;
    caretLocal = null;
    if (c == null || context == null) return;
    _follow();
    final rect = Rect.fromOffsetSize(offset, size);
    canvas.fillRect(rect, style);
    final gutter = _gutter;
    final cols = _textWidth;
    final cursor = c.selection.cursor;
    final (start, end) = c.selectionRange;
    final selecting = start != end;
    final doc = _doc;
    final left = wordWrap ? 0 : _left;

    canvas.clipRect(rect, () {
      if (doc.lineCount == 1 && doc.lines.first.isEmpty && hint != null) {
        canvas.drawText(
          Offset(offset.dx + gutter, offset.dy),
          hint!,
          hintStyle,
        );
      }
      var line = _topLine;
      var row = _topRow;
      TextSpan? span;
      var spanLine = -1;
      for (var y = 0; y < size.height; y++) {
        if (line >= doc.lineCount) break;
        final text = doc.lines[line];
        final rowY = offset.dy + y;
        final deco = decorations?.call(line);
        final back =
            deco?.background ??
            (currentLine != null && !selecting && line == cursor.line
                ? currentLine
                : null);
        if (back != null) {
          canvas.fillRect(
            Rect.fromLTWH(offset.dx, rowY, size.width, 1),
            TextStyle(backgroundColor: back),
          );
        }
        if (gutter > 0 && row == 0) {
          if (lineNumbers) {
            canvas.drawText(
              Offset(offset.dx, rowY),
              '${line + 1}'.padLeft(gutter - 2),
              deco?.numberStyle ??
                  (line == cursor.line ? currentGutterStyle : gutterStyle),
            );
          }
          final marker = deco?.marker;
          if (marker != null) {
            canvas.drawText(
              Offset(offset.dx + gutter - 2, rowY),
              marker,
              deco?.markerStyle ?? gutterStyle,
            );
          }
        }
        if (spanLine != line) {
          spanLine = line;
          span = obscure
              ? TextSpan(text: '•' * text.length, style: style)
              : c.buildLineSpan(context, line, text, style);
        }
        final (rowStart, rowEnd) = _rowRange(line, row);
        final lastRow = rowEnd >= text.length;
        final guides = indentGuides;
        final indentEnd = guides == null
            ? 0
            : text.length - text.trimLeft().length;
        final textLeft = offset.dx + gutter;
        canvas.clipRect(Rect.fromLTWH(textLeft, rowY, cols, 1), () {
          var x = 0;
          var column = 0;
          span!.visit((piece, pieceStyle) {
            for (final cluster in clustersOf(piece)) {
              if (column >= rowStart && column < rowEnd) {
                final w = clusterWidthAt(cluster, x, tabSize: tabSize);
                final selected =
                    selecting &&
                    Pos(line, column) >= start &&
                    Pos(line, column) < end;
                var shown = cluster == '\t' ? ' ' * w : cluster;
                var cellStyle = pieceStyle;
                if (back != null &&
                    cellStyle.backgroundColor == style.backgroundColor) {
                  cellStyle = cellStyle.copyWith(backgroundColor: back);
                }
                if (guides != null && column < indentEnd && cluster == ' ') {
                  shown = x % indentSize == 0 ? '│' : '·';
                  cellStyle = cellStyle.merge(guides);
                }
                if (selected) cellStyle = cellStyle.merge(selectionStyle);
                canvas.drawText(
                  Offset(textLeft + x - left, rowY),
                  shown,
                  cellStyle,
                );
                x += w;
              }
              column += cluster.length;
            }
          }, style);
          // A selected line break shows as one selected cell.
          final lineEnd = Pos(line, text.length);
          if (lastRow && selecting && lineEnd >= start && lineEnd < end) {
            canvas.drawText(
              Offset(textLeft + x - left, rowY),
              ' ',
              style.merge(selectionStyle),
            );
          }
        });
        if (cursor.line == line && _rowOf(cursor) == row) {
          final x = _xBetween(text, rowStart, cursor.column, tabSize) - left;
          if (x >= 0 && x < cols + (wordWrap ? 1 : 0)) {
            caretLocal = Offset(gutter + x, y);
          }
        }
        if (row + 1 < _rowStarts(line).length) {
          row++;
        } else {
          line++;
          row = 0;
        }
      }
      final caret = caretLocal;
      if (focused && caret != null) canvas.setCaret(offset + caret);
    });
  }
}

/// The suggestion list under the cursor.
class _SuggestionPopup extends StatelessWidget {
  final _RenderEditable render;
  final Completion completion;
  final int picked;
  final int shift;
  final ValueChanged<int> onPick;
  final ValueChanged<int> onWheel;

  static const int _rows = 8;

  const _SuggestionPopup({
    required this.render,
    required this.completion,
    required this.picked,
    required this.shift,
    required this.onPick,
    required this.onWheel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final all = completion.suggestions;
    var longest = 0;
    var longestHelp = 0;
    for (final suggestion in all) {
      longest = math.max(longest, textWidth(suggestion.text));
      longestHelp = math.max(longestHelp, textWidth(suggestion.help));
    }
    final width = math.min(
      math.max(1, screen.width),
      (longest + longestHelp + 4).clamp(24, 60),
    );
    final textColumns = math.min(longest, width ~/ 2);
    final count = math.min(_rows, all.length);
    final top = (picked - count + 1)
        .clamp(0, math.max(0, all.length - count))
        .toInt();

    return _PopupAnchor(
      render: render,
      shift: shift,
      child: Listener(
        onPointerSignal: (event) => onWheel(event.scrollDelta.sign),
        child: SizedBox(
          width: width,
          height: count,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = top; i < top + count; i++)
                GestureDetector(
                  onTap: () => onPick(i),
                  child: Container(
                    color: i == picked ? theme.primary : theme.surface,
                    padding: const EdgeInsets.only(left: 1),
                    child: Row(
                      spacing: 1,
                      children: [
                        SizedBox(
                          width: textColumns,
                          child: Text(
                            all[i].text,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: i == picked
                                  ? theme.onPrimary
                                  : theme.onSurface,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            all[i].help,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: i == picked
                                  ? theme.onPrimary
                                  : theme.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Places its child under the editor's caret (or above it when there is
/// no room), and lets clicks elsewhere through.
class _PopupAnchor extends SingleChildRenderObjectWidget {
  final _RenderEditable render;
  final int shift;

  const _PopupAnchor({
    required this.render,
    required this.shift,
    required super.child,
  });

  @override
  _RenderPopupAnchor createRenderObject(BuildContext context) =>
      _RenderPopupAnchor(render, shift);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopupAnchor renderObject,
  ) {
    renderObject
      ..editable = render
      ..shift = shift;
  }
}

class _RenderPopupAnchor extends RenderBox with RenderObjectWithChildMixin {
  _RenderEditable editable;
  int shift;

  _RenderPopupAnchor(this.editable, this.shift);

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(BoxConstraints.loose(size));
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final popup = child;
    final caret = editable.caretGlobal;
    if (popup == null || caret == null || !editable.focused) return;
    final below = caret.dy + 1 + popup.size.height <= size.height;
    final top = below
        ? caret.dy + 1
        : math.max(0, caret.dy - popup.size.height);
    final left = (caret.dx - shift)
        .clamp(0, math.max(0, size.width - popup.size.width))
        .toInt();
    popup.parentData.offset = Offset(left, top) - offset;
    popup.paintAt(canvas, Offset(left, top));
  }

  @override
  bool hitTest(List<RenderObject> result, Offset position) {
    final popup = child;
    if (popup == null || !popup.hitTest(result, position)) return false;
    result.add(this);

    return true;
  }
}
