import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/hijri_calendar_service.dart';
import 'package:huda/core/services/native_miqaat_look.dart';
import 'package:huda/core/services/prayer_widget_style.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda_notifications/huda_notifications.dart';

/// How the Adhan alarm screen looks and speaks ("Lantern light", owner's
/// pick 2026-12-11): always night, from the chosen palette's Lantern tokens,
/// with Huda's Numerals, Time format, day-period words and dated text.
///
/// Android keeps it in device-protected storage (`AdhanAlarmLook.kt`), so
/// the screen has it before the first unlock; until Huda sends one, the
/// screen uses the default palette and its own words.
abstract final class NativeAlarmLook {
  static const version = 1;

  /// The night field and the lantern's light, from the dark Lantern tokens.
  /// Pure black drops the field to black and keeps the light.
  static Map<String, String> colors(
    AppColorTheme palette, {
    HudaDetails? details,
    required bool pureBlack,
  }) {
    final t = WidgetLanternTokens.of(palette, Brightness.dark, details);
    Color mix(Color a, Color b, double amount) => Color.lerp(a, b, amount)!;
    const black = Color(0xFF000000);
    final glow = mix(t.gilt, t.lit, 0.25);
    final hex = WidgetLanternTokens.hex;
    return {
      'top': hex(pureBlack ? black : mix(t.chrome, black, 0.55)),
      'mid': hex(pureBlack ? black : mix(t.chrome, black, 0.35)),
      'bottom': hex(
        pureBlack ? mix(t.chrome, black, 0.7) : mix(t.chromeEnd, black, 0.45),
      ),
      'glow': hex(glow),
      'glowHi': hex(mix(glow, t.onChrome, 0.35)),
      'lit': hex(t.lit),
      'litEnd': hex(mix(t.lit, t.chromeEnd, 0.5)),
      'ink': hex(t.onChrome),
      'gilt': hex(t.gilt),
    };
  }

  /// Everything the screen shows, in [l10n]'s language. `days` carries the
  /// weekday, date and Hijri date (with the user's adjustment) from yesterday
  /// for [PrayerWidgetText.dayCount] days, as the prayer widget does.
  static Map<String, Object?> payload({
    required AppColorTheme palette,
    HudaDetails? details,
    required bool pureBlack,
    required AppLocalizations l10n,
    required HudaFormat format,
    required DateTime today,
    HijriDate Function(DateTime date)? toHijri,
  }) {
    final language = l10n.localeName.split(RegExp('[_-]')).first;
    final days = <String, Map<String, String>>{};
    PrayerWidgetText.days(l10n, format, today, toHijri: toHijri).forEach((
      date,
      words,
    ) {
      days[date] = {
        for (final key in const ['weekday', 'date', 'hijri'])
          if (words[key] != null) key: words[key]!,
      };
    });
    return {
      'version': version,
      'language': language,
      'digits': format.digitSystem.name,
      'use24h': format.use24Hour,
      'colors': colors(palette, details: details, pureBlack: pureBlack),
      'notice': WidgetLanternTokens.notices(palette),
      'strings': {
        'fajr': l10n.fajr,
        'dhuhr': l10n.dhuhr,
        'asr': l10n.asr,
        'maghrib': l10n.maghrib,
        'isha': l10n.isha,
        'jumuah': l10n.jumuah,
        'am': l10n.timeAm,
        'pm': l10n.timePm,
        'timeWithPeriod': l10n.timeWithPeriod('{time}', '{period}'),
        'huda': l10n.huda,
        'callFajrMeaning': l10n.adhanAlarmCallFajrMeaning,
        'callMeaning': l10n.adhanAlarmCallMeaning,
        'line': l10n.macPrayerMenuLineAdhan,
        'source': l10n.macPrayerMenuSourceAdhan,
        'recordingMissing': l10n.adhanAlarmRecordingMissing,
        'timeLeft': l10n.adhanAlarmTimeLeft('{time}'),
      },
      'days': days,
    };
  }

  /// The payload from the saved settings: palette, Pure black, language,
  /// Numerals, Time format and Hijri adjustment.
  static Map<String, Object?> fromSettings(CacheHelper cache, {DateTime? now}) {
    final stored =
        cache.getDataString(key: 'app_locale') ??
        cache.getDataString(key: 'locale') ??
        'en';
    final language = stored.split(RegExp('[_-]')).first;
    final l10n = lookupAppLocalizations(
      Locale(
        AppLocalizations.supportedLocales.any(
              (locale) => locale.languageCode == language,
            )
            ? language
            : 'en',
      ),
    );
    HijriDate Function(DateTime)? toHijri;
    if (getIt.isRegistered<HijriCalendarService>()) {
      toHijri = getIt<HijriCalendarService>().toHijri;
    }
    return payload(
      palette: AppColors.fromStorage(cache.getDataString(key: 'color_theme')),
      details: HudaDetails.fromStorage(
        cache.getDataString(key: HudaDetails.storageKey),
      ),
      pureBlack: cache.getData(key: 'pure_black') == true,
      l10n: l10n,
      format: HudaFormat.fromSettings(l10n, cache),
      today: now ?? DateTime.now(),
      toHijri: toHijri,
    );
  }

  static String? _lastSent;

  /// Sends the look to the Android alarm screen when it changed. Never
  /// throws: the alarm keeps its last look (or the default) if this fails.
  static Future<void> publish({PrayerHostApi? api, CacheHelper? cache}) async {
    // The Miqaat lock screen (Android) and shield (iOS) follow the same settings.
    await NativeMiqaatLook.publish(cache: cache);
    if (!PlatformUtils.isAndroid) return;
    try {
      final json = jsonEncode(fromSettings(cache ?? getIt<CacheHelper>()));
      if (json != _lastSent) {
        await (api ?? PrayerHostApi()).setAlarmLook(json);
        _lastSent = json;
      }
    } catch (error) {
      debugPrint('Could not update the alarm screen: $error');
    }
  }
}
