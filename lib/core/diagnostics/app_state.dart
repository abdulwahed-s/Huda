import 'live_state.dart';

/// Reads settings by their SharedPreferences key. Production wraps
/// `CacheHelper`; tests pass a map.
typedef PreferenceReader = Object? Function(String key);

/// The `app_state` block of the envelope (plan section 4.1 and Phase 2 item 4).
///
/// **Enums, bools and ints only.** Every string that comes from a preference is
/// matched against a closed list or a strict token pattern, so a value a
/// person typed (a city name, a note) can never end up here, and coordinates
/// are never read. The keys below were taken from the cubits and services that
/// own them:
///
/// | field | key | owner |
/// |---|---|---|
/// | `onboarding_completed` | `onboarding_completed` | bootstrap |
/// | `theme_palette` | `color_theme` | `ThemeCubit` (`AppColorTheme.x`) |
/// | `font` | `font_family` | `ThemeCubit` (`AppFonts.selectable`) |
/// | `mushaf_mode` | `quran_reading_mode` | `QuranReadingMode` |
/// | `mushaf_pack` | `mushaf_pack_<id>_installed` + live status | `MushafPackService` |
/// | `reminders_enabled` | the six reminder switches | `NotificationsCubit` |
/// | `prayer_calc_method` | `calculation_method` | `PrayerTimesCalculator` |
/// | `location_mode` | `prayer_location_mode` + `latitude` present | prayer cubit |
abstract final class AppStateSnapshot {
  static const Set<String> _palettes = {
    'teal',
    'green',
    'blue',
    'indigo',
    'purple',
    'pink',
    'red',
    'orange',
    'gold',
    'brown',
    'maroon',
    'olive',
    'petrol',
    'silver',
    'ink',
  };

  static const Set<String> _mushafModes = {
    'scrollList',
    'horizontalPages',
    'tajweed',
    'indopak',
  };

  static const Set<String> _locales = {
    'en',
    'ar',
    'tr',
    'fr',
    'es',
    'de',
    'ru',
    'ur',
    'ms',
    'bn',
  };

  static const Set<String> _rtlLanguages = {'ar', 'ur', 'fa', 'he'};

  static const List<String> _reminderKeys = [
    'kahfFriday',
    'randomAthkar',
    'sabahMasaa',
    'quranReminder',
    'checklistReminder',
    'sahurAlarmEnabled',
  ];

  /// Pack ids as they appear in `MushafPack.id` -> the layout name used in
  /// `mushaf_mode`.
  static const Map<String, String> _packForMode = {
    'horizontalPages': 'hafs',
    'tajweed': 'tajweed',
    'indopak': 'indopak',
  };

  static final RegExp _token = RegExp(r'^[a-z0-9_]{1,32}$');

  /// The current `app_state`. [read] returns the stored preference value (or
  /// `null`); it may throw (preferences not initialised yet), which yields an
  /// empty block rather than an error.
  static Map<String, Object?> collect(PreferenceReader read) {
    final state = <String, Object?>{};
    void put(String key, Object? value) {
      if (value != null) state[key] = value;
    }

    put('route', LiveState.route);
    put(
      'route_stack',
      LiveState.routeStack.isEmpty
          ? null
          : List<String>.of(LiveState.routeStack),
    );

    Object? safe(String key) {
      try {
        return read(key);
      } catch (_) {
        return null;
      }
    }

    final onboarding = safe('onboarding_completed');
    put('onboarding_completed', onboarding is bool ? onboarding : null);

    final palette = _afterDot(safe('color_theme'));
    put('theme_palette', _palettes.contains(palette) ? palette : null);

    put('font', _fontToken(safe('font_family')));

    final mode = safe('quran_reading_mode');
    final modeName = mode is String && _mushafModes.contains(mode)
        ? mode
        : null;
    put('mushaf_mode', modeName == null ? null : _mushafModeToken(modeName));
    final packId = modeName == null ? null : _packForMode[modeName];
    if (packId != null) put('mushaf_pack', _packStatus(packId, safe));

    var reminders = 0;
    var knowsReminders = false;
    for (final key in _reminderKeys) {
      final value = safe(key);
      if (value is bool) {
        knowsReminders = true;
        if (value) reminders += 1;
      }
    }
    if (knowsReminders) {
      put('reminders_enabled', reminders > 0);
      put('reminders_active', reminders);
    }

    final method = safe('calculation_method');
    put(
      'prayer_calc_method',
      method is String && _token.hasMatch(method) ? method : null,
    );

    final mode2 = safe('prayer_location_mode');
    final hasPlace = safe('latitude') != null;
    put('location_mode', switch (mode2) {
      _ when !hasPlace => 'none',
      'automatic' => 'auto',
      'manual' => 'manual',
      _ => null,
    });

    return state;
  }

  /// The app's language code when it is one of the ten supported ones (goes
  /// to `runtime.app_locale`, not `app_state`).
  static String? appLocale(PreferenceReader read) {
    try {
      final value = read('app_locale');
      return value is String && _locales.contains(value) ? value : null;
    } catch (_) {
      return null;
    }
  }

  static bool isRtl(String? languageCode) =>
      languageCode != null && _rtlLanguages.contains(languageCode);

  static String? _afterDot(Object? value) {
    if (value is! String) return null;
    final dot = value.lastIndexOf('.');
    return dot < 0 ? value : value.substring(dot + 1);
  }

  static String? _fontToken(Object? value) {
    if (value is! String) return null;
    final token = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final trimmed = token.replaceAll(RegExp(r'^_+|_+$'), '');
    return _token.hasMatch(trimmed) ? trimmed : null;
  }

  static String _mushafModeToken(String mode) => switch (mode) {
    'scrollList' => 'scroll',
    'horizontalPages' => 'hafs',
    'tajweed' => 'tajweed',
    _ => 'indopak',
  };

  static String _packStatus(String packName, PreferenceReader safe) {
    // The live status first: it is what a crash during a download needs.
    final live = LiveState.mushafPackStatus[packName];
    if (live != null && live != 'idle') return live;
    final installed = safe('mushaf_pack_${_idFor(packName)}_installed');
    return installed == true ? 'ready' : 'missing';
  }

  /// `MushafPack.id` values (the cache key embeds the id).
  static String _idFor(String packName) => switch (packName) {
    'hafs' => 'hafs_v4_1260',
    'tajweed' => 'tajweed_v4_1260',
    _ => 'indopak_15_1260',
  };
}
