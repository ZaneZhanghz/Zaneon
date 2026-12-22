import 'dart:async';

import 'package:dio/dio.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bett_box/common/common.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/state.dart';

class DetectionState {
  static DetectionState? _instance;
  bool? _preIsStart;
  int _requestId = 0;
  CancelToken? _cancelToken;
  bool _isIpMasked = false;
  IpInfo? _rawIpInfo;
  bool _isFirstLaunch = true;
  String? _lastCheckedOutboundNode;
  String? _pendingCheckKey;
  bool _recheckOnFailure = false;
  bool _pendingInit = false;
  String? _riskIp;
  CancelToken? _riskToken;
  Future<void>? _checkFuture;
  Future<void>? _riskFuture;
  Timer? _retryTimer;
  int _checkIpEntryCount = 0;

  final riskyIp = ValueNotifier<String?>(null);

  final state = ValueNotifier<NetworkDetectionState>(
    const NetworkDetectionState(
      isLoading: true,
      ipInfo: null,
      errorMessage: null,
    ),
  );

  DetectionState._internal();

  factory DetectionState() {
    _instance ??= DetectionState._internal();
    return _instance!;
  }

  static String protectedCountryCode([Locale? locale]) {
    final effective =
        locale ??
        utils.getLocaleForString(globalState.config.appSetting.locale) ??
        PlatformDispatcher.instance.locale;
    return switch (effective.languageCode.toLowerCase()) {
      'ja' => 'JP',
      'ko' => 'KR',
      'ru' => 'RU',
      'fa' => 'IR',
      _ => 'CN',
    };
  }

  static IpInfo protectedIpInfo([Locale? locale]) => IpInfo(
    ip: '10.0.0.108',
    countryCode: protectedCountryCode(locale),
    country: 'Protected Mode',
    asn: 'AS 166188',
  );

  bool get isIpMasked => _isIpMasked;
  IpInfo? get rawIpInfo => _rawIpInfo;

  /// Completes when the in-flight IP check (if any) has finished
  /// handling its response. Lets callers/tests await real completion
  /// instead of polling [state].
  Future<void> get checkCompletion => _checkFuture ?? Future<void>.value();

  /// How many times the check entry point has been entered. Lets
  /// tests confirm detection actually started before asserting on
  /// network traffic.
  int get checkIpEntryCount => _checkIpEntryCount;

  /// Cancels any debounced or in-flight check and waits for the
  /// in-flight work to settle, so no response is handled after the
  /// caller has torn down.
  Future<void> cancelPendingCheck() async {
    // Invalidate the in-flight generation first, so a cancelled
    // response cannot rebuild retry state or leave a stale pending
    // key that dedupes the next check into a no-op.
    _requestId++;
    _pendingCheckKey = null;
    _recheckOnFailure = false;
    _pendingInit = false;
    debouncer.cancel(FunctionTag.checkIp);
    debouncer.cancel(FunctionTag.checkIpRisk);
    _retryTimer?.cancel();
    _retryTimer = null;
    _cancelToken?.cancel();
    _riskToken?.cancel();
    await Future.wait([
      checkCompletion,
      _riskFuture ?? Future<void>.value(),
    ]);
    // Confirm nothing rebuilt retry/pending state while settling.
    _retryTimer?.cancel();
    _retryTimer = null;
    _pendingCheckKey = null;
    _recheckOnFailure = false;
  }

  IpInfo? _maskIpInfo(IpInfo? ipInfo) {
    if (ipInfo == null) return null;
    return _isIpMasked ? protectedIpInfo() : ipInfo;
  }

  void toggleIpPrivacy() {
    _isIpMasked = !_isIpMasked;
    if (_rawIpInfo != null) {
      state.value = state.value.copyWith(ipInfo: _maskIpInfo(_rawIpInfo));
    }
  }

  void manualRefresh() {
    _rawIpInfo = null;
    _isIpMasked = false;
    _riskIp = null;
    state.value = state.value.copyWith(
      isLoading: true,
      ipInfo: null,
      errorMessage: null,
    );
    startCheck(immediate: true, showLoading: true, force: true);
  }

  void _onIpProgress(int requestId, IpInfo info) {
    if (requestId != _requestId) return;
    _rawIpInfo = info;
    _lastCheckedOutboundNode = globalState.getCurrentOutboundNode();
    state.value = state.value.copyWith(
      isLoading: false,
      ipInfo: _maskIpInfo(_rawIpInfo),
      errorMessage: null,
    );
    _riskFuture = _scheduleRiskCheck();
  }

  Future<void> _scheduleRiskCheck() async {
    final ip = _rawIpInfo?.ip;
    if (ip == null || ip == _riskIp) return;
    _riskIp = ip;
    _riskToken?.cancel();
    debouncer.cancel(FunctionTag.checkIpRisk);
    riskyIp.value = null;
    if (!globalState.hasNetworkDetectionWidget ||
        !globalState.config.appSetting.ipRiskAlert ||
        utils.classifyIp(ip) != IpCategory.public) {
      return;
    }
    final cached = await request.readIpRiskCache(ip);
    if (ip != _riskIp) return;
    if (cached != null) {
      _applyRisk(ip, cached);
      return;
    }
    final scheduled = debouncer.call(
      FunctionTag.checkIpRisk,
      () => _checkRisk(ip),
      duration: const Duration(seconds: 2),
    );
    _riskFuture = Future.wait([
      _riskFuture ?? Future<void>.value(),
      scheduled,
    ]);
  }

  void _applyRisk(String ip, IpRisk? risk) {
    final level = risk?.level;
    riskyIp.value = level != null && level != IpRiskLevel.low ? ip : null;
  }

  void refreshRiskCheck() {
    _riskIp = null;
    _riskFuture = _scheduleRiskCheck();
  }

