/// The text behind a TextField: a [Document] with undo, the selection,
/// and the edits editors need (find, replace, indent, comment).
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/terminal/text_width.dart';
import 'package:flutter_tui/src/text/document.dart';
import 'package:flutter_tui/src/text/pos.dart';
import 'package:flutter_tui/src/widgets/framework.dart';

/// The text in a TextField, with undo, and where the cursor and
/// selection are. Positions are [Pos]es (line and column).
///
/// For syntax highlighting, extend it and override [buildLineSpan]:
///
/// ```dart
/// class DartController extends TextEditingController {
///   @override
///   TextSpan buildLineSpan(BuildContext context, int line, String text, TextStyle style) =>
///       TextSpan(children: highlight(text), style: style);
/// }
/// ```
///
/// Several parts of an app can share one [document] (say a form that
/// writes into the text): make the controller with
/// [TextEditingController.fromDocument] and call [notifyChanged] after
/// editing the document directly.
class TextEditingController extends ChangeNotifier {
  /// The text, with undo and redo.
  final Document document;

  Selection _selection = const Selection.at(Pos(0, 0));
  int _checkedVersion = -1;

  /// Creates a controller holding [text], with the cursor at the end.
  TextEditingController({String text = ''}) : document = Document() {
    document.load(text);
    _selection = Selection.at(document.end);
    _checkedVersion = document.version;
  }

  /// Creates a controller over an existing [document], with the cursor at
  /// the start.
  TextEditingController.fromDocument(this.document);

  /// All the text.
  String get text => document.text;

  /// Replaces all the text (clearing undo), with the cursor at the end.
  set text(String value) {
    document.load(value);
    _selection = Selection.at(document.end);
    notifyListeners();
  }

  /// The selection; [Selection.cursor] is where the cursor is.
  Selection get selection {
    if (document.version != _checkedVersion) {
      // The document may have been edited from outside: keep the
      // selection inside it.
      _checkedVersion = document.version;
      _selection = Selection(
        document.clamp(_selection.anchor),
        document.clamp(_selection.cursor),
      );
    }

    return _selection;
  }

  set selection(Selection value) {
    _selection = Selection(
      document.clamp(value.anchor),
      document.clamp(value.cursor),
    );
    _checkedVersion = document.version;
    notifyListeners();
  }

  /// Where the cursor is.
  Pos get cursor => selection.cursor;

  /// Whether some text is selected.
  bool get hasSelection => selection.anchor != selection.cursor;

  /// The selected text.
  String get selectedText =>
      document.textBetween(selection.anchor, selection.cursor);

  /// The start and end of the selection, in text order.
  (Pos, Pos) get selectionRange {
    final s = selection;

    return s.anchor <= s.cursor ? (s.anchor, s.cursor) : (s.cursor, s.anchor);
  }

  /// Whether the text changed since [markSaved] (or since loading).
  bool get isModified => document.modified;

  /// Whether there is something to undo.
  bool get canUndo => document.canUndo;

  /// Whether there is something to redo.
  bool get canRedo => document.canRedo;

  /// Notes that the text was saved.
  void markSaved() {
    document.markSaved();
    notifyListeners();
  }

  /// Tells listeners the [document] was changed from outside.
  void notifyChanged() => notifyListeners();

  /// Empties the text.
  void clear() => text = '';

  /// Selects from [anchor] to [cursor].
  void select(Pos anchor, Pos cursor) => selection = Selection(anchor, cursor);

  /// Replaces [start]–[end] with [value] as one undo step, and puts the
  /// cursor after it.
  void edit(Pos start, Pos end, String value, {String? mergeKey}) {
    final after = document.edit(
      start,
      end,
      value,
      before: selection,
      mergeKey: mergeKey,
    );
    _selection = Selection.at(after);
    _checkedVersion = document.version;
    notifyListeners();
  }

  /// Makes several edits (with [Document.edit]) undo as one step. Set the
  /// selection afterwards if it should change.
  void group(void Function() change) {
    document.group(selection, change);
    selection = _selection;
  }

