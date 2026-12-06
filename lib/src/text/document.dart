/// The script's lines of text, with undo.
///
/// Both the code pane and the controls change the script through
/// [Document.edit], so they share one undo history.
library;

import 'package:flutter_tui/src/text/pos.dart';

/// How long edits with the same merge key keep joining one undo step.
const Duration _MERGE_WINDOW = Duration(seconds: 2);

/// The merge key for typing text.
const String TYPING_KEY = 'typing';

/// The merge key for Backspace.
const String BACKSPACE_KEY = 'backspace';

/// The merge key for Delete.
const String DELETE_KEY = 'delete';

/// One change: at [start], [removed] was taken out and [inserted] put in.
class _Edit {
  _Edit(this.start, this.removed, this.inserted);

  final Pos start;
  final String removed;
  final String inserted;
}

/// One undo step: the edits it undoes, and the selection before and after.
class _Step {
  _Step(this.id, this.mergeKey, this.before, this.after);

  final int id;
  final String? mergeKey;
  final Selection before;
  Selection after;
  DateTime time = DateTime.now();
  final List<_Edit> edits = <_Edit>[];
}

/// The lines of text, kept without line endings, plus the undo history.
///
/// Every change is saved as an edit (where it was, the text taken out and
/// the text put in), so undo can put the old text back. Edits are grouped
/// into steps, so typing a word or dragging a slider undoes in one go.
class Document {
  /// The lines. Change them only through [edit].
  final List<String> lines = <String>[''];

  final List<_Step> _undo = <_Step>[];
  final List<_Step> _redo = <_Step>[];
  int _nextId = 1;
  int _savedId = 0;
  int _groupDepth = 0;
  _Step? _group;

  /// Goes up on every change, so anything worked out from the text knows
  /// when to refresh.
  int version = 0;

  /// How many lines there are.
  int get lineCount => lines.length;

  /// The whole text, lines joined with `\n`.
  String get text => lines.join('\n');

  /// The very end of the text.
  Pos get end => Pos(lines.length - 1, lines.last.length);

  /// Whether there is something to undo.
  bool get canUndo => _undo.isNotEmpty;

  /// Whether there is something to redo.
  bool get canRedo => _redo.isNotEmpty;

  int get _stateId => _undo.isEmpty ? 0 : _undo.last.id;

  /// Whether there are changes since the last save or load.
  bool get modified => _stateId != _savedId;

  /// Remembers the current text as saved.
  void markSaved() => _savedId = _stateId;

  /// Flags the text as unsaved, like a new script that has no file yet.
  void markModified() => _savedId = -1;

  /// Replaces everything with [text] and forgets the undo history.
  void load(String text) {
    version++;
    lines
      ..clear()
      ..addAll(normalizeNewlines(text).split('\n'));
    _undo.clear();
    _redo.clear();
    _savedId = 0;
  }

  /// [pos] moved inside the text.
  Pos clamp(Pos pos) {
    final int line = pos.line.clamp(0, lines.length - 1);

    return Pos(line, pos.column.clamp(0, lines[line].length));
  }

  /// The text between [a] and [b], in either order.
  String textBetween(Pos a, Pos b) {
    final Pos start = a <= b ? a : b;
    final Pos end = a <= b ? b : a;
    if (start.line == end.line) {
      return lines[start.line].substring(start.column, end.column);
    }
    final List<String> parts = <String>[
      lines[start.line].substring(start.column),
      ...lines.sublist(start.line + 1, end.line),
      lines[end.line].substring(0, end.column),
    ];

    return parts.join('\n');
  }

  /// Replaces the text from [start] to [end] with [text]. Gives back the
  /// place just after the new text.
  ///
  /// [before] is the selection undo brings back. Edits in a row with the
  /// same [mergeKey] are undone together.
  Pos edit(
    Pos start,
    Pos end,
    String text, {
    Selection? before,
    String? mergeKey,
  }) {
    // The two ends may come in either order, like a selection made
    // backwards.
    if (end < start) {
      return edit(end, start, text, before: before, mergeKey: mergeKey);
    }
    final String inserted = normalizeNewlines(text);
    final String removed = textBetween(start, end);
    if (removed == inserted) return end;

    final Pos after = _apply(start, end, inserted);
    _redo.clear();
    final _Edit change = _Edit(start, removed, inserted);
    final _Step step = _stepFor(
      mergeKey,
      before ?? Selection.at(start),
      change,
    );
    step.edits.add(change);
    step.after = Selection.at(after);
    step.time = DateTime.now();

    return after;
  }

