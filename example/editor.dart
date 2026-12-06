// A small script editor: menu bar, tabs, a code editor with line numbers
// and syntax colours, and a status bar — like the Scripter.
//
//   dart run example/editor.dart [file.dart]
import 'dart:io';

import 'package:flutter_tui/flutter_tui.dart';

Future<void> main(List<String> args) {
  final path = args.isEmpty ? 'untitled.dart' : args.first;
  final file = File(path);
  final text = file.existsSync() ? file.readAsStringSync() : _sample;

  return runApp(
    TuiApp(
      title: 'Editor',
      home: EditorPage(path: path, text: text),
    ),
  );
}

const String _sample = '''
// Press F10 for the menu, Ctrl+S to save, Ctrl+Q to quit.
void main() {
  final names = ['tui', 'flutter'];
  for (final name in names) {
    print('Hello, \$name!');
  }
}
''';

/// Colours Dart keywords, strings and comments.
class DartController extends TextEditingController {
  DartController({super.text});

  static final RegExp _token = RegExp(
    r"(//.*$)|('[^']*'?)|\b(void|final|var|const|for|in|if|else|return|class|import|new|true|false|null)\b",
  );

  @override
  TextSpan buildLineSpan(
    BuildContext context,
    int line,
    String text,
    TextStyle style,
  ) {
    final theme = Theme.of(context);
    final spans = <TextSpan>[];
    var at = 0;
    for (final match in _token.allMatches(text)) {
      if (match.start > at)
        spans.add(TextSpan(text: text.substring(at, match.start)));
      final color = match.group(1) != null
          ? theme.muted
          : match.group(2) != null
          ? Colors.green
          : Colors.magenta;
      spans.add(
        TextSpan(
          text: match[0],
          style: TextStyle(color: color),
        ),
      );
      at = match.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));

    return TextSpan(style: style, children: spans);
  }
}

class EditorPage extends StatefulWidget {
  final String path;
  final String text;

  const EditorPage({super.key, required this.path, required this.text});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final DartController _code = DartController(text: widget.text);
  final TextEditingController _notes = TextEditingController(
    text: 'Notes go here.',
  );

  @override
  void initState() {
    super.initState();
    _code.addListener(_changed);
  }

  @override
  void dispose() {
    _code
      ..removeListener(_changed)
      ..dispose();
    _notes.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _save() {
    File(widget.path).writeAsStringSync(_code.text);
    _code.markSaved();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Saved ${widget.path}')));
  }

  Future<void> _quit() async {
    if (_code.isModified &&
        !await showConfirm(
          context,
          title: 'Unsaved changes',
          message: 'Quit without saving?',
          yes: 'Quit',
          no: 'Cancel',
        )) {
      return;
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    const save = SingleActivator(LogicalKeyboardKey.keyS, control: true);
    const quit = SingleActivator(LogicalKeyboardKey.keyQ, control: true);
    final cursor = _code.cursor;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MenuBar(
              children: [
                SubmenuButton(
                  child: const Text('File'),
                  menuChildren: [
                    MenuItemButton(
                      shortcut: save,
                      onPressed: _save,
                      child: const Text('Save'),
                    ),
                    const MenuDivider(),
                    MenuItemButton(
                      shortcut: quit,
                      onPressed: _quit,
                      child: const Text('Quit'),
                    ),
                  ],
                ),
                SubmenuButton(
                  child: const Text('Edit'),
                  menuChildren: [
                    MenuItemButton(
                      shortcut: const SingleActivator(
                        LogicalKeyboardKey.keyZ,
                        control: true,
                      ),
                      onPressed: _code.undo,
                      child: const Text('Undo'),
                    ),
                    MenuItemButton(
                      shortcut: const SingleActivator(
                        LogicalKeyboardKey.keyY,
                        control: true,
                      ),
                      onPressed: _code.redo,
                      child: const Text('Redo'),
                    ),
                    MenuItemButton(
                      onPressed: _code.selectAll,
                      child: const Text('Select all'),
                    ),
                  ],
                ),
              ],
            ),
            TabBar(
              tabs: [
                Tab(text: '${_code.isModified ? '● ' : ''}${widget.path}'),
                const Tab(text: 'notes'),
              ],
            ),
          ],
        ),
        body: TabBarView(
          children: [
            TextField(
              controller: _code,
              autofocus: true,
              maxLines: null,
              showLineNumbers: true,
              tabText: '  ',
            ),
            TextField(controller: _notes, maxLines: null),
          ],
        ),
        bottomBar: StatusBar(
          children: const [
            KeyHint('F10', 'Menu'),
            KeyHint('Ctrl+S', 'Save'),
            KeyHint('Ctrl+Q', 'Quit'),
          ],
          trailing: [Text('Ln ${cursor.line + 1}, Col ${cursor.column + 1}')],
        ),
      ),
    );
  }
}
