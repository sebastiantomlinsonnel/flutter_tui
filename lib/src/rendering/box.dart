/// The everyday render objects: padding, sizing, alignment, decoration,
/// rows and columns, stacks and text.
library;

import 'dart:math' as math;

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/decoration.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/rendering/object.dart';
import 'package:flutter_tui/src/terminal/text_width.dart';

/// Lays out its child with the same constraints and takes its size.
class RenderProxyBox extends RenderBox with RenderObjectWithChildMixin {
  @override
  void performLayout() {
    final only = child;
    if (only == null) {
      size = constraints.smallest;

      return;
    }
    only.layout(constraints);
    size = only.size;
  }
}

/// Space around a child.
class RenderPadding extends RenderBox with RenderObjectWithChildMixin {
  /// The space.
  EdgeInsets padding;

  /// Creates padding.
  RenderPadding(this.padding);

  @override
  void performLayout() {
    final only = child;
    if (only == null) {
      size = constraints.constrain(padding.inflateSize(Size.zero));

      return;
    }
    only.layout(constraints.deflate(padding));
    only.parentData.offset = padding.topLeft;
    size = padding.inflateSize(only.size);
  }
}

/// Adds extra limits to the constraints given to its child.
class RenderConstrainedBox extends RenderBox with RenderObjectWithChildMixin {
  /// The extra limits.
  BoxConstraints additionalConstraints;

  /// Creates a constrained box.
  RenderConstrainedBox(this.additionalConstraints);

  @override
  void performLayout() {
    final limits = additionalConstraints.enforce(constraints);
    final only = child;
    if (only == null) {
      size = limits.constrain(Size.zero);

      return;
    }
    only.layout(limits);
    size = only.size;
  }
}

/// Lets its child size itself freely, then makes it as wide as that
/// (so a column with `stretch` can be as wide as its widest child).
class RenderIntrinsicWidth extends RenderBox with RenderObjectWithChildMixin {
  @override
  void performLayout() {
    final only = child;
    if (only == null) {
      size = constraints.smallest;

      return;
    }
    only.layout(constraints.loosen());
    final width = constraints.constrainWidth(only.size.width);
    only.layout(constraints.tighten(width: width));
    size = only.size;
  }
}

/// Places its child inside itself by an [Alignment].
class RenderPositionedBox extends RenderBox with RenderObjectWithChildMixin {
  /// Where the child goes.
  Alignment alignment;

  /// When set, this is the child's width times this factor.
  double? widthFactor;

  /// When set, this is the child's height times this factor.
  double? heightFactor;

  /// Creates an aligning box.
  RenderPositionedBox({
    this.alignment = Alignment.center,
    this.widthFactor,
    this.heightFactor,
  });

  @override
  void performLayout() {
    final shrinkWidth = widthFactor != null || !constraints.hasBoundedWidth;
    final shrinkHeight = heightFactor != null || !constraints.hasBoundedHeight;
    final only = child;
    if (only == null) {
      size = constraints.constrain(
        Size(shrinkWidth ? 0 : infinity, shrinkHeight ? 0 : infinity),
      );

      return;
    }
    only.layout(constraints.loosen());
    size = constraints.constrain(
      Size(
        shrinkWidth ? (only.size.width * (widthFactor ?? 1)).round() : infinity,
        shrinkHeight
            ? (only.size.height * (heightFactor ?? 1)).round()
            : infinity,
      ),
    );
    only.parentData.offset = alignment.inscribe(only.size, size);
  }
}

/// Paints a [BoxDecoration] (background, border and title) and lays the
/// child out inside the border.
class RenderDecoratedBox extends RenderBox with RenderObjectWithChildMixin {
  /// What to paint.
  BoxDecoration decoration;

  /// The border colour when the decoration's border has none.
  Color? defaultBorderColor;

  /// Creates a decorated box.
  RenderDecoratedBox(this.decoration, {this.defaultBorderColor});

  @override
  void performLayout() {
    final insets = decoration.padding;
    final only = child;
    if (only == null) {
      size = constraints.constrain(insets.inflateSize(Size.zero));

      return;
    }
    only.layout(constraints.deflate(insets));
    only.parentData.offset = insets.topLeft;
    size = insets.inflateSize(only.size);
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    final rect = Rect.fromOffsetSize(offset, size);
    final background = decoration.color;
    if (background != null) canvas.drawBackground(rect, background);
    final border = decoration.border;
    if (border != null) {
      canvas.drawBorder(
        rect,
        border,
        TextStyle(color: border.color ?? defaultBorderColor),
        title: decoration.title,
        titleStyle:
            decoration.titleStyle ??
            const TextStyle(fontWeight: FontWeight.bold),
      );
    }
    super.paint(canvas, offset);
  }
}

