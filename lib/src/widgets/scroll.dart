/// Scrolling widgets: SingleChildScrollView, ListView and Scrollbar.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/foundation/key.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/rendering/viewport.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

class _Viewport extends SingleChildRenderObjectWidget {
  final ScrollController controller;
  final Axis axis;

  const _Viewport({required this.controller, required this.axis, super.child});

  @override
  RenderViewport createRenderObject(BuildContext context) =>
      RenderViewport(controller: controller, axis: axis);

  @override
  void updateRenderObject(BuildContext context, RenderViewport renderObject) {
    renderObject
      ..controller = controller
      ..axis = axis;
  }

  @override
  void didUnmountRenderObject(RenderViewport renderObject) =>
      renderObject.dispose();
}

/// Mixin for states that may own a [ScrollController].
mixin _OwnsController<T extends StatefulWidget> on State<T> {
  ScrollController? _own;

  ScrollController? get _given;

  ScrollController get controller => _given ?? (_own ??= ScrollController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }
}

/// Makes one child scrollable. Focused widgets inside scroll into view.
class SingleChildScrollView extends StatefulWidget {
  /// The child, which may be bigger than the view.
  final Widget? child;

  /// Up-down or left-right.
  final Axis scrollDirection;

  /// The scroll position; one is made for you when null.
  final ScrollController? controller;

  /// Space around the child, inside the scrolling area.
  final EdgeInsets? padding;

  /// Creates a scroll view.
  const SingleChildScrollView({
    super.key,
    this.child,
    this.scrollDirection = Axis.vertical,
    this.controller,
    this.padding,
  });

  @override
  State<SingleChildScrollView> createState() => _SingleChildScrollViewState();
}

class _SingleChildScrollViewState extends State<SingleChildScrollView>
    with _OwnsController {
  @override
  ScrollController? get _given => widget.controller;

  @override
  Widget build(BuildContext context) {
    var child = widget.child;
    final padding = widget.padding;
    if (padding != null) child = Padding(padding: padding, child: child);

    return _Viewport(
      controller: controller,
      axis: widget.scrollDirection,
      child: child,
    );
  }
}

/// A scrolling list.
///
/// ```dart
/// ListView(children: [for (final file in files) ListTile(title: Text(file))])
///
/// // Only builds the rows on screen, for long lists:
/// ListView.builder(itemCount: 10000, itemExtent: 1,
///     itemBuilder: (context, i) => Text('Row $i'))
/// ```
class ListView extends StatelessWidget {
  /// The items (for the plain constructor).
  final List<Widget>? children;

  /// Builds item [index] (for [ListView.builder]).
  final IndexedWidgetBuilder? itemBuilder;

  /// Builds the separator after item [index] (for [ListView.separated]).
  final IndexedWidgetBuilder? separatorBuilder;

  /// How many items [itemBuilder] can build.
  final int itemCount;

  /// The height of every item. When set, only the items on screen are
  /// built, so the list can be as long as you like.
  final int? itemExtent;

  /// The scroll position.
  final ScrollController? controller;

  /// Up-down or left-right.
  final Axis scrollDirection;

  /// Space around the items.
  final EdgeInsets? padding;

  /// Creates a list from [children].
  const ListView({
    super.key,
    required List<Widget> this.children,
    this.controller,
    this.scrollDirection = Axis.vertical,
    this.padding,
    this.itemExtent,
  }) : itemBuilder = null,
       separatorBuilder = null,
       itemCount = 0;

  /// Creates a list that builds its items on demand.
  const ListView.builder({
    super.key,
    required IndexedWidgetBuilder this.itemBuilder,
    required this.itemCount,
    this.itemExtent,
    this.controller,
    this.scrollDirection = Axis.vertical,
    this.padding,
  }) : children = null,
       separatorBuilder = null;

  /// Creates a list with a separator between each item.
  const ListView.separated({
    super.key,
    required IndexedWidgetBuilder this.itemBuilder,
    required IndexedWidgetBuilder this.separatorBuilder,
    required this.itemCount,
    this.controller,
    this.scrollDirection = Axis.vertical,
    this.padding,
  }) : children = null,
       itemExtent = null;

  @override
  Widget build(BuildContext context) {
    final builder = itemBuilder;
    final extent = itemExtent;
    if (builder != null && extent != null && scrollDirection == Axis.vertical) {
      return _LazyList(
        itemBuilder: builder,
        itemCount: itemCount,
        itemExtent: extent,
        controller: controller,
        padding: padding,
      );
    }
    final separator = separatorBuilder;
    final items =
        children ??
        [
          for (var i = 0; i < itemCount; i++) ...[
            builder!(context, i),
            if (separator != null && i < itemCount - 1) separator(context, i),
          ],
        ];
    final vertical = scrollDirection == Axis.vertical;

    return SingleChildScrollView(
      controller: controller,
      scrollDirection: scrollDirection,
      padding: padding,
      child: Flex(
        direction: scrollDirection,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: vertical
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          for (final item in items)
            if (extent != null)
              SizedBox(
                height: vertical ? extent : null,
                width: vertical ? null : extent,
                child: item,
              )
            else
              item,
        ],
      ),
    );
  }
}

