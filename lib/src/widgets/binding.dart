/// Running an app: the frame loop, input, and the terminal.
library;

import 'dart:async';
import 'dart:io';

import 'package:cmdline/ansi_constants.dart'
    show HIDE_CURSOR, SHOW_CURSOR, SYNC_END, SYNC_START, CLEAR_SCREEN;
import 'package:cmdline/cmdline.dart' show cursorTo, windowTitle;
import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/terminal/clipboard.dart';
import 'package:flutter_tui/src/terminal/input_parser.dart' as raw;
import 'package:flutter_tui/src/terminal/screen.dart';
import 'package:flutter_tui/src/terminal/terminal.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/focus.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/keyboard.dart';

const Duration _resizePoll = Duration(milliseconds: 150);
const Duration _doubleClick = Duration(milliseconds: 400);

/// Runs the app: builds widgets, lays them out, paints them to the
/// screen, and sends keys and mouse events to them.
///
/// [runApp] makes one that talks to the real terminal; tests use one that
/// draws to memory (see `package:flutter_tui/testing.dart`).
class TuiBinding {
  static TuiBinding? _instance;

  /// The running binding.
  static TuiBinding get instance {
    final binding = _instance;
    if (binding == null) {
      throw StateError('No app is running. Call runApp() first.');
    }

    return binding;
  }

  /// The running binding, or null.
  static TuiBinding? get maybeInstance => _instance;

  /// Builds elements.
  late final BuildOwner buildOwner = BuildOwner(
    onBuildScheduled: scheduleFrame,
  );

  /// The off-screen grid frames are painted into.
  final Screen screen = Screen();

  /// The system clipboard.
  final Clipboard clipboard;

  final ValueNotifier<Size> _size;
  final List<VoidCallback> _postFrame = [];
  Element? _root;
  bool _framePending = false;
  List<RenderObject> _captured = const [];
  DateTime _lastClick = DateTime(0);
  Offset? _lastClickAt;
  int _clicks = 0;
  bool _exited = false;

  /// The window title (set by `Title` and `TuiApp`).
  String? title;

  /// Where the terminal cursor was put by the last frame, if anywhere.
  Offset? caret;

  /// Creates a binding for a screen of [size], and makes it the running
  /// one.
  TuiBinding({required Size size, required StringSink clipboardSink})
    : _size = ValueNotifier(size),
      clipboard = Clipboard(clipboardSink) {
    _instance = this;
    screen.resize(size.width, size.height);
    RenderObject.onNeedsFrame = scheduleFrame;
    FocusManager.instance = FocusManager()
      ..onFocusChanged = (node) => addPostFrameCallback(() {
        node.context?.findRenderObject()?.showOnScreen();
      });
  }

  /// The screen size.
  Size get size => _size.value;

  /// The root element, once [attachRootWidget] has run.
  Element? get rootElement => _root;

  /// Whether a frame is waiting to be drawn.
  bool get hasScheduledFrame => _framePending;

  /// Whether frames are drawn by themselves (false in tests, which call
  /// `pump`).
  bool get autoFrames => true;

  /// Puts [app] on screen.
  /// Calling it again swaps in a new [app], keeping the state of widgets
  /// that match, as a rebuild would.
  void attachRootWidget(Widget app) {
    final view = _View(
      child: ValueListenableBuilder<Size>(
        valueListenable: _size,
        builder: (context, size, child) => MediaQuery(
          data: MediaQueryData(size: size),
          child: child!,
        ),
        child: FocusScope(node: FocusManager.instance.rootScope, child: app),
      ),
    );
    final existing = _root;
    if (existing != null) {
      existing.update(view);
    } else {
      _root = view.createElement()..mount(null, buildOwner);
    }
    scheduleFrame();
  }

  /// Asks for a new frame soon.
  void scheduleFrame() {
    if (_framePending || _exited) return;
    _framePending = true;
    if (autoFrames) scheduleMicrotask(drawFrame);
  }

  /// Runs [callback] once, after the next frame is drawn.
  void addPostFrameCallback(VoidCallback callback) {
    _postFrame.add(callback);
    scheduleFrame();
  }

  /// Changes the screen size.
  void resize(Size newSize) {
    if (newSize == size) return;
    screen.resize(newSize.width, newSize.height);
    _size.value = newSize;
    scheduleFrame();
  }

