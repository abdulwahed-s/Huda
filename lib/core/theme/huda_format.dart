import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_time_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:intl/intl.dart' as intl;

/// A clock time as Huda shows it: the Time format setting, the Numerals
/// setting and Huda's own day-period words (`timeAm` / `timePm`), never the
/// English AM/PM that Material and CLDR fall back to for many languages.
class HudaClock {
  HudaClock(this.l10n, {required this.use24Hour, required this.digits});

  final AppLocalizations l10n;
  final bool use24Hour;
  final DigitSystem digits;

  /// The bare clock without a day period: `17:05` or `5:05`.
  String clock(int hour, int minute) {
    final mm = minute.toString().padLeft(2, '0');
    if (use24Hour) {
      return digits.digits('${hour.toString().padLeft(2, '0')}:$mm');
    }
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return digits.digits('$h:$mm');
  }

  /// The day period for [hour], or null on the 24-hour clock.
  String? period(int hour) =>
      use24Hour ? null : (hour < 12 ? l10n.timeAm : l10n.timePm);

  /// Whether this language writes the period before the clock (Turkish).
  bool get periodFirst =>
      l10n.timeWithPeriod('\u0001', '\u0002').indexOf('\u0002') <
      l10n.timeWithPeriod('\u0001', '\u0002').indexOf('\u0001');

  /// `17:05`, `5:05 PM`, `٥:٠٥ م`, `ÖS 5:05`.
  String hm(int hour, int minute) {
    final text = clock(hour, minute);
    final p = period(hour);
    return p == null ? text : l10n.timeWithPeriod(text, p);
  }

  String time(DateTime time) => hm(time.hour, time.minute);

  String timeOfDay(TimeOfDay time) => hm(time.hour, time.minute);
}

/// The one formatting entry point for user-visible numbers, times and dates.
/// Reach it with `context.hudaFormat`, or [HudaFormat.fromSettings] where
/// there is no widget context (notifications, companion payloads).
///
/// Not for machine text: URLs, versions, file names, codes, exported files
/// and logs keep their fixed formats.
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

  /// The saved Numerals and Time format settings, for code without a
  /// widget context. Automatic time follows the device.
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

  /// Arabic-script digits in a left-to-right language (English with Arabic
  /// numerals): bidi treats them as right-to-left numbers, so two numbers
  /// with only punctuation between them swap places ("December ١١, ٢٠٢٦"
  /// reads "٢٠٢٦ ,١١"). A left-to-right mark after each number keeps the
  /// order. Right-to-left languages and other digits need nothing.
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
          // Already marked (formatted twice): leave it.
          (m) => m.end < text.length && text[m.end] == '\u200E'
              ? m[0]!
              : '${m[0]}\u200E',
        )
      : text;

  // Times ------------------------------------------------------------------

  String time(DateTime time) => _mark(clock.time(time));

  String timeOfDay(TimeOfDay time) => _mark(clock.timeOfDay(time));

  String hm(int hour, int minute) => _mark(clock.hm(hour, minute));

  // Numbers ----------------------------------------------------------------

  /// An integer without grouping: `2026`, `٢٦`.
  String number(int value) => _mark(digitSystem.number(value));

  /// ASCII digits in [text] to the chosen digits; the rest passes through.
  String digits(String text) => _mark(digitSystem.digits(text));

  /// Any digits in [text] (Western or local) to the chosen digits.
  String localize(String text) => _mark(digitSystem.localize(text));

  /// A number with the language's grouping and decimal marks: `12,345.5`.
  String grouped(num value, {int decimals = 0}) {
    final format = intl.NumberFormat.decimalPattern(locale)
      ..minimumFractionDigits = decimals
      ..maximumFractionDigits = decimals;
    return localize(format.format(value));
  }

  /// Up to [maxDecimals] decimals, trailing zeros dropped: `1.25`, `2`.
  String decimal(num value, {int maxDecimals = 2}) => localize(
    intl.NumberFormat('0.${'#' * maxDecimals}', locale).format(value),
  );

  /// A fixed number of decimals without grouping: `3.50`.
  String fixed(num value, int decimals) =>
      digits(value.toStringAsFixed(decimals));

  /// A percentage of [fraction] (0–1): `42%`, `12.5%` / `٪٤٢`.
  String percent(double fraction, {int decimals = 0}) {
    final format = decimals == 0
        ? intl.NumberFormat.percentPattern(locale)
        : intl.NumberFormat.decimalPercentPattern(
            locale: locale,
            decimalDigits: decimals,
          );
    return localize(format.format(fraction));
  }

  /// Two-digit, zero-padded: `05`.
  String twoDigits(int value) => digits(value.toString().padLeft(2, '0'));

  // Dates ------------------------------------------------------------------

  /// A Gregorian date in an intl skeleton or pattern (`yMMMMd`, `EEEE`,
  /// `MMMd`, `d MMM`), in the app language with the chosen digits.
  String date(DateTime date, String skeleton) =>
      localize(intl.DateFormat(skeleton, locale).format(date));

  String gregorianDate(DateTime d) => date(d, 'yMMMMd');

  String weekday(DateTime d) => date(d, 'EEEE');

  String weekdayShort(DateTime d) => date(d, 'E');

  String dayMonthShort(DateTime d) => date(d, 'MMMd');

  // Text -------------------------------------------------------------------

  /// Urdu shaping and the Bengali digits font for text with converted digits.
  TextStyle style(TextStyle base) => digitSystem.style(base);

  /// Separator between a number and neighbouring text.
  String get separator => digitSystem.separator;
}

extension HudaFormatContext on BuildContext {
  /// The app's formatter: Numerals, Time format and the app language.
  HudaFormat get hudaFormat => HudaFormat.of(this);
}