  /// Replaces the selection with [value] and puts the cursor after it.
  void replaceSelection(String value, {String? mergeKey}) {
    final (start, end) = selectionRange;
    edit(start, end, value, mergeKey: mergeKey);
  }

  /// Types [value] at the cursor (replacing any selection).
  void insert(String value) => replaceSelection(
    value,
    mergeKey: value.length == 1 && !hasSelection ? TYPING_KEY : null,
  );

  /// Deletes the selection, or what is before the cursor (a word with
  /// [word]).
  void deleteBackward({bool word = false}) {
    if (hasSelection) {
      replaceSelection('');

      return;
    }
    final at = cursor;
    final start = word ? wordBefore(at) : charBefore(at);
    if (start == at) return;
    edit(start, at, '', mergeKey: BACKSPACE_KEY);
  }

  /// Deletes the selection, or what is after the cursor (a word with
  /// [word]).
  void deleteForward({bool word = false}) {
    if (hasSelection) {
      replaceSelection('');

      return;
    }
    final at = cursor;
    final end = word ? wordAfter(at) : charAfter(at);
    if (end == at) return;
    edit(at, end, '', mergeKey: DELETE_KEY);
  }

  /// Undoes the last change; gives back whether there was one.
  bool undo() {
    final restored = document.undo();
    if (restored == null) return false;
    selection = restored;

    return true;
  }

  /// Redoes the last undone change; gives back whether there was one.
  bool redo() {
    final restored = document.redo();
    if (restored == null) return false;
    selection = restored;

    return true;
  }

  /// Selects all the text.
  void selectAll() => selection = Selection(const Pos(0, 0), document.end);

  /// Moves the cursor to [to], selecting from the old place with [extend].
  void moveCursor(Pos to, {bool extend = false}) =>
      selection = Selection(extend ? selection.anchor : to, to);

  /// How line [line] (whose text is [text]) is drawn. Override it for
  /// syntax highlighting; the spans' text must add up to [text].
  TextSpan buildLineSpan(
    BuildContext context,
    int line,
    String text,
    TextStyle style,
  ) => TextSpan(text: text, style: style);

  // ------------------------------------------------------------ places

  /// The place one character before [at] (the end of the line above at
  /// the start of a line).
  Pos charBefore(Pos at) {
    if (at.column > 0) {
      return Pos(at.line, prevBoundary(document.lines[at.line], at.column));
    }
    if (at.line == 0) return at;

    return Pos(at.line - 1, document.lines[at.line - 1].length);
  }

  /// The place one character after [at].
  Pos charAfter(Pos at) {
    final line = document.lines[at.line];
    if (at.column < line.length) {
      return Pos(at.line, nextBoundary(line, at.column));
    }
    if (at.line >= document.lineCount - 1) return at;

    return Pos(at.line + 1, 0);
  }

  static final RegExp _wordChar = RegExp('[A-Za-z0-9_]');

  /// Whether [char] belongs to a word (letters, digits and `_`).
  static bool isWordChar(String char) => _wordChar.hasMatch(char);

  /// The start of the word before [at] (Ctrl+Left).
  Pos wordBefore(Pos at) {
    if (at.column == 0) return charBefore(at);
    final line = document.lines[at.line];
    var i = at.column;
    while (i > 0 && line[i - 1] == ' ') {
      i--;
    }
    final word = i > 0 && isWordChar(line[i - 1]);
    while (i > 0 && line[i - 1] != ' ' && isWordChar(line[i - 1]) == word) {
      i--;
    }

    return Pos(at.line, i);
  }

  /// The end of the word after [at] (Ctrl+Right).
  Pos wordAfter(Pos at) {
    final line = document.lines[at.line];
    if (at.column >= line.length) return charAfter(at);
    var i = at.column;
    while (i < line.length && line[i] == ' ') {
      i++;
    }
    final word = i < line.length && isWordChar(line[i]);
    while (i < line.length && line[i] != ' ' && isWordChar(line[i]) == word) {
      i++;
    }

    return Pos(at.line, i);
  }

