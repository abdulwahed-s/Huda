import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';

/// The prayer widget's design, "the garland" (owner pick, 2026-12-10): a
/// wreath of soft roses and leaves around the countdown that opens from buds
/// into bloom as the prayer comes nearer; "The day" threads the five prayers
/// on a vine, a rose at each.
///
/// Colours are derived here from the app's Lantern tokens and sent to the
/// native widgets inside the payload's `appearance.colors` (see
/// [PrayerWidgetColors.payload]). The Swift and Kotlin widgets and the
/// Settings preview draw the same geometry ([PrayerGarland]), so keep the
/// three in step.
@immutable
class PrayerWidgetColors {
  const PrayerWidgetColors({
    required this.plate,
    required this.plateEnd,
    required this.plateTop,
    required this.plateBottom,
    required this.lantern,
    required this.roseLight,
    required this.vignette,
    required this.rim,
    required this.ink,
    required this.body,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.gilt,
    required this.glow,
    required this.glowHi,
    required this.petalIn,
    required this.petalOut,
    required this.leaf,
  });

  /// The plate's base tones, and its hairline [rim]. The painted plate
  /// (owner pick "A + B", 2026-12-10) is [PrayerPlate]: a deeper fall from
  /// [plateTop] through [plate] to [plateBottom], a [lantern] light from
  /// above, the next prayer's rose throwing [roseLight] across it, and a
  /// faint [vignette] at the edges. [plateEnd] is the plain colour used
  /// where only one tone fits (Android's fallback layout).
  final Color plate;
  final Color plateEnd;
  final Color plateTop;
  final Color plateBottom;
  final Color lantern;
  final Color roseLight;
  final Color vignette;
  final Color rim;

  /// The countdown and headline ink; [body] for the timetable rows.
  final Color ink;
  final Color body;
  final Color muted;
  final Color faint;

  /// The prayer's name and the marked row.
  final Color accent;

  /// The eyebrow date and the voice line.
  final Color gilt;

  /// The light: a soft pool in [glow], brightest at [glowHi].
  final Color glow;
  final Color glowHi;

  /// A rose's petals, from [petalIn] at the heart to [petalOut].
  final Color petalIn;
  final Color petalOut;

  /// Leaves, the vine and the wreath's hairline.
  final Color leaf;

  /// Dark: the palette's chrome deepened, lit by warm gilt. Light: the page
  /// tinted with the palette, the countdown in its deep ink.
  factory PrayerWidgetColors.of(
    AppColorTheme palette,
    Brightness brightness, [
    HudaDetails? details,
  ]) {
    final t = WidgetLanternTokens.of(palette, brightness, details);
    Color mix(Color a, Color b, double amount) => Color.lerp(a, b, amount)!;
    const black = Color(0xFF000000);
    if (brightness == Brightness.dark) {
      final glow = mix(t.gilt, t.lit, 0.25);
      final glowHi = mix(glow, t.onChrome, 0.35);
      return PrayerWidgetColors(
        plate: mix(t.chrome, black, 0.35),
        plateEnd: mix(t.chrome, black, 0.15),
        plateTop: mix(mix(t.chrome, black, 0.35), t.gilt, 0.12),
        plateBottom: mix(mix(t.chrome, black, 0.15), black, 0.28),
        lantern: glow.withValues(alpha: 0.16),
        roseLight: glow.withValues(alpha: 0.16),
        vignette: black.withValues(alpha: 0.26),
        rim: t.gilt.withValues(alpha: 0.22),
        ink: t.onChrome,
        body: t.onChrome,
        muted: t.onChrome.withValues(alpha: 0.66),
        faint: t.onChrome.withValues(alpha: 0.40),
        accent: t.gilt,
        gilt: t.gilt,
        glow: glow,
        glowHi: glowHi,
        petalIn: glowHi,
        petalOut: glow,
        leaf: mix(t.gilt, t.onChrome, 0.15),
      );
    }
    final glow = mix(t.gilt, t.surface, 0.2);
    return PrayerWidgetColors(
      plate: mix(t.surface, t.chrome, 0.06),
      plateEnd: mix(t.surface, t.chromeEnd, 0.14),
      plateTop: mix(
        mix(t.surface, t.chrome, 0.06),
        const Color(0xFFFFFFFF),
        0.45,
      ),
      plateBottom: mix(mix(t.surface, t.chromeEnd, 0.14), t.chrome, 0.10),
      lantern: glow.withValues(alpha: 0.22),
      roseLight: glow.withValues(alpha: 0.20),
      vignette: t.chrome.withValues(alpha: 0.09),
      rim: t.ornament.withValues(alpha: 0.18),
      ink: t.chrome,
      body: t.onSurface,
      muted: t.onSurfaceVariant.withValues(alpha: 0.9),
      faint: t.onSurfaceVariant.withValues(alpha: 0.5),
      accent: t.lit,
      gilt: t.ornament,
      glow: glow,
      glowHi: t.surface,
      petalIn: glow,
      petalOut: t.lit,
      leaf: t.ornament,
    );
  }

