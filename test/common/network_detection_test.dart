import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/l10n/l10n.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _waitFor(bool Function() condition, String description) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('condition not met in time: $description');
    }
    await Future.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  late HttpServer server;
  final pending = <Completer<void>>[];
  var requestCount = 0;
  var respondWithoutIp = false;

  void setConfig({Mode mode = Mode.rule, String? locale}) {
    globalState.config = Config(
      themeProps: defaultThemeProps,
      appSetting: AppSettingProps(
        locale: locale,
        mobileDashboardWidgets: const [],
        desktopDashboardWidgets: const [],
      ),
      patchClashConfig: ClashConfig(mixedPort: server.port, mode: mode),
    );
  }

  void setAppState({required bool isInit}) {
    globalState.appState = AppState(
      isInit: isInit,
      runTime: 1,
      brightness: Brightness.light,
      version: 0,
      viewSize: Size.zero,
      requests: FixedList(maxLength),
      logs: FixedList(maxLogLength),
      traffics: FixedList(30),
      totalTraffic: Traffic(),
      systemUiOverlayStyle: const SystemUiOverlayStyle(),
    );
  }

  void release() {
    for (final completer in pending) {
      completer.complete();
    }
    pending.clear();
  }

  setUpAll(() async {
    // DetectionState reads AppLocalizations.current on the no-IP /
    // error path; load it up front so that path is exercised for
    // real instead of asserting during suite finalization.
    await AppLocalizations.load(const Locale('en'));
    HttpOverrides.global = BettboxHttpOverrides();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.method != 'GET') {
        request.response.statusCode = HttpStatus.badGateway;
        await request.response.close();
        return;
      }
      requestCount++;
      if (respondWithoutIp) {
        request.response.write(
          json.encode({'status': 'fail', 'message': 'no ip'}),
        );
        await request.response.close().catchError((_) {});
        return;
      }
      final completer = Completer<void>();
      pending.add(completer);
      await completer.future;
      request.response.write(
        json.encode({
          'status': 'success',
          'query': '1.2.3.4',
          'countryCode': 'US',
        }),
      );
      await request.response.close().catchError((_) {});
    });
  });

  tearDownAll(() async {
    release();
    await detectionState.cancelPendingCheck();
    await server.close(force: true);
  });

  setUp(() {
    requestCount = 0;
    respondWithoutIp = false;
    setConfig();
    setAppState(isInit: true);
  });

  tearDown(() async {
    release();
    if (detectionState.isIpMasked) {
      detectionState.toggleIpPrivacy();
    }
    // Cancel any debounced/in-flight check and wait for it to
    // settle; polling isLoading alone let a late response run
    // after the suite had finished.
    await detectionState.cancelPendingCheck();
  });

  test('进行中的检测不会被相同条件的触发重启', () async {
    detectionState.startCheck(immediate: true);
    await _waitFor(() => requestCount == 1, 'first request sent');

    detectionState.startCheck(immediate: true);
    await Future.delayed(const Duration(milliseconds: 300));
    expect(requestCount, 1);

    release();
    await detectionState.checkCompletion;
    expect(detectionState.state.value.ipInfo?.ip, '1.2.3.4');
    expect(detectionState.state.value.isLoading, isFalse);
  });

  test('初始化前的触发在初始化完成后补发', () async {
    setAppState(isInit: false);
    detectionState.startCheck(immediate: true);
    await Future.delayed(const Duration(milliseconds: 300));
    expect(requestCount, 0);

    setAppState(isInit: true);
    detectionState.flushPendingCheck();
    await _waitFor(() => requestCount == 1, 'first request sent');

    detectionState.flushPendingCheck();
    release();
    await _waitFor(
      () => !detectionState.state.value.isLoading,
      'loading finished',
    );
    await Future.delayed(const Duration(milliseconds: 2300));
    expect(requestCount, 1);
  });

  test('条件变化时重启检测', () async {
    detectionState.startCheck(immediate: true);
    await _waitFor(() => requestCount == 1, 'first request sent');

    setConfig(mode: Mode.global);
    detectionState.startCheck(immediate: true);
    await _waitFor(() => requestCount == 2, 'second request sent');

    release();
    await detectionState.checkCompletion;
    expect(detectionState.state.value.ipInfo?.ip, '1.2.3.4');
  });

  test('开启保护IP显示后强制替换为固定字段，关闭后恢复真实数据', () async {
    setConfig(locale: 'en');
    detectionState.startCheck(immediate: true);
    await _waitFor(() => requestCount == 1, 'first request sent');
    release();
    await detectionState.checkCompletion;
    expect(detectionState.state.value.ipInfo?.ip, '1.2.3.4');

    detectionState.toggleIpPrivacy();
    final protected = detectionState.state.value.ipInfo;
    expect(protected?.ip, '10.0.0.108');
    expect(protected?.countryCode, 'CN');
    expect(protected?.country, 'Protected Mode');
    expect(protected?.city, isNull);
    expect(protected?.asn, 'AS 166188');
    expect(protected?.asName, isNull);
    expect(protected?.isp, isNull);

    expect(DetectionState.protectedCountryCode(const Locale('zh', 'CN')), 'CN');
    expect(DetectionState.protectedCountryCode(const Locale('zh', 'TC')), 'CN');
    expect(DetectionState.protectedCountryCode(const Locale('en')), 'CN');
    expect(DetectionState.protectedCountryCode(const Locale('ja')), 'JP');
    expect(DetectionState.protectedCountryCode(const Locale('ko')), 'KR');
    expect(DetectionState.protectedCountryCode(const Locale('ru')), 'RU');
    expect(DetectionState.protectedCountryCode(const Locale('fa')), 'IR');

    detectionState.toggleIpPrivacy();
    expect(detectionState.state.value.ipInfo?.ip, '1.2.3.4');

    detectionState.toggleIpPrivacy();
    expect(detectionState.state.value.ipInfo?.ip, '10.0.0.108');

    detectionState.manualRefresh();
    expect(detectionState.isIpMasked, isFalse);
    await _waitFor(() => requestCount == 2, 'second request sent');
    release();
    await detectionState.checkCompletion;
    expect(detectionState.state.value.ipInfo?.ip, '1.2.3.4');
  });

  test('无 IP 数据时给出本地化错误文案', () async {
    respondWithoutIp = true;
    detectionState.manualRefresh();
    await _waitFor(() => requestCount >= 1, 'request sent');
    await detectionState.checkCompletion;
    expect(detectionState.state.value.isLoading, isFalse);
    expect(detectionState.state.value.ipInfo, isNull);
    expect(
      detectionState.state.value.errorMessage,
      appLocalizations.tryManualRefresh,
    );
  });
}