/// Paints nothing and takes no part in hit tests when [offstage], but keeps
/// its child (and the child's state) alive.
class RenderOffstage extends RenderProxyBox {
  /// Whether the child is hidden.
  bool offstage;

  /// Creates an offstage box.
  RenderOffstage({this.offstage = true});

  @override
  void performLayout() {
    super.performLayout();
    if (offstage) size = constraints.smallest;
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    if (!offstage) super.paint(canvas, offset);
  }
}

/// Reports mouse events that land on it to [onPointer].
class RenderPointerListener extends RenderProxyBox {
  /// Called with each mouse event that hits this box; gives back whether it
  /// used the event.
  bool Function(PointerEvent event)? onPointer;

  /// Creates a listener.
  RenderPointerListener({this.onPointer});

  @override
  bool handleEvent(PointerEvent event) => onPointer?.call(event) ?? false;
}

/// How a flexible child fills the space it is given.
enum FlexFit {
  /// It must fill all of it.
  tight,

  /// It may be smaller.
  loose,
}

/// What a [RenderFlex] stores about each child.
class FlexParentData extends ParentData {
  /// The child's share of the free space; 0 means it sizes itself.
  int flex = 0;

  /// Whether it must fill its share.
  FlexFit fit = FlexFit.tight;
}

/// How children are spread along a row or column.
enum MainAxisAlignment {
  /// Packed at the start.
  start,

  /// Packed at the end.
  end,

  /// Packed in the middle.
  center,

  /// Free space between them, none at the ends.
  spaceBetween,

  /// Free space around each, half-size at the ends.
  spaceAround,

  /// Free space evenly between them and at the ends.
  spaceEvenly,
}

/// How children are placed across a row or column.
enum CrossAxisAlignment {
  /// At the start (top of a row, left of a column).
  start,

  /// At the end.
  end,

  /// In the middle.
  center,

  /// Stretched to fill.
  stretch,
}

/// Whether a row or column takes all the room it can, or only what its
/// children need.
enum MainAxisSize {
  /// Only what the children need.
  min,

  /// All the room it can.
  max,
}

/// Lays children out in a row or column, sharing spare room between the
/// flexible ones (the engine behind `Row` and `Column`).
class RenderFlex extends RenderBox with ContainerRenderObjectMixin {
  /// Row or column.
  Axis direction;

  /// How children spread along [direction].
  MainAxisAlignment mainAxisAlignment;

  /// How children sit across [direction].
  CrossAxisAlignment crossAxisAlignment;

  /// Take all the room, or only what's needed.
  MainAxisSize mainAxisSize;

  /// Cells between each child.
  int spacing;

  /// Creates a flex layout.
  RenderFlex({
    this.direction = Axis.vertical,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.mainAxisSize = MainAxisSize.max,
    this.spacing = 0,
  });

  @override
  void setupParentData(RenderObject child) {
    child.parentData = FlexParentData();
  }

  bool get _horizontal => direction == Axis.horizontal;

  int _main(Size s) => _horizontal ? s.width : s.height;

  int _cross(Size s) => _horizontal ? s.height : s.width;

  BoxConstraints _constraintsFor(int minMain, int maxMain) {
    final maxCross = _horizontal ? constraints.maxHeight : constraints.maxWidth;
    final stretch =
        crossAxisAlignment == CrossAxisAlignment.stretch && maxCross < infinity;
    final minCross = stretch ? maxCross : 0;

    return _horizontal
        ? BoxConstraints(
            minWidth: minMain,
            maxWidth: maxMain,
            minHeight: minCross,
            maxHeight: maxCross,
          )
        : BoxConstraints(
            minWidth: minCross,
            maxWidth: maxCross,
            minHeight: minMain,
            maxHeight: maxMain,
          );
  }

