/// Windows console input, turned into the same bytes other terminals send.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Windows console input, turned into the same bytes other terminals send.
///
/// On Windows the app reads the keyboard and mouse as "input records" (see
/// `terminal.dart` for why). Each record is a small block of bytes laid
/// out like Windows' INPUT_RECORD struct. [ConsoleInputTranslator] reads
/// them and writes out the matching VT text, like `ESC [ A` for Up, so
/// [InputParser] can treat every terminal the same.

/// The size of one INPUT_RECORD in bytes.
const int inputRecordSize = 20;

/// Where the event inside a record starts (after its 2-byte type and
/// 2 bytes of padding).
const int _eventStart = 4;

// Record types.
const int _keyEvent = 1;
const int _mouseEvent = 2;

// Where each field is in a key event (KEY_EVENT_RECORD).
const int _keyDownAt = 0; // 4 bytes: pressed (not 0) or let go (0)
const int _keyRepeatAt = 4; // 2 bytes: how many times, when held down
const int _keyCodeAt = 6; // 2 bytes: the "virtual key" code, like 0x26 for Up
const int _keyCharAt = 10; // 2 bytes: the character typed, or 0
const int _keyStateAt = 12; // 4 bytes: Shift, Ctrl and Alt bits

// Where each field is in a mouse event (MOUSE_EVENT_RECORD).
const int _mouseXAt = 0; // 2 bytes
const int _mouseYAt = 2; // 2 bytes
const int _mouseButtonsAt = 4; // 4 bytes; the wheel amount is in the top half
const int _mouseStateAt = 8; // 4 bytes: Shift, Ctrl and Alt bits
const int _mouseFlagsAt = 12; // 4 bytes: moved, wheel ...

// dwControlKeyState bits.
const int _rightAlt = 0x01;
const int _leftAlt = 0x02;
const int _rightCtrl = 0x04;
const int _leftCtrl = 0x08;
const int _shiftPressed = 0x10;

// dwEventFlags for mouse records.
const int _mouseMoved = 0x01;
const int _mouseWheeled = 0x04;
const int _mouseHWheeled = 0x08;

/// Arrow keys, Home and End: the final letter of `ESC [ X`.
const Map<int, String> _letterKeys = {
  0x26: 'A', // up
  0x28: 'B', // down
  0x27: 'C', // right
  0x25: 'D', // left
  0x24: 'H', // home
  0x23: 'F', // end
};

/// Keys sent as `ESC [ n ~`.
const Map<int, int> _tildeKeys = {
  0x2D: 2, // insert
  0x2E: 3, // delete
  0x21: 5, // page up
  0x22: 6, // page down
  0x74: 15, // F5
  0x75: 17,
  0x76: 18,
  0x77: 19,
  0x78: 20,
  0x79: 21,
  0x7A: 23,
  0x7B: 24, // F12
};

/// F1 to F4: `ESC O P` to `ESC O S`.
const Map<int, String> _functionKeys = {
  0x70: 'P',
  0x71: 'Q',
  0x72: 'R',
  0x73: 'S',
};

/// Turns console records into VT bytes.
class ConsoleInputTranslator {
  /// Mouse buttons held down after the last record.
  int _buttons = 0;

  /// A high surrogate waiting for its other half from the next read.
  int? _pendingHigh;

  /// Translates [count] records from [data]. Mouse positions are made
  /// relative to the visible window, whose top-left is ([left], [top]).
  List<int> translate(ByteData data, int count, {int left = 0, int top = 0}) {
    final units = <int>[];
    final pending = _pendingHigh;
    if (pending != null) {
      units.add(pending);
      _pendingHigh = null;
    }
    for (var i = 0; i < count; i++) {
      final offset = i * inputRecordSize;
      final type = data.getUint16(offset, Endian.little);
      if (type == _keyEvent) {
        _key(data, offset + _eventStart, units);
      } else if (type == _mouseEvent) {
        _mouse(data, offset + _eventStart, units, left, top);
      }
    }
    // An emoji comes as two halves (a "surrogate pair"). If the first half
    // is last, keep it until the second half arrives.
    if (units.isNotEmpty && units.last >= 0xD800 && units.last <= 0xDBFF) {
      _pendingHigh = units.removeLast();
    }

    return units.isEmpty ? const [] : utf8.encode(String.fromCharCodes(units));
  }

