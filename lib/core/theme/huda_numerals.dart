import 'package:flutter/widgets.dart';
import 'package:huda/core/theme/huda_time_format.dart';

enum HudaNumerals {
  automatic,
  western,
  arabicIndic,
  urdu,
  bengali;

  static const storageKey = 'app_numerals';

  static const legacyWidgetKey = 'prayerWidgetNumerals';

  static HudaNumerals fromStorage(String? raw, {String? legacyWidget}) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return legacyWidget == 'arabic'
        ? HudaNumerals.arabicIndic
        : HudaNumerals.automatic;
  }

  String get legacyWidgetValue => switch (this) {
    HudaNumerals.automatic => 'auto',
    HudaNumerals.arabicIndic => 'arabic',
    HudaNumerals.western ||
    HudaNumerals.urdu ||
    HudaNumerals.bengali => 'latin',
  };

  DigitSystem resolve(String languageCode) => switch (this) {
    HudaNumerals.western => DigitSystem.western,
    HudaNumerals.arabicIndic => DigitSystem.arabicIndic,
    HudaNumerals.urdu => DigitSystem.urdu,
    HudaNumerals.bengali => DigitSystem.bengali,
    HudaNumerals.automatic => switch (languageCode) {
      'ar' => DigitSystem.arabicIndic,
      'ur' => DigitSystem.urdu,
      'bn' => DigitSystem.bengali,
      _ => DigitSystem.western,
    },
  };
}

enum DigitSystem {
  western,
  arabicIndic,
  urdu,
  bengali;

  static DigitSystem of(BuildContext context) {
    final setting =
        HudaNumeralsScope.maybeOf(context) ?? HudaNumerals.automatic;
    final language = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    return setting.resolve(language);
  }

  int get _zero => switch (this) {
    DigitSystem.western => 0x30,
    DigitSystem.arabicIndic => 0x660,
    DigitSystem.urdu => 0x6F0,
    DigitSystem.bengali => 0x9E6,
  };

  String digits(String ascii) {
    if (this == DigitSystem.western) return ascii;
    final zero = _zero;
    return String.fromCharCodes(
      ascii.codeUnits.map((u) => u >= 0x30 && u <= 0x39 ? zero + u - 0x30 : u),
    );
  }

  String number(int value) => digits('$value');

  String localize(String text) => digits(toAscii(text));

  static String toAscii(String text) => String.fromCharCodes(
    text.codeUnits.map((u) {
      if (u >= 0x660 && u <= 0x669) return u - 0x660 + 0x30;
      if (u >= 0x6F0 && u <= 0x6F9) return u - 0x6F0 + 0x30;
      if (u >= 0x9E6 && u <= 0x9EF) return u - 0x9E6 + 0x30;
      return u;
    }),
  );

  Locale? get shapingLocale =>
      this == DigitSystem.urdu ? const Locale('ur') : null;

  List<String> get fontFallback =>
      this == DigitSystem.bengali ? const ['HudaBengaliDigits'] : const [];

  TextStyle style(TextStyle base) => base.copyWith(
    locale: shapingLocale ?? base.locale,
    fontFamilyFallback: [...fontFallback, ...?base.fontFamilyFallback],
  );

  String get separator => switch (this) {
    DigitSystem.arabicIndic || DigitSystem.urdu => '، ',
    _ => ' · ',
  };
}

class HudaNumeralsScope extends InheritedWidget {
  const HudaNumeralsScope({
    super.key,
    required this.numerals,
    this.timeFormat = HudaTimeFormat.automatic,
    this.use24HourClock,
    required super.child,
  });

  final HudaNumerals numerals;

  final HudaTimeFormat timeFormat;

  final bool? use24HourClock;

  static HudaNumeralsScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HudaNumeralsScope>();

  static HudaNumerals? maybeOf(BuildContext context) => _of(context)?.numerals;

  static bool use24HourOf(BuildContext context) {
    final scope = _of(context);
    final device = MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false;
    if (scope == null) return device;
    return scope.use24HourClock ?? scope.timeFormat.use24Hour(device: device);
  }

  @override
  bool updateShouldNotify(HudaNumeralsScope oldWidget) =>
      oldWidget.numerals != numerals ||
      oldWidget.timeFormat != timeFormat ||
      oldWidget.use24HourClock != use24HourClock;
}
