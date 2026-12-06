/// Progress bars and spinners.
library;

import 'dart:async';

import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/painting/canvas.dart';
import 'package:flutter_tui/src/painting/color.dart';
import 'package:flutter_tui/src/painting/text_style.dart';
import 'package:flutter_tui/src/widgets/basic.dart';
import 'package:flutter_tui/src/widgets/framework.dart';
import 'package:flutter_tui/src/widgets/theme.dart';

const Duration _frame = Duration(milliseconds: 90);
const List<String> _eighths = [' ', '▏', '▎', '▍', '▌', '▋', '▊', '▉', '█'];
const List<String> _spinner = [
  '⠋',
  '⠙',
  '⠹',
  '⠸',
  '⠼',
  '⠴',
  '⠦',
  '⠧',
  '⠇',
  '⠏',
];

mixin _Ticking<T extends StatefulWidget> on State<T> {
  Timer? _timer;
  int tick = 0;

  bool get animating;

  void syncTimer() {
    if (animating && _timer == null) {
      _timer = Timer.periodic(_frame, (_) {
        if (mounted) setState(() => tick++);
      });
    } else if (!animating) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// A bar filled to [value] (0 to 1), or a moving block when [value] is
/// null (still working, amount unknown).
class LinearProgressIndicator extends StatefulWidget {
  /// How far done, 0 to 1; null when unknown.
  final double? value;

  /// The filled colour (the theme's focus colour by default).
  final Color? color;

  /// The empty colour (the theme's border colour by default).
  final Color? backgroundColor;

  /// Creates a progress bar.
  const LinearProgressIndicator({
    super.key,
    this.value,
    this.color,
    this.backgroundColor,
  });

  @override
  State<LinearProgressIndicator> createState() =>
      _LinearProgressIndicatorState();
}

class _LinearProgressIndicatorState extends State<LinearProgressIndicator>
    with _Ticking {
  @override
  bool get animating => widget.value == null;

  @override
  Widget build(BuildContext context) {
    syncTimer();
    final theme = Theme.of(context);

    return CustomPaint(
      size: const Size(infinity, 1),
      painter: _BarPainter(
        widget.value,
        tick,
        TextStyle(color: widget.color ?? theme.focus),
        TextStyle(color: widget.backgroundColor ?? theme.border),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final double? value;
  final int tick;
  final TextStyle fill;
  final TextStyle empty;

  const _BarPainter(this.value, this.tick, this.fill, this.empty);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    if (width <= 0) return;
    canvas.drawText(Offset.zero, '─' * width, empty);
    final amount = value;
    if (amount == null) {
      final block = (width / 4).ceil();
      final travel = width + block;
      final start = tick % travel - block;
      for (var x = start; x < start + block; x++) {
        if (x >= 0 && x < width) canvas.drawText(Offset(x, 0), '█', fill);
      }

      return;
    }
    final eighths = (amount.clamp(0, 1) * width * 8).round();
    final full = eighths ~/ 8;
    canvas.drawText(Offset.zero, '█' * full, fill);
    final rest = eighths % 8;
    if (rest > 0 && full < width) {
      canvas.drawText(Offset(full, 0), _eighths[rest], fill);
    }
  }
}

/// A spinning character, for "working on it".
class CircularProgressIndicator extends StatefulWidget {
  /// The colour (the theme's focus colour by default).
  final Color? color;

  /// Creates a spinner.
  const CircularProgressIndicator({super.key, this.color});

  @override
  State<CircularProgressIndicator> createState() =>
      _CircularProgressIndicatorState();
}

class _CircularProgressIndicatorState extends State<CircularProgressIndicator>
    with _Ticking {
  @override
  bool get animating => true;

  @override
  Widget build(BuildContext context) {
    syncTimer();

    return Text(
      _spinner[tick % _spinner.length],
      style: TextStyle(color: widget.color ?? Theme.of(context).focus),
    );
  }
}