  @override
  void performLayout() {
    final maxMain = _horizontal ? constraints.maxWidth : constraints.maxHeight;
    final bounded = maxMain < infinity;
    final gaps = children.isEmpty ? 0 : spacing * (children.length - 1);
    var totalFlex = 0;
    var used = gaps;
    var crossSize = 0;

    for (final child in children) {
      final data = child.parentData as FlexParentData;
      if (data.flex > 0 && bounded) {
        totalFlex += data.flex;
        continue;
      }
      child.layout(_constraintsFor(0, infinity));
      used += _main(child.size);
      crossSize = math.max(crossSize, _cross(child.size));
    }

    if (totalFlex > 0) {
      final free = math.max(0, maxMain - used);
      var flexSoFar = 0;
      for (final child in children) {
        final data = child.parentData as FlexParentData;
        if (data.flex <= 0) continue;
        final start = free * flexSoFar ~/ totalFlex;
        flexSoFar += data.flex;
        final share = free * flexSoFar ~/ totalFlex - start;
        child.layout(
          _constraintsFor(data.fit == FlexFit.tight ? share : 0, share),
        );
        used += _main(child.size);
        crossSize = math.max(crossSize, _cross(child.size));
      }
    }

    final wantMain = mainAxisSize == MainAxisSize.max && bounded
        ? maxMain
        : used;
    final maxCross = _horizontal ? constraints.maxHeight : constraints.maxWidth;
    final wantCross =
        crossAxisAlignment == CrossAxisAlignment.stretch && maxCross < infinity
        ? maxCross
        : crossSize;
    size = constraints.constrain(
      _horizontal ? Size(wantMain, wantCross) : Size(wantCross, wantMain),
    );

    final mainExtent = _main(size);
    final crossExtent = _cross(size);
    final remaining = math.max(0, mainExtent - used);
    final count = children.length;
    var leading = 0;
    var between = 0;
    var extra = 0;
    switch (mainAxisAlignment) {
      case MainAxisAlignment.start:
        break;
      case MainAxisAlignment.end:
        leading = remaining;
      case MainAxisAlignment.center:
        leading = remaining ~/ 2;
      case MainAxisAlignment.spaceBetween:
        if (count > 1) {
          between = remaining ~/ (count - 1);
          extra = remaining - between * (count - 1);
        }
      case MainAxisAlignment.spaceAround:
        if (count > 0) {
          between = remaining ~/ count;
          leading = between ~/ 2;
        }
      case MainAxisAlignment.spaceEvenly:
        if (count > 0) {
          between = remaining ~/ (count + 1);
          leading = between;
        }
    }

    var position = leading;
    for (var i = 0; i < count; i++) {
      final child = children[i];
      final childCross = _cross(child.size);
      final crossOffset = switch (crossAxisAlignment) {
        CrossAxisAlignment.start || CrossAxisAlignment.stretch => 0,
        CrossAxisAlignment.end => crossExtent - childCross,
        CrossAxisAlignment.center => (crossExtent - childCross) ~/ 2,
      };
      child.parentData.offset = _horizontal
          ? Offset(position, crossOffset)
          : Offset(crossOffset, position);
      position += _main(child.size) + spacing + between;
      // Hand out spaceBetween's leftover cells one at a time.
      if (i < extra) position++;
    }
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    canvas.clipRect(Rect.fromOffsetSize(offset, size), () {
      super.paint(canvas, offset);
    });
  }
}

/// How a stack sizes children that aren't positioned.
enum StackFit {
  /// They may be any size up to the stack's.
  loose,

  /// They are made exactly the stack's size.
  expand,
}

/// What a [RenderStack] stores about each child.
class StackParentData extends ParentData {
  /// Distance from the stack's left edge.
  int? left;

  /// Distance from the stack's top edge.
  int? top;

  /// Distance from the stack's right edge.
  int? right;

  /// Distance from the stack's bottom edge.
  int? bottom;

  /// Fixed width.
  int? width;

  /// Fixed height.
  int? height;

  /// Whether any position is set.
  bool get isPositioned =>
      left != null ||
      top != null ||
      right != null ||
      bottom != null ||
      width != null ||
      height != null;
}

/// Paints children on top of each other (the engine behind `Stack`).
class RenderStack extends RenderBox with ContainerRenderObjectMixin {
  /// Where unpositioned children go.
  Alignment alignment;

  /// How unpositioned children are sized.
  StackFit fit;

  /// Creates a stack.
  RenderStack({this.alignment = Alignment.topLeft, this.fit = StackFit.loose});

  @override
  void setupParentData(RenderObject child) {
    child.parentData = StackParentData();
  }

