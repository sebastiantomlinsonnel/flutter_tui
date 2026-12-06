/// Switching the terminal into a full-screen, key-by-key mode and back.
library;

import 'dart:async';
import 'dart:io';

import 'package:cmdline/ansi_constants.dart';
import 'package:flutter_tui/src/terminal/windows_console.dart';

const int _FALLBACK_WIDTH = 80;
const int _FALLBACK_HEIGHT = 24;
const String _mouseOn = '$CSI?1000h$CSI?1002h$CSI?1006h';
const String _mouseOff = '$CSI?1006l$CSI?1002l$CSI?1000l';
const String _pasteOn = '$CSI?2004h';
const String _pasteOff = '$CSI?2004l';
const String _pushTitle = '${CSI}22;0t';
const String _popTitle = '${CSI}23;0t';

/// The real terminal.
class Terminal {
  /// Every terminal that is in full-screen mode, so a crash can undo it.
  static final Set<Terminal> _active = {};

  RawWindowsConsole? _console;
  String? _sttySettings;

  /// How many columns the terminal has.
  int get width =>
      stdout.hasTerminal ? stdout.terminalColumns : _FALLBACK_WIDTH;

  /// How many rows the terminal has.
  int get height =>
      stdout.hasTerminal ? stdout.terminalLines : _FALLBACK_HEIGHT;

  /// Takes over the terminal: a separate screen, raw keys, mouse and paste.
  void enter() {
    if (!_active.add(this)) return;
    if (Platform.isWindows) {
      _console = RawWindowsConsole()..enterRaw();
    } else {
      _sttySettings = _stty('-g').trim();
      _stty('raw -echo');
    }
    stdout.write(
      '$_pushTitle$ALTERNATE_SCREEN_ON$CLEAR_SCREEN$CURSOR_HOME'
      '$_mouseOn$_pasteOn$CURSOR_BAR_BLINKING',
    );
  }

  /// Sets the console modes again, in case another program changed them.
  void reapply() => _console?.applyRaw();

  /// The keys, mouse and pastes, as VT bytes. Call after [enter].
  ///
  /// On Windows this reads console records directly rather than stdin,
  /// because reading the console as text turns Ctrl+Z into "end of input".
  Stream<List<int>> input() {
    final console = _console;
    if (console == null) return stdin;

    Timer? poll;
    late final StreamController<List<int>> controller;
    controller = StreamController<List<int>>(
      onListen: () {
        poll = Timer.periodic(const Duration(milliseconds: 8), (_) {
          final bytes = console.readInput();
          if (bytes.isNotEmpty) controller.add(bytes);
        });
      },
      onCancel: () {
        poll?.cancel();
        unawaited(controller.close());
      },
    );

    return controller.stream;
  }

  /// Gives the terminal back exactly as it was.
  void leave() {
    if (!_active.remove(this)) return;
    stdout.write(
      '$_mouseOff$_pasteOff$RESET$CURSOR_DEFAULT$SHOW_CURSOR'
      '$ALTERNATE_SCREEN_OFF$_popTitle',
    );
    _console?.restore();
    final settings = _sttySettings;
    if (settings != null && settings.isNotEmpty) _stty(settings);
  }

  /// Undoes [enter] for every terminal, e.g. when the app crashes.
  static void restoreAll() {
    for (final terminal in _active.toList()) {
      terminal.leave();
    }
  }

  static String _stty(String args) {
    final result = Process.runSync('sh', ['-c', 'stty $args < /dev/tty']);

    return '${result.stdout}';
  }
}
