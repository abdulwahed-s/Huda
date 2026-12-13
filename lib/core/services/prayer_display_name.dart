import 'package:huda/l10n/app_localizations.dart';
import 'package:prayer_time_plus/prayer_time_plus.dart';

bool isJumuah(Prayer prayer, DateTime? date) =>
    prayer == Prayer.dhuhr && date != null && date.weekday == DateTime.friday;

String prayerDisplayName(
  AppLocalizations l10n,
  Prayer prayer, [
  DateTime? date,
]) {
  if (isJumuah(prayer, date)) return l10n.jumuah;
  return switch (prayer) {
    Prayer.fajr => l10n.fajr,
    Prayer.sunrise => l10n.prayerSunriseLabel,
    Prayer.dhuhr => l10n.dhuhr,
    Prayer.asr => l10n.asr,
    Prayer.maghrib => l10n.maghrib,
    Prayer.isha => l10n.isha,
    Prayer.none => '',
  };
}

String prayerDisplayNameForKey(
  AppLocalizations l10n,
  String key, [
  DateTime? date,
]) {
  final prayer = Prayer.values.asNameMap()[key];
  if (prayer == null || prayer == Prayer.none) return key;
  return prayerDisplayName(l10n, prayer, date);
}
