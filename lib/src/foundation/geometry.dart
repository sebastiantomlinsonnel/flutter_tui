/// Positions, sizes and layout limits, measured in terminal cells.
library;

import 'dart:math' as math;

/// A size so big it means "no limit", used for unbounded constraints.
const int infinity = 1 << 30;

/// The two directions things can be laid out in.
enum Axis {
  /// Left to right.
  horizontal,

  /// Top to bottom.
  vertical,
}

/// A point, or a distance, in cells: [dx] columns across and [dy] rows down.
class Offset {
  /// Columns across.
  final int dx;

  /// Rows down.
  final int dy;

  /// The top-left corner.
  static const Offset zero = Offset(0, 0);

  /// Creates an offset.
  const Offset(this.dx, this.dy);

  /// This offset moved by [x] columns and [y] rows.
  Offset translate(int x, int y) => Offset(dx + x, dy + y);

  /// Adds two offsets.
  Offset operator +(Offset other) => Offset(dx + other.dx, dy + other.dy);

  /// Subtracts two offsets.
  Offset operator -(Offset other) => Offset(dx - other.dx, dy - other.dy);

  @override
  bool operator ==(Object other) =>
      other is Offset && other.dx == dx && other.dy == dy;

  @override
  int get hashCode => Object.hash(dx, dy);

  @override
  String toString() => 'Offset($dx, $dy)';
}

/// A width and height in cells.
class Size {
  /// Columns.
  final int width;

  /// Rows.
  final int height;

  /// No size at all.
  static const Size zero = Size(0, 0);

  /// Creates a size.
  const Size(this.width, this.height);

  /// A square size.
  const Size.square(int side) : width = side, height = side;

  /// Whether it covers no cells.
  bool get isEmpty => width <= 0 || height <= 0;

  /// Whether [point] (relative to the top-left) is inside.
  bool contains(Offset point) =>
      point.dx >= 0 && point.dy >= 0 && point.dx < width && point.dy < height;

  @override
  bool operator ==(Object other) =>
      other is Size && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'Size($width, $height)';
}

/// A rectangle of cells.
class Rect {
  /// The left column.
  final int left;

  /// The top row.
  final int top;

  /// How many columns.
  final int width;

  /// How many rows.
  final int height;

  /// Nothing.
  static const Rect zero = Rect.fromLTWH(0, 0, 0, 0);

  /// Creates a rectangle from its corner and size.
  const Rect.fromLTWH(this.left, this.top, this.width, this.height);

  /// Creates a rectangle from its edges (right and bottom are exclusive).
  const Rect.fromLTRB(int left, int top, int right, int bottom)
    : this.fromLTWH(left, top, right - left, bottom - top);

  /// Creates a rectangle at [offset] with [size].
  Rect.fromOffsetSize(Offset offset, Size size)
    : this.fromLTWH(offset.dx, offset.dy, size.width, size.height);

  /// The column just past the right edge.
  int get right => left + width;

  /// The row just past the bottom edge.
  int get bottom => top + height;

  /// The top-left corner.
  Offset get topLeft => Offset(left, top);

  /// The middle (rounded towards the top-left).
  Offset get center => Offset(left + width ~/ 2, top + height ~/ 2);

  /// The size.
  Size get size => Size(width, height);

  /// Whether it covers no cells.
  bool get isEmpty => width <= 0 || height <= 0;

  /// Whether [point] is inside.
  bool contains(Offset point) =>
      point.dx >= left &&
      point.dy >= top &&
      point.dx < right &&
      point.dy < bottom;

  /// The part covered by both this and [other].
  Rect intersect(Rect other) {
    final l = math.max(left, other.left);
    final t = math.max(top, other.top);
    final r = math.min(right, other.right);
    final b = math.min(bottom, other.bottom);

    return Rect.fromLTRB(l, t, math.max(l, r), math.max(t, b));
  }

  /// This rectangle moved by [offset].
  Rect shift(Offset offset) =>
      Rect.fromLTWH(left + offset.dx, top + offset.dy, width, height);

