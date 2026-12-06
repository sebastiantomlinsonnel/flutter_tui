/// Turns the bytes a terminal sends into keys, mouse events and pastes.
library;

import 'dart:convert';
import 'dart:math' as math;

/// A key that isn't plain text.
enum Key {
  /// A typed character.
  char,

  /// Enter.
  enter,

  /// Tab.
  tab,

  /// Backspace.
  backspace,

  /// Delete.
  delete,

  /// Insert.
  insert,

  /// Esc.
  escape,

  /// The up arrow.
  up,

  /// The down arrow.
  down,

  /// The left arrow.
  left,

  /// The right arrow.
  right,

  /// Home.
  home,

  /// End.
  end,

  /// Page Up.
  pageUp,

  /// Page Down.
  pageDown,

  /// F1.
  f1,

  /// F2.
  f2,

  /// F3.
  f3,

  /// F4.
  f4,

  /// F5.
  f5,

  /// F6.
  f6,

  /// F7.
  f7,

  /// F8.
  f8,

  /// F9.
  f9,

  /// F10.
  f10,

  /// F11.
  f11,

  /// F12.
  f12,
}

/// Something the user did.
sealed class InputEvent {
  /// Creates an event.
  /// Input event
  /// Input event
  /// Input event
  const InputEvent();
}

/// A key press. For [Key.char], [char] holds the character typed.
final class KeyEvent extends InputEvent {
  /// Creates a key press.
  /// Key event
  /// Key event
  /// Key event
  const KeyEvent(
    this.key, {
    this.char = '',
    this.ctrl = false,
    this.alt = false,
    this.shift = false,
  });

  /// Which key it was.
  final Key key;

  /// The character typed, for [Key.char].
  final String char;

  /// Whether Ctrl was held.
  final bool ctrl;

  /// Whether Alt was held.
  final bool alt;

  /// Whether Shift was held.
  final bool shift;

  /// Plain text to type into the document.
  bool get isText => key == Key.char && !ctrl && !alt;

  /// Whether this is Ctrl plus the letter [letter] (and no Alt).
  bool isCtrl(String letter) =>
      key == Key.char && ctrl && !alt && char.toLowerCase() == letter;

  @override
  String toString() =>
      'KeyEvent(${[if (ctrl) 'ctrl', if (alt) 'alt', if (shift) 'shift', key.name, if (char.isNotEmpty) char].join('+')})';
}

/// What the mouse did.
enum MouseAction {
  /// A button went down.
  press,

  /// A button came up.
  release,

  /// The mouse moved with a button held.
  drag,

  /// The wheel turned up.
  wheelUp,

  /// The wheel turned down.
  wheelDown,
}

/// A mouse event. [x] and [y] count from 0 at the top left.
final class MouseEvent extends InputEvent {
  /// Creates a mouse event.
  /// Mouse event
  /// Mouse event
  /// Mouse event
  MouseEvent(
    this.action, {
    required this.button,
    required this.x,
    required this.y,
    this.shift = false,
    this.ctrl = false,
    this.alt = false,
  });

  /// What the mouse did.
  final MouseAction action;

  /// 0 left, 1 middle, 2 right.
  final int button;

  /// The column.
  final int x;

  /// The row.
  final int y;

  /// Whether Shift was held.
  final bool shift;

  /// Whether Ctrl was held.
  final bool ctrl;

  /// Whether Alt was held.
  final bool alt;

  /// 1 for a click, 2 for a double click, 3 for a triple click.
  int clicks = 1;

  @override
  String toString() => 'MouseEvent(${action.name} b$button $x,$y x$clicks)';
}

/// Text pasted into the terminal (bracketed paste).
final class PasteEvent extends InputEvent {
  /// Creates a paste of [text].
  /// Paste event
  /// Paste event
  /// Paste event
  const PasteEvent(this.text);

  /// The pasted text.
  final String text;
}

// Bytes the terminal sends, by name.
const int _esc = 0x1B; // starts every special key: ESC [ A is Up
const int _openBracket = 0x5B; // '['
const int _letterO = 0x4F; // 'O', as in ESC O P for F1
const int _carriageReturn = 0x0D; // Enter
const int _lineFeed = 0x0A;
const int _tabByte = 0x09;
const int _deleteByte = 0x7F; // what Backspace sends
const int _ctrlH = 0x08;
const int _ctrlUnderscore = 0x1F; // what Ctrl+/ sends
const int _ctrlSpace = 0x00; // what Ctrl+Space sends
const int _ctrlA = 0x01;
const int _ctrlZ = 0x1A;
const int _space = 0x20; // bytes below this are Ctrl + something

/// The end of a bracketed paste: ESC [ 2 0 1 ~.
final List<int> _pasteEnd = utf8.encode('\x1B[201~');

