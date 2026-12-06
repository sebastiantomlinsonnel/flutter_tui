/// The low-level terminal layer: raw keys, mouse and paste input, an
/// off-screen [Screen] that only redraws changed rows, text measuring, and a
/// [Document] with undo.
///
/// This is what `package:flutter_tui/tui.dart` is built on. Use it directly only for
/// hand-drawn, imperative apps; new apps should use the widgets in
/// `package:flutter_tui/tui.dart` instead. The two libraries share some names (like
/// `Key` and `KeyEvent`), so import only one of them in a file.
library terminal;

export 'package:flutter_tui/src/terminal/clipboard.dart';
export 'package:flutter_tui/src/terminal/console_input.dart';
export 'package:flutter_tui/src/terminal/input_parser.dart';
export 'package:flutter_tui/src/terminal/screen.dart';
export 'package:flutter_tui/src/terminal/terminal.dart';
export 'package:flutter_tui/src/terminal/text_width.dart';
export 'package:flutter_tui/src/terminal/windows_console.dart';
export 'package:flutter_tui/src/text/document.dart';
export 'package:flutter_tui/src/text/file_io.dart';
export 'package:flutter_tui/src/text/pos.dart';
