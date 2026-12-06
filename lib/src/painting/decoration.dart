/// Borders and backgrounds for boxes.
library;

import 'package:cmdline/ansi_constants.dart' show BoxChars;
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';

/// Which line characters a border is drawn with.
enum BorderStyle {
  /// No border.
  none(null),

  /// `┌─┐` thin lines.
  light(BoxChars.light),

  /// `╭─╮` thin lines with round corners.
  rounded(BoxChars.rounded),

  /// `┏━┓` thick lines.
  heavy(BoxChars.heavy),

  /// `╔═╗` double lines.
  double(BoxChars.doubleLine),

  /// `+-+` plain ASCII, for terminals without box characters.
  ascii(BoxChars.ansi);

  /// The characters, or null for [none].
  final BoxChars? chars;

  const BorderStyle(this.chars);
}

/// A one-cell line around some or all sides of a box.
class Border {
  /// The line characters.
  final BorderStyle style;

  /// The line colour (the theme's border colour when null).
  final Color? color;

  /// Whether there is a line on top.
  final bool top;

  /// Whether there is a line on the left.
  final bool left;

  /// Whether there is a line on the right.
  final bool right;

  /// Whether there is a line on the bottom.
  final bool bottom;

  /// A border with the sides you choose (all of them by default).
  const Border({
    this.style = BorderStyle.rounded,
    this.color,
    this.top = true,
    this.left = true,
    this.right = true,
    this.bottom = true,
  });

  /// A line all the way round.
  const Border.all({this.style = BorderStyle.rounded, this.color})
    : top = true,
      left = true,
      right = true,
      bottom = true;

  /// Lines on only the sides you choose.
  const Border.only({
    this.style = BorderStyle.light,
    this.color,
    this.top = false,
    this.left = false,
    this.right = false,
    this.bottom = false,
  });

  /// The space the border takes on each side.
  EdgeInsets get dimensions => style == BorderStyle.none
      ? EdgeInsets.zero
      : EdgeInsets.fromLTRB(
          left ? 1 : 0,
          top ? 1 : 0,
          right ? 1 : 0,
          bottom ? 1 : 0,
        );

  @override
  bool operator ==(Object other) =>
      other is Border &&
      other.style == style &&
      other.color == color &&
      other.top == top &&
      other.left == left &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(style, color, top, left, right, bottom);
}

/// What to draw behind and around a box: a background [color], a [border],
/// and a [title] set into the top border line.
class BoxDecoration {
  /// The background colour.
  final Color? color;

  /// The line around the box.
  final Border? border;

  /// Text set into the top border, like `╭─ Title ───╮`.
  final String? title;

  /// How the title looks (bold by default).
  final TextStyle? titleStyle;

  /// Creates a decoration.
  const BoxDecoration({this.color, this.border, this.title, this.titleStyle});

  /// The space the border takes on each side.
  EdgeInsets get padding => border?.dimensions ?? EdgeInsets.zero;

  @override
  bool operator ==(Object other) =>
      other is BoxDecoration &&
      other.color == color &&
      other.border == border &&
      other.title == title &&
      other.titleStyle == titleStyle;

  @override
  int get hashCode => Object.hash(color, border, title, titleStyle);
}
