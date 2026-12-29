/// App-wide colours and text styles.
library;

import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/widgets/framework.dart';

/// Extensions to make working with the theme easier
extension GetTheme on BuildContext {
  /// Returns the Theme of the current context
  ThemeData get theme => Theme.of(this);
}

/// The colours and styles every built-in widget uses. The defaults match
/// the look of `run`'s existing full-screen apps.
class ThemeData {
  /// The accent: focused buttons, selected tabs, highlights.
  final Color primary;

  /// Text on [primary].
  final Color onPrimary;

  /// The screen background (null keeps the terminal's own).
  final Color? background;

  /// Ordinary text (null keeps the terminal's own).
  final Color? onBackground;

  /// Panels, dialogs and menus.
  final Color surface;

  /// Text on [surface].
  final Color onSurface;

  /// App bars and status bars.
  final Color bar;

  /// Text on [bar].
  final Color onBar;

  /// Hints, disabled items and other quiet text.
  final Color muted;

  /// Borders and dividers.
  final Color border;

  /// Borders and markers of focused things.
  final Color focus;

  /// Selected text and list items.
  final Color selection;

  /// Text on [selection].
  final Color onSelection;

  /// Text field backgrounds.
  final Color field;

  /// Text in fields.
  final Color onField;

  /// Button backgrounds.
  final Color button;

  /// Text on buttons.
  final Color onButton;

  /// Headings and titles.
  final Color heading;

  /// Errors.
  final Color error;

  /// Warnings.
  final Color warning;

  /// Success.
  final Color success;

  /// The picked row of a list (or selected text) without the focus.
  final Color selectionInactive;

  /// Text on [selectionInactive].
  final Color onSelectionInactive;

  /// Quieter text on [bar], like key hints.
  final Color onBarMuted;

  /// Line numbers.
  final Color gutter;

  /// The line number of the cursor's line.
  final Color gutterCurrent;

  /// The background of the line the cursor is on.
  final Color currentLine;

  /// The background of a marked line, like the one a form field belongs to.
  final Color markedLine;

  /// Indent guides in code.
  final Color indentGuide;

  /// Computed values, like preprocessor text.
  final Color inline;

  /// Lines used for boxes and dialogs.
  final BorderStyle borderStyle;

  /// The base text style.
  final TextStyle textStyle;

  /// Creates a theme; anything left out uses the dark default.
  const ThemeData({
    this.primary = const Color.fromRGB(0, 90, 158),
    this.onPrimary = const Color.fromRGB(255, 255, 255),
    this.background,
    this.onBackground,
    this.surface = const Color.grey(4),
    this.onSurface = const Color.grey(22),
    this.bar = const Color.grey(3),
    this.onBar = const Color.grey(20),
    this.muted = const Color.grey(11),
    this.border = const Color.grey(8),
    this.focus = const Color.ansi(14),
    this.selection = const Color.fromRGB(0x26, 0x4F, 0x78),
    this.onSelection = const Color.fromRGB(255, 255, 255),
    this.field = const Color.grey(5),
    this.onField = const Color.grey(23),
    this.button = const Color.grey(8),
    this.onButton = const Color.fromRGB(255, 255, 255),
    this.heading = const Color.ansi(14),
    this.error = const Color.ansi(9),
    this.warning = const Color.ansi(11),
    this.success = const Color.ansi(10),
    this.selectionInactive = const Color.grey(6),
    this.onSelectionInactive = const Color.grey(22),
    this.onBarMuted = const Color.grey(13),
    this.gutter = const Color.grey(8),
    this.gutterCurrent = const Color.grey(17),
    this.currentLine = const Color.fromRGB(0x26, 0x28, 0x2E),
    this.markedLine = const Color.fromRGB(0x1E, 0x2A, 0x38),
    this.indentGuide = const Color.fromRGB(0x45, 0x48, 0x4F),
    this.inline = const Color.fromRGB(0xC5, 0x86, 0xC0),
    this.borderStyle = BorderStyle.rounded,
    this.textStyle = TextStyle.none,
  });

