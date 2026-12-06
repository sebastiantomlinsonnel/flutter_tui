/// Testing tui apps without a terminal, like `flutter_test`.
///
/// ```dart
/// import 'package:flutter_tui/testing.dart';
/// import 'package:flutter_tui/flutter_tui.dart';
///
/// void main() {
///   testWidgets('counts', (tester) async {
///     await tester.pumpWidget(const CounterApp());
///     await tester.sendKeyEvent(LogicalKeyboardKey.enter);
///     expect(find.text('1'), findsOneWidget);
///   });
/// }
/// ```
library testing;

import 'dart:async';

import 'package:flutter_tui/flutter_tui.dart';
import 'package:test/test.dart' as t;

export 'package:test/test.dart';

/// Runs [callback] as a test, with a fresh [WidgetTester].
void testWidgets(
  String description,
  Future<void> Function(WidgetTester tester) callback, {
  Object? skip,
}) {
  t.test(description, () async {
    final tester = _current = WidgetTester._();
    try {
      await callback(tester);
    } finally {
      tester._tearDown();
      _current = null;
    }
  }, skip: skip);
}

class _TestBinding extends TuiBinding {
  _TestBinding(Size size, StringSink clipboard)
    : super(size: size, clipboardSink: clipboard);

  @override
  bool get autoFrames => false;
}

/// Drives widgets in a test: shows them, sends keys and clicks, and reads
/// what is on the (pretend) screen.
class WidgetTester {
  _TestBinding? _binding;

  /// What was copied to the clipboard (as escape codes).
  final StringBuffer clipboardOutput = StringBuffer();

  WidgetTester._();

  _TestBinding get _live {
    final binding = _binding;
    if (binding == null) throw StateError('Call pumpWidget first.');

    return binding;
  }

  /// The binding running the widgets.
  TuiBinding get binding => _live;

  void _tearDown() {
    _binding?.exit();
    _binding = null;
  }

  /// Shows [widget] on a screen of [size], then draws a frame.
  ///
  /// Calling it again updates the tree (like a rebuild), so state is kept
  /// where widgets match.
  Future<void> pumpWidget(
    Widget widget, {
    Size size = const Size(80, 24),
  }) async {
    final binding = _binding ??= _TestBinding(size, clipboardOutput);
    binding
      ..resize(size)
      ..attachRootWidget(widget);
    await pump();
  }

  /// Waits [duration] (if given), lets pending work run, and draws any
  /// frames that were asked for.
  Future<void> pump([Duration? duration]) async {
    if (duration != null) await Future<void>.delayed(duration);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
      final binding = _binding;
      if (binding == null || binding.exited || !binding.hasScheduledFrame) {
        return;
      }
      binding.drawFrame();
    }
  }

  /// Pumps until no more frames are asked for.
  Future<void> pumpAndSettle() => pump();

  /// Changes the screen size.
  Future<void> resize(Size size) async {
    _live.resize(size);
    await pump();
  }

  /// Presses [key], with any modifiers.
  Future<void> sendKeyEvent(
    LogicalKeyboardKey key, {
    bool control = false,
    bool alt = false,
    bool shift = false,
  }) async {
    _live.handleKeyEvent(
      KeyEvent(
        key,
        character: key == LogicalKeyboardKey.space && !control && !alt
            ? ' '
            : null,
        isControlPressed: control,
        isAltPressed: alt,
        isShiftPressed: shift,
      ),
    );
    await pump();
  }

  /// Types [text], one character at a time, into whatever has focus.
  /// With [burst] the keys come as a terminal sends pasted text (see
  /// [KeyEvent.isBurst]).
  Future<void> typeText(String text, {bool burst = false}) async {
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final key = KeyEvent.character(char);
      _live.handleKeyEvent(
        burst
            ? KeyEvent(
                key.logicalKey,
                character: char,
                isShiftPressed: key.isShiftPressed,
                isBurst: true,
              )
            : key,
      );
    }
    await pump();
  }

  /// Taps the field found by [finder], selects all its text and types
  /// [text] over it.
  Future<void> enterText(Finder finder, String text) async {
    await tap(finder);
    await sendKeyEvent(LogicalKeyboardKey.keyA, control: true);
    if (text.isEmpty) {
      await sendKeyEvent(LogicalKeyboardKey.backspace);
    } else {
      await typeText(text);
    }
  }

  /// Pastes [text] into whatever has focus.
  Future<void> paste(String text) async {
    FocusManager.instance.handlePaste(text);
    await pump();
  }

  /// Clicks the middle of the widget found by [finder] (or [at] inside it).
  /// [clicks] 2 makes it a double click, 3 a triple click.
  Future<void> tap(
    Finder finder, {
    Offset? at,
    int button = 0,
    int clicks = 1,
    bool shift = false,
  }) async {
    final rect = getRect(finder);
    final point = at == null ? rect.center : rect.topLeft + at;
    _live
      ..handlePointerEvent(
        PointerEvent(
          PointerKind.down,
          point,
          button: button,
          clicks: clicks,
          shift: shift,
        ),
      )
      ..handlePointerEvent(PointerEvent(PointerKind.up, point, button: button));
    await pump();
  }

  /// Presses the mouse at [from] inside the widget found by [finder],
  /// drags it to [to] and lets go.
  Future<void> drag(Finder finder, Offset from, Offset to) async {
    final origin = getRect(finder).topLeft;
    _live
      ..handlePointerEvent(PointerEvent(PointerKind.down, origin + from))
      ..handlePointerEvent(PointerEvent(PointerKind.move, origin + to))
      ..handlePointerEvent(PointerEvent(PointerKind.up, origin + to));
    await pump();
  }

  /// Turns the mouse wheel over the widget found by [finder]; positive
  /// [notches] scroll down.
  Future<void> scroll(Finder finder, int notches) async {
    _live.handlePointerEvent(
      PointerEvent(
        PointerKind.scroll,
        getRect(finder).center,
        scrollDelta: notches,
      ),
    );
    await pump();
  }

  /// Where the widget found by [finder] was painted.
  Rect getRect(Finder finder) {
    final render = _single(finder).findRenderObject();
    if (render == null) throw StateError('$finder has no render object.');

    return render.paintBounds;
  }

  Element _single(Finder finder) {
    final found = finder.evaluate().toList();
    if (found.length != 1) {
      throw StateError(
        'Expected one match for $finder, found ${found.length}.',
      );
    }

    return found.single;
  }

  /// The widget found by [finder].
  T widget<T extends Widget>(Finder finder) => _single(finder).widget as T;

  /// The state of the stateful widget found by [finder].
  T state<T extends State>(Finder finder) =>
      (_single(finder) as StatefulElement).state as T;

  /// The context of the widget found by [finder].
  BuildContext element(Finder finder) => _single(finder);

  /// The rows on screen, without styles or trailing spaces.
  List<String> get screenLines => [
    for (final row in _live.screen.rows) row.trimRight(),
  ];

  /// Everything on screen, one row per line.
  String get screenText => screenLines.join('\n');

  /// Where the terminal cursor is (a focused text field's caret).
  Offset? get caret => _live.caret;

  /// The focused node.
  FocusNode? get primaryFocus => FocusManager.instance.primaryFocus;

  Iterable<Element> _allElements() sync* {
    final root = _binding?.rootElement;
    if (root == null) return;
    final pending = <Element>[root];
    while (pending.isNotEmpty) {
      final element = pending.removeLast();
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) continue;
      yield element;
      final children = <Element>[];
      element.visitChildren(children.add);
      pending.addAll(children.reversed);
    }
  }
}