  @override
  void performLayout() {
    final childLimits = fit == StackFit.expand
        ? BoxConstraints.tight(constraints.biggest)
        : constraints.loosen();
    var width = constraints.minWidth;
    var height = constraints.minHeight;
    var anyPlain = false;
    for (final child in children) {
      if ((child.parentData as StackParentData).isPositioned) continue;
      anyPlain = true;
      child.layout(childLimits);
      width = math.max(width, child.size.width);
      height = math.max(height, child.size.height);
    }
    size = anyPlain
        ? constraints.constrain(Size(width, height))
        : constraints.biggest.width >= infinity ||
              constraints.biggest.height >= infinity
        ? constraints.smallest
        : constraints.biggest;

    for (final child in children) {
      final data = child.parentData as StackParentData;
      if (!data.isPositioned) {
        data.offset = alignment.inscribe(child.size, size);
        continue;
      }
      var limits = const BoxConstraints();
      final left = data.left;
      final right = data.right;
      final top = data.top;
      final bottom = data.bottom;
      if (left != null && right != null) {
        limits = limits.tighten(width: math.max(0, size.width - left - right));
      } else if (data.width != null) {
        limits = limits.tighten(width: data.width);
      } else {
        limits = BoxConstraints(
          maxWidth: math.max(0, size.width - (left ?? 0) - (right ?? 0)),
          maxHeight: limits.maxHeight,
        );
      }
      if (top != null && bottom != null) {
        limits = limits.tighten(
          height: math.max(0, size.height - top - bottom),
        );
      } else if (data.height != null) {
        limits = limits.tighten(height: data.height);
      } else {
        limits = BoxConstraints(
          minWidth: limits.minWidth,
          maxWidth: limits.maxWidth,
          maxHeight: math.max(0, size.height - (top ?? 0) - (bottom ?? 0)),
        );
      }
      child.layout(limits);
      final x =
          left ??
          (right != null
              ? size.width - right - child.size.width
              : alignment.inscribe(child.size, size).dx);
      final y =
          top ??
          (bottom != null
              ? size.height - bottom - child.size.height
              : alignment.inscribe(child.size, size).dy);
      data.offset = Offset(x, y);
    }
  }
}

/// How text that doesn't fit is shown.
enum TextOverflow {
  /// Cut off at the edge.
  clip,

  /// Cut off with a `…`.
  ellipsis,
}

/// How lines of text line up.
enum TextAlign {
  /// Against the left.
  left,

  /// In the middle.
  center,

  /// Against the right.
  right,
}

typedef _Cell = ({String glyph, int width, TextStyle style});

/// Lays out and paints styled text, wrapping at spaces.
class RenderParagraph extends RenderBox {
  /// The text.
  TextSpan text;

  /// The style the text's own styles are merged onto.
  TextStyle baseStyle;

  /// Line up left, middle or right.
  TextAlign textAlign;

  /// Whether to wrap long lines (otherwise they are cut).
  bool softWrap;

  /// The most lines to show.
  int? maxLines;

  /// What to show where text is cut.
  TextOverflow overflow;

  List<List<_Cell>> _lines = const [];

  /// Creates a paragraph.
  RenderParagraph(
    this.text, {
    this.baseStyle = TextStyle.none,
    this.textAlign = TextAlign.left,
    this.softWrap = true,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });

  List<List<_Cell>> _paragraphs() {
    final paragraphs = <List<_Cell>>[[]];
    text.visit((piece, style) {
      for (final cluster in clustersOf(piece)) {
        if (cluster == '\n' || cluster == '\r\n') {
          paragraphs.add([]);
          continue;
        }
        if (cluster == '\r') continue;
        final line = paragraphs.last;
        if (cluster == '\t') {
          final x = line.fold(0, (sum, cell) => sum + cell.width);
          for (var i = clusterWidthAt('\t', x); i > 0; i--) {
            line.add((glyph: ' ', width: 1, style: style));
          }
          continue;
        }
        line.add((
          glyph: displayGlyph(cluster),
          width: clusterWidth(cluster),
          style: style,
        ));
      }
    }, baseStyle);

    return paragraphs;
  }

  static int _widthOf(List<_Cell> line) =>
      line.fold(0, (sum, cell) => sum + cell.width);

  static List<List<_Cell>> _wrap(List<_Cell> cells, int maxWidth) {
    if (cells.isEmpty) return [cells];
    final lines = <List<_Cell>>[];
    var start = 0;
    while (start < cells.length) {
      var used = 0;
      var end = start;
      var lastSpace = -1;
      while (end < cells.length && used + cells[end].width <= maxWidth) {
        if (cells[end].glyph == ' ') lastSpace = end;
        used += cells[end].width;
        end++;
      }
      if (end >= cells.length) {
        lines.add(cells.sublist(start));
        break;
      }
      if (cells[end].glyph == ' ') {
        lines.add(cells.sublist(start, end));
        start = end;
        while (start < cells.length && cells[start].glyph == ' ') {
          start++;
        }
      } else if (lastSpace > start) {
        lines.add(cells.sublist(start, lastSpace));
        start = lastSpace + 1;
      } else {
        if (end == start) end++;
        lines.add(cells.sublist(start, end));
        start = end;
      }
    }

    return lines;
  }

