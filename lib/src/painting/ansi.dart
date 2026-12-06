/// Reading terminal escape codes (SGR) back into [TextStyle]s, so text
/// coloured for a plain terminal — a highlighter's output, or what a
/// process prints — can be shown in widgets.
library;

import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';

final RegExp _sgr = RegExp(r'\x1b\[([0-9;:]*)m');
final RegExp _otherEscape = RegExp(
  r'\x1b(\[[0-9;?]*[A-Za-ln-z@]|\][^\x07\x1b]*(\x07|\x1b\\)|[()][0-9A-B])',
);
final Map<String, TextStyle> _cache = {};

/// The style that [codes] (one or more SGR escapes, like `'\x1b[1;31m'`)
/// switch to, starting from plain text.
TextStyle parseAnsiStyle(String codes) =>
    _cache[codes] ??= _apply(_MutableStyle(), codes).toStyle();

_MutableStyle _apply(_MutableStyle style, String codes) {
  for (final match in _sgr.allMatches(codes)) {
    style.applyParams(match[1]!);
  }

  return style;
}

/// Splits [text], which may hold SGR escapes, into styled runs. Other
/// escape codes (cursor moves, titles) are dropped.
TextSpan parseAnsiSpan(String text, {TextStyle? style}) {
  final clean = text.contains('\x1b')
      ? text.replaceAll(_otherEscape, '')
      : text;
  if (!clean.contains('\x1b[')) return TextSpan(text: clean, style: style);
  final children = <TextSpan>[];
  final current = _MutableStyle();
  var at = 0;
  for (final match in _sgr.allMatches(clean)) {
    if (match.start > at) {
      children.add(
        TextSpan(
          text: clean.substring(at, match.start),
          style: current.toStyle(),
        ),
      );
    }
    current.applyParams(match[1]!);
    at = match.end;
  }
  if (at < clean.length) {
    children.add(TextSpan(text: clean.substring(at), style: current.toStyle()));
  }

  return TextSpan(style: style, children: children);
}

/// Builds a span from [text] and one escape string per UTF-16 unit
/// ([styles], as old-style highlighters give), joining runs that share a
/// style. Units without an entry are plain.
TextSpan spanFromCharStyles(
  String text,
  List<String> styles, {
  TextStyle? style,
}) {
  if (styles.isEmpty) return TextSpan(text: text, style: style);
  final children = <TextSpan>[];
  var start = 0;
  String styleAt(int i) => i < styles.length ? styles[i] : '';
  for (var i = 1; i <= text.length; i++) {
    if (i == text.length || styleAt(i) != styleAt(start)) {
      final codes = styleAt(start);
      children.add(
        TextSpan(
          text: text.substring(start, i),
          style: codes.isEmpty ? null : parseAnsiStyle(codes),
        ),
      );
      start = i;
    }
  }

  return TextSpan(style: style, children: children);
}

class _MutableStyle {
  Color? color;
  Color? background;
  FontWeight? weight;
  bool italic = false;
  bool underline = false;
  bool strike = false;
  bool inverse = false;

  void reset() {
    color = null;
    background = null;
    weight = null;
    italic = false;
    underline = false;
    strike = false;
    inverse = false;
  }

  void applyParams(String params) {
    final codes = params.isEmpty
        ? const [0]
        : [for (final p in params.split(RegExp('[;:]'))) int.tryParse(p) ?? 0];
    var i = 0;
    while (i < codes.length) {
      final code = codes[i++];
      switch (code) {
        case 0:
          reset();
        case 1:
          weight = FontWeight.bold;
        case 2:
          weight = FontWeight.light;
        case 3:
          italic = true;
        case 4:
          underline = true;
        case 7:
          inverse = true;
        case 9:
          strike = true;
        case 22:
          weight = null;
        case 23:
          italic = false;
        case 24:
          underline = false;
        case 27:
          inverse = false;
        case 29:
          strike = false;
        case >= 30 && <= 37:
          color = Color.ansi(code - 30);
        case 39:
          color = null;
        case >= 40 && <= 47:
          background = Color.ansi(code - 40);
        case 49:
          background = null;
        case >= 90 && <= 97:
          color = Color.ansi(code - 90 + 8);
        case >= 100 && <= 107:
          background = Color.ansi(code - 100 + 8);
        case 38 || 48:
          Color? picked;
          if (i < codes.length && codes[i] == 5 && i + 1 < codes.length) {
            picked = Color.ansi(codes[i + 1]);
            i += 2;
          } else if (i < codes.length &&
              codes[i] == 2 &&
              i + 3 < codes.length) {
            picked = Color.fromRGB(codes[i + 1], codes[i + 2], codes[i + 3]);
            i += 4;
          }
          if (code == 38) {
            color = picked;
          } else {
            background = picked;
          }
      }
    }
  }

  TextStyle toStyle() {
    final lines = [
      if (underline) TextDecoration.underline,
      if (strike) TextDecoration.lineThrough,
    ];

    return TextStyle(
      color: color,
      backgroundColor: background,
      fontWeight: weight,
      fontStyle: italic ? FontStyle.italic : null,
      decoration: lines.isEmpty ? null : TextDecoration.combine(lines),
      inverse: inverse ? true : null,
    );
  }
}
