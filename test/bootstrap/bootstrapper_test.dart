import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/diagnostics/breadcrumbs.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/utils/restart_huda.dart';
import 'package:huda/presentation/screens/bootstrapper.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';

const _destination = Key('bootstrap-test-destination');

Widget _buildApp({required String initialRoute}) {
  expect(initialRoute, AppRoute.onboarding);
  return const SizedBox(key: _destination);
}

Iterable<String> get _handledReasons => Breadcrumbs.snapshot()
    .where((crumb) => crumb.category == 'handled')
    .map((crumb) => crumb.message);

void _testOnAndroid(String name, WidgetTesterCallback callback) {
  testWidgets(name, (tester) async {
    final previousErrorWidget = ErrorWidget.builder;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    Breadcrumbs.clear();
    try {
      await callback(tester);
    } finally {
      ErrorWidget.builder = previousErrorWidget;
      debugDefaultTargetPlatformOverride = null;
      Breadcrumbs.clear();
    }
  });
}

void main() {
  _testOnAndroid('off-screen Android failure retries silently on resume', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    final first = Completer<String>();
    final second = Completer<String>();
    var calls = 0;
    await tester.pumpWidget(
      Bootstrapper(
        initialize: () => ++calls == 1 ? first.future : second.future,
        buildApp: _buildApp,
      ),
    );

    first.completeError(StateError('off-screen failure'));
    await tester.pump();
    expect(find.byType(BootSplash), findsOneWidget);
    expect(find.byType(BootRetry), findsNothing);
    expect(_handledReasons, isEmpty);
    expect(calls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, 2);
    expect(find.byType(BootSplash), findsOneWidget);

    second.complete(AppRoute.onboarding);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_destination), findsOneWidget);
    expect(find.byType(BootRetry), findsNothing);
    expect(_handledReasons, isEmpty);
  });

  _testOnAndroid('resumed failure records boot_critical and Retry recovers', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final first = Completer<String>();
    final second = Completer<String>();
    var calls = 0;
    await tester.pumpWidget(
      Bootstrapper(
        initialize: () => ++calls == 1 ? first.future : second.future,
        buildApp: _buildApp,
      ),
    );

    first.completeError(StateError('visible failure'));
    await tester.pump();
    expect(find.byType(BootRetry), findsOneWidget);
    expect(find.byType(BootSplash), findsNothing);
    expect(_handledReasons, ['boot_critical (StateError)']);

    await tester.tap(find.byType(HudaRetryButton));
    await tester.pump();
    expect(calls, 2);
    expect(tester.widget<BootRetry>(find.byType(BootRetry)).retrying, isTrue);

    second.complete(AppRoute.onboarding);
    await tester.pump();
    expect(find.byKey(_destination), findsOneWidget);
    expect(find.byType(BootRetry), findsNothing);
  });

  _testOnAndroid('Android restart asks the plugin to end the process', (
    tester,
  ) async {
    const channel = MethodChannel('restart');
    MethodCall? request;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      request = call;
      return 'ok';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await restartHuda(), isTrue);
    expect(request?.method, 'restartApp');
    expect(request?.arguments, containsPair('forceKill', true));
  });
}
