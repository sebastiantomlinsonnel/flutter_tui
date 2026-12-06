/// An off-screen grid of cells, so the app never flickers.
library;

import 'dart:math' as math;

import 'package:cmdline/ansi_constants.dart';
import 'package:cmdline/cmdline.dart' hide Key, KeyPress, Terminal;
import 'package:flutter_tui/src/terminal/text_width.dart';

/// An off-screen grid of cells, drawn to the terminal one changed row at a
/// time so the app never flickers.
class Screen {
  /// How many columns there are.
  int width = 0;

  /// How many rows there are.
  int height = 0;

  /// Colours under everything that is drawn, like the background of a
  /// dialog.
  String base = '';

  /// What each cell shows. '' marks the right half of a wide character.
  List<List<String>> _chars = [];

  /// The escape codes (colours and styles) for each cell.
  List<List<String>> _styles = [];

  /// The rows as last sent to the terminal.
  List<String?> _shown = [];

  /// Makes the grid [newWidth] by [newHeight] and blanks it.
  void resize(int newWidth, int newHeight) {
    width = math.max(newWidth, 1);
    height = math.max(newHeight, 1);
    _chars = List.generate(height, (_) => List.filled(width, ' '));
    _styles = List.generate(height, (_) => List.filled(width, ''));
    _shown = List.filled(height, null);
  }

  /// The characters on each row, without styles.
  List<String> get rows => [for (final row in _chars) row.join()];

  /// What cell [row], [col] shows: '' for the right half of a wide
  /// character, and a space when off the screen.
  String glyphAt(int row, int col) =>
      row < 0 || row >= height || col < 0 || col >= width
      ? ' '
      : _chars[row][col];

  /// Forgets what is on the terminal, so the next [flush] redraws it all.
  void invalidate() => _shown.fillRange(0, _shown.length, null);

  /// Blanks every cell.
  void clear() {
    for (var r = 0; r < height; r++) {
      _chars[r].fillRange(0, width, ' ');
      _styles[r].fillRange(0, width, '');
    }
  }

  /// Puts one cluster ([glyph], [cellWidth] columns wide) at [row], [col].
  /// Anything off the screen is skipped.
  void put(int row, int col, String glyph, int cellWidth, String style) {
    if (row < 0 || row >= height || col < 0 || col >= width) return;
    // A wide character with no room for its right half becomes a space.
    if (cellWidth == 2 && col + 1 >= width) {
      glyph = ' ';
      cellWidth = 1;
    }
    final chars = _chars[row];
    // Writing over half of a wide character blanks its other half.
    if (chars[col] == '' && col > 0) chars[col - 1] = ' ';
    if (col + 1 < width && chars[col + 1] == '') chars[col + 1] = ' ';
    chars[col] = glyph;
    _styles[row][col] = '$base$style';
    if (cellWidth == 2) {
      if (col + 2 < width && chars[col + 2] == '') chars[col + 2] = ' ';
      chars[col + 1] = '';
      _styles[row][col + 1] = '$base$style';
    }
  }

  /// Writes [text] from [col] and gives back the column after it.
  ///
  /// Nothing is drawn at or past [limit] (the screen edge by default).
  int write(int row, int col, String text, String style, {int? limit}) {
    final end = math.min(limit ?? width, width);
    for (final cluster in clustersOf(text)) {
      final w = clusterWidth(cluster);
      if (col + w > end) break;
      put(row, col, displayGlyph(cluster), w, style);
      col += w;
    }

    return col;
  }

  /// Fills [count] cells from [col] with [char] in [style].
  void fill(int row, int col, int count, String style, [String char = ' ']) {
    final end = math.min(col + count, width);
    for (var x = math.max(col, 0); x < end; x++) {
      put(row, x, char, 1, style);
    }
  }

  /// Adds the escape codes that bring the terminal up to date to [out].
  void flush(StringBuffer out) {
    for (var r = 0; r < height; r++) {
      final text = _rowText(r);
      if (text == _shown[r]) continue;
      out
        ..write(cursorTo(r + 1, 1))
        ..write(text);
      _shown[r] = text;
    }
  }

  String _rowText(int r) {
    final out = StringBuffer(RESET);
    var current = '';
    // Writing the bottom-right cell can make some consoles scroll, so the
    // last row stops one short and is finished by "clear to end of line",
    // which paints the rest in the current background.
    final lastRow = r == height - 1;
    final stop = lastRow ? width - 1 : width;
    for (var c = 0; c < stop; c++) {
      final glyph = _chars[r][c];
      if (glyph.isEmpty) continue;
      final style = _styles[r][c];
      if (style != current) {
        out
          ..write(RESET)
          ..write(style);
        current = style;
      }
      out.write(glyph);
    }
    if (lastRow) {
      final style = _styles[r][width - 1];
      if (style != current) {
        out
          ..write(RESET)
          ..write(style);
      }
      out.write(CLEAR_TO_LINE_END);
    }
    out.write(RESET);

    return out.toString();
  }
}
