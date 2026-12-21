import 'dart:async';

import 'package:bett_box/clash/clash.dart';
import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/state.dart';

import 'package:flutter/foundation.dart';

class DelayTestCoordinator extends ChangeNotifier {
  String? _testingGroupName;
  String? _testingScope;
  int _epoch = 0;
  Completer<void>? _cancelSignal;

  String? get testingGroupName => _testingGroupName;

  /// Sub-scope within the group (e.g. one source section), null when the
  /// whole group is being tested.
  String? get testingScope => _testingScope;

  int get epoch => _epoch;

  bool get isTesting => _testingGroupName != null;

  bool isTestingGroup(String groupName) => _testingGroupName == groupName;

  bool isTestingScope(String groupName, String? scope) =>
      _testingGroupName == groupName && _testingScope == scope;

  Future<bool> run(
    String groupName,
    Future<void> Function() action, {
    String? scope,
  }) async {
    if (isTesting) {
      return false;
    }

    final epoch = _epoch;
    _testingGroupName = groupName;
    _testingScope = scope;
    final signal = Completer<void>();
    _cancelSignal = signal;
    notifyListeners();
    Object? error;
    StackTrace? stackTrace;
    final done = Future<void>.sync(action).then(
      (_) {},
      onError: (Object e, StackTrace st) {
        error = e;
        stackTrace = st;
      },
    );
    try {
      // Racing the cancel signal unlocks the UI immediately; the batch
      // itself may still finish in the core, but its results are dropped
      // by the epoch checks before they reach the delay cache.
      await Future.any([done, signal.future]);
      if (epoch != _epoch) return false;
      if (error != null) {
        Error.throwWithStackTrace(error!, stackTrace!);
      }
      return true;
    } finally {
      if (epoch == _epoch) {
        _testingGroupName = null;
        _testingScope = null;
        _cancelSignal = null;
        notifyListeners();
      }
    }
  }

  void cancel() {
    _epoch++;
    final signal = _cancelSignal;
    _cancelSignal = null;
    if (signal != null && !signal.isCompleted) {
      signal.complete();
    }
    if (_testingGroupName == null) return;
    _testingGroupName = null;
    _testingScope = null;
    notifyListeners();
  }
}

final delayTestCoordinator = DelayTestCoordinator();

@immutable
class DelayTestTarget {
  final String name;
  final String url;

  const DelayTestTarget({required this.name, required this.url});

  @override
  bool operator ==(Object other) {
    return other is DelayTestTarget && other.name == name && other.url == url;
  }

  @override
  int get hashCode => Object.hash(name, url);
}

class DelayTestRequestPool {
  final Map<DelayTestTarget, Future<Delay>> _pendingRequests = {};

  int get pendingCount => _pendingRequests.length;

  Future<Delay>? pendingRequest(DelayTestTarget target) =>
      _pendingRequests[target];

  Future<Delay> run(DelayTestTarget target, Future<Delay> Function() action) {
    final pendingRequest = _pendingRequests[target];
    if (pendingRequest != null) {
      return pendingRequest;
    }

    final request = action();
    _pendingRequests[target] = request;
    return request.whenComplete(() {
      if (identical(_pendingRequests[target], request)) {
        _pendingRequests.remove(target);
      }
    });
  }

  void clear() => _pendingRequests.clear();
}

final _delayTestRequestPool = DelayTestRequestPool();

/// Delay cached before an in-flight test overwrote it with the testing
/// marker (0), so cancelling restores the previous result instead of
/// dropping it.
final _preTestDelays = <DelayTestTarget, int?>{};

void _rememberDelay(DelayTestTarget target) {
  _preTestDelays.putIfAbsent(
    target,
    () => globalState.appState.delayMap[target.url]?[target.name],
  );
}

void cancelDelayTests() {
  delayTestCoordinator.cancel();
  _delayTestRequestPool.clear();
  if (_preTestDelays.isEmpty) return;
  final appController = globalState.appController;
  for (final entry in _preTestDelays.entries) {
    appController.setDelay(
      Delay(url: entry.key.url, name: entry.key.name, value: entry.value),
    );
  }
  _preTestDelays.clear();
}

double get listHeaderHeight {
  final measure = globalState.measure;
  return 20 + measure.titleMediumHeight + 4 + measure.bodyMediumHeight;
}

double getItemHeight(ProxyCardType proxyCardType) {
  final measure = globalState.measure;
  final baseHeight =
      16 + measure.bodyMediumHeight * 2 + measure.bodySmallHeight + 8 + 4;
  return switch (proxyCardType) {
    ProxyCardType.expand =>
      baseHeight - measure.bodySmallHeight + measure.labelSmallHeight * 2 + 4,
    ProxyCardType.shrink => baseHeight,
    ProxyCardType.min => baseHeight - measure.bodyMediumHeight,
  };
}

Future<void> proxyDelayTest(Proxy proxy, [String? testUrl]) async {
  if (_isNonTestableProxy(proxy)) return;
  final appController = globalState.appController;
  final state = appController.getProxyCardState(proxy.name);
  final url = appController.getRealTestUrl(
    state.testUrl.getSafeValue(testUrl ?? ''),
  );
  if (state.proxyName.isEmpty) {
    return;
  }
  await _testProxyDelay(DelayTestTarget(name: state.proxyName, url: url));
  appController.addSortNum();
}