  /// The default dark theme.
  const ThemeData.dark() : this();

  /// A light theme.
  const ThemeData.light()
    : this(
        background: const Color.grey(23),
        onBackground: const Color.grey(2),
        surface: const Color.grey(21),
        onSurface: const Color.grey(2),
        bar: const Color.grey(19),
        onBar: const Color.grey(3),
        muted: const Color.grey(12),
        border: const Color.grey(15),
        focus: const Color.fromRGB(0, 90, 158),
        selection: const Color.fromRGB(0xAD, 0xD6, 0xFF),
        onSelection: const Color.grey(0),
        field: const Color.grey(22),
        onField: const Color.grey(1),
        button: const Color.grey(18),
        onButton: const Color.grey(1),
        heading: const Color.fromRGB(0, 90, 158),
      );

  /// A copy with some parts changed.
  ThemeData copyWith({
    Color? primary,
    Color? onPrimary,
    Color? background,
    Color? onBackground,
    Color? surface,
    Color? onSurface,
    Color? bar,
    Color? onBar,
    Color? muted,
    Color? border,
    Color? focus,
    Color? selection,
    Color? onSelection,
    Color? field,
    Color? onField,
    Color? button,
    Color? onButton,
    Color? heading,
    Color? error,
    Color? warning,
    Color? success,
    Color? selectionInactive,
    Color? onSelectionInactive,
    Color? onBarMuted,
    Color? gutter,
    Color? gutterCurrent,
    Color? currentLine,
    Color? markedLine,
    Color? indentGuide,
    Color? inline,
    BorderStyle? borderStyle,
    TextStyle? textStyle,
  }) => ThemeData(
    primary: primary ?? this.primary,
    onPrimary: onPrimary ?? this.onPrimary,
    background: background ?? this.background,
    onBackground: onBackground ?? this.onBackground,
    surface: surface ?? this.surface,
    onSurface: onSurface ?? this.onSurface,
    bar: bar ?? this.bar,
    onBar: onBar ?? this.onBar,
    muted: muted ?? this.muted,
    border: border ?? this.border,
    focus: focus ?? this.focus,
    selection: selection ?? this.selection,
    onSelection: onSelection ?? this.onSelection,
    field: field ?? this.field,
    onField: onField ?? this.onField,
    button: button ?? this.button,
    onButton: onButton ?? this.onButton,
    heading: heading ?? this.heading,
    error: error ?? this.error,
    warning: warning ?? this.warning,
    success: success ?? this.success,
    selectionInactive: selectionInactive ?? this.selectionInactive,
    onSelectionInactive: onSelectionInactive ?? this.onSelectionInactive,
    onBarMuted: onBarMuted ?? this.onBarMuted,
    gutter: gutter ?? this.gutter,
    gutterCurrent: gutterCurrent ?? this.gutterCurrent,
    currentLine: currentLine ?? this.currentLine,
    markedLine: markedLine ?? this.markedLine,
    indentGuide: indentGuide ?? this.indentGuide,
    inline: inline ?? this.inline,
    borderStyle: borderStyle ?? this.borderStyle,
    textStyle: textStyle ?? this.textStyle,
  );

  /// A border all round in this theme's style and colour.
  Border get defaultBorder => Border.all(style: borderStyle, color: border);
}

/// Shares a [ThemeData] with everything below it.
class Theme extends InheritedWidget {
  /// The theme.
  final ThemeData data;

  /// Creates a theme.
  const Theme({super.key, required this.data, required super.child});

  /// The nearest theme above [context], or the default one.
  static ThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Theme>()?.data ??
      const ThemeData();

  @override
  bool updateShouldNotify(Theme oldWidget) => !identical(data, oldWidget.data);
}