const Map<int, Key> _inputTildeKeys = {
  1: Key.home,
  2: Key.insert,
  3: Key.delete,
  4: Key.end,
  5: Key.pageUp,
  6: Key.pageDown,
  7: Key.home,
  8: Key.end,
  11: Key.f1,
  12: Key.f2,
  13: Key.f3,
  14: Key.f4,
  15: Key.f5,
  17: Key.f6,
  18: Key.f7,
  19: Key.f8,
  20: Key.f9,
  21: Key.f10,
  23: Key.f11,
  24: Key.f12,
};

const Map<String, Key> _inputLetterKeys = {
  'A': Key.up,
  'B': Key.down,
  'C': Key.right,
  'D': Key.left,
  'H': Key.home,
  'F': Key.end,
  'P': Key.f1,
  'Q': Key.f2,
  'R': Key.f3,
  'S': Key.f4,
};

/// Reads VT input as sent by Windows Terminal, conhost (with virtual
/// terminal input on) and xterm-style terminals.
///
/// Normal keys arrive as their text ("a", "é"). Special keys arrive as
/// "escape sequences" starting with ESC: Up is `ESC [ A`, Ctrl+Up is
/// `ESC [ 1 ; 5 A`, F5 is `ESC [ 1 5 ~`. The mouse sends `ESC [ < ...`.
/// A paste is wrapped in `ESC [ 200 ~` and `ESC [ 201 ~`.
class InputParser {
  final List<int> _buffer = [];
  final List<int> _pasted = [];
  bool _pasting = false;

  /// Adds [bytes] and gives back every complete event found so far.
  ///
  /// Bytes that only make up part of an event wait for the next call.
  List<InputEvent> feed(List<int> bytes) {
    _buffer.addAll(bytes);
    final events = <InputEvent>[];
    var at = 0;
    while (at < _buffer.length) {
      if (_pasting) {
        final end = _find(_pasteEnd, at);
        if (end == -1) {
          // Keep a few bytes back in case the end marker was cut in two.
          final keep = math.min(_pasteEnd.length - 1, _buffer.length - at);
          _pasted.addAll(_buffer.sublist(at, _buffer.length - keep));
          at = _buffer.length - keep;
          break;
        }
        _pasted.addAll(_buffer.sublist(at, end));
        events.add(PasteEvent(utf8.decode(_pasted, allowMalformed: true)));
        _pasted.clear();
        _pasting = false;
        at = end + _pasteEnd.length;
        continue;
      }
      final used = _parse(at, events);
      if (used == 0) break;
      at += used;
    }
    _buffer.removeRange(0, at);

    return events;
  }

  int _find(List<int> pattern, int from) {
    outer:
    for (var i = from; i <= _buffer.length - pattern.length; i++) {
      for (var j = 0; j < pattern.length; j++) {
        if (_buffer[i + j] != pattern[j]) continue outer;
      }

      return i;
    }

    return -1;
  }

  /// Reads one event starting at [at]. Gives back how many bytes it used,
  /// or 0 when more bytes are needed.
  int _parse(int at, List<InputEvent> events) {
    final left = _buffer.length - at;
    if (_buffer[at] != _esc) return _plain(at, events);

    // A lone ESC at the end of a read is the Escape key.
    if (left == 1) {
      events.add(const KeyEvent(Key.escape));

      return 1;
    }

    final next = _buffer[at + 1];
    if (next == _openBracket) return _csi(at, events);
    if (next == _letterO && left >= 3) {
      final key = _inputLetterKeys[String.fromCharCode(_buffer[at + 2])];
      if (key != null) events.add(KeyEvent(key));

      return 3;
    }
    if (next == _esc) {
      events.add(const KeyEvent(Key.escape));

      return 1;
    }

    // ESC followed by a key is that key with Alt held.
    final inner = <InputEvent>[];
    final used = _plain(at + 1, inner);
    if (used == 0) return 0;
    for (final event in inner) {
      if (event is KeyEvent) {
        events.add(
          KeyEvent(
            event.key,
            char: event.char,
            ctrl: event.ctrl,
            shift: event.shift,
            alt: true,
          ),
        );
      }
    }

    return used + 1;
  }

  /// Reads one key that isn't an escape sequence: a control key like Enter
  /// or Ctrl+S, or one typed character.
  int _plain(int at, List<InputEvent> events) {
    final byte = _buffer[at];
    switch (byte) {
      case _carriageReturn:
        events.add(const KeyEvent(Key.enter));
        // CR LF from a plain paste counts as one Enter.
        final lf = at + 1 < _buffer.length && _buffer[at + 1] == _lineFeed;

        return lf ? 2 : 1;
      case _lineFeed:
        events.add(const KeyEvent(Key.enter));

        return 1;
      case _tabByte:
        events.add(const KeyEvent(Key.tab));

        return 1;
      case _deleteByte:
        events.add(const KeyEvent(Key.backspace));

        return 1;
      case _ctrlH:
        // Ctrl+H (Windows Terminal also sends this for Ctrl+Backspace).
        events.add(const KeyEvent(Key.char, char: 'h', ctrl: true));

        return 1;
    }
    if (byte < _space) {
      if (byte == _ctrlSpace) {
        events.add(const KeyEvent(Key.char, char: ' ', ctrl: true));
      }
      if (byte == _ctrlUnderscore) {
        // Ctrl+/ (terminals send it as Ctrl+_).
        events.add(const KeyEvent(Key.char, char: '/', ctrl: true));
      }
      if (byte >= _ctrlA && byte <= _ctrlZ) {
        // Ctrl+A is 1, Ctrl+B is 2, ... so add the code of 'a' minus 1.
        final letter = String.fromCharCode(byte - _ctrlA + 'a'.codeUnitAt(0));
        events.add(KeyEvent(Key.char, char: letter, ctrl: true));
      }

      return 1;
    }

    final length = _utf8Length(byte);
    // The rest of the character hasn't arrived yet.
    if (at + length > _buffer.length) return 0;
    final text = utf8.decode(
      _buffer.sublist(at, at + length),
      allowMalformed: true,
    );
    events.add(KeyEvent(Key.char, char: text));

    return length;
  }

