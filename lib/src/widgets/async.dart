/// Building from futures and streams.
library;

import 'dart:async';

import 'package:flutter_tui/src/widgets/framework.dart';

/// Where an async computation is up to.
enum ConnectionState {
  /// There is no future or stream.
  none,

  /// Waiting for the first value.
  waiting,

  /// A stream has given values and may give more.
  active,

  /// Finished.
  done,
}

/// The latest state of a future or stream.
class AsyncSnapshot<T> {
  /// Where it is up to.
  final ConnectionState connectionState;

  /// The latest value, if any.
  final T? data;

  /// The error, if it failed.
  final Object? error;

  /// The error's stack trace.
  final StackTrace? stackTrace;

  /// Creates a snapshot.
  const AsyncSnapshot(
    this.connectionState, {
    this.data,
    this.error,
    this.stackTrace,
  });

  /// Nothing yet.
  const AsyncSnapshot.nothing() : this(ConnectionState.none);

  /// Waiting.
  const AsyncSnapshot.waiting() : this(ConnectionState.waiting);

  /// Whether there is a value.
  bool get hasData => data != null;

  /// Whether it failed.
  bool get hasError => error != null;

  /// The value; throws when there is none.
  T get requireData {
    if (hasError) throw error!;

    return data as T;
  }

  /// This snapshot in a different state.
  AsyncSnapshot<T> inState(ConnectionState state) =>
      AsyncSnapshot(state, data: data, error: error, stackTrace: stackTrace);
}

/// Builds from the latest state of a [Future].
class FutureBuilder<T> extends StatefulWidget {
  /// The future.
  final Future<T>? future;

  /// The value to show before it completes.
  final T? initialData;

  /// Builds from the snapshot.
  final Widget Function(BuildContext context, AsyncSnapshot<T> snapshot)
  builder;

  /// Creates a future builder.
  const FutureBuilder({
    super.key,
    required this.future,
    required this.builder,
    this.initialData,
  });

  @override
  State<FutureBuilder<T>> createState() => _FutureBuilderState<T>();
}

class _FutureBuilderState<T> extends State<FutureBuilder<T>> {
  late AsyncSnapshot<T> _snapshot;
  Object? _token;

  @override
  void initState() {
    super.initState();
    _snapshot = AsyncSnapshot(ConnectionState.none, data: widget.initialData);
    _subscribe();
  }

  @override
  void didUpdateWidget(FutureBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.future, widget.future)) {
      _token = null;
      _snapshot = _snapshot.inState(ConnectionState.none);
      _subscribe();
    }
  }

  void _subscribe() {
    final future = widget.future;
    if (future == null) return;
    final token = _token = Object();
    _snapshot = _snapshot.inState(ConnectionState.waiting);
    unawaited(
      future.then(
        (value) {
          if (!mounted || !identical(token, _token)) return;
          setState(
            () => _snapshot = AsyncSnapshot(ConnectionState.done, data: value),
          );
        },
        onError: (Object error, StackTrace stack) {
          if (!mounted || !identical(token, _token)) return;
          setState(
            () => _snapshot = AsyncSnapshot(
              ConnectionState.done,
              error: error,
              stackTrace: stack,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _token = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _snapshot);
}

/// Builds from the latest value of a [Stream].
class StreamBuilder<T> extends StatefulWidget {
  /// The stream.
  final Stream<T>? stream;

  /// The value to show before the first event.
  final T? initialData;

  /// Builds from the snapshot.
  final Widget Function(BuildContext context, AsyncSnapshot<T> snapshot)
  builder;

  /// Creates a stream builder.
  const StreamBuilder({
    super.key,
    required this.stream,
    required this.builder,
    this.initialData,
  });

  @override
  State<StreamBuilder<T>> createState() => _StreamBuilderState<T>();
}

class _StreamBuilderState<T> extends State<StreamBuilder<T>> {
  late AsyncSnapshot<T> _snapshot;
  StreamSubscription<T>? _subscription;

  @override
  void initState() {
    super.initState();
    _snapshot = AsyncSnapshot(ConnectionState.none, data: widget.initialData);
    _subscribe();
  }

  @override
  void didUpdateWidget(StreamBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.stream, widget.stream)) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _snapshot = _snapshot.inState(ConnectionState.none);
      _subscribe();
    }
  }

  void _subscribe() {
    final stream = widget.stream;
    if (stream == null) return;
    _snapshot = _snapshot.inState(ConnectionState.waiting);
    _subscription = stream.listen(
      (value) => setState(
        () => _snapshot = AsyncSnapshot(ConnectionState.active, data: value),
      ),
      onError: (Object error, StackTrace stack) => setState(
        () => _snapshot = AsyncSnapshot(
          ConnectionState.active,
          error: error,
          stackTrace: stack,
        ),
      ),
      onDone: () {
        if (mounted) {
          setState(() => _snapshot = _snapshot.inState(ConnectionState.done));
        }
      },
    );
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _snapshot);
}
