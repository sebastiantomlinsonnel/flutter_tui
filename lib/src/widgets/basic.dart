/// The basic building blocks: text, boxes, padding, rows, columns and
/// stacks — the same names and arguments as Flutter.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/box.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

/// The text style used by [Text] widgets below it that don't set every
/// part of their own style.
class DefaultTextStyle extends InheritedWidget {
  /// The style.
  final TextStyle style;

  /// Creates a default text style.
  const DefaultTextStyle({
    super.key,
    required this.style,
    required super.child,
  });

  /// Merges [style] onto the default text style above.
  static Widget merge({required TextStyle style, required Widget child}) =>
      Builder(
        builder: (context) =>
            DefaultTextStyle(style: of(context).merge(style), child: child),
      );

  /// The nearest default text style above [context].
  static TextStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DefaultTextStyle>()?.style ??
      TextStyle.none;

  @override
  bool updateShouldNotify(DefaultTextStyle oldWidget) =>
      style != oldWidget.style;
}

/// Some text in one style. It wraps at spaces unless [softWrap] is false.
///
/// ```dart
/// Text('Hello', style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold))
/// ```
class Text extends StatelessWidget {
  /// The text.
  final String? data;

  /// Styled text, for [Text.rich].
  final TextSpan? textSpan;

  /// How it looks, merged onto [DefaultTextStyle].
  final TextStyle? style;

  /// Line up left, middle or right.
  final TextAlign textAlign;

  /// Whether to wrap long lines.
  final bool softWrap;

  /// The most lines to show.
  final int? maxLines;

  /// What to show where the text is cut.
  final TextOverflow overflow;

  /// Creates some text.
  const Text(
    String this.data, {
    super.key,
    this.style,
    this.textAlign = TextAlign.left,
    this.softWrap = true,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  }) : textSpan = null;

  /// Creates text from styled runs.
  const Text.rich(
    TextSpan this.textSpan, {
    super.key,
    this.style,
    this.textAlign = TextAlign.left,
    this.softWrap = true,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  }) : data = null;

  @override
  Widget build(BuildContext context) => RichText(
    text: TextSpan(
      text: data,
      style: style,
      children: textSpan == null ? null : [textSpan!],
    ),
    style: DefaultTextStyle.of(context),
    textAlign: textAlign,
    softWrap: softWrap,
    maxLines: maxLines,
    overflow: overflow,
  );
}

/// Styled text without [DefaultTextStyle]. Usually you want [Text.rich].
class RichText extends LeafRenderObjectWidget {
  /// The text.
  final TextSpan text;

  /// The base style.
  final TextStyle style;

  /// Line up left, middle or right.
  final TextAlign textAlign;

  /// Whether to wrap long lines.
  final bool softWrap;

  /// The most lines to show.
  final int? maxLines;

  /// What to show where the text is cut.
  final TextOverflow overflow;

  /// Creates rich text.
  const RichText({
    super.key,
    required this.text,
    this.style = TextStyle.none,
    this.textAlign = TextAlign.left,
    this.softWrap = true,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });

  @override
  RenderParagraph createRenderObject(BuildContext context) => RenderParagraph(
    text,
    baseStyle: style,
    textAlign: textAlign,
    softWrap: softWrap,
    maxLines: maxLines,
    overflow: overflow,
  );

  @override
  void updateRenderObject(BuildContext context, RenderParagraph renderObject) {
    renderObject
      ..text = text
      ..baseStyle = style
      ..textAlign = textAlign
      ..softWrap = softWrap
      ..maxLines = maxLines
      ..overflow = overflow;
  }
}

/// Space around a child.
class Padding extends SingleChildRenderObjectWidget {
  /// The space.
  final EdgeInsets padding;

  /// Creates padding.
  const Padding({super.key, required this.padding, super.child});

  @override
  RenderPadding createRenderObject(BuildContext context) =>
      RenderPadding(padding);

  @override
  void updateRenderObject(BuildContext context, RenderPadding renderObject) {
    renderObject.padding = padding;
  }
}

/// Extra limits on the size of a child.
class ConstrainedBox extends SingleChildRenderObjectWidget {
  /// The limits.
  final BoxConstraints constraints;