  /// Builds, lays out and paints a frame, then shows it.
  void drawFrame() {
    _framePending = false;
    final root = _root;
    if (root == null || _exited) return;
    buildOwner.buildScope();
    syncRenderTree(root);
    final view = root.renderObject!..layout(BoxConstraints.tight(size));
    RenderObject.frame++;
    final canvas = Canvas(screen);
    view.paintAt(canvas, Offset.zero);
    caret = canvas.caret;
    present(canvas);
    final callbacks = [..._postFrame];
    _postFrame.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  /// Shows a painted frame. The terminal binding writes it out.
  void present(Canvas canvas) {}

  /// Handles one event from the terminal.
  /// [burst] marks keys that came faster than anyone types (see
  /// [KeyEvent.isBurst]).
  void handleInput(raw.InputEvent event, {bool burst = false}) {
    switch (event) {
      case raw.KeyEvent():
        handleKeyEvent(KeyEvent.fromRaw(event, burst: burst));
      case raw.MouseEvent():
        handlePointerEvent(_pointerFrom(event));
      case raw.PasteEvent():
        FocusManager.instance.handlePaste(event.text);
    }
  }

  /// Sends a key to the focused widget. Ctrl+C quits if nothing uses it.
  void handleKeyEvent(KeyEvent event) {
    final used = FocusManager.instance.handleKeyEvent(event);
    if (!used && event.isCtrl('c')) exit();
  }

  PointerEvent _pointerFrom(raw.MouseEvent event) {
    final at = Offset(event.x, event.y);
    final kind = switch (event.action) {
      raw.MouseAction.press => PointerKind.down,
      raw.MouseAction.release => PointerKind.up,
      raw.MouseAction.drag => PointerKind.move,
      raw.MouseAction.wheelUp ||
      raw.MouseAction.wheelDown => PointerKind.scroll,
    };
    if (kind == PointerKind.down) {
      final now = DateTime.now();
      _clicks = at == _lastClickAt && now.difference(_lastClick) < _doubleClick
          ? _clicks + 1
          : 1;
      _lastClick = now;
      _lastClickAt = at;
    }

    return PointerEvent(
      kind,
      at,
      button: event.button,
      scrollDelta: switch (event.action) {
        raw.MouseAction.wheelUp => -1,
        raw.MouseAction.wheelDown => 1,
        _ => 0,
      },
      clicks: kind == PointerKind.scroll ? 1 : _clicks,
      shift: event.shift,
      control: event.ctrl,
      alt: event.alt,
    );
  }

  /// Sends a mouse event to the deepest widget under it that wants it.
  /// After a button goes down, moves and the release go to whatever took
  /// the press.
  void handlePointerEvent(PointerEvent event) {
    final view = _root?.renderObject;
    if (view == null) return;
    if (event.kind == PointerKind.move || event.kind == PointerKind.up) {
      final captured = _captured;
      if (event.kind == PointerKind.up) _captured = const [];
      for (final target in captured) {
        if (target.handleEvent(event)) return;
      }
      if (event.kind == PointerKind.move) return;
    }
    final path = <RenderObject>[];
    view.hitTest(path, event.position);
    for (final target in path) {
      if (target.handleEvent(event)) {
        if (event.kind == PointerKind.down) _captured = [target];
        scheduleFrame();

        return;
      }
    }
  }

  /// Writes escape codes straight to the terminal, for things outside the
  /// screen like taskbar progress. Does nothing in tests.
  void writeEscape(String codes) {}

  /// Puts the terminal back in app mode after another program (like a
  /// file manager or an editor) changed it, and redraws everything.
  void reapplyTerminal() {
    screen.invalidate();
    scheduleFrame();
  }

  /// Stops the app: disposes every widget and gives the terminal back.
  void exit() {
    if (_exited) return;
    _root?.unmount();
    _root = null;
    _exited = true;
    if (identical(_instance, this)) _instance = null;
    RenderObject.onNeedsFrame = null;
    onExit();
  }

  /// Whether [exit] has run.
  bool get exited => _exited;

  /// Called by [exit]. The terminal binding restores the terminal here.
  void onExit() {}
}

class _View extends SingleChildRenderObjectWidget {
  const _View({super.child});