  /// The word (or run of other characters) around [at].
  (Pos, Pos) wordAround(Pos at) {
    final line = document.lines[at.line];
    if (line.isEmpty) return (at, at);
    final column = math.min(at.column, line.length - 1);
    final word = isWordChar(line[column]);
    final space = line[column] == ' ';
    bool same(String char) =>
        space ? char == ' ' : char != ' ' && isWordChar(char) == word;
    var start = column;
    while (start > 0 && same(line[start - 1])) {
      start--;
    }
    var end = column;
    while (end < line.length && same(line[end])) {
      end++;
    }

    return (Pos(at.line, start), Pos(at.line, end));
  }

  /// Selects the word under [at].
  void selectWordAt(Pos at) {
    final (start, end) = wordAround(at);
    select(start, end);
  }

  /// Selects line [line], with its line break.
  void selectLineAt(int line) {
    final next = line + 1 < document.lineCount
        ? Pos(line + 1, 0)
        : Pos(line, document.lines[line].length);
    select(Pos(line, 0), next);
  }

  // ------------------------------------------------------------ lines

  /// Indents the lines of the selection by [indent], or takes one
  /// [indent] off each with [outdent]. The whole lines end up selected.
  void indentLines({String indent = '  ', bool outdent = false}) {
    final (start, end) = selectionRange;
    final first = start.line;
    final last = end.line > first && end.column == 0 ? end.line - 1 : end.line;
    final lines = document.lines;
    document.group(selection, () {
      for (var line = first; line <= last; line++) {
        if (!outdent) {
          if (lines[line].isNotEmpty) {
            document.edit(Pos(line, 0), Pos(line, 0), indent);
          }
          continue;
        }
        final text = lines[line];
        var cut = 0;
        while (cut < indent.length &&
            cut < text.length &&
            (text[cut] == ' ' || text[cut] == '\t')) {
          if (text[cut] == '\t') {
            cut++;
            break;
          }
          cut++;
        }
        if (cut > 0) document.edit(Pos(line, 0), Pos(line, cut), '');
      }
    });
    selection = Selection(Pos(first, 0), Pos(last, lines[last].length));
  }

  /// Comments the selected lines out with [mark] (like `//`), or back in
  /// when they all are already.
  void toggleLineComment(String mark) {
    final (start, end) = selectionRange;
    final first = start.line;
    final last = end.line > first && end.column == 0 ? end.line - 1 : end.line;
    final lines = document.lines;
    var all = true;
    for (var line = first; line <= last; line++) {
      final text = lines[line].trimLeft();
      if (text.isNotEmpty && !text.startsWith(mark)) all = false;
    }
    document.group(selection, () {
      for (var line = first; line <= last; line++) {
        final text = lines[line];
        final at = text.length - text.trimLeft().length;
        if (!all) {
          if (text.trim().isEmpty) continue;
          document.edit(Pos(line, at), Pos(line, at), '$mark ');
        } else if (text.startsWith(mark, at)) {
          final cut = at + mark.length;
          final space = text.startsWith(' ', cut);
          document.edit(Pos(line, at), Pos(line, space ? cut + 1 : cut), '');
        }
      }
    });
    selection = Selection(
      document.clamp(selection.anchor),
      document.clamp(selection.cursor),
    );
  }

  // ------------------------------------------------------------ find

  /// Finds [query] after the selection (before it when not [forward]),
  /// going round the end when [wrap]; selects it and gives back whether
  /// it was found.
  bool find(
    String query, {
    bool matchCase = false,
    bool forward = true,
    bool wrap = true,
  }) {
    final found = search(
      query,
      matchCase: matchCase,
      forward: forward,
      wrap: wrap,
    );
    if (found == null) return false;
    select(found.$1, found.$2);
    revealLine(found.$1.line);

    return true;
  }