  /// Creates a constrained box.
  const ConstrainedBox({super.key, required this.constraints, super.child});

  @override
  RenderConstrainedBox createRenderObject(BuildContext context) =>
      RenderConstrainedBox(constraints);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderConstrainedBox renderObject,
  ) {
    renderObject.additionalConstraints = constraints;
  }
}

/// A box of a fixed size (or as big as allowed, with [SizedBox.expand]).
/// Without a child it is empty space.
class SizedBox extends SingleChildRenderObjectWidget {
  /// The width, or null to let the child decide.
  final int? width;

  /// The height, or null to let the child decide.
  final int? height;

  /// Creates a box [width] wide and [height] tall (either can be left out).
  const SizedBox({super.key, this.width, this.height, super.child});

  /// A box as big as its parent allows.
  const SizedBox.expand({super.key, super.child})
    : width = infinity,
      height = infinity;

  /// A box with no size.
  const SizedBox.shrink({super.key, super.child}) : width = 0, height = 0;

  /// A square box.
  const SizedBox.square({super.key, required int dimension, super.child})
    : width = dimension,
      height = dimension;

  BoxConstraints get _constraints =>
      BoxConstraints.tightFor(width: width, height: height);

  @override
  RenderConstrainedBox createRenderObject(BuildContext context) =>
      RenderConstrainedBox(_constraints);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderConstrainedBox renderObject,
  ) {
    renderObject.additionalConstraints = _constraints;
  }
}

/// Places its child inside itself by an [Alignment].
class Align extends SingleChildRenderObjectWidget {
  /// Where the child goes.
  final Alignment alignment;

  /// When set, this is the child's width times this.
  final double? widthFactor;

  /// When set, this is the child's height times this.
  final double? heightFactor;

  /// Creates an aligning box.
  const Align({
    super.key,
    this.alignment = Alignment.center,
    this.widthFactor,
    this.heightFactor,
    super.child,
  });

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      RenderPositionedBox(
        alignment: alignment,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPositionedBox renderObject,
  ) {
    renderObject
      ..alignment = alignment
      ..widthFactor = widthFactor
      ..heightFactor = heightFactor;
  }
}

/// Puts its child in the middle of itself.
class Center extends Align {
  /// Creates a centring box.
  const Center({super.key, super.widthFactor, super.heightFactor, super.child});
}

/// Paints a [BoxDecoration] behind its child: a background colour, a border
/// and a title. The child sits inside the border.
class DecoratedBox extends SingleChildRenderObjectWidget {
  /// What to paint.
  final BoxDecoration decoration;

  /// Creates a decorated box.
  const DecoratedBox({super.key, required this.decoration, super.child});

  @override
  RenderDecoratedBox createRenderObject(BuildContext context) =>
      RenderDecoratedBox(
        decoration,
        defaultBorderColor: Theme.of(context).border,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDecoratedBox renderObject,
  ) {
    renderObject
      ..decoration = decoration
      ..defaultBorderColor = Theme.of(context).border;
  }
}

/// Fills itself with [color] behind its child.
class ColoredBox extends StatelessWidget {
  /// The colour.
  final Color color;

  /// The child.
  final Widget? child;

  /// Creates a coloured box.
  const ColoredBox({super.key, required this.color, this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: color),
    child: child ?? const _Fill(),
  );
}

/// A box that fills all the room it may, or none when unbounded.
class _Fill extends LeafRenderObjectWidget {
  const _Fill();

  @override
  RenderPositionedBox createRenderObject(BuildContext context) =>
      RenderPositionedBox();
}

/// The everyday box: size, padding, margin, colour, border and alignment
/// in one widget.
///
/// ```dart
/// Container(
///   padding: EdgeInsets.symmetric(horizontal: 1),
///   decoration: BoxDecoration(border: Border.all(), title: 'Details'),
///   child: Text('...'),
/// )
/// ```
class Container extends StatelessWidget {
  /// Where the child goes inside.
  final Alignment? alignment;

  /// Space inside the decoration, around the child.
  final EdgeInsets? padding;

  /// Background colour (don't set with [decoration]).
  final Color? color;

  /// Background, border and title.
  final BoxDecoration? decoration;

