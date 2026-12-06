/// Reading and writing script files, keeping their encoding and line endings.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tui/src/text/document.dart';

/// How lines end in the saved file.
enum LineEnding {
  /// Windows.
  crlf('Windows (CRLF)', '\r\n'),

  /// Unix.
  lf('Unix (LF)', '\n'),

  /// Old Mac.
  cr('Macintosh (CR)', '\r');

  /// Line ending
  /// Line ending
  /// Line ending
  const LineEnding(this.label, this.chars);

  /// The name shown to the user.
  final String label;

  /// The characters themselves.
  final String chars;
}

/// How characters are stored in the saved file.
enum TextEncoding {
  /// UTF-8.
  utf8('UTF-8'),

  /// UTF-8 with a byte order mark.
  utf8Bom('UTF-8 with BOM'),

  /// UTF-16, little end first.
  utf16le('UTF-16 LE'),

  /// UTF-16, big end first.
  utf16be('UTF-16 BE'),

  /// Windows-1252.
  ansi('ANSI');

  /// Text encoding
  /// Text encoding
  /// Text encoding
  const TextEncoding(this.label);

  /// The name shown to the user.
  final String label;
}

/// A file's text, with its line ending and encoding worked out.
class DecodedText {
  /// Creates a decoded text.
  /// Decoded text
  /// Decoded text
  /// Decoded text
  const DecodedText(this.text, this.ending, this.encoding);

  /// The text, with every line ending turned into `\n`.
  final String text;

  /// How its lines end.
  final LineEnding ending;

  /// How it is stored.
  final TextEncoding encoding;
}

/// Reads [bytes] like Notepad does: a byte order mark wins, then UTF-8,
/// and anything that isn't valid UTF-8 is read as ANSI (Windows-1252).
DecodedText decodeBytes(List<int> bytes) {
  final String raw;
  final TextEncoding encoding;
  if (_startsWith(bytes, const [0xEF, 0xBB, 0xBF])) {
    encoding = TextEncoding.utf8Bom;
    raw = utf8.decode(bytes.sublist(3), allowMalformed: true);
  } else if (_startsWith(bytes, const [0xFF, 0xFE])) {
    encoding = TextEncoding.utf16le;
    raw = _decodeUtf16(bytes, 2, littleEndian: true);
  } else if (_startsWith(bytes, const [0xFE, 0xFF])) {
    encoding = TextEncoding.utf16be;
    raw = _decodeUtf16(bytes, 2, littleEndian: false);
  } else {
    String? text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = null;
    }
    if (text != null) {
      encoding = TextEncoding.utf8;
      raw = text;
    } else {
      encoding = TextEncoding.ansi;
      raw = _decodeAnsi(bytes);
    }
  }

  return DecodedText(normalizeNewlines(raw), detectLineEnding(raw), encoding);
}

/// The first kind of line ending in [text], or CRLF when there are none.
LineEnding detectLineEnding(String text) {
  final i = text.indexOf(RegExp('[\r\n]'));
  if (i == -1) return LineEnding.crlf;
  if (text[i] == '\n') return LineEnding.lf;

  return i + 1 < text.length && text[i + 1] == '\n'
      ? LineEnding.crlf
      : LineEnding.cr;
}

/// [text] (lines split by `\n`) as file bytes.
///
/// Gives back null when [encoding] is ANSI and the text has characters ANSI
/// can't hold.
Uint8List? encodeText(String text, LineEnding ending, TextEncoding encoding) {
  final content = ending == LineEnding.lf
      ? text
      : text.replaceAll('\n', ending.chars);
  switch (encoding) {
    case TextEncoding.utf8:
      return Uint8List.fromList(utf8.encode(content));
    case TextEncoding.utf8Bom:
      return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(content)]);
    case TextEncoding.utf16le:
    case TextEncoding.utf16be:
      final little = encoding == TextEncoding.utf16le;
      final out = Uint8List(2 + content.length * 2);
      out[0] = little ? 0xFF : 0xFE;
      out[1] = little ? 0xFE : 0xFF;
      for (var i = 0; i < content.length; i++) {
        final unit = content.codeUnitAt(i);
        out[2 + i * 2] = little ? unit & 0xFF : unit >> 8;
        out[3 + i * 2] = little ? unit >> 8 : unit & 0xFF;
      }

      return out;
    case TextEncoding.ansi:
      final out = Uint8List(content.length);
      for (var i = 0; i < content.length; i++) {
        final byte = _ansiByte(content.codeUnitAt(i));
        if (byte == null) return null;
        out[i] = byte;
      }

      return out;
  }
}

bool _startsWith(List<int> bytes, List<int> prefix) {
  if (bytes.length < prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }

  return true;
}

String _decodeUtf16(List<int> bytes, int start, {required bool littleEndian}) {
  final units = <int>[];
  for (var i = start; i + 1 < bytes.length; i += 2) {
    units.add(
      littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1],
    );
  }

  return String.fromCharCodes(units);
}

/// Windows-1252 characters for bytes 0x80 to 0x9F. 0 means "same as the
/// byte" (those five bytes have no character).
const List<int> _cp1252 = [
  0x20AC, 0, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0, 0x017D, 0, //
  0, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, //
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0, 0x017E, 0x0178, //
];

String _decodeAnsi(List<int> bytes) {
  final units = List<int>.filled(bytes.length, 0);
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    units[i] = b >= 0x80 && b < 0xA0 && _cp1252[b - 0x80] != 0
        ? _cp1252[b - 0x80]
        : b;
  }

  return String.fromCharCodes(units);
}

int? _ansiByte(int unit) {
  if (unit < 0x80 || (unit >= 0xA0 && unit <= 0xFF)) return unit;
  final i = _cp1252.indexOf(unit);
  if (i > 0 || (i == 0 && unit == 0x20AC)) return 0x80 + i;
  if (unit >= 0x80 && unit < 0xA0 && _cp1252[unit - 0x80] == 0) return unit;

  return null;
}

/// Saves [bytes] as [path] by writing a temporary file first, so a crash
/// never leaves half a script behind.
void writeSafely(String path, List<int> bytes) {
  final File temporary = File('$path.tmp');
  temporary.writeAsBytesSync(bytes, flush: true);
  temporary.renameSync(path);
}