  static List<_Cell> _cut(List<_Cell> line, int maxWidth, bool ellipsis) {
    if (_widthOf(line) <= maxWidth) return line;
    final room = ellipsis ? maxWidth - 1 : maxWidth;
    final kept = <_Cell>[];
    var used = 0;
    for (final cell in line) {
      if (used + cell.width > room) break;
      kept.add(cell);
      used += cell.width;
    }
    if (ellipsis && maxWidth > 0) {
      kept.add((
        glyph: '…',
        width: 1,
        style: line.isEmpty
            ? TextStyle.none
            : line[kept.isEmpty ? 0 : kept.length - 1].style,
      ));
    }

    return kept;
  }

  @override
  void performLayout() {
    final maxWidth = constraints.maxWidth;
    final ellipsis = overflow == TextOverflow.ellipsis;
    var lines = <List<_Cell>>[];
    for (final paragraph in _paragraphs()) {
      if (softWrap && maxWidth < infinity) {
        lines.addAll(_wrap(paragraph, math.max(1, maxWidth)));
      } else {
        lines.add(_cut(paragraph, maxWidth, ellipsis));
      }
    }
    final limit = maxLines;
    if (limit != null && lines.length > limit) {
      lines = lines.sublist(0, limit);
      if (ellipsis && lines.isNotEmpty) {
        final last = lines.last;
        lines[lines.length - 1] = _widthOf(last) < maxWidth
            ? [
                ...last,
                (
                  glyph: '…',
                  width: 1,
                  style: last.isEmpty ? baseStyle : last.last.style,
                ),
              ]
            : _cut(
                [...last, (glyph: ' ', width: 1, style: baseStyle)],
                maxWidth,
                true,
              );
      }
    }
    _lines = lines;
    final widest = lines.fold(0, (w, line) => math.max(w, _widthOf(line)));
    size = constraints.constrain(Size(widest, lines.length));
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    canvas.clipRect(Rect.fromOffsetSize(offset, size), () {
      for (var row = 0; row < _lines.length && row < size.height; row++) {
        final line = _lines[row];
        final free = size.width - _widthOf(line);
        var x =
            offset.dx +
            switch (textAlign) {
              TextAlign.left => 0,
              TextAlign.center => math.max(0, free ~/ 2),
              TextAlign.right => math.max(0, free),
            };
        for (final cell in line) {
          x = canvas.drawText(
            Offset(x.toInt(), offset.dy + row),
            cell.glyph,
            cell.style,
          );
        }
      }
    });
  }
}

/// Draws whatever [painter] draws, at the size [sizer] picks.
class RenderCustomPaint extends RenderProxyBox {
  /// Draws onto the canvas, given the top-left and size.
  void Function(Canvas canvas, Offset offset, Size size)? painter;

  /// Draws on top of the child.
  void Function(Canvas canvas, Offset offset, Size size)? foregroundPainter;

  /// The size to be when there's no child (as big as allowed by default).
  Size preferredSize;

  /// Creates a custom painter box.
  RenderCustomPaint({
    this.painter,
    this.foregroundPainter,
    this.preferredSize = Size.zero,
  });

  @override
  void performLayout() {
    if (child == null) {
      // An infinite preferred size means "as big as allowed" (0 if unbounded).
      int fit(int wanted, int max) =>
          wanted >= infinity && max >= infinity ? 0 : wanted;
      size = constraints.constrain(
        Size(
          fit(preferredSize.width, constraints.maxWidth),
          fit(preferredSize.height, constraints.maxHeight),
        ),
      );

      return;
    }
    super.performLayout();
  }

  @override
  void paint(Canvas canvas, Offset offset) {
    painter?.call(canvas, offset, size);
    super.paint(canvas, offset);
    foregroundPainter?.call(canvas, offset, size);
  }
}

/// The root of the render tree: exactly the screen's size.
class RenderView extends RenderBox with RenderObjectWithChildMixin {
  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(BoxConstraints.tight(size));
  }
}