  /// Fixed width.
  final int? width;

  /// Fixed height.
  final int? height;

  /// Extra size limits.
  final BoxConstraints? constraints;

  /// Space outside the decoration.
  final EdgeInsets? margin;

  /// The child.
  final Widget? child;

  /// Creates a container.
  const Container({
    super.key,
    this.alignment,
    this.padding,
    this.color,
    this.decoration,
    this.width,
    this.height,
    this.constraints,
    this.margin,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    var current = child;
    final limits = width != null || height != null
        ? (constraints ?? const BoxConstraints()).tighten(
            width: width,
            height: height,
          )
        : constraints;
    if (current == null &&
        (limits == null || !limits.hasTightWidth || !limits.hasTightHeight)) {
      current = const _Fill();
    }
    if (alignment != null) {
      current = Align(alignment: alignment!, child: current);
    }
    if (padding != null) current = Padding(padding: padding!, child: current);
    if (color != null) {
      current = DecoratedBox(
        decoration: BoxDecoration(color: color),
        child: current,
      );
    }
    if (decoration != null) {
      current = DecoratedBox(decoration: decoration!, child: current);
    }
    if (limits != null) {
      current = ConstrainedBox(constraints: limits, child: current);
    }
    if (margin != null) current = Padding(padding: margin!, child: current);

    return current!;
  }
}

/// Makes its child as wide as the child would naturally be, so that
/// `CrossAxisAlignment.stretch` inside it stretches to the widest child.
class IntrinsicWidth extends SingleChildRenderObjectWidget {
  /// Creates an intrinsic-width box.
  const IntrinsicWidth({super.key, super.child});

  @override
  RenderIntrinsicWidth createRenderObject(BuildContext context) =>
      RenderIntrinsicWidth();
}

/// Hides its child (keeping its state) when [offstage].
class Offstage extends SingleChildRenderObjectWidget {
  /// Whether the child is hidden.
  final bool offstage;

  /// Creates an offstage box.
  const Offstage({super.key, this.offstage = true, super.child});

  @override
  RenderOffstage createRenderObject(BuildContext context) =>
      RenderOffstage(offstage: offstage);

  @override
  void updateRenderObject(BuildContext context, RenderOffstage renderObject) {
    renderObject.offstage = offstage;
  }
}

/// Shows or hides its child.
class Visibility extends StatelessWidget {
  /// The child.
  final Widget child;

  /// Whether to show it.
  final bool visible;

  /// Shown instead when hidden.
  final Widget replacement;

  /// Whether to keep the child's state while hidden.
  final bool maintainState;

  /// Creates a visibility switch.
  const Visibility({
    super.key,
    required this.child,
    this.visible = true,
    this.replacement = const SizedBox.shrink(),
    this.maintainState = false,
  });

  @override
  Widget build(BuildContext context) {
    if (maintainState) return Offstage(offstage: !visible, child: child);

    return visible ? child : replacement;
  }
}

/// Lays children out in a line, along [direction].
class Flex extends MultiChildRenderObjectWidget {
  /// Row or column.
  final Axis direction;

  /// How children spread along the line.
  final MainAxisAlignment mainAxisAlignment;

  /// Take all the room, or only what's needed.
  final MainAxisSize mainAxisSize;

  /// How children sit across the line.
  final CrossAxisAlignment crossAxisAlignment;

  /// Cells between each child.
  final int spacing;

  /// Creates a flex layout.
  const Flex({
    super.key,
    required this.direction,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.spacing = 0,
    super.children,
  });

  @override
  RenderFlex createRenderObject(BuildContext context) => RenderFlex(
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    spacing: spacing,
  );

  @override
  void updateRenderObject(BuildContext context, RenderFlex renderObject) {
    renderObject
      ..direction = direction
      ..mainAxisAlignment = mainAxisAlignment
      ..mainAxisSize = mainAxisSize
      ..crossAxisAlignment = crossAxisAlignment
      ..spacing = spacing;
  }
}

/// Lays children out left to right.
class Row extends Flex {
  /// Creates a row.
  const Row({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.spacing,
    super.children,
  }) : super(direction: Axis.horizontal);
}

/// Lays children out top to bottom.
class Column extends Flex {
  /// Creates a column.
  const Column({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.spacing,
    super.children,
  }) : super(direction: Axis.vertical);
}

/// Gives a child of a [Row] or [Column] a share of the spare room.
class Flexible extends ParentDataWidget {
  /// The size of its share, relative to other flexible children.
  final int flex;

