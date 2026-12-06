/// Key events and shortcut activators, with Flutter's names.
library;

import 'package:flutter_tui/src/terminal/input_parser.dart' as raw;

/// A key on the keyboard, named as in Flutter (`LogicalKeyboardKey.enter`,
/// `LogicalKeyboardKey.keyS`, `LogicalKeyboardKey.arrowUp`).
class LogicalKeyboardKey {
  /// A readable name, like `Enter`, `A` or `F5`.
  final String keyLabel;

  const LogicalKeyboardKey._(this.keyLabel);

  /// The key that types [character]: `keyA` for `a` or `A`, `digit1` for
  /// `1`, `space` for ` `, or a key labelled with the character itself.
  factory LogicalKeyboardKey.character(String character) {
    if (character == ' ') return space;
    final upper = character.toUpperCase();

    return _byLabel[upper] ?? LogicalKeyboardKey._(character);
  }

  /// The Enter key.
  static const LogicalKeyboardKey enter = LogicalKeyboardKey._('Enter');

  /// The Tab key.
  static const LogicalKeyboardKey tab = LogicalKeyboardKey._('Tab');

  /// The Esc key.
  static const LogicalKeyboardKey escape = LogicalKeyboardKey._('Esc');

  /// The Backspace key.
  static const LogicalKeyboardKey backspace = LogicalKeyboardKey._('Backspace');

  /// The Delete key.
  static const LogicalKeyboardKey delete = LogicalKeyboardKey._('Delete');

  /// The Insert key.
  static const LogicalKeyboardKey insert = LogicalKeyboardKey._('Insert');

  /// The space bar.
  static const LogicalKeyboardKey space = LogicalKeyboardKey._('Space');

  /// The up arrow key.
  static const LogicalKeyboardKey arrowUp = LogicalKeyboardKey._('Up');

  /// The down arrow key.
  static const LogicalKeyboardKey arrowDown = LogicalKeyboardKey._('Down');

  /// The left arrow key.
  static const LogicalKeyboardKey arrowLeft = LogicalKeyboardKey._('Left');

  /// The right arrow key.
  static const LogicalKeyboardKey arrowRight = LogicalKeyboardKey._('Right');

  /// The Home key.
  static const LogicalKeyboardKey home = LogicalKeyboardKey._('Home');

  /// The End key.
  static const LogicalKeyboardKey end = LogicalKeyboardKey._('End');

  /// The Page Up key.
  static const LogicalKeyboardKey pageUp = LogicalKeyboardKey._('PgUp');

  /// The Page Down key.
  static const LogicalKeyboardKey pageDown = LogicalKeyboardKey._('PgDn');

  /// The F1 function key.
  static const LogicalKeyboardKey f1 = LogicalKeyboardKey._('F1');

  /// The F2 function key.
  static const LogicalKeyboardKey f2 = LogicalKeyboardKey._('F2');

  /// The F3 function key.
  static const LogicalKeyboardKey f3 = LogicalKeyboardKey._('F3');

  /// The F4 function key.
  static const LogicalKeyboardKey f4 = LogicalKeyboardKey._('F4');

  /// The F5 function key.
  static const LogicalKeyboardKey f5 = LogicalKeyboardKey._('F5');

  /// The F6 function key.
  static const LogicalKeyboardKey f6 = LogicalKeyboardKey._('F6');

  /// The F7 function key.
  static const LogicalKeyboardKey f7 = LogicalKeyboardKey._('F7');

  /// The F8 function key.
  static const LogicalKeyboardKey f8 = LogicalKeyboardKey._('F8');

  /// The F9 function key.
  static const LogicalKeyboardKey f9 = LogicalKeyboardKey._('F9');

  /// The F10 function key.
  static const LogicalKeyboardKey f10 = LogicalKeyboardKey._('F10');

  /// The F11 function key.
  static const LogicalKeyboardKey f11 = LogicalKeyboardKey._('F11');

  /// The F12 function key.
  static const LogicalKeyboardKey f12 = LogicalKeyboardKey._('F12');

  /// The A key.
  static const LogicalKeyboardKey keyA = LogicalKeyboardKey._('A');

