// Renders the examples off-screen and saves them as PNG screenshots for the
// README.
//
//   dart run tool/screenshots.dart
//
// Each frame is painted into memory (no terminal needed), turned into an
// HTML terminal window, and photographed by headless Microsoft Edge or
// Google Chrome. Set BROWSER to the browser's path if it is not found.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_tui/flutter_tui.dart';

import '../example/dashboard.dart' as dashboard;
import '../example/editor.dart' as editor;
import '../example/example.dart' as counter;
import '../example/form.dart' as form;

const String _outDir = 'screenshots';

Future<void> main() async {
  final browser = _findBrowser();
  if (browser == null) {
    stderr.writeln('No Edge or Chrome found; set BROWSER to its path.');
    exit(1);
  }
  Directory(_outDir).createSync(recursive: true);
  final work = Directory.systemTemp.createTempSync('flutter_tui_shots');

  Future<void> save(String name, String title, _Shooter shooter) async {
    final page = _toHtml(shooter.frame(), title);
    final html = File('${work.path}/$name.html')..writeAsStringSync(page.html);
    await _photograph(browser, html, '$_outDir/$name.png', page, work);
    stdout.writeln('  $_outDir/$name.png');
  }

  // A dashboard: split view, list, progress, slider, switches.
  var shot = _Shooter(
    const TuiApp(title: 'Deploy', home: dashboard.DashboardPage()),
    const Size(100, 26),
  );
  await shot.pump();
  await save('dashboard', 'dart run example/dashboard.dart', shot);
  shot.close();

  // The editor: line numbers, syntax colours, an unsaved change.
  shot = _Shooter(
    const TuiApp(
      title: 'Editor',
      home: editor.EditorPage(path: 'hello.dart', text: _editorSample),
    ),
    const Size(84, 24),
  );
  await shot.pump();
  await shot.key(LogicalKeyboardKey.home, control: true);
  for (var i = 0; i < 4; i++) {
    await shot.key(LogicalKeyboardKey.arrowDown);
  }
  await shot.key(LogicalKeyboardKey.end);
  await shot.type(" // and 'you'");
  await save('editor', 'dart run example/editor.dart', shot);
  shot.close();

  // The form, filled in.
  shot = _Shooter(
    const TuiApp(title: 'Download options', home: form.OptionsPage()),
    const Size(84, 26),
  );
  await shot.pump();
  await shot.type('https://example.com/talks/flutter-in-the-terminal');
  for (var i = 0; i < 4; i++) {
    await shot.key(LogicalKeyboardKey.tab);
  }
  await save('form', 'dart run example/form.dart', shot);

  // …and its confirm dialog.
  await shot.key(LogicalKeyboardKey.keyS, control: true);
  await save('dialog', 'dart run example/form.dart', shot);
  shot.close();

  // The Flutter counter.
  shot = _Shooter(const counter.CounterApp(), const Size(72, 16));
  await shot.pump();
  for (var i = 0; i < 3; i++) {
    await shot.key(LogicalKeyboardKey.enter);
  }
  await save('counter', 'dart run example/example.dart', shot);
  shot.close();

  work.deleteSync(recursive: true);
  exit(0);
}

const String _editorSample = '''
// Press F10 for the menu, Ctrl+S to save, Ctrl+Q to quit.
import 'dart:io';

void main() {
  final names = ['tui', 'flutter', 'dart'];
  for (final name in names) {
    print('Hello, \$name!');
  }
  if (stdout.hasTerminal) {
    print('Running in a terminal');
  }
}
''';

class _ShotBinding extends TuiBinding {
  _ShotBinding(Size size) : super(size: size, clipboardSink: StringBuffer());

  @override
  bool get autoFrames => false;
}

/// Drives one app in memory and reads its frames.
class _Shooter {
  final _ShotBinding _binding;

  _Shooter(Widget app, Size size) : _binding = _ShotBinding(size) {
    _binding.attachRootWidget(app);
  }

