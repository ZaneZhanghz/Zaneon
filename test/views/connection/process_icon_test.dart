import 'package:bett_box/common/common.dart';
import 'package:bett_box/enum/enum.dart';
import 'package:bett_box/l10n/l10n.dart';
import 'package:bett_box/models/models.dart';
import 'package:bett_box/state.dart';
import 'package:bett_box/views/connection/item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('首次加载的图标请求会完成并刷新当前行', (tester) async {
    const channel = MethodChannel('window_ext');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    globalState.appState = AppState(
      brightness: Brightness.light,
      version: 0,
      viewSize: Size.zero,
      requests: FixedList(maxLength),
      logs: FixedList(maxLogLength),
      traffics: FixedList(30),
      totalTraffic: Traffic(),
      systemUiOverlayStyle: const SystemUiOverlayStyle(),
    );
    globalState.config = Config(
      themeProps: defaultThemeProps,
      patchClashConfig: const ClashConfig(
        findProcessMode: FindProcessMode.always,
      ),
    );
    final info = TrackerInfo(
      id: 'request',
      start: DateTime(2026),
      metadata: const Metadata(
        process: 'app',
        processPath: '/tmp/bettbox-test/missing-app',
      ),
      chains: const ['DIRECT'],
      rule: '',
      rulePayload: '',
    );
    // On Linux the first icon load builds the desktop-entry index in a
    // real isolate with real file IO, which fake-async pumps cannot
    // advance (Windows/macOS fast-return for a missing path is pure
    // microtasks). Warm the shared index in real async time first; the
    // row's own icon cache stays cold, so the waiting -> done refresh
    // under test still happens in the widget.
    expect(
      await tester.runAsync(
        () => processIcon.get('/tmp/bettbox-test/missing-app'),
      ),
      isNull,
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Builder(
            builder: (context) {
              globalState.measure = Measure.of(context, 1);
              return Scaffold(
                body: TrackerInfoItem(
                  trackerInfo: info,
                  detailTitle: 'detail',
                  index: 0,
                  count: 1,
                ),
              );
            },
          ),
        ),
      ),
    );
    // The widget-layer icon future chains through the real async zone
    // (isolate + file IO on Linux); fake-async pumps alone never drain
    // it. Alternate bounded real-async waits with pumps until the row
    // refreshes or the bound is hit; the assertion below is unchanged.
    for (var i = 0; i < 20; i++) {
      if (find.byIcon(Icons.settings_suggest_outlined).evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    expect(find.byIcon(Icons.settings_suggest_outlined), findsOneWidget);
  }, skip: !system.isDesktop);
}