  /// The B key.
  static const LogicalKeyboardKey keyB = LogicalKeyboardKey._('B');

  /// The C key.
  static const LogicalKeyboardKey keyC = LogicalKeyboardKey._('C');

  /// The D key.
  static const LogicalKeyboardKey keyD = LogicalKeyboardKey._('D');

  /// The E key.
  static const LogicalKeyboardKey keyE = LogicalKeyboardKey._('E');

  /// The F key.
  static const LogicalKeyboardKey keyF = LogicalKeyboardKey._('F');

  /// The G key.
  static const LogicalKeyboardKey keyG = LogicalKeyboardKey._('G');

  /// The H key.
  static const LogicalKeyboardKey keyH = LogicalKeyboardKey._('H');

  /// The I key.
  static const LogicalKeyboardKey keyI = LogicalKeyboardKey._('I');

  /// The J key.
  static const LogicalKeyboardKey keyJ = LogicalKeyboardKey._('J');

  /// The K key.
  static const LogicalKeyboardKey keyK = LogicalKeyboardKey._('K');

  /// The L key.
  static const LogicalKeyboardKey keyL = LogicalKeyboardKey._('L');

  /// The M key.
  static const LogicalKeyboardKey keyM = LogicalKeyboardKey._('M');

  /// The N key.
  static const LogicalKeyboardKey keyN = LogicalKeyboardKey._('N');

  /// The O key.
  static const LogicalKeyboardKey keyO = LogicalKeyboardKey._('O');

  /// The P key.
  static const LogicalKeyboardKey keyP = LogicalKeyboardKey._('P');

  /// The Q key.
  static const LogicalKeyboardKey keyQ = LogicalKeyboardKey._('Q');

  /// The R key.
  static const LogicalKeyboardKey keyR = LogicalKeyboardKey._('R');

  /// The S key.
  static const LogicalKeyboardKey keyS = LogicalKeyboardKey._('S');

  /// The T key.
  static const LogicalKeyboardKey keyT = LogicalKeyboardKey._('T');

  /// The U key.
  static const LogicalKeyboardKey keyU = LogicalKeyboardKey._('U');

  /// The V key.
  static const LogicalKeyboardKey keyV = LogicalKeyboardKey._('V');

  /// The W key.
  static const LogicalKeyboardKey keyW = LogicalKeyboardKey._('W');

  /// The X key.
  static const LogicalKeyboardKey keyX = LogicalKeyboardKey._('X');

  /// The Y key.
  static const LogicalKeyboardKey keyY = LogicalKeyboardKey._('Y');

  /// The Z key.
  static const LogicalKeyboardKey keyZ = LogicalKeyboardKey._('Z');

  /// The 0 key on the number row.
  static const LogicalKeyboardKey digit0 = LogicalKeyboardKey._('0');

  /// The 1 key on the number row.
  static const LogicalKeyboardKey digit1 = LogicalKeyboardKey._('1');

  /// The 2 key on the number row.
  static const LogicalKeyboardKey digit2 = LogicalKeyboardKey._('2');

  /// The 3 key on the number row.
  static const LogicalKeyboardKey digit3 = LogicalKeyboardKey._('3');

  /// The 4 key on the number row.
  static const LogicalKeyboardKey digit4 = LogicalKeyboardKey._('4');

  /// The 5 key on the number row.
  static const LogicalKeyboardKey digit5 = LogicalKeyboardKey._('5');

  /// The 6 key on the number row.
  static const LogicalKeyboardKey digit6 = LogicalKeyboardKey._('6');

  /// The 7 key on the number row.
  static const LogicalKeyboardKey digit7 = LogicalKeyboardKey._('7');

  /// The 8 key on the number row.
  static const LogicalKeyboardKey digit8 = LogicalKeyboardKey._('8');

  /// The 9 key on the number row.
  static const LogicalKeyboardKey digit9 = LogicalKeyboardKey._('9');

