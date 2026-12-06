/// Colours, as in Flutter, drawn with terminal escape codes.
library;

import 'package:cmdline/cmdline.dart' show AnsiColour, AnsiColourRgb, AnsiInk;

/// A colour: true colour (`Color(0xFF3366FF)`) or one of the terminal's 256
/// palette colours (`Color.ansi(208)`).
///
/// Palette colours 0–15 follow the user's terminal theme, so they always
/// look at home; true colours look the same everywhere.
class Color {
  /// The RGB value (0xRRGGBB), or the palette index for [Color.ansi].
  final int value;

  /// Whether [value] is a palette index.
  final bool isAnsi;

  /// A true colour from `0xAARRGGBB` or `0xRRGGBB` (alpha is ignored).
  const Color(int value) : value = value & 0xFFFFFF, isAnsi = false;

  /// A true colour from red, green and blue (each 0–255).
  const Color.fromRGB(int red, int green, int blue)
    : value = (red << 16) | (green << 8) | blue,
      isAnsi = false;

  /// One of the terminal's 256 palette colours.
  const Color.ansi(int index) : value = index, isAnsi = true;

  /// A grey from the palette's 24-step ramp, 0 (near black) to 23 (near
  /// white).
  const Color.grey(int step) : value = 232 + step, isAnsi = true;

  /// The cmdline colour behind this one.
  AnsiInk get ink =>
      isAnsi ? AnsiColour(value) : AnsiColourRgb(red8, green8, blue8);

  int get red8 => isAnsi ? ink.toRgb().red : (value >> 16) & 0xFF;

  int get green8 => isAnsi ? ink.toRgb().green : (value >> 8) & 0xFF;

  int get blue8 => isAnsi ? ink.toRgb().blue : value & 0xFF;

  /// The escape code that makes text this colour.
  String get fg => ink.fg;

  /// The escape code that makes the background this colour.
  String get bg => ink.bg;

  /// A mix of [a] and [b]: [t] 0 is all [a], 1 is all [b].
  static Color lerp(Color a, Color b, double t) {
    int mix(int x, int y) => (x + (y - x) * t).round().clamp(0, 255);

    return Color.fromRGB(
      mix(a.red8, b.red8),
      mix(a.green8, b.green8),
      mix(a.blue8, b.blue8),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Color && other.value == value && other.isAnsi == isAnsi;

  @override
  int get hashCode => Object.hash(value, isAnsi);

  @override
  String toString() => isAnsi
      ? 'Color.ansi($value)'
      : 'Color(0x${value.toRadixString(16).padLeft(6, '0')})';
}

/// Ready-made colours. The plain names use the terminal's own palette, so
/// they match the user's theme.
abstract final class Colors {
  static const Color black = Color.ansi(0);
  static const Color darkRed = Color.ansi(1);
  static const Color darkGreen = Color.ansi(2);
  static const Color darkYellow = Color.ansi(3);
  static const Color darkBlue = Color.ansi(4);
  static const Color darkMagenta = Color.ansi(5);
  static const Color darkCyan = Color.ansi(6);
  static const Color lightGrey = Color.ansi(7);
  static const Color darkGrey = Color.ansi(8);
  static const Color red = Color.ansi(9);
  static const Color green = Color.ansi(10);
  static const Color yellow = Color.ansi(11);
  static const Color blue = Color.ansi(12);
  static const Color magenta = Color.ansi(13);
  static const Color cyan = Color.ansi(14);
  static const Color white = Color.ansi(15);
  static const Color grey = Color.grey(12);
  static const Color orange = Color.ansi(208);
  static const Color purple = Color.ansi(135);
  static const Color pink = Color.ansi(211);
  static const Color teal = Color.ansi(37);
  static const Color amber = Color.ansi(214);
  static const Color indigo = Color.ansi(61);
  static const Color brown = Color.ansi(130);
}