  Future<void> pump() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
      if (_binding.exited || !_binding.hasScheduledFrame) return;
      _binding.drawFrame();
    }
  }

  Future<void> key(LogicalKeyboardKey key, {bool control = false}) async {
    _binding.handleKeyEvent(KeyEvent(key, isControlPressed: control));
    await pump();
  }

  Future<void> type(String text) async {
    for (final rune in text.runes) {
      _binding.handleKeyEvent(KeyEvent.character(String.fromCharCode(rune)));
    }
    await pump();
  }

  _Frame frame() {
    final screen = _binding.screen..invalidate();
    final out = StringBuffer();
    screen.flush(out);

    return _Frame.parse(
      out.toString(),
      screen.width,
      screen.height,
      _binding.caret,
    );
  }

  void close() => _binding.exit();
}

// ---------------------------------------------------------------------------
// Frames: the escape codes a frame writes, read back into a grid of cells.

class _Style {
  int? fg;
  int? bg;
  bool bold = false;
  bool dim = false;
  bool italic = false;
  bool underline = false;
  bool inverse = false;
  bool strike = false;

  _Style copy() => _Style()
    ..fg = fg
    ..bg = bg
    ..bold = bold
    ..dim = dim
    ..italic = italic
    ..underline = underline
    ..inverse = inverse
    ..strike = strike;

  String get key => '$fg|$bg|$bold|$dim|$italic|$underline|$inverse|$strike';
}

class _Cell {
  String glyph = ' ';
  _Style style = _Style();
}

class _Frame {
  final int width;
  final int height;
  final List<List<_Cell>> cells;
  final Offset? caret;

  _Frame(this.width, this.height, this.caret)
    : cells = List.generate(
        height,
        (_) => List.generate(width, (_) => _Cell()),
      );

  static final RegExp _csi = RegExp(r'\x1B\[([0-9;:?]*)([@-~])');

  factory _Frame.parse(String codes, int width, int height, Offset? caret) {
    final frame = _Frame(width, height, caret);
    var style = _Style();
    var row = 0;
    var col = 0;

    void text(String run) {
      for (final cluster in clustersOf(run)) {
        final w = clusterWidth(cluster);
        if (row < height && col < width) {
          frame.cells[row][col]
            ..glyph = cluster
            ..style = style.copy();
          if (w == 2 && col + 1 < width) {
            frame.cells[row][col + 1]
              ..glyph = ''
              ..style = style.copy();
          }
        }
        col += w;
      }
    }

    var at = 0;
    for (final match in _csi.allMatches(codes)) {
      if (match.start > at) text(codes.substring(at, match.start));
      at = match.end;
      final params = match[1]!;
      switch (match[2]) {
        case 'H':
          final parts = params.split(';');
          row = int.parse(parts[0]) - 1;
          col = int.parse(parts[1]) - 1;
        case 'K':
          for (var c = col; c < width; c++) {
            frame.cells[row][c]
              ..glyph = ' '
              ..style = style.copy();
          }
        case 'm':
          style = _sgr(style, params);
      }
    }
    if (at < codes.length) text(codes.substring(at));

    return frame;
  }

  static _Style _sgr(_Style current, String params) {
    var style = current.copy();
    final codes = [
      for (final p in params.split(RegExp('[;:]'))) int.tryParse(p) ?? 0,
    ];
    for (var i = 0; i < codes.length; i++) {
      final code = codes[i];
      switch (code) {
        case 0:
          style = _Style();
        case 1:
          style.bold = true;
        case 2:
          style.dim = true;
        case 3:
          style.italic = true;
        case 4:
          style.underline = true;
        case 7:
          style.inverse = true;
        case 9:
          style.strike = true;
        case 22:
          style
            ..bold = false
            ..dim = false;
        case 23:
          style.italic = false;
        case 24:
          style.underline = false;
        case 27:
          style.inverse = false;
        case 29:
          style.strike = false;
        case 39:
          style.fg = null;
        case 49:
          style.bg = null;
        case >= 30 && <= 37:
          style.fg = _ansi[code - 30];
        case >= 90 && <= 97:
          style.fg = _ansi[code - 90 + 8];
        case >= 40 && <= 47:
          style.bg = _ansi[code - 40];
        case >= 100 && <= 107:
          style.bg = _ansi[code - 100 + 8];
        case 38 || 48 || 58:
          int? colour;
          if (i + 2 < codes.length && codes[i + 1] == 5) {
            colour = _palette(codes[i + 2]);
            i += 2;
          } else if (i + 4 < codes.length && codes[i + 1] == 2) {
            colour = (codes[i + 2] << 16) | (codes[i + 3] << 8) | codes[i + 4];
            i += 4;
          }
          if (code == 38) style.fg = colour;
          if (code == 48) style.bg = colour;
      }
    }

    return style;
  }
}