  static final Map<String, LogicalKeyboardKey> _byLabel = {
    for (final key in const [
      keyA, keyB, keyC, keyD, keyE, keyF, keyG, keyH, keyI, keyJ, keyK, //
      keyL, keyM, keyN, keyO, keyP, keyQ, keyR, keyS, keyT, keyU, keyV,
      keyW, keyX, keyY, keyZ, digit0, digit1, digit2, digit3, digit4,
      digit5, digit6, digit7, digit8, digit9,
    ])
      key.keyLabel: key,
  };

  static const Map<raw.Key, LogicalKeyboardKey> _fromRaw = {
    raw.Key.enter: enter,
    raw.Key.tab: tab,
    raw.Key.escape: escape,
    raw.Key.backspace: backspace,
    raw.Key.delete: delete,
    raw.Key.insert: insert,
    raw.Key.up: arrowUp,
    raw.Key.down: arrowDown,
    raw.Key.left: arrowLeft,
    raw.Key.right: arrowRight,
    raw.Key.home: home,
    raw.Key.end: end,
    raw.Key.pageUp: pageUp,
    raw.Key.pageDown: pageDown,
    raw.Key.f1: f1,
    raw.Key.f2: f2,
    raw.Key.f3: f3,
    raw.Key.f4: f4,
    raw.Key.f5: f5,
    raw.Key.f6: f6,
    raw.Key.f7: f7,
    raw.Key.f8: f8,
    raw.Key.f9: f9,
    raw.Key.f10: f10,
    raw.Key.f11: f11,
    raw.Key.f12: f12,
  };

  /// Whether this is one of `keyA`…`keyZ`.
  bool get isLetter =>
      keyLabel.length == 1 &&
      keyLabel.codeUnitAt(0) >= 0x41 &&
      keyLabel.codeUnitAt(0) <= 0x5A;

  @override
  bool operator ==(Object other) =>
      other is LogicalKeyboardKey && other.keyLabel == keyLabel;

  @override
  int get hashCode => keyLabel.hashCode;

  @override
  String toString() => 'LogicalKeyboardKey($keyLabel)';
}

/// What a key handler did with a key.
enum KeyEventResult {
  /// It used the key; nobody else gets it.
  handled,

  /// It didn't use the key; it goes on to the next handler up.
  ignored,

  /// It didn't use the key, and no other focus handler should see it.
  skipRemainingHandlers,
}

/// A key press, as in Flutter.
class KeyEvent {
  /// Which key.
  final LogicalKeyboardKey logicalKey;

  /// The text it types, or null if it types nothing (like an arrow or a
  /// Ctrl shortcut).
  final String? character;

  /// Whether Ctrl was held.
  final bool isControlPressed;

  /// Whether Alt was held.
  final bool isAltPressed;

  /// Whether Shift was held.
  final bool isShiftPressed;

  /// Whether this key came in a burst with others faster than anyone
  /// types: usually text pasted by a terminal without bracketed paste.
  /// Editors skip auto-indent, closing brackets and suggestions for these.
  final bool isBurst;

  /// Creates a key event.
  const KeyEvent(
    this.logicalKey, {
    this.character,
    this.isControlPressed = false,
    this.isAltPressed = false,
    this.isShiftPressed = false,
    this.isBurst = false,
  });

  /// The event for typing [character].
  factory KeyEvent.character(String character) => KeyEvent(
    LogicalKeyboardKey.character(character),
    character: character,
    isShiftPressed: _isUpper(character),
  );

  /// Converts an event from the terminal layer.
  factory KeyEvent.fromRaw(raw.KeyEvent event, {bool burst = false}) {
    if (event.key != raw.Key.char) {
      return KeyEvent(
        LogicalKeyboardKey._fromRaw[event.key] ??
            LogicalKeyboardKey._(event.key.name),
        isControlPressed: event.ctrl,
        isAltPressed: event.alt,
        isShiftPressed: event.shift,
        isBurst: burst,
      );
    }
    final typed = event.char;
    final plain = !event.ctrl && !event.alt;

    return KeyEvent(
      LogicalKeyboardKey.character(typed),
      character: plain ? typed : null,
      isControlPressed: event.ctrl,
      isAltPressed: event.alt,
      isShiftPressed: event.shift || _isUpper(typed),
      isBurst: burst,
    );
  }

  static bool _isUpper(String text) =>
      text.length == 1 && text != text.toLowerCase();

