import 'dart:convert';

abstract final class NotificationIds {
  static const sahurBase = 114;
  static const sahurLimit = 30;
  static bool isSahur(int id) => id >= sahurBase && id < sahurBase + sahurLimit;

  static const kahfFriday = 1001;
  static const morningAthkar = 1002;
  static const eveningAthkar = 1003;
  static const quranReminder = 1004;
  static const checklistReminder = 1005;
  static const khatmaReminder = 1006;

  static const testNotification = 1099;

  static const randomAthkarBase = 1100;
  static const randomAthkarHistoricalLimit = 450;

  static const calendarBase = 420000000;
  static const calendarRange = 10000000;

  static const windowsReminderBase = 430000000;
  static const windowsReminderRange = 10000000;

  static const prayerAdvanceOffset = 140000000;

  static bool isPrayerAdvance(int id) =>
      id >= 300000000 + prayerAdvanceOffset &&
      id < 400000000 + prayerAdvanceOffset;

  static bool isRandomAthkar(int id) =>
      id > randomAthkarBase &&
      id <= randomAthkarBase + randomAthkarHistoricalLimit;

  static int calendar(String eventId) =>
      calendarBase + _fnv1a32(eventId) % calendarRange;

  static bool isCalendar(int id) =>
      id >= calendarBase && id < calendarBase + calendarRange;

  static int windowsReminderOccurrence(int reminderId, DateTime localDate) {
    final slot = reminderId - 1000;
    if (slot < 1 || slot > 9) {
      throw ArgumentError.value(reminderId, 'reminderId');
    }
    final date = localDate.year * 10000 + localDate.month * 100 + localDate.day;
    return windowsReminderBase + (date - 20000000) * 10 + slot;
  }

  static int? windowsReminderOf(int id) {
    if (id < windowsReminderBase ||
        id >= windowsReminderBase + windowsReminderRange) {
      return null;
    }
    final slot = (id - windowsReminderBase) % 10;
    return slot == 0 ? null : 1000 + slot;
  }

  static int _fnv1a32(String value) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(value)) {
      hash ^= byte;
      hash = (hash * 0x193 + ((hash << 24) & 0xffffffff)) & 0xffffffff;
    }
    return hash;
  }
}
