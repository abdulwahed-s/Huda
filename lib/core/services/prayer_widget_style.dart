import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';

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

  final Color plate;
  final Color plateEnd;
  final Color plateTop;
  final Color plateBottom;
  final Color lantern;
  final Color roseLight;
  final Color vignette;
  final Color rim;

  final Color ink;
  final Color body;
  final Color muted;
  final Color faint;

  final Color accent;

  final Color gilt;

  final Color glow;
  final Color glowHi;

  final Color petalIn;
  final Color petalOut;

  final Color leaf;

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

abstract final class PrayerWidgetText {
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

  static Map<String, String> strings(AppLocalizations l10n) => {
    'fajr': l10n.fajr,
    'sunrise': l10n.prayerSunriseLabel,
    'dhuhr': l10n.dhuhr,
    'asr': l10n.asr,
    'maghrib': l10n.maghrib,
    'isha': l10n.isha,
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

abstract final class PrayerGarland {
  static const rosesSmall = 18;
  static const rosesLarge = 28;
  static const rosesTiny = 12;

  static const bigRose = 0.11;
  static const smallRose = 0.075;
  static const headRose = 0.16;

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

  static ({double offset, double rx, double ry}) petals(
    double r,
    double bloom,
  ) => (
    offset: r * (0.26 + 0.28 * bloom),
    rx: r * (0.28 + 0.20 * bloom),
    ry: r * (0.20 + 0.15 * bloom),
  );

  static double angle(double fraction, {required bool rtl}) =>
      (-90 + (rtl ? -1 : 1) * fraction * 360) * math.pi / 180;
}
