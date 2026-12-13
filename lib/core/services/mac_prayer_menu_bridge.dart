import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_engraving.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/services/active_downloads.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:just_audio/just_audio.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/core/services/desktop_prayer_settings_navigation.dart';

enum MacPrayerMenuStyle {
  iconOnly,
  iconNameCountdown,
  iconNameClock;

  static MacPrayerMenuStyle fromStorage(String? value) {
    return switch (value) {
      'iconOnly' => iconOnly,
      'iconNameClock' || 'nextPrayerClock' => iconNameClock,
      _ => iconNameCountdown,
    };
  }
}

class MacPrayerMenuPreferences {
  const MacPrayerMenuPreferences({
    this.enabled = true,
    this.style = MacPrayerMenuStyle.iconNameCountdown,
    this.confirmQuit = true,
  });

  final bool enabled;
  final MacPrayerMenuStyle style;

  /// Ask before quitting, naming what would stop. Turned off here or by the
  /// dialog's "Don't ask again".
  final bool confirmQuit;

  MacPrayerMenuPreferences copyWith({
    bool? enabled,
    MacPrayerMenuStyle? style,
    bool? confirmQuit,
  }) => MacPrayerMenuPreferences(
    enabled: enabled ?? this.enabled,
    style: style ?? this.style,
    confirmQuit: confirmQuit ?? this.confirmQuit,
  );

  static MacPrayerMenuPreferences fromMap(Map<Object?, Object?>? map) =>
      MacPrayerMenuPreferences(
        enabled: map?['enabled'] is bool ? map!['enabled'] as bool : true,
        style: MacPrayerMenuStyle.fromStorage(map?['style'] as String?),
        confirmQuit: map?['confirmQuit'] is bool
            ? map!['confirmQuit'] as bool
            : true,
      );

  Map<String, Object> toMap() => {
    'enabled': enabled,
    'style': style.name,
    'confirmQuit': confirmQuit,
  };
}

class MacPrayerMenuBridge {
  MacPrayerMenuBridge._();

  static const MethodChannel _channel = MethodChannel(
    'com.aw.huda/mac_prayer_menu',
  );
  static bool _installed = false;
  static String? _publishedPresentation;

  static void registerPrayerPageAction(bool Function() action) {
    DesktopPrayerSettingsNavigation.register(action);
  }

  static void unregisterPrayerPageAction(bool Function() action) {
    DesktopPrayerSettingsNavigation.unregister(action);
  }

  static bool openSettingsOnCurrentPrayerPage() {
    return DesktopPrayerSettingsNavigation.openOnCurrentPage();
  }

