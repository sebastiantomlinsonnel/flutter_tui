/// Measuring text for the screen.
///
/// What a person sees as one character (a "cluster") can be several Dart
/// code units, like an emoji, and some clusters are two columns wide.
library;

import 'package:cmdline/ansi_constants.dart';
import 'package:cmdline/cmdline.dart' hide Key, KeyPress, Terminal;

/// How many columns a tab reaches to, unless the caller says otherwise.
const int TAB_SIZE = 4;

/// The first code unit that can combine with others. Text below it never
/// does, so every code unit is its own cluster.
const int _FIRST_COMBINING = 0x300;

/// Control characters are below this.
const int _FIRST_PRINTABLE = 0x20;

/// The delete control character.
const int _DELETE_CHARACTER = 0x7F;

/// Where the Unicode pictures of control characters start.
const int _CONTROL_PICTURES = 0x2400;

/// Where each cluster of [text] starts, followed by `text.length`.
List<int> clusterStarts(String text) {
  if (_isSimple(text)) {
    return List<int>.generate(text.length + 1, _itself);
  }
  final List<int> starts = <int>[];
  int at = 0;
  for (final String cluster in graphemes(text)) {
    starts.add(at);
    at += cluster.length;
  }
  starts.add(text.length);

  return starts;
}

int _itself(int index) => index;

bool _isSimple(String text) {
  for (int i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) >= _FIRST_COMBINING) return false;
  }

  return true;
}

/// The first index in the sorted [list] whose value is at least [value].
int lowerBound(List<int> list, int value) {
  int low = 0;
  int high = list.length;
  while (low < high) {
    final int middle = (low + high) >> 1;
    if (list[middle] < value) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }

  return low;
}

/// The cluster boundary after [column].
int nextBoundary(String text, int column) {
  if (column >= text.length) return text.length;
  final List<int> starts = clusterStarts(text);

  return starts[lowerBound(starts, column + 1)];
}

/// The cluster boundary before [column].
int prevBoundary(String text, int column) {
  if (column <= 0) return 0;
  final List<int> starts = clusterStarts(text);

  return starts[lowerBound(starts, column) - 1];
}

/// Each cluster of [text] in order.
Iterable<String> clustersOf(String text) sync* {
  final List<int> starts = clusterStarts(text);
  for (int i = 0; i < starts.length - 1; i++) {
    yield text.substring(starts[i], starts[i + 1]);
  }
}

/// How many columns one cluster takes: 1, or 2 for wide characters.
int clusterWidth(String cluster) {
  if (cluster.isEmpty) return 0;
  if (cluster.length == 1 && cluster.codeUnitAt(0) < _FIRST_COMBINING) return 1;
  final int width = graphemeWidth(cluster);

  return width == 0 ? 1 : width;
}

/// How many columns [cluster] takes when drawn at column [x]. A tab reaches
/// to the next tab stop, every [tabSize] columns.
int clusterWidthAt(String cluster, int x, {int tabSize = TAB_SIZE}) {
  if (cluster == '\t') return tabSize - x % tabSize;

  return clusterWidth(cluster);
}

/// What to draw for a cluster: control characters become a visible picture.
String displayGlyph(String cluster) {
  if (cluster.length == 1) {
    final int code = cluster.codeUnitAt(0);
    if (code < _FIRST_PRINTABLE) {
      return String.fromCharCode(_CONTROL_PICTURES + code);
    }
    if (code == _DELETE_CHARACTER) return '␡';
  }

  return cluster;
}

/// The width of [text] in columns, with tabs expanded from column 0.
int textWidth(String text) {
  int x = 0;
  for (final String cluster in clustersOf(text)) {
    x += clusterWidthAt(cluster, x);
  }

  return x;
}

/// [text] cut to [width] columns, ending in "…" when it was longer. With
/// [keepEnd] the end is kept instead, which suits folder paths.dart.
String fitText(String text, int width, {bool keepEnd = false}) {
  if (width <= 0) return '';
  if (textWidth(text) <= width) return text;
  if (!keepEnd) return text.fitWidth(width);
  final List<String> kept = <String>[];
  int used = 1; // the "…"
  for (final String cluster in clustersOf(text).toList().reversed) {
    final int size = clusterWidth(cluster);
    if (used + size > width) break;
    kept.add(cluster);
    used += size;
  }

  return '$ELLIPSIS${kept.reversed.join()}';
}

/// Splits [text] into lines of at most [width] columns at spaces.
List<String> wrapWords(String text, int width) {
  if (text.isEmpty) return <String>[''];

  return text.wrapWidth(width);
}