  /// Whether this is plain text to type (a character with no Ctrl or Alt).
  bool get isText => character != null;

  /// Whether this is [key] with exactly these modifiers. Shift is only
  /// checked when [shift] is given.
  bool isKey(
    LogicalKeyboardKey key, {
    bool control = false,
    bool alt = false,
    bool? shift,
  }) =>
      logicalKey == key &&
      isControlPressed == control &&
      isAltPressed == alt &&
      (shift == null || shift == isShiftPressed);

  /// Whether this typed exactly [text].
  bool isChar(String text) => character == text;

  /// Whether this is Ctrl and [letter] (no Alt).
  bool isCtrl(String letter) =>
      isControlPressed &&
      !isAltPressed &&
      logicalKey == LogicalKeyboardKey.character(letter);

  @override
  String toString() {
    final parts = [
      if (isControlPressed) 'Ctrl',
      if (isAltPressed) 'Alt',
      if (isShiftPressed) 'Shift',
      logicalKey.keyLabel,
    ];

    return 'KeyEvent(${parts.join('+')})';
  }
}

/// Something that decides whether a key event triggers a shortcut.
abstract class ShortcutActivator {
  /// Lets subclasses be `const`.
  const ShortcutActivator();

  /// Whether [event] triggers this shortcut.
  bool accepts(KeyEvent event);

  /// How the shortcut is shown in menus, like `Ctrl+S`.
  String get label;
}

/// A shortcut of one key plus modifiers, like
/// `SingleActivator(LogicalKeyboardKey.keyS, control: true)` for Ctrl+S.
class SingleActivator extends ShortcutActivator {
  /// The key.
  final LogicalKeyboardKey trigger;

  /// Whether Ctrl must be held.
  final bool control;

  /// Whether Alt must be held.
  final bool alt;

  /// Whether Shift must be held.
  final bool shift;

  /// Creates the shortcut.
  const SingleActivator(
    this.trigger, {
    this.control = false,
    this.alt = false,
    this.shift = false,
  });

  @override
  bool accepts(KeyEvent event) =>
      event.logicalKey == trigger &&
      event.isControlPressed == control &&
      event.isAltPressed == alt &&
      event.isShiftPressed == shift;

  @override
  String get label => [
    if (control) 'Ctrl',
    if (alt) 'Alt',
    if (shift) 'Shift',
    trigger.keyLabel,
  ].join('+');

  @override
  bool operator ==(Object other) =>
      other is SingleActivator &&
      other.trigger == trigger &&
      other.control == control &&
      other.alt == alt &&
      other.shift == shift;

  @override
  int get hashCode => Object.hash(trigger, control, alt, shift);
}

/// A shortcut for typing a character, like `CharacterActivator('?')`.
class CharacterActivator extends ShortcutActivator {
  /// The character.
  final String character;

  /// Creates the shortcut.
  const CharacterActivator(this.character);

  @override
  bool accepts(KeyEvent event) => event.character == character;

  @override
  String get label => character;

  @override
  bool operator ==(Object other) =>
      other is CharacterActivator && other.character == character;

  @override
  int get hashCode => character.hashCode;
}

/// Sees every key event before focused widgets do.
///
/// ```dart
/// HardwareKeyboard.instance.addHandler((event) {
///   if (event.isKey(LogicalKeyboardKey.f1)) { showHelp(); return true; }
///   return false;
/// });
/// ```
class HardwareKeyboard {
  /// The one keyboard.
  static final HardwareKeyboard instance = HardwareKeyboard._();

  final List<bool Function(KeyEvent event)> _handlers = [];

  HardwareKeyboard._();

  /// Adds [handler]; it gives back true when it used the key.
  void addHandler(bool Function(KeyEvent event) handler) =>
      _handlers.add(handler);

  /// Removes [handler].
  void removeHandler(bool Function(KeyEvent event) handler) =>
      _handlers.remove(handler);

  /// Gives [event] to each handler, newest first, until one uses it.
  bool dispatch(KeyEvent event) {
    for (final handler in _handlers.reversed.toList()) {
      if (handler(event)) return true;
    }

    return false;
  }
}
