/// A dialog for picking files and folders, and for choosing where to save.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:cmdline/cmdline.dart' show AnsiTheme;
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/material/app.dart';
import 'package:flutter_tui/src/material/buttons.dart';
import 'package:flutter_tui/src/material/selection_list.dart';
import 'package:flutter_tui/src/material/text_field.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/terminal/text_width.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';
import 'package:flutter_tui/src/widgets/navigator.dart';
import 'package:flutter_tui/src/widgets/theme.dart';
import 'package:path/path.dart' as p;

/// What a file picker is for.
enum FilePickerKind {
  /// Picking one file.
  open,

  /// Picking one or more files (Space ticks them).
  openMany,

  /// Picking a folder.
  folder,

  /// Choosing where to save.
  save,
}

/// Shows a folder listing with a name box; completes with the picked
/// paths, or null when cancelled.
///
/// [types] are the file endings to show (like `['txt', 'md']`); a button
/// switches between those and all files. A save picker doesn't ask about
/// replacing files: do that after it.
Future<List<String>?> showFilePicker(
  BuildContext context, {
  required FilePickerKind kind,
  required String title,
  String? folder,
  List<String> types = const [],
  String name = '',
}) => showDialog<List<String>>(
  context: context,
  builder: (context) => _FilePicker(
    kind: kind,
    title: title,
    folder: folder ?? Directory.current.path,
    types: types,
    name: name,
  ),
);

class _Entry {
  final String name;
  final String path;
  final bool isFolder;
  final int size;

  const _Entry(this.name, this.path, {required this.isFolder, this.size = 0});
}

class _FilePicker extends StatefulWidget {
  final FilePickerKind kind;
  final String title;
  final String folder;
  final List<String> types;
  final String name;

  const _FilePicker({
    required this.kind,
    required this.title,
    required this.folder,
    required this.types,
    required this.name,
  });

  @override
  State<_FilePicker> createState() => _FilePickerState();
}