  /// Where [query] is next, without selecting it.
  (Pos, Pos)? search(
    String query, {
    bool matchCase = false,
    bool forward = true,
    bool wrap = true,
  }) {
    if (query.isEmpty || query.contains('\n')) return null;
    final lines = document.lines;
    final wanted = matchCase ? query : query.toLowerCase();
    String lineAt(int i) => matchCase ? lines[i] : lines[i].toLowerCase();
    final (start, end) = selectionRange;
    final count = lines.length;
    if (forward) {
      for (var step = 0; step <= count; step++) {
        if (!wrap && end.line + step >= count) break;
        final i = (end.line + step) % count;
        final from = step == 0 ? end.column : 0;
        final at = lineAt(i).indexOf(wanted, from);
        if (at >= 0 && !(step == count && at >= end.column)) {
          return (Pos(i, at), Pos(i, at + query.length));
        }
      }
    } else {
      for (var step = 0; step <= count; step++) {
        if (!wrap && start.line - step < 0) break;
        final i = ((start.line - step) % count + count) % count;
        final text = lineAt(i);
        final before = step == 0 ? start.column - query.length : text.length;
        if (before < 0) continue;
        final at = text.lastIndexOf(wanted, before);
        if (at >= 0) return (Pos(i, at), Pos(i, at + query.length));
      }
    }

    return null;
  }

  /// Replaces the selection with [replacement] if it is [query], then
  /// finds the next one. Gives back whether there was anything to do.
  bool replaceNext(String query, String replacement, {bool matchCase = false}) {
    if (query.isEmpty) return false;
    final picked = selectedText;
    final same = matchCase
        ? picked == query
        : picked.toLowerCase() == query.toLowerCase();
    if (same) replaceSelection(replacement);

    return find(query, matchCase: matchCase) || same;
  }

  /// Replaces every [query] with [replacement] as one undo step; gives back
  /// how many were replaced.
  int replaceAll(String query, String replacement, {bool matchCase = false}) {
    if (query.isEmpty) return 0;
    final pattern = RegExp(RegExp.escape(query), caseSensitive: matchCase);
    final before = text;
    final count = pattern.allMatches(before).length;
    if (count == 0) return 0;
    final after = before.replaceAll(pattern, replacement);
    final cursorAt = cursor;
    edit(const Pos(0, 0), document.end, after);
    moveCursor(document.clamp(cursorAt));

    return count;
  }

  // ------------------------------------------------------------ view

  int? _revealLine;
  bool _revealCentre = true;
  int _scrollRequest = 0;
  bool Function({required bool force})? _suggest;
  void Function()? _refreshSuggestions;

  /// Asks the field showing this text to scroll [line] into view (into
  /// the middle with [centre]).
  void revealLine(int line, {bool centre = true}) {
    _revealLine = line;
    _revealCentre = centre;
    notifyListeners();
  }

  /// Asks the field to scroll by [rows] without moving the cursor.
  void scrollBy(int rows) {
    _scrollRequest += rows;
    notifyListeners();
  }

  /// Opens the field's suggestion list (like Ctrl+Space does). Gives back
  /// whether there was anything to suggest.
  bool showSuggestions() => _suggest?.call(force: true) ?? false;

  /// Asks for suggestions again at the same place, for suggestions that
  /// arrive later (like a language server's). Does nothing once the cursor
  /// has moved on.
  void refreshSuggestions() => _refreshSuggestions?.call();
}

/// Parts of [TextEditingController] for the text field and editors in
/// this package.
extension TextEditingControllerInternals on TextEditingController {
  /// Takes the pending [TextEditingController.revealLine] request.
  (int, bool)? takeReveal() {
    final line = _revealLine;
    if (line == null) return null;
    _revealLine = null;

    return (line, _revealCentre);
  }

  /// Takes the pending [TextEditingController.scrollBy] request.
  int takeScroll() {
    final rows = _scrollRequest;
    _scrollRequest = 0;

    return rows;
  }

  /// Connects [TextEditingController.showSuggestions] to a field.
  void attachSuggestions(
    bool Function({required bool force})? suggest,
    void Function()? refresh,
  ) {
    _suggest = suggest;
    _refreshSuggestions = refresh;
  }
}
