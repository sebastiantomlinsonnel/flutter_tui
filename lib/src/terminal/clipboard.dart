/// Copy and paste with the system clipboard.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cmdline/cmdline.dart' hide Key, KeyPress, Terminal;

/// Copies by sending the text to the terminal, and pastes by asking
/// PowerShell (Windows) or `wl-paste`/`xclip` (Linux). If that doesn't work,
/// the last copied text is pasted.
class Clipboard {
  /// Creates a clipboard that writes escape codes to [_out].
  /// Clipboard
  /// Clipboard
  /// Clipboard
  Clipboard(this._out);

  final StringSink _out;
  String _lastCopied = '';

  // The bytes go straight to PowerShell's output stream, so it never changes
  // the code pages of the console it shares with the app.
  static const String _GET_SCRIPT =
      r'$t=[string](Get-Clipboard -Raw); '
      r'$b=[Text.Encoding]::UTF8.GetBytes($t); '
      r'$o=[Console]::OpenStandardOutput(); $o.Write($b,0,$b.Length)';

  /// Puts [text] on the clipboard.
  void write(String text) {
    _lastCopied = text;
    _out.write(copyToClipboard(text));
  }

  /// The text on the clipboard.
  Future<String> read() async {
    if (!Platform.isWindows) return _readOnLinux();
    try {
      final ProcessResult result = await Process.run('powershell.exe', <String>[
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        _GET_SCRIPT,
      ], stdoutEncoding: utf8);
      if (result.exitCode == 0) return '${result.stdout}';
    } on Exception {
      // PowerShell couldn't be started or sent bad text: use the fallback.
    }

    return _lastCopied;
  }

  /// Linux has no single clipboard program: Wayland desktops have
  /// `wl-paste`, and older X11 ones have `xclip`. Try each in turn.
  Future<String> _readOnLinux() async {
    final List<List<String>> pasteCommands = <List<String>>[
      <String>['wl-paste', '--no-newline'],
      <String>['xclip', '-selection', 'clipboard', '-o'],
    ];
    for (final List<String> command in pasteCommands) {
      try {
        final ProcessResult result = await Process.run(
          command.first,
          command.sublist(1),
          stdoutEncoding: utf8,
        );
        if (result.exitCode == 0) return '${result.stdout}';
      } on Exception {
        // Not installed: try the next one.
      }
    }

    return _lastCopied;
  }
}