  Map<String, String> toJson() => {
    'plate': WidgetLanternTokens.hex(plate),
    'plateEnd': WidgetLanternTokens.hex(plateEnd),
    'plateTop': WidgetLanternTokens.hex(plateTop),
    'plateBottom': WidgetLanternTokens.hex(plateBottom),
    'lantern': WidgetLanternTokens.hex(lantern),
    'roseLight': WidgetLanternTokens.hex(roseLight),
    'vignette': WidgetLanternTokens.hex(vignette),
    'rim': WidgetLanternTokens.hex(rim),
    'ink': WidgetLanternTokens.hex(ink),
    'body': WidgetLanternTokens.hex(body),
    'muted': WidgetLanternTokens.hex(muted),
    'faint': WidgetLanternTokens.hex(faint),
    'accent': WidgetLanternTokens.hex(accent),
    'gilt': WidgetLanternTokens.hex(gilt),
    'glow': WidgetLanternTokens.hex(glow),
    'glowHi': WidgetLanternTokens.hex(glowHi),
    'petalIn': WidgetLanternTokens.hex(petalIn),
    'petalOut': WidgetLanternTokens.hex(petalOut),
    'leaf': WidgetLanternTokens.hex(leaf),
  };

  /// Both appearances, so the widget follows the system's light/dark switch
  /// without waiting for the app.
  static Map<String, Object?> payload(
    AppColorTheme palette, [
    HudaDetails? details,
  ]) => {
    'version': 1,
    'palette': palette.name,
    'light': PrayerWidgetColors.of(palette, Brightness.light, details).toJson(),
    'dark': PrayerWidgetColors.of(palette, Brightness.dark, details).toJson(),
  };
}

/// Everything the widget writes, in the widget's language, formatted the way
/// the app formats it (Numerals, Time format, Huda's own AM/PM words), so the
/// native widgets never fall back to the system's digits or day periods.
/// Sent inside the payload's `appearance.text`.
abstract final class PrayerWidgetText {
  /// How many days of dates (weekday, Gregorian, Hijri) are sent, from
  /// yesterday on: the widget's timeline looks a week ahead, and the app
  /// republishes whenever it opens.
  static const dayCount = 32;

  static Map<String, Object?> payload({
    required AppLocalizations l10n,
    required HudaFormat format,
    required DateTime today,
    HijriDate Function(DateTime date)? toHijri,
  }) {
    final language = l10n.localeName.split(RegExp('[_-]')).first;
    return {
      'version': 1,
      'language': language,
      'rtl': const {'ar', 'ur', 'fa', 'he'}.contains(language),
      'digits': format.digitSystem.name,
      'use24h': format.use24Hour,
      'strings': strings(l10n),
      'days': days(l10n, format, today, toHijri: toHijri),
    };
  }

