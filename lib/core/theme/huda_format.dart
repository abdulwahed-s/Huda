import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_time_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:intl/intl.dart' as intl;

class HudaClock {
  HudaClock(this.l10n, {required this.use24Hour, required this.digits});

  final AppLocalizations l10n;
  final bool use24Hour;
  final DigitSystem digits;

  String clock(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hour) {
      return digits.digits('${hour.toString().padLeft(2, '0')}:$mm');
    }
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return digits.digits('$h:$mm');
  }

  String? period(int hour) =>
      use24Hour ? null : (hour < 12 ? l10n.timeAm : l10n.timePm);

  bool get periodFirst =>
      l10n.timeWithPeriod('\u0001', '\u0002').indexOf('\u0002') <
      l10n.timeWithPeriod('\u0001', '\u0002').indexOf('\u0001');

  String hm(int hour, int minute) {
    final text = clock(hour, minute);
    final p = period(hour);
    return p == null ? text : l10n.timeWithPeriod(text, p);
  }

  String time(DateTime time) => hm(time.hour, time.minute);

  String timeOfDay(TimeOfDay time) => hm(time.hour, time.minute);
}

class HudaFormat {
  HudaFormat({
    required this.l10n,
    required this.locale,
    required this.digitSystem,
    required bool use24Hour,
  }) : clock = HudaClock(l10n, use24Hour: use24Hour, digits: digitSystem);

  factory HudaFormat.of(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    return HudaFormat(
      l10n: l10n,
      locale: locale.toLanguageTag(),
      digitSystem: DigitSystem.of(context),
      use24Hour: HudaNumeralsScope.use24HourOf(context),
    );
  }

  factory HudaFormat.fromSettings(
    AppLocalizations l10n,
    CacheHelper cache, {
    bool? device24Hour,
  }) {
    final numerals = HudaNumerals.fromStorage(
      cache.getDataString(key: HudaNumerals.storageKey),
      legacyWidget: cache.getDataString(key: HudaNumerals.legacyWidgetKey),
    );
    final timeFormat = HudaTimeFormat.fromStorage(
      cache.getDataString(key: HudaTimeFormat.storageKey),
      legacyWidget: cache.getDataString(key: HudaTimeFormat.legacyWidgetKey),
    );
    final language = l10n.localeName.split(RegExp('[_-]')).first;
    return HudaFormat(
      l10n: l10n,
      locale: l10n.localeName,
      digitSystem: numerals.resolve(language),
      use24Hour: timeFormat.use24Hour(
        device:
            device24Hour ?? PlatformDispatcher.instance.alwaysUse24HourFormat,
      ),
    );
  }

  final AppLocalizations l10n;
  final String locale;
  final DigitSystem digitSystem;
  final HudaClock clock;

  bool get use24Hour => clock.use24Hour;

  late final bool _marksNumbers =
      (digitSystem == DigitSystem.arabicIndic ||
          digitSystem == DigitSystem.urdu) &&
      !const {
        'ar',
        'ur',
        'fa',
        'he',
      }.contains(locale.split(RegExp('[_-]')).first);

  static final _arabicScriptNumber = RegExp(
    '[\u0660-\u0669\u06F0-\u06F9]+(?:[:.,\u066B\u066C/][\u0660-\u0669\u06F0-\u06F9]+)*',
  );

  String _mark(String text) => _marksNumbers
      ? text.replaceAllMapped(
          _arabicScriptNumber,
          (m) => m.end < text.length && text[m.end] == '\u200E'
              ? m[0]!
              : '${m[0]}\u200E',
        )
      : text;

  String time(DateTime time) => _mark(clock.time(time));

  String timeOfDay(TimeOfDay time) => _mark(clock.timeOfDay(time));

  String hm(int hour, int minute) => _mark(clock.hm(hour, minute));

  String number(int value) => _mark(digitSystem.number(value));

  String digits(String text) => _mark(digitSystem.digits(text));

  String localize(String text) => _mark(digitSystem.localize(text));

  String grouped(num value, {int decimals = 0}) {
    final format = intl.NumberFormat.decimalPattern(locale)
      ..minimumFractionDigits = decimals
      ..maximumFractionDigits = decimals;
    return localize(format.format(value));
  }

  String decimal(num value, {int maxDecimals = 2}) => localize(
    intl.NumberFormat('0.${'#' * maxDecimals}', locale).format(value),
  );

  String fixed(num value, int decimals) =>
      digits(value.toStringAsFixed(decimals));

  String percent(double fraction, {int decimals = 0}) {
    final format = decimals == 0
        ? intl.NumberFormat.percentPattern(locale)
        : intl.NumberFormat.decimalPercentPattern(
            locale: locale,
            decimalDigits: decimals,
          );
    return localize(format.format(fraction));
  }

  String twoDigits(int value) => digits(value.toString().padLeft(2, '0'));

  String date(DateTime date, String skeleton) =>
      localize(intl.DateFormat(skeleton, locale).format(date));

  String gregorianDate(DateTime d) => date(d, 'yMMMMd');

  String weekday(DateTime d) => date(d, 'EEEE');

  String weekdayShort(DateTime d) => date(d, 'E');

  String dayMonthShort(DateTime d) => date(d, 'MMMd');

  TextStyle style(TextStyle base) => digitSystem.style(base);

  String get separator => digitSystem.separator;
}

extension HudaFormatContext on BuildContext {
  HudaFormat get hudaFormat => HudaFormat.of(this);
}