  /// How many bytes the UTF-8 character starting with [first] has. Its
  /// first byte says so: 0xxxxxxx is 1, 110xxxxx 2, 1110xxxx 3, 11110xxx 4.
  static int _utf8Length(int first) {
    if (first >= 0xF0) return 4;
    if (first >= 0xE0) return 3;
    if (first >= 0xC0) return 2;

    return 1; // plain ASCII (or a broken byte, read on its own)
  }

  /// Reads a sequence starting `ESC [` (a "CSI" sequence): special keys,
  /// the mouse and the start of a paste.
  int _csi(int at, List<InputEvent> events) {
    var end = at + 2;
    while (end < _buffer.length) {
      // The sequence ends with a byte from '@' to '~' (a letter or ~).
      final c = _buffer[end];
      if (c >= 0x40 && c <= 0x7E) break;
      end++;
    }
    if (end >= _buffer.length) {
      if (end == at + 2) {
        events.add(const KeyEvent(Key.char, char: '[', alt: true));

        return 2;
      }

      return 0;
    }

    final params = String.fromCharCodes(_buffer.sublist(at + 2, end));
    final last = String.fromCharCode(_buffer[end]);
    final used = end - at + 1;

    if (params == '200' && last == '~') {
      _pasting = true;

      return used;
    }
    if (params.startsWith('<') && (last == 'M' || last == 'm')) {
      _mouse(params.substring(1), last == 'M', events);

      return used;
    }
    if (last == 'Z') {
      events.add(const KeyEvent(Key.tab, shift: true));

      return used;
    }

    // "1;5" means key 1 with modifiers 5. The modifier number is 1 plus
    // the bits Shift = 1, Alt = 2, Ctrl = 4.
    final parts = params.split(';');
    final mods = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) - 1 : 0;

    final Key? key;
    if (last == 'u') {
      // CSI <code>;<mods> u: a key with modifiers, e.g. 127;5u for
      // Ctrl+Backspace.
      final code = int.tryParse(parts[0]);
      key = code == _deleteByte || code == _ctrlH ? Key.backspace : null;
    } else if (last == '~') {
      key = _inputTildeKeys[int.tryParse(parts[0])];
    } else {
      key = _inputLetterKeys[last];
    }
    if (key != null) events.add(_withMods(key, mods));

    return used;
  }

  static KeyEvent _withMods(Key key, int mods) => KeyEvent(
    key,
    shift: mods & 1 != 0,
    alt: mods & 2 != 0,
    ctrl: mods & 4 != 0,
  );

  // Bits in a mouse report's first number.
  static const int _mouseButtonBits = 3; // 0 left, 1 middle, 2 right
  static const int _mouseShift = 4;
  static const int _mouseAlt = 8;
  static const int _mouseCtrl = 16;
  static const int _mouseMoving = 32; // moved with a button held: a drag
  static const int _mouseWheel = 64;

  /// Reads a mouse report: `ESC [ < code ; x ; y M` (or `m` for a release).
  void _mouse(String params, bool pressed, List<InputEvent> events) {
    final numbers = params.split(';').map(int.tryParse).toList();
    if (numbers.length < 3 || numbers.contains(null)) return;
    final code = numbers[0]!;
    // The terminal counts from 1, the app from 0.
    final x = numbers[1]! - 1;
    final y = numbers[2]! - 1;
    final button = code & _mouseButtonBits;

    final MouseAction action;
    if (code & _mouseWheel != 0) {
      if (button > 1) return; // sideways scrolling
      action = button == 0 ? MouseAction.wheelUp : MouseAction.wheelDown;
    } else if (code & _mouseMoving != 0) {
      action = MouseAction.drag;
    } else {
      action = pressed ? MouseAction.press : MouseAction.release;
    }

    events.add(
      MouseEvent(
        action,
        button: button,
        x: x,
        y: y,
        shift: code & _mouseShift != 0,
        alt: code & _mouseAlt != 0,
        ctrl: code & _mouseCtrl != 0,
      ),
    );
  }
}