  /// `{time}` and `{prayer}` stay as placeholders; the widget fills them in.
  static Map<String, String> strings(AppLocalizations l10n) => {
    'fajr': l10n.fajr,
    'sunrise': l10n.prayerSunriseLabel,
    'dhuhr': l10n.dhuhr,
    'asr': l10n.asr,
    'maghrib': l10n.maghrib,
    'isha': l10n.isha,
    // Friday's Dhuhr; the widget picks it by each entry's own date.
    'jumuah': l10n.jumuah,
    'am': l10n.timeAm,
    'pm': l10n.timePm,
    'timeWithPeriod': l10n.timeWithPeriod('{time}', '{period}'),
    'atTime': l10n.prayerWidgetAtTime('{time}'),
    'inTime': l10n.prayerWidgetInTime('{time}'),
    'prayerInTime': l10n.prayerWidgetPrayerInTime('{prayer}', '{time}'),
    'untilIqamah': l10n.prayerWidgetUntilIqamah,
    'iqamahInTime': l10n.prayerWidgetIqamahInTime('{time}'),
    'middleOfNight': l10n.prayerWidgetMiddleOfNight,
    'lastThird': l10n.prayerWidgetLastThird,
    'setTitle': l10n.prayerWidgetSetTitle,
    'setBody': l10n.prayerWidgetSetBody,
    'verify': l10n.prayerWidgetVerify,
    'verifyShort': l10n.prayerWidgetVerifyShort,
    'minuteUnit': l10n.macPrayerMenuMinuteShort,
    'hourUnit': l10n.macPrayerMenuHourShort,
    // One line from the Qur'an or an authentic hadith for each moment of the
    // day, always with its reference (the Mac companion's lines).
    'line.wudu': l10n.macPrayerMenuLineWudu,
    'source.wudu': l10n.macPrayerMenuSourceWudu,
    'line.adhan': l10n.macPrayerMenuLineAdhan,
    'source.adhan': l10n.macPrayerMenuSourceAdhan,
    'line.iqamah': l10n.macPrayerMenuLineIqamah,
    'source.iqamah': l10n.macPrayerMenuSourceIqamah,
    'line.fajrSunnah': l10n.macPrayerMenuLineFajrSunnah,
    'source.fajrSunnah': l10n.macPrayerMenuSourceFajrSunnah,
    'line.morning': l10n.macPrayerMenuLineMorning,
    'source.morning': l10n.macPrayerMenuSourceMorning,
    'line.duha': l10n.macPrayerMenuLineDuha,
    'source.duha': l10n.macPrayerMenuSourceDuha,
    'line.beforeDhuhr': l10n.macPrayerMenuLineBeforeDhuhr,
    'source.beforeDhuhr': l10n.macPrayerMenuSourceBeforeDhuhr,
    'line.middle': l10n.macPrayerMenuLineMiddle,
    'source.middle': l10n.macPrayerMenuSourceMiddle,
    'line.beforeAsr': l10n.macPrayerMenuLineBeforeAsr,
    'source.beforeAsr': l10n.macPrayerMenuSourceBeforeAsr,
    'line.evening': l10n.macPrayerMenuLineEvening,
    'source.evening': l10n.macPrayerMenuSourceEvening,
    'line.afterMaghrib': l10n.macPrayerMenuLineAfterMaghrib,
    'source.afterMaghrib': l10n.macPrayerMenuSourceAfterMaghrib,
    'line.witr': l10n.macPrayerMenuLineWitr,
    'source.witr': l10n.macPrayerMenuSourceWitr,
    'line.kursi': l10n.macPrayerMenuLineKursi,
    'source.kursi': l10n.macPrayerMenuSourceKursi,
    'line.lastThird': l10n.macPrayerMenuLineLastThird,
    'source.lastThird': l10n.macPrayerMenuSourceLastThird,
    'line.kahf': l10n.macPrayerMenuLineKahf,
    'source.kahf': l10n.macPrayerMenuSourceKahf,
    'line.salawat': l10n.macPrayerMenuLineSalawat,
    'source.salawat': l10n.macPrayerMenuSourceSalawat,
    'line.fridayHour': l10n.macPrayerMenuLineFridayHour,
    'source.fridayHour': l10n.macPrayerMenuSourceFridayHour,
  };

  /// `yyyy-MM-dd` (in the prayer location's calendar) to the day's words:
  /// weekday, short weekday, Gregorian date (long and short), the day
  /// number, and the Hijri date with the user's adjustment.
  static Map<String, Map<String, String>> days(
    AppLocalizations l10n,
    HudaFormat format,
    DateTime today, {
    HijriDate Function(DateTime date)? toHijri,
  }) {
    final months = [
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
    ];
    final hijriOf =
        toHijri ?? (date) => UmmAlQuraCalendar().toHijriDateTime(date).date;
    final out = <String, Map<String, String>>{};
    for (var offset = -1; offset < dayCount - 1; offset++) {
      final day = DateTime(today.year, today.month, today.day + offset, 12);
      final key =
          '${day.year}-${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}';
      final entry = <String, String>{'day': format.number(day.day)};
      try {
        entry['weekday'] = format.weekday(day);
        entry['weekdayShort'] = format.weekdayShort(day);
        entry['date'] = format.date(day, 'MMMMd');
        entry['dateShort'] = format.dayMonthShort(day);
      } catch (_) {
        // Date symbols not loaded for this language (tests, very early
        // start): the widget formats the date itself.
      }
      try {
        final hijri = hijriOf(day);
        final month = months[hijri.month - 1];
        entry['hijriShort'] = '${format.number(hijri.day)} $month';
        entry['hijri'] =
            '${format.number(hijri.day)} $month ${format.number(hijri.year)}';
      } catch (_) {}
      out[key] = entry;
    }
    return out;
  }
}

