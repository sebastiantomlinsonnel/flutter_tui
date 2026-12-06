/// Ready-made dialogs: a question with buttons, a text box, and a
/// searchable list to pick from.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/material/app.dart';
import 'package:flutter_tui/src/material/buttons.dart';
import 'package:flutter_tui/src/material/mnemonic.dart';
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

/// A button in [showChoices]: the [value] it gives back and its [label]
/// (`&` marks the letter that presses it).
class DialogChoice<T> {
  /// What choosing it gives back.
  final T value;

  /// The button text, like `&Save`.
  final String label;

  /// Creates a choice.
  const DialogChoice(this.value, this.label);
}

/// Presses the button whose `&` letter is typed (with or without Alt).
class MnemonicScope extends StatelessWidget {
  /// The labels, in order.
  final List<String> labels;

  /// Called with the index of the label whose letter was typed.
  final ValueChanged<int> onPressed;

  /// Whether plain letters count (otherwise only Alt+letter does, so text
  /// boxes inside still get typing).
  final bool plainLetters;

  /// The content.
  final Widget child;

  /// Creates the scope.
  const MnemonicScope({
    super.key,
    required this.labels,
    required this.onPressed,
    required this.child,
    this.plainLetters = true,
  });

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (node, event) {
      if (event.isControlPressed) return KeyEventResult.ignored;
      final typed = event.isAltPressed
          ? event.logicalKey.keyLabel.toLowerCase()
          : plainLetters
          ? event.character?.toLowerCase()
          : null;
      if (typed == null) return KeyEventResult.ignored;
      for (var i = 0; i < labels.length; i++) {
        if (mnemonicOf(labels[i]) == typed) {
          onPressed(i);

          return KeyEventResult.handled;
        }
      }

      return KeyEventResult.ignored;
    },
    child: child,
  );
}

