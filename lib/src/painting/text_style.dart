/// How text looks: colours, weight, italics and lines.
library;

import 'package:cmdline/ansi_constants.dart'
    show BOLD, DIM, INVERSE, ITALIC, STRIKETHROUGH, UNDERLINE;
import 'package:flutter_tui/src/painting/ansi.dart';
import 'package:flutter_tui/src/painting/color.dart';

/// How heavy text is. Terminals only have three: [light] (dim), [normal]
/// and [bold]; the numbered weights map onto those.
class FontWeight {
  /// 100 to 900, like CSS.
  final int value;

  const FontWeight._(this.value);

  /// Weight 100: thin; drawn dim.
  static const FontWeight w100 = FontWeight._(100);

  /// Weight 200: extra-light; drawn dim.
  static const FontWeight w200 = FontWeight._(200);

  /// Weight 300: light; drawn dim.
  static const FontWeight w300 = FontWeight._(300);

  /// Weight 400: normal.
  static const FontWeight w400 = FontWeight._(400);

  /// Weight 500: medium; drawn normal.
  static const FontWeight w500 = FontWeight._(500);

  /// Weight 600: semi-bold; drawn bold.
  static const FontWeight w600 = FontWeight._(600);

  /// Weight 700: bold.
  static const FontWeight w700 = FontWeight._(700);

  /// Weight 800: extra-bold; drawn bold.
  static const FontWeight w800 = FontWeight._(800);

  /// Weight 900: black; drawn bold.
  static const FontWeight w900 = FontWeight._(900);

  /// Dim text.
  static const FontWeight light = w300;

  /// Ordinary text.
  static const FontWeight normal = w400;

  /// Bold text.
  static const FontWeight bold = w700;

  bool get _isBold => value >= 600;

  bool get _isDim => value <= 300;

  @override
  bool operator ==(Object other) => other is FontWeight && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Upright or slanted text.
enum FontStyle {
  /// Upright.
  normal,

  /// Slanted.
  italic,
}

/// Lines drawn with text. Combine them with [TextDecoration.combine].
class TextDecoration {
  final int _mask;

  const TextDecoration._(this._mask);

  /// Combines several decorations.
  factory TextDecoration.combine(List<TextDecoration> decorations) =>
      TextDecoration._(decorations.fold(0, (mask, d) => mask | d._mask));

  /// No lines.
  static const TextDecoration none = TextDecoration._(0);

  /// A line under the text.
  static const TextDecoration underline = TextDecoration._(1);

  /// A line through the text.
  static const TextDecoration lineThrough = TextDecoration._(2);

  /// Whether every line in [other] is in this one.
  bool contains(TextDecoration other) => _mask & other._mask == other._mask;

  @override
  bool operator ==(Object other) =>
      other is TextDecoration && other._mask == _mask;

  @override
  int get hashCode => _mask.hashCode;
}

/// How a piece of text is drawn. Anything left null is taken from the
/// style underneath (see [merge] and `DefaultTextStyle`).
class TextStyle {
  /// The text colour.
  final Color? color;

  /// The colour behind the text. When null, whatever is already painted
  /// underneath shows through.
  final Color? backgroundColor;

  /// Bold, normal or light (dim).
  final FontWeight? fontWeight;

  /// Upright or italic.
  final FontStyle? fontStyle;

  /// Underline and/or strike-through.
  final TextDecoration? decoration;

  /// Swaps the text and background colours (a terminal speciality).
  final bool? inverse;

  /// Creates a style.
  const TextStyle({
    this.color,
    this.backgroundColor,
    this.fontWeight,
    this.fontStyle,
    this.decoration,
    this.inverse,
  });

  /// The style that terminal escape codes switch to, like
  /// `TextStyle.fromAnsi('\x1b[1;31m')` for bold red.
  factory TextStyle.fromAnsi(String codes) => parseAnsiStyle(codes);

  /// A style that changes nothing.
  static const TextStyle none = TextStyle();

  static final Map<TextStyle, String> _codes = {};

  /// This style, with anything [other] sets taking priority.
  TextStyle merge(TextStyle? other) {
    if (other == null) return this;

    return TextStyle(
      color: other.color ?? color,
      backgroundColor: other.backgroundColor ?? backgroundColor,
      fontWeight: other.fontWeight ?? fontWeight,
      fontStyle: other.fontStyle ?? fontStyle,
      decoration: other.decoration ?? decoration,
      inverse: other.inverse ?? inverse,
    );
  }

  /// A copy with some parts changed.
  TextStyle copyWith({
    Color? color,
    Color? backgroundColor,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    bool? inverse,
  }) => TextStyle(
    color: color ?? this.color,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    fontWeight: fontWeight ?? this.fontWeight,
    fontStyle: fontStyle ?? this.fontStyle,
    decoration: decoration ?? this.decoration,
    inverse: inverse ?? this.inverse,
  );

  /// The escape codes that switch the terminal to this style.
  String get ansi => _codes[this] ??= _buildAnsi();

  String _buildAnsi() {
    final out = StringBuffer();
    if (color != null) out.write(color!.fg);
    if (backgroundColor != null) out.write(backgroundColor!.bg);
    final weight = fontWeight;
    if (weight != null && weight._isBold) out.write(BOLD);
    if (weight != null && weight._isDim) out.write(DIM);
    if (fontStyle == FontStyle.italic) out.write(ITALIC);
    final lines = decoration;
    if (lines != null && lines.contains(TextDecoration.underline)) {
      out.write(UNDERLINE);
    }
    if (lines != null && lines.contains(TextDecoration.lineThrough)) {
      out.write(STRIKETHROUGH);
    }
    if (inverse ?? false) out.write(INVERSE);

    return out.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is TextStyle &&
      other.color == color &&
      other.backgroundColor == backgroundColor &&
      other.fontWeight == fontWeight &&
      other.fontStyle == fontStyle &&
      other.decoration == decoration &&
      other.inverse == inverse;

  @override
  int get hashCode => Object.hash(
    color,
    backgroundColor,
    fontWeight,
    fontStyle,
    decoration,
    inverse,
  );
}

/// A run of text with a style, and more runs inside it, like Flutter's
/// `TextSpan`. Children inherit this span's style.
class TextSpan {
  /// The text of this run (may be null if it only has children).
  final String? text;

  /// The style for this run and its children.
  final TextStyle? style;

  /// Runs that follow [text], inheriting [style].
  final List<TextSpan>? children;

  /// Creates a span.
  const TextSpan({this.text, this.style, this.children});

  /// Text that holds terminal colour codes, as styled runs. Other escape
  /// codes are dropped.
  factory TextSpan.fromAnsi(String text, {TextStyle? style}) =>
      parseAnsiSpan(text, style: style);

  /// [text] with one escape string per UTF-16 unit in [styles] (the
  /// output of a character-by-character highlighter).
  factory TextSpan.fromCharStyles(
    String text,
    List<String> styles, {
    TextStyle? style,
  }) => spanFromCharStyles(text, styles, style: style);

  /// Calls [visitor] with each piece of text and its full style, in order.
  void visit(
    void Function(String text, TextStyle style) visitor, [
    TextStyle base = TextStyle.none,
  ]) {
    final merged = base.merge(style);
    final own = text;
    if (own != null && own.isNotEmpty) visitor(own, merged);
    for (final child in children ?? const <TextSpan>[]) {
      child.visit(visitor, merged);
    }
  }

  /// All the text, without styles.
  String toPlainText() {
    final out = StringBuffer();
    visit((text, _) => out.write(text));

    return out.toString();
  }
}