// ---------------------------------------------------------------------------
// Colours: a dark terminal theme like VS Code's.

const int _defaultBg = 0x1E1E1E;
const int _defaultFg = 0xCCCCCC;

const List<int> _ansi = [
  0x000000, 0xCD3131, 0x0DBC79, 0xE5E510, 0x2472C8, 0xBC3FBC, 0x11A8CD, //
  0xE5E5E5, 0x666666, 0xF14C4C, 0x23D18B, 0xF5F543, 0x3B8EEA, 0xD670D6,
  0x29B8DB, 0xFFFFFF,
];

int _palette(int index) {
  if (index < 16) return _ansi[index];
  if (index >= 232) {
    final v = 8 + (index - 232) * 10;

    return (v << 16) | (v << 8) | v;
  }
  const levels = [0, 95, 135, 175, 215, 255];
  final i = index - 16;

  return (levels[i ~/ 36] << 16) | (levels[i ~/ 6 % 6] << 8) | levels[i % 6];
}

int _mix(int a, int b, double t) {
  int channel(int shift) {
    final x = (a >> shift) & 0xFF;
    final y = (b >> shift) & 0xFF;

    return (x + (y - x) * t).round();
  }

  return (channel(16) << 16) | (channel(8) << 8) | channel(0);
}

String _css(int rgb) => '#${rgb.toRadixString(16).padLeft(6, '0')}';

// ---------------------------------------------------------------------------
// HTML: a terminal window with the frame inside.

const double _fontSize = 16;
const double _cellWidth = _fontSize * 1200 / 2048; // Cascadia Mono's advance.
const double _cellHeight = 20;
const int _margin = 36;
const int _titleBar = 34;
const int _padX = 14;
const int _padY = 12;

class _Page {
  final String html;
  final int width;
  final int height;

  const _Page(this.html, this.width, this.height);
}

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