Future<Delay> _testProxyDelay(DelayTestTarget target) {
  final epoch = delayTestCoordinator.epoch;
  return _delayTestRequestPool.run(target, () async {
    final appController = globalState.appController;
    _rememberDelay(target);
    appController.setDelay(Delay(url: target.url, name: target.name, value: 0));
    final delay = await clashCore.getDelay(target.url, target.name);
    if (epoch == delayTestCoordinator.epoch) {
      appController.setDelay(delay);
      _preTestDelays.remove(target);
    }
    return delay;
  });
}

class _DelayProgressListener with AppMessageListener {
  final Future<void> Function() onDelayUpdated;

  _DelayProgressListener(this.onDelayUpdated);

  @override
  void onDelays(List<Delay> delays) {
    unawaited(onDelayUpdated());
  }
}

Future<void> _testProxyDelays(
  Iterable<DelayTestTarget> targets, {
  Future<void> Function()? onDelayUpdated,
}) async {
  final appController = globalState.appController;
  final epoch = delayTestCoordinator.epoch;
  final pending = <Future<Delay>>[];
  final batch = <DelayTestTarget>[];
  for (final target in targets) {
    final request = _delayTestRequestPool.pendingRequest(target);
    if (request != null) {
      pending.add(request);
    } else {
      batch.add(target);
    }
  }
  final listener = batch.isNotEmpty && onDelayUpdated != null
      ? _DelayProgressListener(onDelayUpdated)
      : null;
  if (listener != null) clashMessage.addListener(listener);
  try {
    if (batch.isNotEmpty) {
      for (final target in batch) {
        _rememberDelay(target);
        appController.setDelay(
          Delay(url: target.url, name: target.name, value: 0),
        );
      }
      final results = clashCore
          .getDelays(
            [
              for (final target in batch) (name: target.name, url: target.url),
            ],
            // Batch tests stay gentle on the core and the nodes: the
            // configured limit is honoured only inside 4-6.
            concurrency: globalState.config.proxiesStyle.concurrencyLimit
                .clamp(4, 6)
                .toInt(),
          )
          .then(
            (delays) => {
              for (final delay in delays)
                DelayTestTarget(name: delay.name, url: delay.url): delay,
            },
            onError: (Object e) {
              commonPrint.warn('Batch delay test failed: $e');
              return <DelayTestTarget, Delay>{};
            },
          );
      for (final target in batch) {
        pending.add(
          _delayTestRequestPool.run(target, () async {
            final delay =
                (await results)[target] ??
                Delay(name: target.name, url: target.url, value: -1);
            if (epoch == delayTestCoordinator.epoch) {
              // Results stream in one by one via the core's onDelays
              // push (clash_manager setDelay per node, each pill watches
              // only its own delay). Skip the duplicate final write for
              // values already streamed, so finishing a batch does not
              // rebuild the whole group at once.
              final streamed =
                  globalState.appState.delayMap[delay.url]?[delay.name];
              if (streamed != delay.value) {
                appController.setDelay(delay);
              }
            }
            return delay;
          }),
        );
      }
    }
    await Future.wait(pending);
    if (epoch == delayTestCoordinator.epoch) {
      for (final target in batch) {
        _preTestDelays.remove(target);
      }
    }
  } finally {
    if (listener != null) clashMessage.removeListener(listener);
  }
  await onDelayUpdated?.call();
}

bool _isNonTestableProxyName(String proxyName) {
  final name = proxyName.toUpperCase();
  return name == 'REJECT' || name == 'REJECT-DROP' || name == 'PASS';
}

bool _isNonTestableProxyType(String proxyType) {
  return proxyType.toUpperCase() == 'REMATCH';
}

bool _isNonTestableProxy(Proxy proxy) {
  return _isNonTestableProxyName(proxy.name) ||
      _isNonTestableProxyType(proxy.type);
}

/// Tests delays only; it never touches the current selection (including
/// a fixed/locked pick on computed groups such as url-test). Results land
/// in the shared delay cache keyed by (test URL, resolved proxy name).
///
/// With [scope] set, exactly [proxies] are tested (one source section);
/// without it, a named group is re-read whole so stale lists still test
/// the full group.
Future<void> delayTest(
  List<Proxy> proxies, {
  String? testUrl,
  String? groupName,
  String? scope,
  Future<void> Function()? onDelayUpdated,
}) async {
  Future<void> runTest() async {
    final epoch = delayTestCoordinator.epoch;
    final appController = globalState.appController;
    final currentGroups = appController.getCurrentGroups();
    final testProxies =
        (scope == null && groupName != null && groupName.isNotEmpty)
        ? currentGroups.getGroup(groupName)?.all ?? proxies
        : proxies;
    final targets = <DelayTestTarget>{};
    for (final proxy in testProxies) {
      if (_isNonTestableProxy(proxy)) {
        continue;
      }
      final state = appController.getProxyCardState(proxy.name);
      final url = appController.getRealTestUrl(
        state.testUrl.getSafeValue(testUrl ?? ''),
      );
      final name = state.proxyName;
      if (name.isEmpty ||
          _isNonTestableProxyName(name) ||
          (currentGroups.getGroup(name) == null &&
              currentGroups.getRematchProxy(name) != null)) {
        continue;
      }
      targets.add(DelayTestTarget(name: name, url: url));
    }
    await _testProxyDelays(targets, onDelayUpdated: onDelayUpdated);
    if (epoch == delayTestCoordinator.epoch) {
      appController.addSortNum();
    }
  }

  if (groupName == null || groupName.isEmpty) {
    await runTest();
    return;
  }
  await delayTestCoordinator.run(groupName, runTest, scope: scope);
}