/// The plate (owner pick "A + B", 2026-12-10). The Swift
/// (`PrayerPlate` in `PrayerWidgetCelestialViews.swift`), Kotlin
/// (`PrayerGarlandDraw.plate`) and preview widgets paint the same four
/// layers over the whole widget:
/// 1. a 170° fall from [PrayerWidgetColors.plateTop] through `plate` (at
///    42 %) to `plateBottom`;
/// 2. the lantern: `lantern` light in an ellipse centred above the top edge
///    (50 %, −8 %), radii 90 % × 55 % of the widget, gone by 75 %;
/// 3. the rose light: `roseLight` round the next prayer's rose (the head of
///    the wreath, the next rose on the vine, or the lone rose with no
///    location), radius 1.05 × the longer side, its alpha raised by
///    0.13 × [near]; stops 1, 0.45 and 0 of that alpha at 0, 30 % and 70 %;
/// 4. the vignette: clear to 58 % of an ellipse centred at (50 %, 45 %),
///    radii 75 % × 80 %, `vignette` at its edge and beyond.
abstract final class PrayerPlate {
  static void paint(
    Canvas canvas,
    Size size,
    PrayerWidgetColors c, {
    Offset? light,
    double near = 0,
  }) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    // 170°, as CSS draws it: the line through the centre, long enough for
    // the corners.
    const dx = 0.17365, dy = 0.98481;
    final half = (w * dx + h * dy) / 2;
    final centre = Offset(w / 2, h / 2);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.linear(
          centre - Offset(dx * half, dy * half),
          centre + Offset(dx * half, dy * half),
          [c.plateTop, c.plate, c.plateBottom],
          [0, 0.42, 1],
        ),
    );
    _ellipse(
      canvas,
      rect,
      Offset(w * 0.5, -h * 0.08),
      w * 0.9,
      h * 0.55,
      [c.lantern, c.lantern.withValues(alpha: 0)],
      [0, 0.75],
    );
    if (c.roseLight.a > 0) {
      final a = (c.roseLight.a + 0.13 * near).clamp(0.0, 1.0);
      final r = math.max(w, h) * 1.05;
      _ellipse(
        canvas,
        rect,
        light ?? Offset(w * 0.2, 0),
        r,
        r,
        [
          c.roseLight.withValues(alpha: a),
          c.roseLight.withValues(alpha: a * 0.45),
          c.roseLight.withValues(alpha: 0),
        ],
        [0, 0.3, 0.7],
      );
    }
    _ellipse(
      canvas,
      rect,
      Offset(w * 0.5, h * 0.45),
      w * 0.75,
      h * 0.8,
      [c.vignette.withValues(alpha: 0), c.vignette],
      [0.58, 1],
    );
  }

  /// A radial gradient stretched to an ellipse of radii [rx] × [ry], filling
  /// [rect].
  static void _ellipse(
    Canvas canvas,
    Rect rect,
    Offset centre,
    double rx,
    double ry,
    List<Color> colors,
    List<double> stops,
  ) {
    if (rx <= 0 || ry <= 0) return;
    final squash = ry / rx;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(1, squash)
      ..drawRect(
        Rect.fromLTRB(
          rect.left - centre.dx,
          (rect.top - centre.dy) / squash,
          rect.right - centre.dx,
          (rect.bottom - centre.dy) / squash,
        ),
        Paint()..shader = Gradient.radial(Offset.zero, rx, colors, stops),
      )
      ..restore();
  }
}

/// The garland's geometry, shared (as numbers) with the Swift and Kotlin
/// widgets: `PrayerGarland` in `PrayerWidgetCelestialViews.swift` and
/// `PrayerGarlandRenderer.kt`.
abstract final class PrayerGarland {
  /// The wreath's roses at each size (small/medium, large, Android 1×1 and
  /// the 4×1 strip). Big and small roses alternate.
  static const rosesSmall = 18;
  static const rosesLarge = 28;
  static const rosesTiny = 12;

  /// Rose radius as a share of the wreath's radius: big, small, and the
  /// newest open rose at the head.
  static const bigRose = 0.11;
  static const smallRose = 0.075;
  static const headRose = 0.16;

  /// How far the wait has come, 0 to 1: from the last prayer (or the adhan,
  /// during the iqamah window) to the coming one.
  static double progress({
    required DateTime now,
    required DateTime start,
    required DateTime end,
  }) {
    final span = end.difference(start).inSeconds;
    if (span <= 0) return 1;
    final done = now.difference(start).inSeconds / span;
    return done.clamp(0.0, 1.0);
  }

  /// A rose's petals: offset from the heart and their two radii, for a rose
  /// of radius [r] opened by [bloom] (0 a bud, 1 open).
  static ({double offset, double rx, double ry}) petals(
    double r,
    double bloom,
  ) => (
    offset: r * (0.26 + 0.28 * bloom),
    rx: r * (0.28 + 0.20 * bloom),
    ry: r * (0.20 + 0.15 * bloom),
  );

  /// The angle (radians, 0 = 3 o'clock, clockwise) of [fraction] around the
  /// wreath, starting at the top and running clockwise, or anticlockwise in
  /// a right-to-left language.
  static double angle(double fraction, {required bool rtl}) =>
      (-90 + (rtl ? -1 : 1) * fraction * 360) * math.pi / 180;
}
