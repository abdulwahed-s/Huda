import 'package:material_ui/material_ui.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:intl/intl.dart' as intl;

/// Calendar words and numbers, on top of the app's [HudaFormat] (Numerals,
/// Time format, app language).
class CalendarFormat {
  CalendarFormat.of(BuildContext context)
    : l10n = AppLocalizations.of(context)!,
      format = HudaFormat.of(context),
      _locale = Localizations.localeOf(context).toLanguageTag(),
      _material = MaterialLocalizations.of(context);

  final AppLocalizations l10n;
  final HudaFormat format;
  final String _locale;
  final MaterialLocalizations _material;

  String number(int value) => format.number(value);

  String hijriMonth(int month) => [
    l10n.muharram,
    l10n.safar,
    l10n.rabiAlAwwal,
    l10n.rabiAlThani,
    l10n.jumadaAlAwwal,
    l10n.jumadaAlThani,
    l10n.rajab,
    l10n.shaban,
    l10n.ramadan,
    l10n.shawwal,
    l10n.dhuAlQidah,
    l10n.dhuAlHijjah,
  ][month - 1];

  String hijriMonthYear(HijriDate date) =>
      '${hijriMonth(date.month)} ${number(date.year)}';

  String hijriDate(HijriDate date) =>
      '${number(date.day)} ${hijriMonthYear(date)}';

  String gregorianDate(DateTime date) => format.gregorianDate(date);

  String weekday(DateTime date) => format.weekday(date);

  String weekdayShort(DateTime date) => format.weekdayShort(date);

  String dayMonthShort(DateTime date) => format.dayMonthShort(date);

  String gregorianSpan(DateTime first, DateTime last) {
    final month = intl.DateFormat.MMMM(_locale);
    final year = intl.DateFormat.y(_locale);
    if (first.month == last.month && first.year == last.year) {
      return format.date(first, 'yMMMM');
    }
    if (first.year == last.year) {
      return format.localize(
        '${month.format(first)} – ${month.format(last)} '
        '${year.format(last)}',
      );
    }
    return '${format.date(first, 'yMMM')} – ${format.date(last, 'yMMM')}';
  }

  String time(TimeOfDay time) => format.timeOfDay(time);

  String timeOf(DateTime date) => format.time(date);

  /// Urdu shaping and the Bengali digits font for numbers in calendar text.
  TextStyle style(TextStyle base) => format.style(base);

  int get firstDayOfWeek => _material.firstDayOfWeekIndex;
}
