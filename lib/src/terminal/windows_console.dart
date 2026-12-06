/// The Windows console API, straight from kernel32.dll.
library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter_tui/src/terminal/console_input.dart';

const int _stdInput = 0xFFFFFFF6; // (DWORD)-10
const int _stdOutput = 0xFFFFFFF5; // (DWORD)-11
const int _enableMouseInput = 0x0010;
const int _enableExtendedFlags = 0x0080;
const int _enableProcessedOutput = 0x0001;
const int _enableVirtualTerminalProcessing = 0x0004;
const int _utf8CodePage = 65001;

/// Reads the console's keys and mouse, and sets its modes.
class RawWindowsConsole {
  final DynamicLibrary _kernel32 = DynamicLibrary.open('kernel32.dll');

  late final int Function(int) _getStdHandle = _kernel32
      .lookupFunction<IntPtr Function(Uint32), int Function(int)>(
        'GetStdHandle',
      );
  late final int Function(int, Pointer<Uint32>) _getConsoleMode = _kernel32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetConsoleMode');
  late final int Function(int, int) _setConsoleMode = _kernel32
      .lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>(
        'SetConsoleMode',
      );
  late final int Function() _getConsoleCP = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetConsoleCP');
  late final int Function() _getConsoleOutputCP = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetConsoleOutputCP');
  late final int Function(int) _setConsoleCP = _kernel32
      .lookupFunction<Int32 Function(Uint32), int Function(int)>(
        'SetConsoleCP',
      );
  late final int Function(int) _setConsoleOutputCP = _kernel32
      .lookupFunction<Int32 Function(Uint32), int Function(int)>(
        'SetConsoleOutputCP',
      );

  late final int Function(int, Pointer<Uint32>) _getNumberOfInputEvents =
      _kernel32.lookupFunction<
        Int32 Function(IntPtr, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetNumberOfConsoleInputEvents');
  late final int Function(int, Pointer<Uint8>, int, Pointer<Uint32>)
  _readConsoleInput = _kernel32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Uint8>, Uint32, Pointer<Uint32>),
        int Function(int, Pointer<Uint8>, int, Pointer<Uint32>)
      >('ReadConsoleInputW');
  late final int Function(int, Pointer<Uint8>) _getScreenBufferInfo = _kernel32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Uint8>),
        int Function(int, Pointer<Uint8>)
      >('GetConsoleScreenBufferInfo');

  static const int _maxRecords = 128;
  final ConsoleInputTranslator _translator = ConsoleInputTranslator();
  Pointer<Uint8>? _records;
  Pointer<Uint32>? _count;
  Pointer<Uint8>? _bufferInfo;

  int _input = 0;
  int _output = 0;
  int? _inputMode;
  int? _outputMode;
  int _inputCP = 0;
  int _outputCP = 0;

  /// Remembers the console modes and switches to raw input.
  void enterRaw() {
    _input = _getStdHandle(_stdInput);
    _output = _getStdHandle(_stdOutput);
    final mode = calloc<Uint32>();
    try {
      if (_getConsoleMode(_input, mode) != 0) _inputMode = mode.value;
      if (_getConsoleMode(_output, mode) != 0) _outputMode = mode.value;
    } finally {
      calloc.free(mode);
    }
    _inputCP = _getConsoleCP();
    _outputCP = _getConsoleOutputCP();
    applyRaw();
  }

  /// Keys and mouse arrive as console records, with no echo and no line
  /// editing; [ConsoleInputTranslator] turns them into VT bytes. Ctrl+C is
  /// left as a normal key, so it can mean Copy.
  ///
  /// VT input mode stays off: with it on, Windows turns keys into VT text
  /// itself and drops the key codes, so Ctrl+Backspace and Ctrl+H both
  /// arrive as the same 0x08 byte.
  void applyRaw() {
    _setConsoleCP(_utf8CodePage);
    _setConsoleOutputCP(_utf8CodePage);
    _setConsoleMode(_input, _enableExtendedFlags | _enableMouseInput);
    final output = _outputMode;
    if (output != null) {
      _setConsoleMode(
        _output,
        output | _enableProcessedOutput | _enableVirtualTerminalProcessing,
      );
    }
  }

  /// Whatever the user typed or clicked since the last call, as VT bytes.
  /// Never waits: gives back nothing when there is no input.
  List<int> readInput() {
    final count = _count ??= calloc<Uint32>();
    if (_getNumberOfInputEvents(_input, count) == 0 || count.value == 0) {
      return const [];
    }
    final records = _records ??= calloc<Uint8>(_maxRecords * inputRecordSize);
    if (_readConsoleInput(_input, records, _maxRecords, count) == 0) {
      return const [];
    }

    // Mouse positions are counted from the top of the whole buffer, so
    // find where the visible window starts.
    var left = 0;
    var top = 0;
    final info = _bufferInfo ??= calloc<Uint8>(32);
    if (_getScreenBufferInfo(_output, info) != 0) {
      final view = ByteData.sublistView(info.asTypedList(32));
      left = view.getInt16(10, Endian.little);
      top = view.getInt16(12, Endian.little);
    }

    final data = ByteData.sublistView(
      records.asTypedList(_maxRecords * inputRecordSize),
    );

    return _translator.translate(data, count.value, left: left, top: top);
  }

  /// Puts the console modes back as they were.
  void restore() {
    final input = _inputMode;
    final output = _outputMode;
    if (input != null) _setConsoleMode(_input, input);
    if (output != null) _setConsoleMode(_output, output);
    if (_inputCP != 0) _setConsoleCP(_inputCP);
    if (_outputCP != 0) _setConsoleOutputCP(_outputCP);
  }
}