class _FilePickerState extends State<_FilePicker> {
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );
  final FocusNode _listNode = FocusNode();
  final FocusNode _nameNode = FocusNode();
  final Set<String> _ticked = {};
  String _folder = '';
  List<_Entry> _entries = const [];
  int _picked = 0;
  bool _onlyTypes = false;
  String? _error;

  FilePickerKind get _kind => widget.kind;

  @override
  void initState() {
    super.initState();
    _onlyTypes = widget.types.isNotEmpty;
    if (!_load(_nearestFolder(widget.folder))) _load(Directory.current.path);
    if (_kind == FilePickerKind.save) {
      _nameNode.requestFocus();
    } else {
      _listNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _listNode.dispose();
    _nameNode.dispose();
    super.dispose();
  }

  static String _nearestFolder(String path) {
    var directory = Directory(path).absolute;
    while (!directory.existsSync()) {
      final parent = directory.parent;
      if (parent.path == directory.path) return Directory.current.path;
      directory = parent;
    }

    return directory.path;
  }

  bool _load(String path) {
    try {
      final entries = [
        for (final entity in Directory(path).listSync(followLinks: false))
          if (_shows(entity)) _read(entity),
      ]..sort(_compare);
      final parent = Directory(path).parent.path;
      if (parent != path) {
        entries.insert(0, _Entry('..', parent, isFolder: true));
      } else {
        entries.insertAll(0, _drives(path));
      }
      _folder = p.normalize(Directory(path).absolute.path);
      _entries = entries;
      _error = null;
      _picked = 0;

      return true;
    } on FileSystemException catch (error) {
      _error = error.osError?.message ?? error.message;

      return false;
    }
  }

  bool _shows(FileSystemEntity entity) {
    if (FileSystemEntity.isDirectorySync(entity.path)) return true;
    if (_kind == FilePickerKind.folder) return false;
    if (!_onlyTypes) return true;
    final lower = entity.path.toLowerCase();

    return widget.types.any((type) => lower.endsWith('.$type'));
  }

  static _Entry _read(FileSystemEntity entity) {
    final isFolder = FileSystemEntity.isDirectorySync(entity.path);
    var size = 0;
    if (entity is File) {
      try {
        size = entity.lengthSync();
      } on FileSystemException {
        size = 0;
      }
    }

    return _Entry(
      p.basename(entity.path),
      entity.path,
      isFolder: isFolder,
      size: size,
    );
  }

  static int _compare(_Entry a, _Entry b) {
    if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;

    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  static List<_Entry> _drives(String here) {
    if (!Platform.isWindows) return const [];

    return [
      for (final letter in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split(''))
        if (!here.toUpperCase().startsWith('$letter:') &&
            Directory('$letter:\\').existsSync())
          _Entry('$letter:', '$letter:\\', isFolder: true),
    ];
  }

  _Entry? get _current =>
      _picked >= 0 && _picked < _entries.length ? _entries[_picked] : null;

  void _move(int index) {
    if (_entries.isEmpty) return;
    setState(() {
      _picked = index.clamp(0, _entries.length - 1);
      final entry = _current;
      if (entry != null && !entry.isFolder) _name.text = entry.name;
    });
  }

  void _open() {
    final entry = _current;
    if (entry == null) return;
    if (entry.isFolder) {
      setState(() => _load(entry.path));
    } else {
      _name.text = entry.name;
      _accept();
    }
  }

  void _tick() {
    final entry = _current;
    if (entry == null || entry.isFolder) return;
    setState(() {
      if (!_ticked.remove(entry.path)) _ticked.add(entry.path);
    });
  }

  void _accept() {
    if (_ticked.isNotEmpty) {
      Navigator.pop(context, _ticked.toList());

      return;
    }
    final typed = _name.text.trim();
    if (_kind == FilePickerKind.folder && typed.isEmpty) {
      Navigator.pop(context, [_folder]);

      return;
    }
    if (typed.isEmpty) return;
    final path = p.normalize(
      p.isAbsolute(typed) ? typed : p.join(_folder, typed),
    );
    if (FileSystemEntity.isDirectorySync(path)) {
      if (_kind == FilePickerKind.folder) {
        Navigator.pop(context, [path]);
      } else {
        setState(() {
          if (_load(path)) _name.text = '';
        });
      }

      return;
    }
    if (_kind == FilePickerKind.save) {
      if (!FileSystemEntity.isDirectorySync(p.dirname(path))) {
        setState(() => _error = 'That folder does not exist.');

        return;
      }
    } else if (!FileSystemEntity.isFileSync(path)) {
      setState(() => _error = 'Cannot find "$typed".');

      return;
    }
    Navigator.pop(context, [path]);
  }

  void _toggleFilter() => setState(() {
    _onlyTypes = !_onlyTypes && widget.types.isNotEmpty;
    _load(_folder);
  });

  String get _okText => switch (_kind) {
    FilePickerKind.save => 'Save',
    FilePickerKind.folder => 'Use this folder',
    FilePickerKind.open => 'Pick',
    FilePickerKind.openMany =>
      _ticked.isEmpty ? 'Pick' : 'Pick ${_ticked.length}',
  };

  String get _filterText {
    if (widget.types.isEmpty) return 'All files';

    return _onlyTypes ? 'Only .${widget.types.join(' .')}' : 'All files';
  }

  KeyEventResult _onListKey(FocusNode node, KeyEvent event) {
    if (event.isControlPressed || event.isAltPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.backspace || LogicalKeyboardKey.arrowLeft:
        setState(() => _load(Directory(_folder).parent.path));

        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        if (_current?.isFolder ?? false) _open();

        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
        if (_ticked.isEmpty) {
          _open();
        } else {
          _accept();
        }

        return KeyEventResult.handled;
    }
    final typed = event.character;
    if (typed == ' ' && _kind == FilePickerKind.openMany) {
      _tick();
      _move(_picked + 1);

      return KeyEventResult.handled;
    }
    if (typed != null && typed != ' ') {
      // Typing goes to the name box.
      _name.text = typed;
      _nameNode.requestFocus();

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  KeyEventResult _onNameKey(FocusNode node, KeyEvent event) {
    if (event.isKey(LogicalKeyboardKey.arrowUp) ||
        event.isKey(LogicalKeyboardKey.arrowDown)) {
      _listNode.requestFocus();

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  static String _formatSize(int bytes) {
    const kb = 1024;
    if (bytes < kb) return '$bytes B';
    if (bytes < kb * kb) return '${(bytes / kb).ceil()} KB';

    return '${(bytes / kb / kb).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final width = math.min(84, screen.width - 4) - 4;
    final height = math.max(8, math.min(28, screen.height - 2) - 8);
    final glyphs = AnsiTheme.current.glyphs;
    final error = _error;

    return Dialog(
      title: widget.title,
      maxWidth: 84,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              fitText(_folder, width, keepEnd: true),
              style: TextStyle(color: theme.heading),
            ),
            SizedBox(
              height: height,
              child: SelectionList(
                focusNode: _listNode,
                itemCount: _entries.length,
                selected: _picked,
                onSelect: _move,
                onActivate: (_) {
                  if (_kind == FilePickerKind.openMany &&
                      !(_current?.isFolder ?? true) &&
                      _ticked.isNotEmpty) {
                    _accept();
                  } else {
                    _open();
                  }
                },
                onKeyEvent: _onListKey,
                itemBuilder: (context, i, selected, focused) {
                  final entry = _entries[i];
                  var mark = entry.isFolder ? glyphs.folder : glyphs.file;
                  if (_kind == FilePickerKind.openMany && !entry.isFolder) {
                    mark = _ticked.contains(entry.path)
                        ? glyphs.checked
                        : glyphs.unchecked;
                  }
                  final back = selected
                      ? (focused ? theme.primary : theme.selectionInactive)
                      : null;
                  final fore = selected
                      ? (focused ? theme.onPrimary : theme.onSelectionInactive)
                      : entry.isFolder
                      ? theme.heading
                      : null;

                  return Container(
                    color: back,
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: fore),
                      child: Row(
                        spacing: 1,
                        children: [
                          Expanded(
                            child: Text(
                              '$mark ${entry.name}',
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!entry.isFolder) Text(_formatSize(entry.size)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Text(
              error ??
                  (_kind == FilePickerKind.openMany
                      ? 'Space ticks a file, so you can pick several'
                      : ''),
              style: TextStyle(
                color: error != null ? theme.error : theme.muted,
              ),
            ),
            TextField(
              controller: _name,
              focusNode: _nameNode,
              decoration: InputDecoration(
                labelText: _kind == FilePickerKind.folder
                    ? 'Folder'
                    : 'File name',
                labelWidth: 11,
              ),
              onKeyEvent: _onNameKey,
              onSubmitted: (_) => _accept(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 1,
              children: [
                ElevatedButton(onPressed: _accept, child: Text(_okText)),
                TextButton(onPressed: _toggleFilter, child: Text(_filterText)),
                TextButton(
                  onPressed: () => Navigator.pop<List<String>>(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