/// Asks [message] with a row of [choices]; completes with the chosen
/// value, or null when closed with Esc. Typing a button's `&` letter
/// presses it.
///
/// ```dart
/// final answer = await showChoices(context,
///   title: 'Unsaved changes',
///   message: 'Save the changes to notes.txt?',
///   choices: const [DialogChoice('save', '&Save'), DialogChoice('discard', "&Don't save"),
///                   DialogChoice('cancel', 'Cancel')],
/// );
/// ```
Future<T?> showChoices<T>(
  BuildContext context, {
  required String title,
  required String message,
  required List<DialogChoice<T>> choices,
  int defaultChoice = 0,
  int width = 64,
}) => showDialog<T>(
  context: context,
  builder: (context) => MnemonicScope(
    labels: [for (final choice in choices) choice.label],
    onPressed: (i) => Navigator.pop(context, choices[i].value),
    child: Dialog(
      title: title,
      maxWidth: width,
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 1),
            Text(message),
            const SizedBox(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 1,
              children: [
                for (final (i, choice) in choices.indexed)
                  TextButton(
                    autofocus: i == defaultChoice,
                    onPressed: () => Navigator.pop(context, choice.value),
                    child: MnemonicText(choice.label),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  ),
);

/// Asks for a line of text; completes with it, or null when cancelled.
/// [validate] can refuse the text by giving back a message, which is shown
/// and keeps the dialog open.
Future<String?> showTextInput(
  BuildContext context, {
  required String title,
  String? label,
  String initial = '',
  String? hint,
  String ok = '&OK',
  String cancel = 'Cancel',
  String? Function(String text)? validate,
  int width = 50,
  bool selectAll = true,
}) => showDialog<String>(
  context: context,
  builder: (context) => _TextInputDialog(
    title: title,
    label: label,
    initial: initial,
    hint: hint,
    ok: ok,
    cancel: cancel,
    validate: validate,
    width: width,
    selectAll: selectAll,
  ),
);

class _TextInputDialog extends StatefulWidget {
  final String title;
  final String? label;
  final String initial;
  final String? hint;
  final String ok;
  final String cancel;
  final String? Function(String text)? validate;
  final int width;
  final bool selectAll;

  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.hint,
    required this.ok,
    required this.cancel,
    required this.validate,
    required this.width,
    required this.selectAll,
  });

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.selectAll) _text.selectAll();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = widget.validate?.call(_text.text);
    if (problem != null) {
      setState(() => _error = problem);

      return;
    }
    Navigator.pop(context, _text.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.label;

    return MnemonicScope(
      labels: [widget.ok, widget.cancel],
      plainLetters: false,
      onPressed: (i) => i == 0 ? _submit() : Navigator.pop<String>(context),
      child: Dialog(
        title: widget.title,
        maxWidth: widget.width,
        child: SizedBox(
          width: widget.width - 4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 1),
              TextField(
                controller: _text,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: label,
                  labelWidth: label == null ? null : textWidth(label) + 2,
                  hintText: widget.hint,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: theme.error)),
              const SizedBox(height: 1),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 1,
                children: [
                  TextButton(
                    onPressed: _submit,
                    child: MnemonicText(widget.ok),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop<String>(context),
                    child: MnemonicText(widget.cancel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing in [showPicker]: the [value] it gives back, the [label]
/// shown, and some [help] beside it.
class PickerItem<T> {
  /// What picking it gives back.
  final T value;

  /// What is shown.
  final String label;

  /// Shown dim beside the label.
  final String help;

  /// Creates an item; the label is the value's text when left out.
  PickerItem(this.value, {String? label, this.help = ''})
    : label = label ?? '$value';
}

/// Shows [items] with a search box on top; completes with the value of the
/// one picked (Enter or a click), or null with Esc.
Future<T?> showPicker<T>(
  BuildContext context, {
  required String title,
  required List<PickerItem<T>> items,
  T? selected,
  int width = 78,
}) => showDialog<T>(
  context: context,
  builder: (context) => _PickerDialog<T>(
    title: title,
    items: items,
    selected: selected,
    width: width,
    isTicked: null,
    onToggle: null,
  ),
);

/// Shows [items] as tick boxes with a search box on top; Space or Enter
/// ticks one (calling [onToggle]), Esc closes.
Future<void> showTickPicker<T>(
  BuildContext context, {
  required String title,
  required List<PickerItem<T>> items,
  required bool Function(T value) isTicked,
  required ValueChanged<T> onToggle,
  int width = 78,
}) => showDialog<void>(
  context: context,
  builder: (context) => _PickerDialog<T>(
    title: title,
    items: items,
    selected: null,
    width: width,
    isTicked: isTicked,
    onToggle: onToggle,
  ),
);

class _PickerDialog<T> extends StatefulWidget {
  final String title;
  final List<PickerItem<T>> items;
  final T? selected;
  final int width;
  final bool Function(T value)? isTicked;
  final ValueChanged<T>? onToggle;

  const _PickerDialog({
    required this.title,
    required this.items,
    required this.selected,
    required this.width,
    required this.isTicked,
    required this.onToggle,
  });

  @override
  State<_PickerDialog<T>> createState() => _PickerDialogState<T>();
}

class _PickerDialogState<T> extends State<_PickerDialog<T>> {
  final TextEditingController _search = TextEditingController();
  late List<PickerItem<T>> _shown = widget.items;
  int _picked = 0;

  static const int _maxRows = 16;

  bool get _ticks => widget.isTicked != null;

  @override
  void initState() {
    super.initState();
    final at = widget.items.indexWhere((item) => item.value == widget.selected);
    if (at >= 0) _picked = at;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _filter(String text) {
    final wanted = text.toLowerCase();
    setState(() {
      _shown = [
        for (final item in widget.items)
          if ('${item.label} ${item.help}'.toLowerCase().contains(wanted)) item,
      ];
      _picked = 0;
    });
  }

  void _accept(int index) {
    if (index < 0 || index >= _shown.length) return;
    final value = _shown[index].value;
    final toggle = widget.onToggle;
    if (toggle != null) {
      toggle(value);
      setState(() {});
    } else {
      Navigator.pop(context, value);
    }
  }

  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (event.isControlPressed || event.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final count = _shown.length;
    void move(int to) =>
        setState(() => _picked = to.clamp(0, math.max(0, count - 1)));
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        move(_picked - 1);
      case LogicalKeyboardKey.arrowDown:
        move(_picked + 1);
      case LogicalKeyboardKey.pageUp:
        move(_picked - _maxRows + 1);
      case LogicalKeyboardKey.pageDown:
        move(_picked + _maxRows - 1);
      case LogicalKeyboardKey.enter:
        _accept(_picked);
      case LogicalKeyboardKey.space when _ticks:
        _accept(_picked);
      case LogicalKeyboardKey.f2:
        Navigator.pop<T>(context);
      default:
        return KeyEventResult.ignored;
    }

    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final width = math.min(widget.width, screen.width - 4) - 4;
    var longest = 0;
    for (final item in widget.items) {
      longest = math.max(longest, textWidth(item.label) + (_ticks ? 4 : 0));
    }
    final textColumns = math.min(longest, width ~/ 2);
    final rows = math.max(
      1,
      math.min(math.min(_maxRows, widget.items.length), screen.height - 9),
    );
    final ticked = widget.isTicked;

    return Dialog(
      title: widget.title,
      maxWidth: widget.width,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _search,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Type to search'),
              onChanged: _filter,
              onKeyEvent: _onSearchKey,
            ),
            const SizedBox(height: 1),
            SizedBox(
              height: rows,
              child: SelectionList(
                itemCount: _shown.length,
                selected: _picked,
                skipTraversal: true,
                onSelect: (i) => setState(() => _picked = i),
                onActivate: _accept,
                activateOnClick: true,
                empty: Text('No match', style: TextStyle(color: theme.muted)),
                itemBuilder: (context, i, selected, focused) {
                  final item = _shown[i];
                  final mark = ticked == null
                      ? ''
                      : ticked(item.value)
                      ? '[x] '
                      : '[ ] ';

                  return SelectionList.row(
                    context,
                    '$mark${item.label}',
                    detail: item.help.isEmpty ? null : item.help,
                    selected: selected,
                    focused: true,
                    textWidth: textColumns,
                  );
                },
              ),
            ),
            const SizedBox(height: 1),
            Text(
              _ticks
                  ? 'Space or Enter tick   Esc done'
                  : 'Enter pick   Esc cancel',
              style: TextStyle(color: theme.muted),
            ),
          ],
        ),
      ),
    );
  }
}