  @override
  RenderView createRenderObject(BuildContext context) => RenderView();
}

/// Ends the app, as in Flutter.
abstract final class SystemNavigator {
  /// Quits the running app; `runApp` then returns.
  static Future<void> pop() async => TuiBinding.maybeInstance?.exit();
}

class _TerminalBinding extends TuiBinding {
  final Terminal terminal;
  final Completer<void> done = Completer<void>();
  final raw.InputParser _parser = raw.InputParser();
  StreamSubscription<List<int>>? _input;
  Timer? _poll;
  String? _shownTitle;

  _TerminalBinding(this.terminal)
    : super(size: Size(terminal.width, terminal.height), clipboardSink: stdout);

  void start() {
    terminal.enter();
    _input = terminal.input().listen((bytes) {
      final events = _parser.feed(bytes);
      final burst = events.whereType<raw.KeyEvent>().length > 2;
      for (final event in events) {
        handleInput(event, burst: burst);
      }
    });
    _poll = Timer.periodic(_resizePoll, (_) => _checkSize());
  }

  void _checkSize() {
    final now = Size(terminal.width, terminal.height);
    if (now == size) return;
    screen.invalidate();
    stdout.write(CLEAR_SCREEN);
    resize(now);
  }

  @override
  void present(Canvas canvas) {
    final out = StringBuffer()
      ..write(SYNC_START)
      ..write(HIDE_CURSOR);
    screen.flush(out);
    final at = canvas.caret;
    if (at != null) {
      out
        ..write(cursorTo(at.dy + 1, at.dx + 1))
        ..write(SHOW_CURSOR);
    }
    out.write(SYNC_END);
    final wanted = title;
    if (wanted != null && wanted != _shownTitle) {
      out.write(windowTitle(wanted));
      _shownTitle = wanted;
    }
    stdout.write(out);
  }

  @override
  void writeEscape(String codes) => stdout.write(codes);

  @override
  void reapplyTerminal() {
    terminal.reapply();
    stdout.write(CLEAR_SCREEN);
    super.reapplyTerminal();
  }

  @override
  void onExit() {
    unawaited(_input?.cancel());
    _poll?.cancel();
    terminal.leave();
    if (!done.isCompleted) done.complete();
  }
}

final List<String> _debugLog = [];

/// Prints [message] after the app ends (printing while it runs would draw
/// over the screen). `print` calls inside the app come here too.
void debugPrint(Object? message) {
  if (TuiBinding.maybeInstance == null) {
    stdout.writeln(message);
  } else {
    _debugLog.add('$message');
  }
}

/// Runs [app] full screen until it quits (see [SystemNavigator.pop]).
///
/// The terminal is put back as it was when the app ends, even if it
/// crashes. On a crash [onCrash] can save the user's work: give back where
/// it went, and that is printed with the error.
///
/// ```dart
/// Future<void> main() => runApp(const MyApp());
/// ```
Future<void> runApp(Widget app, {String? Function()? onCrash}) async {
  if (!stdin.hasTerminal || !stdout.hasTerminal) {
    stderr.writeln('This app needs a real terminal.');
    exitCode = 1;

    return;
  }
  final binding = _TerminalBinding(Terminal());

  void crashed(Object error, StackTrace stack) {
    Terminal.restoreAll();
    stderr
      ..writeln('The app crashed: $error')
      ..writeln(stack);
    final saved = onCrash?.call();
    if (saved != null) stderr.writeln('Your unsaved work is in $saved');
    for (final line in _debugLog) {
      stdout.writeln(line);
    }
    // The frame loop can't carry on after a crash.
    exit(1);
  }

  runZonedGuarded(
    () {
      binding
        ..start()
        ..attachRootWidget(app);
    },
    crashed,
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) => _debugLog.add(line),
    ),
  );
  await binding.done.future;
  for (final line in _debugLog) {
    stdout.writeln(line);
  }
  _debugLog.clear();
}

/// Sets the terminal window's title while it is in the tree.
class Title extends StatelessWidget {
  /// The title.
  final String title;

  /// The child.
  final Widget child;

  /// Creates a title.
  const Title({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    TuiBinding.maybeInstance?.title = title;

    return child;
  }
}