_Page _toHtml(_Frame frame, String title) {
  final rows = StringBuffer();
  for (final row in frame.cells) {
    rows.write('<div class="row">');
    var c = 0;
    while (c < frame.width) {
      String keyOf(_Cell cell) => '${cell.style.key}|${cell.glyph == '█'}';
      final key = keyOf(row[c]);
      var end = c;
      final text = StringBuffer();
      while (end < frame.width && keyOf(row[end]) == key) {
        text.write(row[end].glyph);
        end++;
      }
      rows.write(_span(row[c].style, text.toString(), end - c));
      c = end;
    }
    rows.write('</div>');
  }

  final caret = frame.caret;
  final caretHtml = caret == null
      ? ''
      : '<div class="caret" style="left:${_padX + caret.dx * _cellWidth}px;'
            'top:${_padY + caret.dy * _cellHeight}px"></div>';

  final termWidth = (frame.width * _cellWidth).ceil() + 2 * _padX;
  final termHeight = (frame.height * _cellHeight).ceil() + 2 * _padY;
  final width = termWidth + 2 * _margin;
  final height = termHeight + _titleBar + 2 * _margin;

  final html =
      '''
<!doctype html>
<html><head><meta charset="utf-8"><style>
html,body{margin:0;background:transparent}
.win{position:absolute;left:${_margin}px;top:${_margin - 8}px;width:${termWidth}px;
  border-radius:10px;overflow:hidden;background:${_css(_defaultBg)};
  box-shadow:0 14px 40px rgba(0,0,0,.42),0 0 0 1px rgba(255,255,255,.09)}
.bar{height:${_titleBar}px;background:#2a2a2a;position:relative;
  border-bottom:1px solid #161616;box-sizing:border-box}
.dots{position:absolute;left:14px;top:11px;display:flex;gap:8px}
.dots i{width:12px;height:12px;border-radius:50%;display:block}
.title{position:absolute;left:0;right:0;top:0;line-height:${_titleBar}px;
  text-align:center;font-family:"Segoe UI",system-ui,sans-serif;
  font-size:13px;color:#9d9d9d}
.term{position:relative;height:${termHeight}px;padding:${_padY}px ${_padX}px;
  box-sizing:border-box;font-family:"Cascadia Mono",Consolas,monospace;
  font-size:${_fontSize}px;line-height:${_cellHeight}px;color:${_css(_defaultFg)};
  white-space:pre;font-variant-ligatures:none}
.row{height:${_cellHeight}px;display:flex}
.row span{display:block;flex:none;height:${_cellHeight}px;overflow:hidden}
.caret{position:absolute;width:2px;height:${_cellHeight}px;background:#e8e8e8}
</style></head><body>
<div class="win">
  <div class="bar"><div class="dots"><i style="background:#ff5f57"></i><i
    style="background:#febc2e"></i><i style="background:#28c840"></i></div>
    <div class="title">${_escape(title)}</div></div>
  <div class="term">$rows$caretHtml</div>
</div>
</body></html>
''';

  return _Page(html, width, height);
}

String _span(_Style style, String glyphs, int cells) {
  var text = glyphs;
  var fg = style.fg ?? _defaultFg;
  var bg = style.bg ?? _defaultBg;
  if (style.inverse) {
    final swap = fg;
    fg = style.bg ?? _defaultBg;
    bg = swap;
  }
  if (style.dim) fg = _mix(fg, bg, 0.45);
  // Solid blocks are painted as background, so they join up seamlessly.
  if (text.isNotEmpty && text.split('').every((c) => c == '█')) {
    bg = fg;
    text = ' ' * text.length;
  }
  final css = StringBuffer('width:${cells * _cellWidth}px;color:${_css(fg)}');
  if (bg != _defaultBg) css.write(';background:${_css(bg)}');
  if (style.bold) css.write(';font-weight:bold');
  if (style.italic) css.write(';font-style:italic');
  final lines = [
    if (style.underline) 'underline',
    if (style.strike) 'line-through',
  ];
  if (lines.isNotEmpty) css.write(';text-decoration:${lines.join(' ')}');

  return '<span style="$css">${_escape(text)}</span>';
}

// ---------------------------------------------------------------------------
// The browser that takes the photo.

String? _findBrowser() {
  final fromEnv = Platform.environment['BROWSER'];
  final candidates = [
    ?fromEnv,
    r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
    r'C:\Program Files\Microsoft\Edge\Application\msedge.exe',
    r'C:\Program Files\Google\Chrome\Application\chrome.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
    '/usr/bin/microsoft-edge',
  ];

  return candidates.where((path) => File(path).existsSync()).firstOrNull;
}

Future<void> _photograph(
  String browser,
  File html,
  String out,
  _Page page,
  Directory work,
) async {
  final result = await Process.run(browser, [
    '--headless=new',
    '--disable-gpu',
    '--hide-scrollbars',
    '--no-first-run',
    '--user-data-dir=${work.path}/profile',
    '--force-device-scale-factor=2',
    '--default-background-color=00000000',
    '--window-size=${page.width},${math.max(page.height - 8, 1)}',
    '--screenshot=${File(out).absolute.path}',
    html.absolute.uri.toString(),
  ]);
  if (!File(out).existsSync()) {
    throw StateError('Screenshot failed: ${result.stderr}');
  }
}
