import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/notifications/reminder_planner.dart';
import 'package:huda/core/notifications/notification_taps.dart';
import 'package:huda/core/notifications/test_notification.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/routes/page_router.dart';
import 'package:huda/core/services/notification_ids.dart';
import 'package:huda/core/services/quick_actions_service.dart';
import 'package:huda/core/services/widget_link_queue.dart';
import 'package:huda/presentation/screens/app.dart';

void main() {
  testWidgets('an unknown platform route push falls back to Home', (
    tester,
  ) async {
    final router = PageRouter();
    final pushedRoutes = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: const SizedBox(),
        onGenerateRoute: (settings) {
          final route = router.generateRoute(settings);
          pushedRoutes.add(route.settings.name);
          return MaterialPageRoute<void>(
            settings: route.settings,
            builder: (_) => const SizedBox(),
          );
        },
      ),
    );

    expect(
      await tester.binding.handlePushRoute('/retired-widget-route'),
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(pushedRoutes, [AppRoute.home]);
    expect(tester.takeException(), isNull);
  });

  test('native widget URIs resolve to their named pages', () {
    final router = PageRouter();
    for (final entry in {
      'huda://quran': AppRoute.homeQuran,
      'huda://quran?homeWidget': AppRoute.homeQuran,
      'huda://prayer_times': AppRoute.prayerTimes,
      'huda://prayer_times?homeWidget': AppRoute.prayerTimes,
    }.entries) {
      final queue = WidgetLinkQueue()..accept(Uri.parse(entry.key));
      expect(queue.hasPending, isTrue);
      expect(
        queue.drain((route) {
          expect(route, entry.value);
          expect(
            router.generateRoute(RouteSettings(name: route)).settings.name,
            route,
          );
          return true;
        }),
        isTrue,
      );
    }
  });

  test('notification payloads resolve to their named pages', () {
    final router = PageRouter();
    for (final entry in <Object, String>{
      {'type': 'prayer_time'}: AppRoute.prayerTimes,
      {'type': 'calendar_event'}: AppRoute.hijriCalendar,
      [TestNotification.payloadTag]: AppRoute.notification,
      [ReminderPlanner.athkarPayloadVersion]: AppRoute.athkar,
      [ReminderPlanner.repeatingAthkarPayloadVersion]: AppRoute.athkar,
      [ReminderPlanner.liveAthkarPayloadVersion]: AppRoute.athkar,
      ['huda-reminder-v1', NotificationIds.morningAthkar]:
          AppRoute.morningAthkar,
      ['huda-reminder-v1', NotificationIds.eveningAthkar]:
          AppRoute.eveningAthkar,
      ['huda-reminder-v1', NotificationIds.checklistReminder]:
          AppRoute.islamicChecklist,
      ['huda-reminder-v1', NotificationIds.kahfFriday]: AppRoute.homeQuran,
      ['huda-reminder-v1', NotificationIds.quranReminder]: AppRoute.homeQuran,
      ['huda-reminder-v1', NotificationIds.khatmaReminder]: AppRoute.homeQuran,
    }.entries) {
      final route = NotificationTaps.routeForPayload(jsonEncode(entry.key));
      expect(route, entry.value);
      expect(
        router.generateRoute(RouteSettings(name: route)).settings.name,
        route,
      );
    }
    expect(NotificationTaps.routeForPayload('{truncated'), isNull);
  });

  testWidgets('Android and iOS launcher action IDs open their named pages', (
    tester,
  ) async {
    final router = PageRouter();
    final routes = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: App.navigatorKey,
        home: const SizedBox(),
        onGenerateRoute: (settings) {
          routes.add(router.generateRoute(settings).settings.name);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const SizedBox(),
          );
        },
      ),
    );
    for (final action in [
      'action_quran',
      'action_prayer_time',
      'action_athkar',
      'unknown',
    ]) {
      QuickActionsService.open(action);
      await tester.pumpAndSettle();
    }
    expect(routes, [AppRoute.homeQuran, AppRoute.prayerTimes, AppRoute.athkar]);
  });
}