WidgetTester? _current;

/// Finds widgets in the tree, for [WidgetTester] and the `finds…`
/// matchers.
class Finder {
  final String _description;
  final bool Function(Element element) _test;

  Finder._(this._description, this._test);

  /// The matching elements, in tree order (hidden routes and offstage
  /// widgets are skipped).
  Iterable<Element> evaluate() {
    final tester = _current;
    if (tester == null) return const [];

    return tester._allElements().where(_test);
  }

  /// Only the first match.
  Finder get first {
    final all = this;

    return Finder._(
      'first of $_description',
      (e) => identical(all.evaluate().firstOrNull, e),
    );
  }

  /// Only the last match.
  Finder get last {
    final all = this;

    return Finder._(
      'last of $_description',
      (e) => identical(all.evaluate().lastOrNull, e),
    );
  }

  /// Only match number [index].
  Finder at(int index) {
    final all = this;

    return Finder._(
      'match $index of $_description',
      (e) => identical(all.evaluate().elementAtOrNull(index), e),
    );
  }

  @override
  String toString() => _description;
}

/// Ways to find widgets: `find.text('OK')`, `find.byType(TextField)`.
class CommonFinders {
  const CommonFinders._();

  static String? _textOf(Widget widget) {
    if (widget is Text) return widget.data ?? widget.textSpan?.toPlainText();

    return null;
  }

  /// [Text] widgets showing exactly [text].
  Finder text(String text) =>
      Finder._('text "$text"', (e) => _textOf(e.widget) == text);

  /// [Text] widgets containing [pattern].
  Finder textContaining(Pattern pattern) => Finder._(
    'text containing "$pattern"',
    (e) => _textOf(e.widget)?.contains(pattern) ?? false,
  );

  /// Widgets of exactly type [type].
  Finder byType(Type type) =>
      Finder._('type $type', (e) => e.widget.runtimeType == type);

  /// The widget with [key].
  Finder byKey(Key key) => Finder._('key $key', (e) => e.widget.key == key);

  /// The widget [widget] itself.
  Finder byWidget(Widget widget) =>
      Finder._('widget $widget', (e) => identical(e.widget, widget));

  /// Widgets that [predicate] accepts.
  Finder byWidgetPredicate(
    bool Function(Widget widget) predicate, {
    String description = 'widget predicate',
  }) => Finder._(description, (e) => predicate(e.widget));
}

/// Finds widgets. Use inside [testWidgets].
const CommonFinders find = CommonFinders._();

class _FindsCount extends t.Matcher {
  final int? exactly;
  final int atLeast;

  const _FindsCount({this.exactly, this.atLeast = 0});

  @override
  bool matches(Object? item, Map<Object?, Object?> matchState) {
    if (item is! Finder) return false;
    final count = item.evaluate().length;
    matchState['count'] = count;

    return exactly != null ? count == exactly : count >= atLeast;
  }

  @override
  t.Description describe(t.Description description) => description.add(
    exactly != null
        ? 'finds exactly $exactly widget(s)'
        : 'finds at least $atLeast widget(s)',
  );

  @override
  t.Description describeMismatch(
    Object? item,
    t.Description mismatchDescription,
    Map<Object?, Object?> matchState,
    bool verbose,
  ) => mismatchDescription.add('found ${matchState['count']} for $item');
}

/// Matches a [Finder] that finds exactly one widget.
const t.Matcher findsOneWidget = _FindsCount(exactly: 1);

/// Matches a [Finder] that finds nothing.
const t.Matcher findsNothing = _FindsCount(exactly: 0);

/// Matches a [Finder] that finds at least one widget.
const t.Matcher findsWidgets = _FindsCount(atLeast: 1);

/// Matches a [Finder] that finds exactly [n] widgets.
t.Matcher findsNWidgets(int n) => _FindsCount(exactly: n);
