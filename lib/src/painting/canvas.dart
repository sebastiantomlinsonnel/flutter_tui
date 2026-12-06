/// Drawing text, boxes and colours into the off-screen [Screen].
library;

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/terminal/screen.dart';
import 'package:flutter_tui/src/terminal/text_width.dart';

/// What render objects paint on: a grid of cells with a clip rectangle.
///
/// Text drawn without a background keeps the background already painted
/// under it, so a `Text` inside a coloured `Container` looks right.
class Canvas {
  /// The grid this canvas draws into.
  final Screen screen;

  final List<TextStyle> _styles;
  Rect _clip;
  Offset _origin = Offset.zero;

  /// Where the terminal's blinking cursor should go after this frame, if
  /// anywhere (set by focused text fields).
  Offset? caret;

  /// A canvas over [screen], which it blanks first.
  Canvas(this.screen)
    : _styles = List.filled(screen.width * screen.height, TextStyle.none),
      _clip = Rect.fromLTWH(0, 0, screen.width, screen.height) {
    screen.clear();
  }

  /// Columns.
  int get width => screen.width;

  /// Rows.
  int get height => screen.height;

  /// The area drawing is limited to.
  Rect get clip => _clip;

  /// Runs [paint] with everything drawn moved by [by], so it can draw from
  /// (0, 0). Used by `CustomPaint`.
  void translate(Offset by, void Function() paint) {
    final saved = _origin;
    _origin = _origin + by;
    try {
      paint();
    } finally {
      _origin = saved;
    }
  }

  /// Runs [paint] with drawing limited to [rect] (inside the current clip).
  void clipRect(Rect rect, void Function() paint) {
    final saved = _clip;
    _clip = _clip.intersect(rect.shift(_origin));
    try {
      if (!_clip.isEmpty) paint();
    } finally {
      _clip = saved;
    }
  }

  /// The style already painted at [x], [y].
  TextStyle styleAt(int localX, int localY) {
    final x = localX + _origin.dx;
    final y = localY + _origin.dy;

    return x < 0 || y < 0 || x >= width || y >= height
        ? TextStyle.none
        : _styles[y * width + x];
  }

  void _put(int x, int y, String glyph, int cellWidth, TextStyle style) {
    if (!_clip.contains(Offset(x, y))) return;
    var glyphWidth = cellWidth;
    var shown = glyph;
    if (glyphWidth == 2 && x + 1 >= _clip.right) {
      shown = ' ';
      glyphWidth = 1;
    }
    final index = y * width + x;
    final under = _styles[index].backgroundColor;
    final effective = under == null || style.backgroundColor != null
        ? style
        : style.copyWith(backgroundColor: under);
    _styles[index] = effective;
    if (glyphWidth == 2) _styles[index + 1] = effective;
    screen.put(y, x, shown, glyphWidth, effective.ansi);
  }

  /// Draws [text] on one row starting at [at], and gives back the column
  /// after it. Tabs reach the next tab stop; nothing wraps.
  int drawText(Offset local, String text, [TextStyle style = TextStyle.none]) {
    final at = local + _origin;
    var x = at.dx;
    final y = at.dy;
    if (y < _clip.top || y >= _clip.bottom) return local.dx + textWidth(text);
    for (final cluster in clustersOf(text)) {
      if (cluster == '\n') continue;
      if (cluster == '\t') {
        final size = clusterWidthAt(cluster, x - at.dx);
        for (var i = 0; i < size; i++) {
          _put(x + i, y, ' ', 1, style);
        }
        x += size;
        continue;
      }
      final size = clusterWidth(cluster);
      if (x + size > _clip.left) _put(x, y, displayGlyph(cluster), size, style);
      x += size;
      if (x >= _clip.right) break;
    }

    return x - _origin.dx;
  }

  /// Draws every run of [span] on one row, and gives back the column after.
  int drawSpan(Offset at, TextSpan span, [TextStyle base = TextStyle.none]) {
    var x = at.dx;
    span.visit((text, style) {
      x = drawText(Offset(x, at.dy), text, style);
    }, base);

    return x;
  }

  /// Fills [rect] with [char] in [style].
  void fillRect(Rect rect, TextStyle style, [String char = ' ']) {
    final area = rect.shift(_origin).intersect(_clip);
    for (var y = area.top; y < area.bottom; y++) {
      for (var x = area.left; x < area.right; x++) {
        _put(x, y, char, 1, style);
      }
    }
  }

  /// Paints [rect]'s background [color], blanking it.
  void drawBackground(Rect rect, Color color) =>
      fillRect(rect, TextStyle(backgroundColor: color));

  /// Changes the look of what is already drawn in [rect], keeping the text:
  /// [overlay] is merged over each cell's style. Used for selections and
  /// for dimming what is behind a dialog.
  void restyle(Rect rect, TextStyle overlay) {
    final area = rect.shift(_origin).intersect(_clip);
    for (var y = area.top; y < area.bottom; y++) {
      for (var x = area.left; x < area.right; x++) {
        final glyph = screen.glyphAt(y, x);
        if (glyph.isEmpty) continue;
        final index = y * width + x;
        final style = _styles[index].merge(overlay);
        _styles[index] = style;
        final size = clusterWidth(glyph);
        if (size == 2 && x + 1 < width) _styles[index + 1] = style;
        screen.put(y, x, glyph, size, style.ansi);
      }
    }
  }

  /// Draws [border] around the inside edge of [rect], with an optional
  /// [title] in the top line.
  void drawBorder(
    Rect local,
    Border border,
    TextStyle style, {
    String? title,
    TextStyle? titleStyle,
  }) {
    final chars = border.style.chars;
    if (chars == null || local.isEmpty) return;
    final rect = local.shift(_origin);
    final right = rect.right - 1;
    final bottom = rect.bottom - 1;
    for (var x = rect.left; x <= right; x++) {
      if (border.top) _put(x, rect.top, chars.horizontal, 1, style);
      if (border.bottom) _put(x, bottom, chars.horizontal, 1, style);
    }
    for (var y = rect.top; y <= bottom; y++) {
      if (border.left) _put(rect.left, y, chars.vertical, 1, style);
      if (border.right) _put(right, y, chars.vertical, 1, style);
    }
    if (border.top && border.left) {
      _put(rect.left, rect.top, chars.topLeft, 1, style);
    }
    if (border.top && border.right) {
      _put(right, rect.top, chars.topRight, 1, style);
    }
    if (border.bottom && border.left) {
      _put(rect.left, bottom, chars.bottomLeft, 1, style);
    }
    if (border.bottom && border.right) {
      _put(right, bottom, chars.bottomRight, 1, style);
    }
    if (title != null && title.isNotEmpty && border.top && rect.width > 4) {
      final room = rect.width - 4;
      clipRect(
        Rect.fromLTWH(local.left + 1, local.top, local.width - 2, 1),
        () {
          drawText(
            Offset(local.left + 2, local.top),
            ' ${fitText(title, room - 2)} ',
            style.merge(titleStyle),
          );
        },
      );
    }
  }

  /// Puts the terminal cursor at [at] after this frame, if it is visible.
  void setCaret(Offset local) {
    final at = local + _origin;
    if (_clip.contains(at)) caret = at;
  }
}