  /// Whether it must fill its share.
  final FlexFit fit;

  /// Creates a flexible child.
  const Flexible({
    super.key,
    this.flex = 1,
    this.fit = FlexFit.loose,
    required super.child,
  });

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData;
    if (data is FlexParentData) {
      data
        ..flex = flex
        ..fit = fit;
    }
  }
}

/// Makes a child of a [Row] or [Column] fill a share of the spare room.
class Expanded extends Flexible {
  /// Creates an expanded child.
  const Expanded({super.key, super.flex, required super.child})
    : super(fit: FlexFit.tight);
}

/// Empty space that takes a share of the spare room in a [Row] or
/// [Column].
class Spacer extends StatelessWidget {
  /// The size of its share.
  final int flex;

  /// Creates a spacer.
  const Spacer({super.key, this.flex = 1});

  @override
  Widget build(BuildContext context) =>
      Expanded(flex: flex, child: const SizedBox.shrink());
}

/// Paints children on top of each other; place them with [Positioned].
class Stack extends MultiChildRenderObjectWidget {
  /// Where unpositioned children go.
  final Alignment alignment;

  /// How unpositioned children are sized.
  final StackFit fit;

  /// Creates a stack.
  const Stack({
    super.key,
    this.alignment = Alignment.topLeft,
    this.fit = StackFit.loose,
    super.children,
  });

  @override
  RenderStack createRenderObject(BuildContext context) =>
      RenderStack(alignment: alignment, fit: fit);

  @override
  void updateRenderObject(BuildContext context, RenderStack renderObject) {
    renderObject
      ..alignment = alignment
      ..fit = fit;
  }
}

/// Places a child of a [Stack] by its distance from the stack's edges.
class Positioned extends ParentDataWidget {
  /// Distance from the left edge.
  final int? left;

  /// Distance from the top edge.
  final int? top;

  /// Distance from the right edge.
  final int? right;

  /// Distance from the bottom edge.
  final int? bottom;

  /// Fixed width.
  final int? width;

  /// Fixed height.
  final int? height;

  /// Creates a positioned child.
  const Positioned({
    super.key,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    required super.child,
  });

  /// Fills the whole stack.
  const Positioned.fill({super.key, required super.child})
    : left = 0,
      top = 0,
      right = 0,
      bottom = 0,
      width = null,
      height = null;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData;
    if (data is StackParentData) {
      data
        ..left = left
        ..top = top
        ..right = right
        ..bottom = bottom
        ..width = width
        ..height = height;
    }
  }
}

/// Calls [builder] to build its child, giving it a context of its own.
class Builder extends StatelessWidget {
  /// Builds the child.
  final WidgetBuilder builder;

  /// Creates a builder.
  const Builder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => builder(context);
}

/// A builder with its own `setState`, for a little state without a class.
class StatefulBuilder extends StatefulWidget {
  /// Builds the child.
  final Widget Function(BuildContext context, StateSetter setState) builder;

  /// Creates a stateful builder.
  const StatefulBuilder({super.key, required this.builder});

  @override
  State<StatefulBuilder> createState() => _StatefulBuilderState();
}

class _StatefulBuilderState extends State<StatefulBuilder> {
  @override
  Widget build(BuildContext context) => widget.builder(context, setState);
}

/// Gives its child a key, so it keeps its state when moved in a list.
class KeyedSubtree extends StatelessWidget {
  /// The child.
  final Widget child;