  static Future<void> install({
    required Future<void> Function() openSettings,
  }) async {
    if (!PlatformUtils.isMacOS || _installed) return;
    _installed = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openPrayerSettings') {
        await openSettings();
      } else if (call.method == 'quitState') {
        return quitState();
      }
      return null;
    });
    await _channel.invokeMethod<void>('ready');
    unawaited(
      _publishEngravings().catchError((Object error) {
        debugPrint('Mac menu engravings failed: $error');
      }),
    );
  }

  /// The popover and the Focus panel engrave the day's pattern in their
  /// corners, as the app's surfaces do. The lattices live in Dart, so each
  /// is rendered once per size as a white mask (2x), keyed `pattern@reach`,
  /// that macOS tints with the palette's ornament: 58 for the menu, 90 for
  /// the Focus card, 150 for full-screen Focus.
  static const _engravingVersion = 2;
  static const _engravingReaches = [58, 90, 150];

  /// What quitting would cut off, beyond prayers: the audio that's playing
  /// (by kind) and downloads in progress. macOS asks before it quits.
  @visibleForTesting
  static Map<String, Object?> quitState() {
    String? audio;
    if (getIt.isRegistered<AudioPlayer>() &&
        getIt.isRegistered<AudioCoordinator>() &&
        getIt<AudioPlayer>().playing) {
      audio = switch (getIt<AudioCoordinator>().currentOwner) {
        AudioCoordinator.quranPlayer || AudioCoordinator.surahAyah => 'quran',
        AudioCoordinator.quranRadio => 'radio',
        AudioCoordinator.audiobook => 'audiobook',
        AudioCoordinator.adhanPreview || AudioCoordinator.adhan => null,
        _ => 'other',
      };
    }
    return {'audio': audio, 'downloads': ActiveDownloads.any};
  }

  static Future<void> _publishEngravings() async {
    const scale = 2.0;
    final images = <String, Uint8List>{};
    for (final reach in _engravingReaches) {
      final size = reach * 2 + 4.0;
      for (final pattern in HudaPattern.values) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(scale);
        HudaEngraving.paint(
          canvas,
          pattern: pattern,
          center: Offset(size / 2, size / 2),
          reach: reach.toDouble(),
          color: const Color(0xFFFFFFFF),
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(
          (size * scale).round(),
          (size * scale).round(),
        );
        picture.dispose();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (bytes != null) {
          images['${pattern.name}@$reach'] = bytes.buffer.asUint8List();
        }
      }
    }
    await _channel.invokeMethod<void>('setEngravings', {
      'version': _engravingVersion,
      'images': images,
    });
  }

  /// The Lantern tokens the popover is drawn with, for one brightness.
  static Map<String, Object> _paletteTokens(
    AppColorTheme colorTheme,
    Brightness brightness, {
    required bool pureBlack,
  }) {
    final theme = HudaTheme.build(
      colorTheme: colorTheme,
      brightness: brightness,
      pureBlack: pureBlack,
    );
    final scheme = theme.colorScheme;
    final tokens = theme.extension<HudaTokens>()!;
    int argb(Color color) => color.toARGB32();
    return {
      'chrome': argb(tokens.chrome),
      'chromeEnd': argb(tokens.chromeEnd),
      'onChrome': argb(tokens.onChrome),
      'lit': argb(tokens.lit),
      'gilt': argb(tokens.gilt),
      'ornament': argb(tokens.ornament),
      'primary': argb(scheme.primary),
      'surfaceLow': argb(scheme.surfaceContainerLow),
      'onSurface': argb(scheme.onSurface),
      'onSurfaceVariant': argb(scheme.onSurfaceVariant),
      'outlineVariant': argb(scheme.outlineVariant),
      'error': argb(scheme.error),
      'pureBlack': pureBlack && brightness == Brightness.dark,
    };
  }

  static Future<MacPrayerMenuPreferences> getPreferences() async {
    if (!PlatformUtils.isMacOS) return const MacPrayerMenuPreferences();
    final raw = await _channel.invokeMapMethod<Object?, Object?>(
      'getPreferences',
    );
    return MacPrayerMenuPreferences.fromMap(raw);
  }

  static Future<void> setPreferences(MacPrayerMenuPreferences preferences) =>
      PlatformUtils.isMacOS
      ? _channel.invokeMethod<void>('setPreferences', preferences.toMap())
      : Future<void>.value();

  static Future<void> syncPresentation(
    AppLocalizations l10n, {
    required Color primaryColor,
    required AppColorTheme colorTheme,
    required bool pureBlack,
  }) async {
    if (!PlatformUtils.isMacOS) return;
    final colorValue = primaryColor.toARGB32();
    final presentationKey =
        '${l10n.localeName}:$colorValue:${colorTheme.name}:$pureBlack';
    if (_publishedPresentation == presentationKey) return;
    _publishedPresentation = presentationKey;
    final strings = <String, String>{
      'prayerTimes': l10n.prayerTimes,
      'nextPrayer': l10n.nextPrayer,
      'prayerSettings': l10n.macPrayerMenuSettings,
      'quitHuda': l10n.macPrayerMenuQuit,
      'needsSetup': l10n.macPrayerMenuNeedsSetup,
      'verifyLocation': l10n.macPrayerMenuVerifyLocation,
      'nameCountdown': l10n.macPrayerMenuNameCountdown('{prayer}', '{time}'),
      'nameElapsed': l10n.macPrayerMenuNameElapsed('{prayer}', '{time}'),
      'current': l10n.prayerHeroStarted,
      'hourUnit': l10n.macPrayerMenuHourShort,
      'minuteUnit': l10n.macPrayerMenuMinuteShort,
      'fajr': l10n.fajr,
      'sunrise': l10n.prayerSunriseLabel,
      'dhuhr': l10n.dhuhr,
      'asr': l10n.asr,
      'maghrib': l10n.maghrib,
      'isha': l10n.isha,
      // Friday's Dhuhr; the native side picks it by date.
      'jumuah': l10n.jumuah,
      'stopAdhan': l10n.windowsPrayerStopAdhan,
      'dismissFocus': l10n.windowsPrayerDismissFocus,
      'serviceError': l10n.macPrayerApplyError,
      'now': l10n.macPrayerMenuNow,
      'until': l10n.macPrayerMenuUntil('{prayer}', '{time}'),
      'since': l10n.macPrayerMenuSince('{prayer}', '{time}'),
      'untilIqamah': l10n.macPrayerMenuUntilIqamah('{prayer}', '{time}'),
      'arrived': l10n.macPrayerMenuArrived('{prayer}', '{time}'),
      'adhanPlaying': l10n.macPrayerMenuAdhanPlaying('{prayer}'),
      'stop': l10n.macPrayerMenuStop,
      'openSettings': l10n.macPrayerMenuOpenSettings,
      'attention': l10n.macPrayerMenuAttention,
      'secondUnit': l10n.macPrayerMenuSecondShort,
      // One line from the Qur'an or an authentic hadith for each moment of
      // the day, always shown with its reference.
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
    try {
      await _channel.invokeMethod<void>('setPresentation', {
        'locale': l10n.localeName,
        'strings': strings,
        'primaryColor': colorValue,
        'palette': {
          'light': _paletteTokens(
            colorTheme,
            Brightness.light,
            pureBlack: pureBlack,
          ),
          'dark': _paletteTokens(
            colorTheme,
            Brightness.dark,
            pureBlack: pureBlack,
          ),
        },
      });
    } catch (_) {
      if (_publishedPresentation == presentationKey) {
        _publishedPresentation = null;
      }
      rethrow;
    }
  }
}
