/// How a multi-line TextField reacts to typing, Enter, Backspace and Tab,
/// for editors that want more than plain typing (closing brackets, smart
/// indents).
library;

import 'package:flutter_tui/src/material/text_editing_controller.dart';
import 'package:flutter_tui/src/text/document.dart';
import 'package:flutter_tui/src/text/pos.dart';

/// Changes how a multi-line TextField edits. Each method gets the key's
/// edit first: make the edit on the controller and give back true, or give
/// back false for the field's own behaviour.
///
/// The field doesn't ask for keys that arrive in a burst (pasted text, see
/// `KeyEvent.isBurst`).
abstract class TextEditingBehavior {
  /// Lets subclasses be `const`.
  const TextEditingBehavior();

  /// Typing [char].
  bool insertCharacter(TextEditingController controller, String char) =>
      false;

  /// Enter.
  bool insertNewline(TextEditingController controller) => false;

  /// Backspace (without Ctrl).
  bool deleteBackward(TextEditingController controller) => false;

  /// Tab, or Shift+Tab with [outdent].
  bool indent(TextEditingController controller, {required bool outdent}) =>
      false;
}

/// Code editing: brackets and quotes close themselves, Enter keeps the
/// indent and opens `{}` blocks, Backspace deletes an empty pair, and Tab
/// indents (Shift+Tab outdents) the selected lines.
class CodeEditingBehavior extends TextEditingBehavior {
  /// What one level of indent is.
  final String indentText;

  /// Whether brackets and quotes close themselves.
  final bool closePairs;

  /// Each opening character and the one that closes it.
  final Map<String, String> pairs;

  /// Creates the behaviour.
  const CodeEditingBehavior({
    this.indentText = '  ',
    this.closePairs = true,
    this.pairs = defaultPairs,
  });

  /// `()`, `[]`, `{}`, `""` and `''`.
  static const Map<String, String> defaultPairs = {
    '(': ')',
    '[': ']',
    '{': '}',
    '"': '"',
    "'": "'",
  };

  /// The characters that can follow the cursor when a pair is closed.
  static const String _closeBefore = ')]},;:';

  bool _isQuote(String char) => char == '"' || char == "'";

  static bool _isLetterOrDigit(String char) =>
      RegExp('[A-Za-z0-9]').hasMatch(char);

  /// Whether typing [opener] at [column] of [line] should add its closer.
  bool shouldAutoClose(String line, int column, String opener) {
    if (column < line.length) {
      final next = line[column];
      if (next.trim().isNotEmpty && !_closeBefore.contains(next)) {
        return false;
      }
    }
    // A quote right after a letter is an apostrophe, like in `don't`.
    if (_isQuote(opener) && column > 0 && _isLetterOrDigit(line[column - 1])) {
      return false;
    }

    return true;
  }

  /// Whether [column] of [line] is between an empty pair, like `(|)`.
  bool isInsideEmptyPair(String line, int column) {
    if (column == 0 || column >= line.length) return false;

    return pairs[line[column - 1]] == line[column];
  }

  @override
  bool insertCharacter(TextEditingController controller, String char) {
    final c = controller;
    if (!closePairs) return false;
    final at = c.cursor;
    final line = c.document.lines[at.line];
    if (c.hasSelection && pairs.containsKey(char)) {
      _wrapSelection(c, char);

      return true;
    }
    if (c.hasSelection) return false;
    final isCloser = pairs.containsValue(char);
    if (isCloser && at.column < line.length && line[at.column] == char) {
      c.moveCursor(Pos(at.line, at.column + 1));

      return true;
    }
    if (pairs.containsKey(char) && shouldAutoClose(line, at.column, char)) {
      c.replaceSelection('$char${pairs[char]}', mergeKey: TYPING_KEY);
      c.moveCursor(Pos(at.line, at.column + 1));

      return true;
    }

    return false;
  }

  void _wrapSelection(TextEditingController controller, String opener) {
    final c = controller;
    final (start, end) = c.selectionRange;
    final cursorAtEnd = c.cursor == end;
    c.group(() {
      // The end first, so the start doesn't move.
      c.document
        ..edit(end, end, pairs[opener]!)
        ..edit(start, start, opener);
    });
    final newStart = Pos(start.line, start.column + 1);
    final newEnd = end.line == start.line
        ? Pos(end.line, end.column + 1)
        : end;
    if (cursorAtEnd) {
      c.select(newStart, newEnd);
    } else {
      c.select(newEnd, newStart);
    }
  }

  @override
  bool insertNewline(TextEditingController controller) {
    final c = controller;
    final at = c.cursor;
    final line = c.document.lines[at.line];
    final indent = RegExp(r'^[ \t]*').firstMatch(line)![0]!;
    final kept = indent.substring(0, at.column < indent.length ? at.column : indent.length);
    final between =
        !c.hasSelection &&
        isInsideEmptyPair(line, at.column) &&
        !_isQuote(line[at.column - 1]);
    if (between) {
      c.replaceSelection('\n$kept$indentText\n$kept');
      c.moveCursor(Pos(at.line + 1, kept.length + indentText.length));

      return true;
    }
    c.replaceSelection('\n$kept');

    return true;
  }

  @override
  bool deleteBackward(TextEditingController controller) {
    final c = controller;
    if (!closePairs || c.hasSelection) return false;
    final at = c.cursor;
    final line = c.document.lines[at.line];
    if (!isInsideEmptyPair(line, at.column)) return false;
    c.edit(
      Pos(at.line, at.column - 1),
      Pos(at.line, at.column + 1),
      '',
      mergeKey: BACKSPACE_KEY,
    );

    return true;
  }

  @override
  bool indent(TextEditingController controller, {required bool outdent}) {
    final c = controller;
    final (start, end) = c.selectionRange;
    if (outdent || start.line != end.line) {
      c.indentLines(indent: indentText, outdent: outdent);
    } else {
      c.replaceSelection(indentText);
    }

    return true;
  }
}