  /// Adds the VT text for the key event at [o] to [units].
  void _key(ByteData data, int o, List<int> units) {
    final down = data.getInt32(o + _keyDownAt, Endian.little) != 0;
    if (!down) return; // only key presses count, not letting go
    final repeat = data.getUint16(o + _keyRepeatAt, Endian.little).clamp(1, 64);
    final vk = data.getUint16(o + _keyCodeAt, Endian.little);
    final char = data.getUint16(o + _keyCharAt, Endian.little);
    final state = data.getUint32(o + _keyStateAt, Endian.little);
    final shift = state & _shiftPressed != 0;
    final alt = state & (_leftAlt | _rightAlt) != 0;
    final ctrl = state & (_leftCtrl | _rightCtrl) != 0;
    // The modifier number in sequences like ESC [ 1 ; 5 A (Ctrl+Up).
    final mods = 1 + (shift ? 1 : 0) + (alt ? 2 : 0) + (ctrl ? 4 : 0);

    String? sequence;
    final letter = _letterKeys[vk];
    final tilde = _tildeKeys[vk];
    final function = _functionKeys[vk];
    if (letter != null) {
      sequence = mods > 1 ? '\x1B[1;$mods$letter' : '\x1B[$letter';
    } else if (tilde != null) {
      sequence = mods > 1 ? '\x1B[$tilde;$mods~' : '\x1B[$tilde~';
    } else if (function != null) {
      sequence = mods > 1 ? '\x1B[1;$mods$function' : '\x1BO$function';
    } else if (vk == 0x08) {
      // Backspace. Ctrl+Backspace gets its own sequence (CSI 127;5u):
      // the 0x08 most terminals send can't be told apart from Ctrl+H.
      if (ctrl) {
        sequence = '\x1B[127;${mods}u';
      } else if (alt) {
        sequence = '\x1B\x7F';
      } else {
        sequence = '\x7F';
      }
    } else if (vk == 0x09) {
      sequence = shift ? '\x1B[Z' : '\t';
    } else if (vk == 0x20 && ctrl && !alt) {
      // Ctrl+Space, sent the way terminals send it.
      sequence = '\x00';
    } else if (vk == 0xBF && ctrl && !alt) {
      // Ctrl+/ on the / key, sent the way terminals send it.
      sequence = '\x1F';
    } else if (char != 0) {
      // Alt+key is ESC then the key. Ctrl+Alt together is AltGr, which
      // types a normal character on many keyboards.
      final withAlt = alt && !ctrl && char >= 0x20;
      sequence = String.fromCharCodes([if (withAlt) 0x1B, char]);
    }
    if (sequence == null) return; // Shift, Ctrl and Alt on their own.

    for (var n = 0; n < repeat; n++) {
      units.addAll(sequence.codeUnits);
    }
  }

  /// Adds the VT mouse report for the mouse event at [o] to [units].
  void _mouse(ByteData data, int o, List<int> units, int left, int top) {
    // VT counts from 1, from the top left of the visible window.
    final x = data.getInt16(o + _mouseXAt, Endian.little) - left + 1;
    final y = data.getInt16(o + _mouseYAt, Endian.little) - top + 1;
    final buttons = data.getUint32(o + _mouseButtonsAt, Endian.little);
    final state = data.getUint32(o + _mouseStateAt, Endian.little);
    final flags = data.getUint32(o + _mouseFlagsAt, Endian.little);
    var mods = 0;
    if (state & _shiftPressed != 0) mods |= 4;
    if (state & (_leftAlt | _rightAlt) != 0) mods |= 8;
    if (state & (_leftCtrl | _rightCtrl) != 0) mods |= 16;

    void send(int code, {bool press = true}) => units.addAll(
      '\x1B[<${code | mods};$x;$y${press ? 'M' : 'm'}'.codeUnits,
    );

    if (flags & _mouseHWheeled != 0) return;
    if (flags & _mouseWheeled != 0) {
      final delta = (buttons >> 16).toSigned(16);
      send(delta > 0 ? 64 : 65);

      return;
    }

    // Windows bits: 1 left, 2 right, 4 middle. VT codes: 0 left, 1 middle,
    // 2 right.
    const buttonCodes = [(0x1, 0), (0x4, 1), (0x2, 2)];
    final held = buttons & 0x7;
    final changed = held ^ _buttons;
    _buttons = held;
    if (changed != 0) {
      for (final (bit, code) in buttonCodes) {
        if (changed & bit != 0) send(code, press: held & bit != 0);
      }
    } else if (flags & _mouseMoved != 0 && held != 0) {
      final (_, code) = buttonCodes.firstWhere((b) => held & b.$1 != 0);
      send(code | 32);
    }
  }
}
