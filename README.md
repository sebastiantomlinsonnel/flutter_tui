# flutter_tui

**Build terminal apps the way you build Flutter apps.**

`StatelessWidget`, `setState`, `Column`, `Navigator`, `Theme`, `showDialog`,
`testWidgets`: the Flutter you already know, drawn in any terminal, in **pure Dart**. You don't need the Flutter SDK, an engine or a C toolchain.
Just `dart run`.

[![pub package](https://img.shields.io/pub/v/flutter_tui.svg)](https://pub.dev/packages/flutter_tui)
[![Dart](https://img.shields.io/badge/dart-%3E%3D3.13-0175C2.svg)](https://dart.dev)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

![A deploy dashboard built with flutter_tui: a resizable split view, a service list, a progress bar, a slider, a switch and buttons](screenshots/dashboard.png)

<sub>Every screenshot on this page is a real frame, painted by flutter_tui
itself. See [How the screenshots are made](#how-the-screenshots-are-made).</sub>

---

## Why flutter_tui?

- **You already know it.** If you've written a Flutter app, you can write
  a flutter_tui app this afternoon. Widgets, elements, render objects,
  keys, `InheritedWidget`, `FutureBuilder`, `ValueListenableBuilder`: same
  names, same ideas.
- **Real apps, not just prompts.** Menu bars, dialogs, tabs, resizable
  split panes, dropdowns, file pickers, searchable pickers, snack bars, and
  a multi-line code editor with line numbers, syntax colours and undo.
- **Keyboard *and* mouse.** Tab focus traversal, shortcuts (`CallbackShortcuts`, `SingleActivator`), `&Save`-style mnemonics, plus
  clicks, double clicks, drags and the scroll wheel.
- **No flicker.** Frames are painted off-screen, and only the rows that
  changed are sent to the terminal.
- **Windows is first-class.** flutter_tui talks to the Windows console API
  directly over FFI, so keys and mouse work properly in Windows Terminal
  and the classic console, with no WSL needed. Linux and macOS terminals
  work through standard VT escape codes.
- **Testable like Flutter.** `testWidgets`, `find.text`,
  `tester.sendKeyEvent`, `tester.tap`. Tests run headless, so they need
  no terminal and work in CI.
- **Unicode-aware.** Wide CJK characters, emoji and combining characters
  are measured by grapheme cluster, so your borders line up.

## Quick start

```sh
dart pub add flutter_tui
```

```dart
import 'package:flutter_tui/flutter_tui.dart';

Future<void> main() => runApp(const TuiApp(title: 'Hello', home: Hello()));

class Hello extends StatefulWidget {
  const Hello({super.key});

  @override
  State<Hello> createState() => _HelloState();
}

class _HelloState extends State<Hello> {
  int _count = 0;

  @override
  Widget build(BuildContext context) =>
      Scaffold(
        appBar: const AppBar(title: Text('Hello, terminal')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 1,
            children: [
              Text('Pressed $_count times'),
              ElevatedButton(
                autofocus: true,
                onPressed: () => setState(() => _count++),
                child: const Text('Press me'),
              ),
            ],
          ),
        ),
        bottomBar: const StatusBar(
          children: [KeyHint('Enter', 'Press'), KeyHint('Ctrl+C', 'Quit')],
        ),
      );
}
```

Save it as `bin/hello.dart` and run it:

```sh
dart run bin/hello.dart
```

Sizes are in **terminal cells**: `SizedBox(width: 20)` is 20 columns, and
`EdgeInsets.all(1)` is one cell of padding.

## Gallery

<table>
  <tr>
    <td width="50%"><img src="screenshots/editor.png" alt="A code editor with a menu bar, tabs, line numbers and Dart syntax colours"></td>
    <td width="50%"><img src="screenshots/form.png" alt="A form with text fields, a dropdown, radio buttons, a switch and a checkbox"></td>
  </tr>
  <tr>
    <td><b>Code editor:</b> <code>MenuBar</code>, <code>TabBar</code> and a
    multi-line <code>TextField</code> with line numbers and a custom
    controller for syntax colours.<br><code>dart run example/editor.dart</code></td>
    <td><b>Forms:</b> <code>TextField</code>, <code>DropdownButton</code>,
    <code>Radio</code>, <code>SwitchListTile</code> and
    <code>CheckboxListTile</code>, building a live command line.<br><code>dart run example/form.dart</code></td>
  </tr>
  <tr>
    <td><img src="screenshots/dialog.png" alt="A confirm dialog over the form"></td>
    <td><img src="screenshots/counter.png" alt="The Flutter counter app in a terminal"></td>
  </tr>
  <tr>
    <td><b>Dialogs:</b> <code>await showConfirm(...)</code> returns a
    <code>bool</code>, just like <code>showDialog</code> in Flutter.</td>
    <td><b>The counter app</b> from <code>flutter create</code>, in a
    terminal.<br><code>dart run example/example.dart</code></td>
  </tr>
</table>

## What's in the box

|                       |                                                                                                                                                                                                                                     |
|-----------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **App structure**     | `TuiApp`, `Scaffold`, `AppBar`, `StatusBar`, `KeyHint`, `Navigator`, `PageRoute`, `DialogRoute`, `PopupRoute`, `Overlay`, `ScaffoldMessenger`, `SnackBar`, `Theme` (dark and light)                                                 |
| **Layout**            | `Row`, `Column`, `Flex`, `Expanded`, `Flexible`, `Spacer`, `Stack`, `Positioned`, `Padding`, `Align`, `Center`, `SizedBox`, `Container`, `ConstrainedBox`, `IntrinsicWidth`, `LayoutBuilder`, `SplitView`                           |
| **Input**             | `TextField` (single and multi-line, line numbers, selection, undo/redo, completion pop-ups, smart indents), `ElevatedButton`, `TextButton`, `Checkbox`, `Switch`, `Radio`, `Slider`, `DropdownButton`, and the `…ListTile` versions |
| **Lists & scrolling** | `ListView`, `SingleChildScrollView`, `Scrollbar`, `SelectionList` (keyboard-driven, with a selected row)                                                                                                                            |
| **Menus & dialogs**   | `MenuBar`, `SubmenuButton`, `MenuItemButton`, `CheckboxMenuButton`, `AlertDialog`, `showConfirm`, `showMessage`, `showTextInput`, `showChoices`, `showPicker` (searchable), `showTickPicker`, `showFilePicker`                      |
| **Feedback**          | `LinearProgressIndicator` (to ⅛ of a cell), `CircularProgressIndicator`, `TabBar` / `TabBarView`                                                                                                                                    |
| **Input plumbing**    | `Focus`, `FocusScope`, `FocusNode`, `CallbackShortcuts`, `SingleActivator`, `CharacterActivator`, `GestureDetector`, `Listener`, `MnemonicText`                                                                                     |
| **Async & state**     | `FutureBuilder`, `StreamBuilder`, `ValueListenableBuilder`, `ListenableBuilder`, `AnimatedBuilder`, `ChangeNotifier`, `ValueNotifier`                                                                                               |
| **Painting**          | `CustomPaint` / `CustomPainter`, `RichText` / `TextSpan`, `BoxDecoration` with titled borders (light, rounded, heavy, double, ASCII), true colour and the 256-colour palette                                                        |

## Testing

Import `package:flutter_tui/testing.dart` and write tests the way you would
for Flutter. Widgets render into an in-memory screen, so you can find
widgets, send keys and clicks, and even assert on the exact text on screen.

```dart
import 'package:flutter_tui/flutter_tui.dart';
import 'package:flutter_tui/testing.dart';

import '../example/example.dart';

void main() {
  testWidgets('the + button counts up', (tester) async {
    await tester.pumpWidget(const CounterApp());
    expect(find.text('0'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter); // + has focus
    expect(find.text('1'), findsOneWidget);
    expect(tester.screenText, contains('You have pushed the button'));
  });
}
```

`WidgetTester` also has `tap`, `drag`, `scroll`, `typeText`, `enterText`,
`paste`, `resize` and `caret`, and `screenLines` for golden-style checks.

## Examples

| Example                                    | Shows                                                 | Run it                                     |
|--------------------------------------------|-------------------------------------------------------|--------------------------------------------|
| [`example.dart`](example/example.dart)     | The Flutter counter                                   | `dart run example/example.dart`            |
| [`dashboard.dart`](example/dashboard.dart) | Split view, list, progress, slider, switches          | `dart run example/dashboard.dart`          |
| [`form.dart`](example/form.dart)           | Fields, dropdown, radios, shortcuts, a confirm dialog | `dart run example/form.dart`               |
| [`editor.dart`](example/editor.dart)       | Menu bar, tabs, a code editor with syntax colours     | `dart run example/editor.dart [file.dart]` |

## How the screenshots are made

The screenshots come from [`tool/screenshots.dart`](tool/screenshots.dart).
It runs each example in memory, presses keys the way a test does, reads the
finished frame, and has headless Edge or Chrome turn it into a PNG. When
the UI changes, update them all with one command:

```sh
dart run tool/screenshots.dart
```

## Status

flutter_tui is young (0.0.x), so expect the API to change between minor
versions while it settles. Bug reports and pull requests are very welcome.

## License

MIT. See [LICENSE](LICENSE).