  @override
  bool operator ==(Object other) =>
      other is Rect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'Rect($left, $top, ${width}x$height)';
}

/// Space around the four sides of something, in cells.
class EdgeInsets {
  /// Columns on the left.
  final int left;

  /// Rows on top.
  final int top;

  /// Columns on the right.
  final int right;

  /// Rows on the bottom.
  final int bottom;

  /// No space.
  static const EdgeInsets zero = EdgeInsets.all(0);

  /// The same space on every side.
  const EdgeInsets.all(int value)
    : left = value,
      top = value,
      right = value,
      bottom = value;

  /// [horizontal] on the left and right, [vertical] on top and bottom.
  const EdgeInsets.symmetric({int vertical = 0, int horizontal = 0})
    : left = horizontal,
      top = vertical,
      right = horizontal,
      bottom = vertical;

  /// Only the sides given.
  const EdgeInsets.only({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  /// Each side in turn.
  const EdgeInsets.fromLTRB(this.left, this.top, this.right, this.bottom);

  /// Left plus right.
  int get horizontal => left + right;

  /// Top plus bottom.
  int get vertical => top + bottom;

  /// The top-left offset.
  Offset get topLeft => Offset(left, top);

  /// [size] with this space taken away (never below zero).
  Size deflateSize(Size size) => Size(
    math.max(0, size.width - horizontal),
    math.max(0, size.height - vertical),
  );

  /// [size] with this space added.
  Size inflateSize(Size size) =>
      Size(size.width + horizontal, size.height + vertical);

  /// Adds two insets.
  EdgeInsets operator +(EdgeInsets other) => EdgeInsets.fromLTRB(
    left + other.left,
    top + other.top,
    right + other.right,
    bottom + other.bottom,
  );

  @override
  bool operator ==(Object other) =>
      other is EdgeInsets &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'EdgeInsets($left, $top, $right, $bottom)';
}

/// Where to put a child inside a bigger box: x and y go from -1 (start) to
/// 1 (end), with 0 in the middle.
class Alignment {
  /// -1 is the left edge, 1 the right.
  final double x;

  /// -1 is the top edge, 1 the bottom.
  final double y;

  /// Creates an alignment.
  const Alignment(this.x, this.y);

  /// Top left.
  static const Alignment topLeft = Alignment(-1, -1);

  /// Top middle.
  static const Alignment topCenter = Alignment(0, -1);

  /// Top right.
  static const Alignment topRight = Alignment(1, -1);

  /// Middle left.
  static const Alignment centerLeft = Alignment(-1, 0);

  /// The middle.
  static const Alignment center = Alignment(0, 0);

  /// Middle right.
  static const Alignment centerRight = Alignment(1, 0);

  /// Bottom left.
  static const Alignment bottomLeft = Alignment(-1, 1);

  /// Bottom middle.
  static const Alignment bottomCenter = Alignment(0, 1);

  /// Bottom right.
  static const Alignment bottomRight = Alignment(1, 1);

  /// Where a child of [child] size goes inside [parent].
  Offset inscribe(Size child, Size parent) {
    final freeX = parent.width - child.width;
    final freeY = parent.height - child.height;

    return Offset(((x + 1) / 2 * freeX).floor(), ((y + 1) / 2 * freeY).floor());
  }

  @override
  bool operator ==(Object other) =>
      other is Alignment && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// The smallest and largest size a box may be, given to it by its parent.
class BoxConstraints {
  /// The narrowest it may be.
  final int minWidth;

  /// The widest it may be ([infinity] for no limit).
  final int maxWidth;

  /// The shortest it may be.
  final int minHeight;

  /// The tallest it may be ([infinity] for no limit).
  final int maxHeight;

  /// Creates constraints.
  const BoxConstraints({
    this.minWidth = 0,
    this.maxWidth = infinity,
    this.minHeight = 0,
    this.maxHeight = infinity,
  });

  /// Exactly [size].
  BoxConstraints.tight(Size size)
    : minWidth = size.width,
      maxWidth = size.width,
      minHeight = size.height,
      maxHeight = size.height;

  /// Exactly [width] and/or [height]; the other is free.
  const BoxConstraints.tightFor({int? width, int? height})
    : minWidth = width ?? 0,
      maxWidth = width ?? infinity,
      minHeight = height ?? 0,
      maxHeight = height ?? infinity;

  /// Anything up to [size].
  BoxConstraints.loose(Size size)
    : minWidth = 0,
      maxWidth = size.width,
      minHeight = 0,
      maxHeight = size.height;

  /// As big as the parent allows.
  const BoxConstraints.expand({int? width, int? height})
    : minWidth = width ?? infinity,
      maxWidth = width ?? infinity,
      minHeight = height ?? infinity,
      maxHeight = height ?? infinity;

  /// Whether the width has an upper limit.
  bool get hasBoundedWidth => maxWidth < infinity;

  /// Whether the height has an upper limit.
  bool get hasBoundedHeight => maxHeight < infinity;

  /// Whether only one width is allowed.
  bool get hasTightWidth => minWidth >= maxWidth;

  /// Whether only one height is allowed.
  bool get hasTightHeight => minHeight >= maxHeight;

  /// The biggest allowed size.
  Size get biggest => Size(maxWidth, maxHeight);

  /// The smallest allowed size.
  Size get smallest => Size(minWidth, minHeight);

  /// [width] squeezed into the allowed range.
  int constrainWidth([int width = infinity]) => width.clamp(minWidth, maxWidth);

  /// [height] squeezed into the allowed range.
  int constrainHeight([int height = infinity]) =>
      height.clamp(minHeight, maxHeight);

  /// [size] squeezed into the allowed range.
  Size constrain(Size size) =>
      Size(constrainWidth(size.width), constrainHeight(size.height));

  /// The same limits with no minimum.
  BoxConstraints loosen() =>
      BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight);

  /// These limits with [insets] taken off.
  BoxConstraints deflate(EdgeInsets insets) {
    int shrink(int value, int by) =>
        value >= infinity ? infinity : math.max(0, value - by);
    final minW = shrink(minWidth, insets.horizontal);
    final minH = shrink(minHeight, insets.vertical);

    return BoxConstraints(
      minWidth: minW,
      maxWidth: math.max(minW, shrink(maxWidth, insets.horizontal)),
      minHeight: minH,
      maxHeight: math.max(minH, shrink(maxHeight, insets.vertical)),
    );
  }

  /// These limits, kept inside [other]'s.
  BoxConstraints enforce(BoxConstraints other) => BoxConstraints(
    minWidth: minWidth.clamp(other.minWidth, other.maxWidth),
    maxWidth: maxWidth.clamp(other.minWidth, other.maxWidth),
    minHeight: minHeight.clamp(other.minHeight, other.maxHeight),
    maxHeight: maxHeight.clamp(other.minHeight, other.maxHeight),
  );

  /// Tight at [width] and/or [height], where they fit these limits.
  BoxConstraints tighten({int? width, int? height}) => BoxConstraints(
    minWidth: width == null ? minWidth : width.clamp(minWidth, maxWidth),
    maxWidth: width == null ? maxWidth : width.clamp(minWidth, maxWidth),
    minHeight: height == null ? minHeight : height.clamp(minHeight, maxHeight),
    maxHeight: height == null ? maxHeight : height.clamp(minHeight, maxHeight),
  );

  @override
  bool operator ==(Object other) =>
      other is BoxConstraints &&
      other.minWidth == minWidth &&
      other.maxWidth == maxWidth &&
      other.minHeight == minHeight &&
      other.maxHeight == maxHeight;

  @override
  int get hashCode => Object.hash(minWidth, maxWidth, minHeight, maxHeight);

  @override
  String toString() {
    String range(int min, int max) =>
        min == max ? '$min' : '$min..${max >= infinity ? '∞' : max}';

    return 'BoxConstraints(w ${range(minWidth, maxWidth)}, '
        'h ${range(minHeight, maxHeight)})';
  }
}
