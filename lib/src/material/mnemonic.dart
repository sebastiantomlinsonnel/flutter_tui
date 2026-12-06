/// Labels with a shortcut letter, written `&Save`: the letter after `&` is
/// underlined, and menus and dialogs press the item when it is typed.
library;

import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';

/// [label] without its `&` marks (`&&` is a plain `&`).
String stripMnemonic(String label) =>
    label.replaceAllMapped(RegExp('&(.)'), (m) => m[1]!);

/// The shortcut letter of [label] (the one after `&`), in lower case, or
/// null when it has none.
String? mnemonicOf(String label) {
  for (final match in RegExp('&(.)').allMatches(label)) {
    if (match[1] != '&') return match[1]!.toLowerCase();
  }

  return null;
}

/// Shows a label like `&Save` as "Save" with the S underlined.
class MnemonicText extends StatelessWidget {
  /// The label, with `&` before the shortcut letter.
  final String label;

  /// The style.
  final TextStyle? style;

  /// Creates the text.
  const MnemonicText(this.label, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final match = RegExp('&([^&])').firstMatch(label);
    if (match == null) return Text(stripMnemonic(label), style: style);

    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: stripMnemonic(label.substring(0, match.start))),
          TextSpan(
            text: match[1],
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
          TextSpan(text: stripMnemonic(label.substring(match.end))),
        ],
      ),
      softWrap: false,
    );
  }
}
