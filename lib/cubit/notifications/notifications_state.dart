part of 'notifications_cubit.dart';

@immutable
sealed class NotificationsState {}

final class NotificationsInitial extends NotificationsState {}

class NotificationPreferencesLoaded extends NotificationsState {
  final bool kahfFriday;
  final bool randomAthkar;
  final bool sabahMasaa;
  final bool quranReminder;
  final bool checklistReminder;
  final String quranReminderTime;
  final String checklistReminderTime;
  final int randomAthkarFrequency;

  final int? randomAthkarScheduledFrequency;

  final String kahfFridayTime;
  final String morningAthkarTime;
  final String eveningAthkarTime;

  final bool sahurAlarmEnabled;
  final int sahurAlarmType;
  final String sahurExactTime;
  final int sahurMinutesBeforeFajr;
  final bool sahurNotificationOnly;

  final Set<String> loadingKeys;

  NotificationPreferencesLoaded({
    required this.kahfFriday,
    required this.randomAthkar,
    required this.sabahMasaa,
    required this.quranReminder,
    required this.quranReminderTime,
    required this.randomAthkarFrequency,
    this.randomAthkarScheduledFrequency,
    this.kahfFridayTime = '09:00',
    this.morningAthkarTime = '07:00',
    this.eveningAthkarTime = '18:00',
    this.checklistReminder = false,
    this.checklistReminderTime = '20:00',
    this.sahurAlarmEnabled = false,
    this.sahurAlarmType = 0,
    this.sahurExactTime = '04:00',
    this.sahurMinutesBeforeFajr = 30,
    this.sahurNotificationOnly = false,
    this.loadingKeys = const {},
  });
}
