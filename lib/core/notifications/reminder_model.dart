import 'package:flutter/painting.dart' show Color;
import 'package:timezone/timezone.dart' as tz;

enum ReminderCategory { reminder, randomAthkar, calendar }

enum ReminderStyle { dailyReminder, weeklyReminder, athkar, calendar }

enum NotificationRepeat { none, hourly, daily, weekly, interval }

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.category,
    required this.style,
    required this.title,
    required this.body,
    required this.payload,
    required this.at,
    this.repeat = NotificationRepeat.none,
    this.color,
    this.intervalMinutes,
    this.texts = const [],
  });

  final int id;
  final ReminderCategory category;
  final ReminderStyle style;
  final String title;
  final String body;
  final String payload;

  final tz.TZDateTime at;
  final NotificationRepeat repeat;

  final Color? color;

  final int? intervalMinutes;
  final List<String> texts;

  Map<String, Object?> toRule() {
    final kind = switch (repeat) {
      NotificationRepeat.none => 'once',
      NotificationRepeat.daily => 'daily',
      NotificationRepeat.weekly => 'weekly',
      NotificationRepeat.interval => 'interval',
      NotificationRepeat.hourly => throw UnsupportedError(
        'Hourly triggers are Apple-only; elsewhere Athkar use an interval',
      ),
    };
    final timed = kind == 'daily' || kind == 'weekly';
    return {
      'id': id,
      'kind': kind,
      'style': style.name,
      'title': title,
      'body': body,
      'payload': payload,
      'utcMillis': at.millisecondsSinceEpoch,
      'hour': timed ? at.hour : null,
      'minute': timed ? at.minute : null,
      'weekday': kind == 'weekly' ? at.weekday : null,
      'intervalMinutes': intervalMinutes,
      'texts': texts,
      'color': color?.toARGB32(),
    };
  }

  bool isSatisfiedBy(QueuedNotification? queued) =>
      queued != null &&
      !queued.ambiguous &&
      !queued.legacy &&
      queued.payload == payload &&
      queued.title == title &&
      queued.body == body &&
      (queued.instantUtc == null ||
          queued.instantUtc!.millisecondsSinceEpoch ~/ 1000 ==
              at.millisecondsSinceEpoch ~/ 1000);
}

class QueuedNotification {
  const QueuedNotification({
    required this.id,
    this.title,
    this.body,
    this.payload,
    this.instantUtc,
    this.ambiguous = false,
    this.legacy = false,
  });

  final int id;
  final String? title;
  final String? body;
  final String? payload;

  final DateTime? instantUtc;

  final bool ambiguous;

  final bool legacy;
}

class ReminderChanges {
  const ReminderChanges({this.cancel = const {}, this.schedule = const []});

  final Set<int> cancel;
  final List<PlannedNotification> schedule;

  bool get isEmpty => cancel.isEmpty && schedule.isEmpty;
}

class ApplyReport {
  const ApplyReport({this.failed = const {}});

  final Set<int> failed;
}
