import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/data/models/miqaat_lock/miqaat_lock.dart';
import 'package:huda/l10n/app_localizations.dart';

String miqaatTime(BuildContext context, TimeOfDay time) =>
    context.hudaFormat.timeOfDay(time);

String miqaatRange(BuildContext context, TimeSlot slot) =>
    '${miqaatTime(context, slot.startTime)} – ${miqaatTime(context, slot.endTime)}';

String miqaatWeekday(BuildContext context, int weekday) {
  return context.hudaFormat.weekdayShort(DateTime(2024, 1, weekday));
}

String miqaatDays(BuildContext context, List<int> weekdays) {
  if (weekdays.isEmpty || weekdays.length == 7) {
    return AppLocalizations.of(context)!.everyday;
  }
  final sorted = [...weekdays]..sort();
  return sorted
      .map((d) => miqaatWeekday(context, d))
      .join(context.hudaFormat.separator);
}

DateTime? miqaatNextWindow(List<TimeSlot> slots, DateTime now) {
  DateTime? best;
  for (var offset = 0; offset <= 7; offset++) {
    final day = DateTime(now.year, now.month, now.day + offset);
    for (final slot in slots) {
      if (slot.weekdays.isNotEmpty && !slot.weekdays.contains(day.weekday)) {
        continue;
      }
      final start = DateTime(
        day.year,
        day.month,
        day.day,
        slot.startTime.hour,
        slot.startTime.minute,
      );
      if (!start.isAfter(now)) continue;
      if (best == null || start.isBefore(best)) best = start;
    }
    if (best != null) return best;
  }
  return best;
}

String miqaatWhen(BuildContext context, DateTime at, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final time = miqaatTime(context, TimeOfDay.fromDateTime(at));
  final sameDay =
      at.year == today.year && at.month == today.month && at.day == today.day;
  return sameDay ? time : '${miqaatWeekday(context, at.weekday)} $time';
}
