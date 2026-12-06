/// Build terminal apps the way you build Flutter apps.
///
/// ```dart
/// import 'package:flutter_tui/flutter_tui.dart';
///
/// Future<void> main() => runApp(const TuiApp(title: 'Hello', home: Center(child: Text('Hello!'))));
/// ```
library flutter_tui;

export 'package:flutter_tui/src/foundation/change_notifier.dart';
export 'package:flutter_tui/src/foundation/geometry.dart';
export 'package:flutter_tui/src/foundation/key.dart';
export 'package:flutter_tui/src/material/app.dart';
export 'package:flutter_tui/src/material/buttons.dart';
export 'package:flutter_tui/src/material/dialogs.dart';
export 'package:flutter_tui/src/material/file_picker.dart';
export 'package:flutter_tui/src/material/menus.dart';
export 'package:flutter_tui/src/material/mnemonic.dart';
export 'package:flutter_tui/src/material/pressable.dart';
export 'package:flutter_tui/src/material/progress.dart';
export 'package:flutter_tui/src/material/selection_list.dart';
export 'package:flutter_tui/src/material/slider.dart';
export 'package:flutter_tui/src/material/tabs.dart';
export 'package:flutter_tui/src/material/text_field.dart';
export 'package:flutter_tui/src/painting/canvas.dart';
export 'package:flutter_tui/src/painting/color.dart';
export 'package:flutter_tui/src/painting/decoration.dart';
export 'package:flutter_tui/src/painting/text_style.dart';
export 'package:flutter_tui/src/rendering/box.dart';
export 'package:flutter_tui/src/rendering/object.dart';
export 'package:flutter_tui/src/rendering/viewport.dart';
export 'package:flutter_tui/src/terminal/clipboard.dart';
export 'package:flutter_tui/src/terminal/text_width.dart'
    show TAB_SIZE, clustersOf, clusterWidth, fitText, textWidth, wrapWords;
export 'package:flutter_tui/src/text/completion.dart';
export 'package:flutter_tui/src/text/document.dart'
    show Document, TYPING_KEY, BACKSPACE_KEY, DELETE_KEY, normalizeNewlines;
export 'package:flutter_tui/src/text/file_io.dart';
export 'package:flutter_tui/src/text/pos.dart';
export 'package:flutter_tui/src/widgets/async.dart';
export 'package:flutter_tui/src/widgets/basic.dart';
export 'package:flutter_tui/src/widgets/binding.dart';
export 'package:flutter_tui/src/widgets/focus.dart';
export 'package:flutter_tui/src/widgets/framework.dart' hide syncRenderTree;
export 'package:flutter_tui/src/widgets/gestures.dart';
export 'package:flutter_tui/src/widgets/keyboard.dart';
export 'package:flutter_tui/src/widgets/navigator.dart';
export 'package:flutter_tui/src/widgets/overlay.dart';
export 'package:flutter_tui/src/widgets/scroll.dart';
export 'package:flutter_tui/src/widgets/shortcuts.dart';
export 'package:flutter_tui/src/widgets/split_view.dart';
export 'package:flutter_tui/src/widgets/theme.dart';
