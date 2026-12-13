import 'package:flutter/widgets.dart';
import 'package:huda/core/theme/huda_time_format.dart';

/// The app-wide Numerals setting (Settings › Appearance). It replaced the
/// widget-only `prayerWidgetNumerals`, which still carries the native
/// widgets' and companions' value (see [legacyWidgetValue]).
enum HudaNumerals {
  automatic,
  western,
  arabicIndic,
  urdu,
  bengali;

  static const storageKey = 'app_numerals';

  /// The old widget key, still read by the native widgets and companions.
  static const legacyWidgetKey = 'prayerWidgetNumerals';

  static HudaNumerals fromStorage(String? raw, {String? legacyWidget}) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    // Nothing in the app ever set the widget value to anything but its
    // default, so only an explicit 'arabic' carries over.
    return legacyWidget == 'arabic'
        ? HudaNumerals.arabicIndic
        : HudaNumerals.automatic;
  }

  /// What the native widgets/companions understand (auto, latin, arabic).
  /// They can't draw Urdu or Bengali digits yet; those read as Western there.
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

/// The digits actually drawn, after [HudaNumerals.automatic] is resolved.
enum DigitSystem {
  western,
  arabicIndic,
  urdu,
  bengali;

  /// The digits for this context: the Numerals setting from
  /// [HudaNumeralsScope], resolved against the app language.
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

  /// ASCII digits to this system; everything else passes through.
  String digits(String ascii) {
    if (this == DigitSystem.western) return ascii;
    final zero = _zero;
    return String.fromCharCodes(
      ascii.codeUnits.map((u) => u >= 0x30 && u <= 0x39 ? zero + u - 0x30 : u),
    );
  }

  String number(int value) => digits('$value');

  /// Any digits (Western, Arabic-Indic, Urdu/Persian, Bengali) to this
  /// system. For text that another formatter (intl) already localized.
  String localize(String text) => digits(toAscii(text));

  /// Arabic-Indic, Urdu/Persian and Bengali digits to ASCII.
  static String toAscii(String text) => String.fromCharCodes(
    text.codeUnits.map((u) {
      if (u >= 0x660 && u <= 0x669) return u - 0x660 + 0x30;
      if (u >= 0x6F0 && u <= 0x6F9) return u - 0x6F0 + 0x30;
      if (u >= 0x9E6 && u <= 0x9EF) return u - 0x9E6 + 0x30;
      return u;
    }),
  );

  /// Urdu digits share code points with Persian; only an Urdu locale makes
  /// Amiri's `locl` draw the Urdu 4, 6 and 7.
  Locale? get shapingLocale =>
      this == DigitSystem.urdu ? const Locale('ur') : null;

  /// Amiri has no Bengali digits: the bundled digits-only subset covers
  /// them (fixed-width, the same on every platform).
  List<String> get fontFallback =>
      this == DigitSystem.bengali ? const ['HudaBengaliDigits'] : const [];

  /// Applies [shapingLocale] and [fontFallback] to a style.
  TextStyle style(TextStyle base) => base.copyWith(
    locale: shapingLocale ?? base.locale,
    fontFamilyFallback: [...fontFallback, ...?base.fontFamilyFallback],
  );

  /// Separator between a number and neighbouring text: in Amiri a middle dot
  /// beside Arabic-script digits reads as the digit zero (٠).
  String get separator => switch (this) {
    DigitSystem.arabicIndic || DigitSystem.urdu => '، ',
    _ => ' · ',
  };
}

/// Hands the Numerals and Time format settings down the tree (set once in
/// the app builder).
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

  /// [timeFormat] resolved against the device. The app builder sets it,
  /// since it also overrides `MediaQuery.alwaysUse24HourFormat` below.
  final bool? use24HourClock;

  static HudaNumeralsScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HudaNumeralsScope>();

  static HudaNumerals? maybeOf(BuildContext context) => _of(context)?.numerals;

  /// Whether this context shows 24-hour times.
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