  Future<void> _checkRisk(String ip) async {
    if (!globalState.hasNetworkDetectionWidget ||
        !globalState.config.appSetting.ipRiskAlert) {
      return;
    }
    final token = _riskToken = CancelToken();
    final res = await request
        .queryIpRisk(ip, cancelToken: token)
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () {
            token.cancel();
            return Result.error('timeout');
          },
        );
    if (ip != _riskIp) return;
    _applyRisk(ip, res.data);
  }

  void startCheck({
    bool immediate = false,
    bool showLoading = false,
    bool force = false,
  }) {
    final appState = globalState.appState;
    if (!appState.isInit) {
      _pendingInit = true;
      return;
    }

    state.value = state.value.copyWith(isLoading: true, errorMessage: null);

    final delay = immediate
        ? Duration.zero
        : const Duration(milliseconds: 1000);

    final scheduled = debouncer.call(
      FunctionTag.checkIp,
      () => _checkIp(showLoading: showLoading, force: force),
      duration: delay,
    );
    // Track from schedule time, chained with any earlier in-flight
    // check, so checkCompletion covers queueing through completion.
    _checkFuture = Future.wait([
      _checkFuture ?? Future<void>.value(),
      scheduled,
    ]);
  }

  void flushPendingCheck() {
    if (!_pendingInit) return;
    _pendingInit = false;
    final scheduled = debouncer.call(
      FunctionTag.checkIp,
      () => _checkIp(),
      duration: const Duration(seconds: 2),
    );
    _checkFuture = Future.wait([
      _checkFuture ?? Future<void>.value(),
      scheduled,
    ]);
  }

  void tryStartCheck() {
    if (!globalState.hasNetworkDetectionWidget) return;
    if (!state.value.isLoading &&
        state.value.ipInfo == null &&
        (_preIsStart == null || state.value.errorMessage != null)) {
      startCheck();
    }
  }

  void checkOnForegroundResume() {
    if (!globalState.hasNetworkDetectionWidget) return;
    final currentNode = globalState.getCurrentOutboundNode();
    if (state.value.ipInfo != null &&
        _lastCheckedOutboundNode == currentNode &&
        state.value.errorMessage == null) {
      return;
    }
    _lastCheckedOutboundNode = currentNode;
    startCheck(showLoading: state.value.ipInfo == null);
  }

  void _cancelPreviousRequest() {
    _cancelToken?.cancel();
    _cancelToken = null;
    _pendingCheckKey = null;
  }

  void _handleResponse(Result<IpInfo?> res) {
    if (res.isError) {
      if (res.message == 'cancelled') {
        state.value = state.value.copyWith(
          isLoading: false,
          errorMessage: null,
        );
        return;
      }
      if (state.value.ipInfo == null) {
        _rawIpInfo = null;
        state.value = state.value.copyWith(
          isLoading: false,
          ipInfo: null,
          errorMessage: appLocalizations.tryManualRefresh,
        );
      } else {
        state.value = state.value.copyWith(isLoading: false);
      }
      return;
    }

    if (res.data != null) {
      _rawIpInfo = res.data;
      _lastCheckedOutboundNode = globalState.getCurrentOutboundNode();
    }
    state.value = state.value.copyWith(
      isLoading: false,
      ipInfo: _maskIpInfo(_rawIpInfo),
      errorMessage: _rawIpInfo != null
          ? null
          : (state.value.ipInfo == null
                ? appLocalizations.tryManualRefresh
                : null),
    );
    _riskFuture = _scheduleRiskCheck();
  }

  Future<void> _checkIp({bool showLoading = false, bool force = false}) async {
    _checkIpEntryCount++;
    final appState = globalState.appState;

    if (!appState.isInit) return;

    final isStart = appState.runTime != null;
    final checkKey = '$isStart|${globalState.getCurrentOutboundNode()}';
    if (!force && _pendingCheckKey == checkKey) {
      _recheckOnFailure = true;
      return;
    }

    final isStateChanged = _preIsStart != isStart;
    _preIsStart = isStart;

    if (!isStart &&
        _rawIpInfo != null &&
        !state.value.isLoading &&
        !isStateChanged) {
      return;
    }

    _cancelPreviousRequest();
    _cancelToken = CancelToken();
    _pendingCheckKey = checkKey;
    _recheckOnFailure = false;
    final requestId = ++_requestId;

    final shouldShowLoading =
        showLoading || state.value.ipInfo == null || isStateChanged;
    if (shouldShowLoading) {
      _rawIpInfo = null;
      state.value = state.value.copyWith(
        isLoading: true,
        errorMessage: null,
        ipInfo: isStateChanged ? null : state.value.ipInfo,
      );
    }

    final timeout = const Duration(seconds: 8);

    final res = await request.checkIp(
      cancelToken: _cancelToken,
      timeout: timeout,
      onUpdate: (info) => _onIpProgress(requestId, info),
    );

    if (requestId != _requestId) return;
    _pendingCheckKey = null;

    // A cancelled request exits before the failure/retry path, so it
    // cannot rebuild the retry timer after cancellation.
    if (res.isError && res.message == 'cancelled') {
      _handleResponse(res);
      return;
    }

    final isFailed = res.isError || res.data == null;
    final isFirstLaunch = _isFirstLaunch;
    _isFirstLaunch = false;
    _handleResponse(res);
    if (!isFailed) return;

    if (_recheckOnFailure) {
      startCheck();
      return;
    }
    if (isFirstLaunch) {
      _retryTimer?.cancel();
      _retryTimer = Timer(const Duration(seconds: 3), () {
        _retryTimer = null;
        if (state.value.ipInfo == null && !state.value.isLoading) {
          startCheck();
        }
      });
    }
  }
}

final detectionState = DetectionState();
