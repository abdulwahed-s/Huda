import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/native_alarm_look.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';

/// How the Miqaat lock screen over a limited app looks and speaks ("Light
/// behind the door", owner's pick 2026-12-11): always night, the carved
/// door in the palette's gilt and wood, in the app's language, Numerals,
/// Time format and day-period words. Android keeps it with the lock's
/// settings (`MiqaatLockLook.kt`), iOS in the app group for the Screen Time
/// shield (`MiqaatShieldText.swift`); before Huda sends one, they use the
/// default palette and the phone's language.
abstract final class NativeMiqaatLook {
  static const version = 1;

  static Map<String, Object?> payload({
    required AppColorTheme palette,
    HudaDetails? details,
    required bool pureBlack,
    required AppLocalizations l10n,
    required HudaFormat format,
  }) {
    final dark = WidgetLanternTokens.of(palette, Brightness.dark, details);
    final light = WidgetLanternTokens.of(palette, Brightness.light, details);
    return {
      'version': version,
      'language': l10n.localeName.split(RegExp('[_-]')).first,
      'digits': format.digitSystem.name,
      'use24h': format.use24Hour,
      'colors': {
        ...NativeAlarmLook.colors(
          palette,
          details: details,
          pureBlack: pureBlack,
        ),
        // The door's leaves: the deep palette tone, a little darker.
        'wood': WidgetLanternTokens.hex(
          Color.lerp(dark.chrome, const Color(0xFF000000), 0.2)!,
        ),
      },
      // Android's countdown, video and Quran player notifications.
      'notice': WidgetLanternTokens.notices(palette),
      // The video's Live Activity on iOS: always on the night chrome.
      'night': {
        'chrome': WidgetLanternTokens.hex(dark.chrome),
        'chromeEnd': WidgetLanternTokens.hex(dark.chromeEnd),
        'gilt': WidgetLanternTokens.hex(dark.gilt),
      },
      // The iOS Screen Time shield follows the phone's light or dark look.
      'shield': {'dark': _shield(dark, true), 'light': _shield(light, false)},
      'strings': {
        'am': l10n.timeAm,
        'pm': l10n.timePm,
        'timeWithPeriod': l10n.timeWithPeriod('{time}', '{period}'),
        'until': l10n.miqaatOverlayUntil('{time}'),
        'resting': l10n.miqaatOverlayResting('{app}'),
        'progress': l10n.miqaatOverlayProgress('{done}', '{goal}', '{left}'),
        'windowEnds': l10n.miqaatOverlayWindowEnds('{time}'),
        'open': l10n.windowsPrayerOpenHuda,
        'home': l10n.miqaatOverlayHome,
        'shieldTitle': l10n.miqaatLock,
        'shieldSubtitle': l10n.miqaatShieldSubtitle(
          '{done}',
          '{goal}',
          '{time}',
        ),
        'shieldSubtitleNoEnd': l10n.miqaatShieldSubtitleNoEnd(
          '{done}',
          '{goal}',
        ),
        'shieldDone': l10n.miqaatShieldDone,
        'close': l10n.close,
      },
    };
  }

  static Map<String, String> _shield(WidgetLanternTokens t, bool dark) {
    const black = Color(0xFF000000);
    final ink = dark ? t.onChrome : t.onSurface;
    String hex(Color color) => WidgetLanternTokens.hex(color);
    return {
      'background': hex(
        dark
            ? Color.lerp(t.chrome, black, 0.35)!
            : Color.lerp(t.surface, t.chrome, 0.06)!,
      ),
      'ink': hex(ink),
      'sub': hex(ink.withValues(alpha: dark ? 0.72 : 0.66)),
      'button': hex(dark ? t.lit : t.chrome),
      'buttonInk': hex(t.onChrome),
      'gilt': hex(dark ? t.gilt : t.ornament),
      'wood': hex(
        dark
            ? Color.lerp(t.chrome, black, 0.2)!
            : Color.lerp(t.surface, t.chrome, 0.1)!,
      ),
      'glow': hex(dark ? Color.lerp(t.gilt, t.lit, 0.25)! : t.ornament),
    };
  }

  static Map<String, Object?> fromSettings(CacheHelper cache) {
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
    return payload(
      palette: AppColors.fromStorage(cache.getDataString(key: 'color_theme')),
      details: HudaDetails.fromStorage(
        cache.getDataString(key: HudaDetails.storageKey),
      ),
      pureBlack: cache.getData(key: 'pure_black') == true,
      l10n: l10n,
      format: HudaFormat.fromSettings(l10n, cache),
    );
  }

  static const _channel = MethodChannel('com.aw.huda/miqaat_lock');
  static String? _lastSent;

  /// Sends the look to the Android lock screen or the iOS shield when it
  /// changed. Never throws.
  static Future<void> publish({CacheHelper? cache}) async {
    if (!PlatformUtils.isAndroid && !PlatformUtils.isIOS) return;
    try {
      final json = jsonEncode(fromSettings(cache ?? getIt<CacheHelper>()));
      if (json == _lastSent) return;
      await _channel.invokeMethod('updateLook', {'json': json});
      _lastSent = json;
    } catch (error) {
      debugPrint('Could not update the Miqaat lock screen: $error');
    }
  }
}
