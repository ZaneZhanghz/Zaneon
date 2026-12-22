import 'dart:async';

import 'package:bett_box/enum/enum.dart';

class Debouncer {
  final Map<FunctionTag, Timer?> _operations = {};
  final Map<FunctionTag, Completer<void>> _pending = {};

  /// Schedules [func] after [duration], replacing any pending call for
  /// [tag]. The returned future is created at schedule time and
  /// completes when the call has run to completion, or when it is
  /// superseded/cancelled before running, so callers can await the
  /// whole queue-to-completion chain instead of only the execution.
  Future<void> call(
    FunctionTag tag,
    Function func, {
    List<dynamic>? args,
    Duration duration = const Duration(milliseconds: 600),
  }) {
    _operations[tag]?.cancel();
    final superseded = _pending.remove(tag);
    if (superseded != null && !superseded.isCompleted) {
      superseded.complete();
    }
    final completer = Completer<void>();
    _pending[tag] = completer;
    _operations[tag] = Zone.root.run(() {
      return Timer(duration, () async {
        _operations.remove(tag);
        if (identical(_pending[tag], completer)) {
          _pending.remove(tag);
        }
        try {
          await Zone.root.run(() => Function.apply(func, args));
        } catch (_) {
          // The scheduled work handles its own errors; completing
          // normally here keeps an ignored future from surfacing as
          // an unhandled async error after teardown.
        } finally {
          if (!completer.isCompleted) {
            completer.complete();
          }
        }
      });
    });
    return completer.future;
  }

  void cancel(FunctionTag tag) {
    _operations[tag]?.cancel();
    _operations[tag] = null;
    final pending = _pending.remove(tag);
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
  }
}

class Throttler {
  final Map<FunctionTag, Timer?> _operations = {};

  bool call(
    FunctionTag tag,
    Function func, {
    List<dynamic>? args,
    Duration duration = const Duration(milliseconds: 600),
  }) {
    final timer = _operations[tag];
    if (timer != null) {
      return true;
    }
    _operations[tag] = Zone.root.run(() {
      return Timer(duration, () {
        _operations[tag]?.cancel();
        _operations.remove(tag);
        Zone.root.run(() {
          Function.apply(func, args);
        });
      });
    });
    return false;
  }

  void cancel(FunctionTag tag) {
    _operations[tag]?.cancel();
    _operations[tag] = null;
  }
}

Future<T> retry<T>({
  required Future<T> Function() task,
  int maxAttempts = 3,
  required bool Function(T res) retryIf,
  Duration delay = Duration.zero,
}) async {
  int attempts = 0;
  while (true) {
    final res = await task();
    if (!retryIf(res) || attempts >= maxAttempts - 1) {
      return res;
    }
    attempts++;
    if (delay > Duration.zero) {
      await Future.delayed(delay);
    }
  }
}

final debouncer = Debouncer();

final throttler = Throttler();