  /// Runs [change] so every edit in it is undone as one step.
  void group(Selection before, void Function() change) {
    _groupDepth++;
    if (_groupDepth == 1) _group = null;
    _groupBefore = before;
    try {
      change();
    } finally {
      _groupDepth--;
      if (_groupDepth == 0) _group = null;
    }
  }

  Selection? _groupBefore;

  /// The undo step the next edit belongs to.
  _Step _stepFor(String? mergeKey, Selection before, _Edit change) {
    final _Step? open = _group;
    if (_groupDepth > 0 && open != null) return open;
    if (_groupDepth == 0 && _undo.isNotEmpty) {
      final _Step last = _undo.last;
      if (_canMerge(last, mergeKey, change)) return last;
    }
    final Selection start = _groupDepth > 0 ? _groupBefore ?? before : before;
    final _Step step = _Step(_nextId, mergeKey, start, start);
    _nextId++;
    _undo.add(step);
    if (_groupDepth > 0) _group = step;

    return step;
  }

  bool _canMerge(_Step last, String? mergeKey, _Edit change) {
    if (mergeKey == null || last.mergeKey != mergeKey) return false;
    if (last.id == _savedId) return false;
    if (DateTime.now().difference(last.time) > _MERGE_WINDOW) return false;
    final _Edit previous = last.edits.last;
    switch (mergeKey) {
      case TYPING_KEY:
        if (change.removed.isNotEmpty || change.inserted.contains('\n')) {
          return false;
        }
        if (previous.inserted.endsWith('\n')) return false;
        if (change.start != _after(previous.start, previous.inserted)) {
          return false;
        }

        // A space after a word starts a new undo step.
        final bool isSpace = change.inserted == ' ' || change.inserted == '\t';
        final bool wasSpace =
            previous.inserted.endsWith(' ') || previous.inserted.endsWith('\t');

        return !isSpace || wasSpace;
      case BACKSPACE_KEY:
        return _after(change.start, change.removed) == previous.start;
      case DELETE_KEY:
        return change.start == previous.start;
      default:
        return true;
    }
  }

  /// Undoes the last step. Gives back the selection to restore.
  Selection? undo() {
    if (_undo.isEmpty) return null;
    final _Step step = _undo.removeLast();
    for (final _Edit edit in step.edits.reversed) {
      _apply(edit.start, _after(edit.start, edit.inserted), edit.removed);
    }
    _redo.add(step);

    return step.before;
  }

  /// Redoes the last undone step. Gives back the selection to restore.
  Selection? redo() {
    if (_redo.isEmpty) return null;
    final _Step step = _redo.removeLast();
    for (final _Edit edit in step.edits) {
      _apply(edit.start, _after(edit.start, edit.removed), edit.inserted);
    }
    _undo.add(step);

    return step.after;
  }

  Pos _apply(Pos start, Pos end, String text) {
    version++;
    final String head = lines[start.line].substring(0, start.column);
    final String tail = lines[end.line].substring(end.column);
    final List<String> parts = text.split('\n');
    final int lastLength = parts.last.length;
    final int endColumn = parts.length == 1
        ? head.length + lastLength
        : lastLength;
    parts[0] = head + parts[0];
    parts[parts.length - 1] = parts.last + tail;
    lines.replaceRange(start.line, end.line + 1, parts);

    return Pos(start.line + parts.length - 1, endColumn);
  }

  /// Where [text] ends if it starts at [start].
  static Pos _after(Pos start, String text) {
    final int newline = text.lastIndexOf('\n');
    if (newline == -1) return Pos(start.line, start.column + text.length);

    return Pos(
      start.line + '\n'.allMatches(text).length,
      text.length - newline - 1,
    );
  }
}

/// [text] with every CR LF and lone CR turned into LF.
String normalizeNewlines(String text) =>
    text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