  /// Creates a keyed subtree.
  const KeyedSubtree({required super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

/// Draws cells yourself. Subclass it and give it to [CustomPaint].
///
/// ```dart
/// class Bar extends CustomPainter {
///   @override
///   void paint(Canvas canvas, Size size) =>
///       canvas.drawText(Offset.zero, '█' * size.width);
/// }
/// ```
abstract class CustomPainter {
  /// Lets subclasses be `const`.
  const CustomPainter();

  /// Draws into [canvas], from (0, 0) to [size].
  void paint(Canvas canvas, Size size);

  /// Kept for Flutter compatibility; every frame is repainted anyway.
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Lets a [CustomPainter] draw behind (and [foregroundPainter] in front
/// of) [child]. Without a child it is [size] (or as big as allowed).
class CustomPaint extends SingleChildRenderObjectWidget {
  /// Draws behind the child.
  final CustomPainter? painter;

  /// Draws in front of the child.
  final CustomPainter? foregroundPainter;

  /// The size to be without a child.
  final Size size;

  /// Creates a custom paint.
  const CustomPaint({
    super.key,
    this.painter,
    this.foregroundPainter,
    this.size = Size.zero,
    super.child,
  });

  static void Function(Canvas, Offset, Size)? _wrap(CustomPainter? painter) =>
      painter == null
      ? null
      : (canvas, offset, size) => canvas.clipRect(
          Rect.fromOffsetSize(offset, size),
          () => canvas.translate(offset, () => painter.paint(canvas, size)),
        );

  @override
  RenderCustomPaint createRenderObject(BuildContext context) =>
      RenderCustomPaint(
        painter: _wrap(painter),
        foregroundPainter: _wrap(foregroundPainter),
        preferredSize: size,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCustomPaint renderObject,
  ) {
    renderObject
      ..painter = _wrap(painter)
      ..foregroundPainter = _wrap(foregroundPainter)
      ..preferredSize = size;
  }
}

/// Facts about the screen.
class MediaQueryData {
  /// The screen size in cells.
  final Size size;

  /// Creates the data.
  const MediaQueryData({this.size = const Size(80, 24)});

  @override
  bool operator ==(Object other) =>
      other is MediaQueryData && other.size == size;

  @override
  int get hashCode => size.hashCode;
}

/// Shares [MediaQueryData] (the screen size) with everything below.
class MediaQuery extends InheritedWidget {
  /// The data.
  final MediaQueryData data;

  /// Creates a media query.
  const MediaQuery({super.key, required this.data, required super.child});

  /// The nearest data above [context].
  static MediaQueryData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MediaQuery>()?.data ??
      const MediaQueryData();

  /// The screen size.
  static Size sizeOf(BuildContext context) => of(context).size;

  @override
  bool updateShouldNotify(MediaQuery oldWidget) => data != oldWidget.data;
}

/// Rebuilds whenever [listenable] changes.
///
/// ```dart
/// ListenableBuilder(
///   listenable: counter,
///   builder: (context, child) => Text('${counter.value}'),
/// )
/// ```
class ListenableBuilder extends StatefulWidget {
  /// What to listen to.
  final Listenable listenable;

  /// Builds the widget; [child] is passed through unchanged.
  final Widget Function(BuildContext context, Widget? child) builder;

  /// A part that doesn't depend on [listenable].
  final Widget? child;

  /// Creates a listenable builder.
  const ListenableBuilder({
    super.key,
    required this.listenable,
    required this.builder,
    this.child,
  });

  @override
  State<ListenableBuilder> createState() => _ListenableBuilderState();
}

class _ListenableBuilderState extends State<ListenableBuilder> {
  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(ListenableBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.listenable, widget.listenable)) {
      oldWidget.listenable.removeListener(_changed);
      widget.listenable.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.child);
}

/// Another name for [ListenableBuilder], as in Flutter.
class AnimatedBuilder extends ListenableBuilder {
  /// Creates the builder.
  const AnimatedBuilder({
    super.key,
    required Listenable animation,
    required super.builder,
    super.child,
  }) : super(listenable: animation);
}

/// Rebuilds with the new value whenever [valueListenable] changes.
class ValueListenableBuilder<T> extends StatelessWidget {
  /// What to listen to.
  final ValueListenable<T> valueListenable;

  /// Builds the widget from the value.
  final Widget Function(BuildContext context, T value, Widget? child) builder;

  /// A part that doesn't depend on the value.
  final Widget? child;

  /// Creates a value listenable builder.
  const ValueListenableBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.child,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: valueListenable,
    builder: (context, child) => builder(context, valueListenable.value, child),
    child: child,
  );
}