class _LazyList extends StatefulWidget {
  final IndexedWidgetBuilder itemBuilder;
  final int itemCount;
  final int itemExtent;
  final ScrollController? controller;
  final EdgeInsets? padding;

  const _LazyList({
    required this.itemBuilder,
    required this.itemCount,
    required this.itemExtent,
    required this.controller,
    required this.padding,
  });

  @override
  State<_LazyList> createState() => _LazyListState();
}

class _LazyListState extends State<_LazyList> with _OwnsController {
  ScrollController? _listening;

  @override
  ScrollController? get _given => widget.controller;

  void _scrolled() {
    if (mounted) setState(() {});
  }

  void _listen() {
    if (identical(_listening, controller)) return;
    _listening?.removeListener(_scrolled);
    _listening = controller..addListener(_scrolled);
  }

  @override
  void dispose() {
    _listening?.removeListener(_scrolled);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _listen();
    final padding = widget.padding ?? EdgeInsets.zero;

    return LayoutBuilder(
      builder: (context, constraints) {
        final extent = math.max(1, widget.itemExtent);
        final view = constraints.maxHeight < infinity
            ? constraints.maxHeight
            : widget.itemCount * extent;
        final scrolled = math.max(0, controller.offset - padding.top);
        final first = math.min(widget.itemCount, scrolled ~/ extent);
        final last = math.min(
          widget.itemCount,
          (scrolled + view) ~/ extent + 1,
        );

        return _Viewport(
          controller: controller,
          axis: Axis.vertical,
          child: Padding(
            padding: padding,
            child: _FixedExtentList(
              itemCount: widget.itemCount,
              itemExtent: extent,
              firstIndex: first,
              children: [
                for (var i = first; i < last; i++)
                  KeyedSubtree(
                    key: ValueKey(i),
                    child: widget.itemBuilder(context, i),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FixedExtentList extends MultiChildRenderObjectWidget {
  final int itemCount;
  final int itemExtent;
  final int firstIndex;

  const _FixedExtentList({
    required this.itemCount,
    required this.itemExtent,
    required this.firstIndex,
    super.children,
  });

  @override
  RenderFixedExtentList createRenderObject(BuildContext context) =>
      RenderFixedExtentList(
        itemCount: itemCount,
        itemExtent: itemExtent,
        firstIndex: firstIndex,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFixedExtentList renderObject,
  ) {
    renderObject
      ..itemCount = itemCount
      ..itemExtent = itemExtent
      ..firstIndex = firstIndex;
  }
}

/// Shows a scroll bar beside [child] for [controller], when there is more
/// than fits. Clicking the track jumps there.
class Scrollbar extends StatelessWidget {
  /// The scrolling child (using [controller]).
  final Widget child;

  /// The scroll position to show.
  final ScrollController controller;

  /// Whether to show the bar even when everything fits.
  final bool thumbVisibility;

  /// Creates a scroll bar.
  const Scrollbar({
    super.key,
    required this.child,
    required this.controller,
    this.thumbVisibility = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        _ScrollbarTrack(
          controller: controller,
          always: thumbVisibility,
          track: TextStyle(color: theme.border),
          thumb: TextStyle(color: theme.muted),
        ),
      ],
    );
  }
}

class _ScrollbarTrack extends LeafRenderObjectWidget {
  final ScrollController controller;
  final bool always;
  final TextStyle track;
  final TextStyle thumb;

  const _ScrollbarTrack({
    required this.controller,
    required this.always,
    required this.track,
    required this.thumb,
  });

  @override
  _RenderScrollbar createRenderObject(BuildContext context) =>
      _RenderScrollbar(controller, always, track, thumb);

  @override
  void updateRenderObject(BuildContext context, _RenderScrollbar renderObject) {
    renderObject
      ..controller = controller
      ..always = always
      ..track = track
      ..thumb = thumb;
  }
}

class _RenderScrollbar extends RenderBox {
  ScrollController controller;
  bool always;
  TextStyle track;
  TextStyle thumb;

  _RenderScrollbar(this.controller, this.always, this.track, this.thumb);

  @override
  void performLayout() {
    size = constraints.constrain(Size(1, constraints.maxHeight));
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final view = controller.viewportDimension;
    final max = controller.maxScrollExtent;
    if (max <= 0 && !always) return;
    final height = size.height;
    final content = view + max;
    final thumbSize = content <= 0
        ? height
        : math.max(1, (height * view / content).round());
    final room = height - thumbSize;
    final thumbTop = max <= 0 ? 0 : (room * controller.offset / max).round();
    for (var row = 0; row < height; row++) {
      final inThumb = row >= thumbTop && row < thumbTop + thumbSize;
      canvas.drawText(
        Offset(offset.dx, offset.dy + row),
        inThumb ? '┃' : '│',
        inThumb ? thumb : track,
      );
    }
  }

  @override
  bool handleEvent(PointerEvent event) {
    if (event.kind != PointerKind.down) return false;
    final row = globalToLocal(event.position).dy;
    final height = math.max(1, size.height - 1);
    controller.jumpTo((controller.maxScrollExtent * row / height).round());

    return true;
  }
}
