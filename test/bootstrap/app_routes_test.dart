import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/notifications/reminder_planner.dart';
import 'package:huda/core/notifications/notification_taps.dart';
import 'package:huda/core/notifications/test_notification.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/routes/page_router.dart';
import 'package:huda/core/services/notification_ids.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/quick_actions_service.dart';
import 'package:huda/core/services/widget_link_queue.dart';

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

  testWidgets('App-icon shortcut ids reach Home, old plugin ids included', (
    tester,
  ) async {
    QuickActionsService.resetForTest();
    addTearDown(QuickActionsService.resetForTest);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final opened = <AppShortcut>[];
    // Taps before Home exists wait for it.
    QuickActionsService.open('quran');
    expect(opened, isEmpty);
    QuickActionsService.attach(opened.add);
    await tester.pump();
    for (final id in [
      'action_quran',
      'action_prayer_time',
      'action_athkar',
      'recitation',
      'tasbih',
      'unknown',
    ]) {
      QuickActionsService.open(id);
    }
    expect(opened, [
      AppShortcut.quran,
      AppShortcut.quran,
      AppShortcut.prayer,
      AppShortcut.athkar,
      AppShortcut.recitation,
      AppShortcut.tasbih,
    ]);
  });

  test('The Athkar shortcut opens the athkar for the hour', () {
    final times = DailyPrayerTimes(
      fajr: DateTime(2026, 12, 13, 5),
      dhuhr: DateTime(2026, 12, 13, 12),
      asr: DateTime(2026, 12, 13, 15),
      isha: DateTime(2026, 12, 13, 19),
    );
    String at(int hour) =>
        QuickActionsService.athkarRoute(times, DateTime(2026, 12, 13, hour));
    expect(at(6), AppRoute.morningAthkar);
    expect(at(13), AppRoute.athkar);
    expect(at(16), AppRoute.eveningAthkar);
    expect(at(21), AppRoute.athkar);
    expect(
      QuickActionsService.athkarRoute(null, DateTime(2026, 12, 13, 6)),
      AppRoute.athkar,
    );
  });
}
