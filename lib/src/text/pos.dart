/// Places and ranges in the script text.
library;

/// A place in the text: a line and an offset (UTF-16 code units) in it.
class Pos implements Comparable<Pos> {
  /// Creates a place. Both numbers count from 0.
  /// Pos
  /// Pos
  /// Pos
  const Pos(this.line, this.column);

  /// The line, counting from 0.
  final int line;

  /// The offset in the line.
  final int column;

  @override
  int compareTo(Pos other) =>
      line != other.line ? line - other.line : column - other.column;

  /// Whether this comes before [other].
  bool operator <(Pos other) => compareTo(other) < 0;

  /// Whether this is [other] or comes before it.
  bool operator <=(Pos other) => compareTo(other) <= 0;

  /// Whether this comes after [other].
  bool operator >(Pos other) => compareTo(other) > 0;

  /// Whether this comes after or at [other].
  bool operator >=(Pos other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is Pos && other.line == line && other.column == column;

  @override
  int get hashCode => Object.hash(line, column);

  @override
  String toString() => 'Pos($line, $column)';
}

/// A stretch of text from [start] up to [end].
class Span {
  /// Creates a span.
  /// Span
  /// Span
  /// Span
  const Span(this.start, this.end);

  /// Where it starts.
  final Pos start;

  /// Where it ends (the place just after its last character).
  final Pos end;
}

/// A selection: [anchor] is where it started, [cursor] where it ends.
class Selection {
  /// Creates a selection.
  /// Selection
  /// Selection
  /// Selection
  const Selection(this.anchor, this.cursor);

  /// An empty selection at [pos].
  const Selection.at(Pos pos) : anchor = pos, cursor = pos;

  /// Where the selection started.
  final Pos anchor;

  /// Where the cursor is.
  final Pos cursor;
}
