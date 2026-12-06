/// Things drawn on top of everything else, like a suggestion list under
/// the cursor, without taking the focus.
library;

import 'package:flutter_tui/src/foundation/key.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';

/// One thing shown in an [Overlay]. Insert it with
/// `Overlay.of(context).insert(entry)` and take it away with [remove].
class OverlayEntry {
  /// Builds what is shown. It fills the whole screen; place things with
  /// `Positioned` or a custom layout, and leave the rest empty so clicks
  /// go through.
  final WidgetBuilder builder;

  OverlayState? _overlay;

  /// Creates an entry.
  OverlayEntry({required this.builder});

  /// Whether it is in an overlay.
  bool get mounted => _overlay != null;

  /// Takes it out of its overlay.
  void remove() {
    final overlay = _overlay;
    _overlay = null;
    overlay?._remove(this);
  }

  /// Builds it again, after what it shows changed.
  void markNeedsBuild() => _overlay?._changed();
}

/// A layer on top of [child] for [OverlayEntry]s. `TuiApp` has one above
/// its navigator.
class Overlay extends StatefulWidget {
  /// What the entries are drawn over.
  final Widget child;

  /// Creates an overlay.
  const Overlay({super.key, required this.child});

  /// The nearest overlay.
  static OverlayState of(BuildContext context) => maybeOf(context)!;

  /// The nearest overlay, or null.
  static OverlayState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<OverlayState>();

  @override
  State<Overlay> createState() => OverlayState();
}

/// The state of an [Overlay].
class OverlayState extends State<Overlay> {
  final List<OverlayEntry> _entries = [];

  /// Shows [entry] on top of the others.
  void insert(OverlayEntry entry) {
    entry._overlay = this;
    setState(() => _entries.add(entry));
  }

  void _remove(OverlayEntry entry) {
    if (mounted) setState(() => _entries.remove(entry));
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      for (final entry in _entries)
        KeyedSubtree(
          key: ObjectKey(entry),
          child: Builder(builder: entry.builder),
        ),
    ],
  );
}
