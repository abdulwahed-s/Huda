import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/core/services/quran_widget_service.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:huda/core/notifications/notification_orchestrator.dart';
import 'package:huda/core/notifications/reminder_model.dart';
import 'package:huda/core/services/sahur_alarm_gateway.dart';
import 'package:huda/core/utils/first_moments.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:huda/core/mixins/safe_emit.dart';

class LocalizationState {
  final Locale locale;

  LocalizationState({required this.locale});

  LocalizationState copyWith({Locale? locale}) {
    return LocalizationState(locale: locale ?? this.locale);
  }
}

class LocalizationCubit extends Cubit<LocalizationState>
    with SafeEmit<LocalizationState> {
  static const _localeKey = 'app_locale';

  static const List<Locale> supportedLocales = [
    Locale('en', ''),
    Locale('ar', ''),
    Locale('tr', ''),
    Locale('fr', ''),
    Locale('es', ''),
    Locale('de', ''),
    Locale('ru', ''),
    Locale('ur', ''),
    Locale('ms', ''),
    Locale('bn', ''),
  ];

  static const Map<String, String> languageNames = {
    'en': 'English',
    'ar': 'العربية',
    'tr': 'Türkçe',
    'fr': 'Français',
    'es': 'Español',
    'de': 'Deutsch',
    'ru': 'Русский',
    'ur': 'اردو',
    'ms': 'Bahasa Melayu',
    'bn': 'বাংলা',
  };

  LocalizationCubit()
    : super(LocalizationState(locale: const Locale('en', ''))) {
    _loadSavedLocale();
  }

  Future<void> _loadSavedLocale() async {
    final prefs = getIt<CacheHelper>();
    final savedLocale = prefs.getDataString(key: _localeKey);

    if (savedLocale != null && savedLocale.isNotEmpty) {
      final locale = Locale(savedLocale, '');
      if (supportedLocales.contains(locale)) {
        emit(LocalizationState(locale: locale));
        if (!await _stillAfterFirstMoments(locale)) return;
        try {
          await _persistSelectedLocale(savedLocale);
          await QuranWidgetService.onLocaleChanged();
          await _reconcilePrayerPresentation('saved-locale-loaded');
        } catch (error) {
          debugPrint('Could not refresh saved locale: $error');
        }
        return;
      }
    }

    final systemLocale = PlatformDispatcher.instance.locale;
    final systemLanguageCode = systemLocale.languageCode;

    final supportedSystemLocale = supportedLocales.firstWhere(
      (locale) => locale.languageCode == systemLanguageCode,
      orElse: () => const Locale('en', ''),
    );

    if (supportedSystemLocale.languageCode != 'en') {
      emit(LocalizationState(locale: supportedSystemLocale));
    }
    if (!await _stillAfterFirstMoments(state.locale)) return;
    try {
      await _persistSelectedLocale(supportedSystemLocale.languageCode);
      await _reconcilePrayerPresentation('system-locale-selected');
      await QuranWidgetService.onLocaleChanged();
    } catch (error) {
      debugPrint('Could not persist system locale: $error');
    }
  }

  Future<bool> _stillAfterFirstMoments(Locale locale) async {
    if (FirstMoments.over case final over?) await over;
    return !isClosed && state.locale == locale;
  }

  Future<void> setLocale(Locale locale) async {
    if (supportedLocales.contains(locale)) {
      await _persistSelectedLocale(locale.languageCode);

      emit(LocalizationState(locale: locale));
      await QuranWidgetService.onLocaleChanged();

      await _reconcilePrayerPresentation('locale-changed');
      try {
        await NotificationOrchestrator.shared.requestSync('locale-changed', categories: {
          ReminderCategory.reminder, ReminderCategory.randomAthkar,
        });
        if (PlatformUtils.isMobile) {
          await NativeSahurAlarmGateway.sync(getIt<CacheHelper>());
        }
      } catch (error) {
        debugPrint('Could not refresh notification language: $error');
      }
    }
  }

  String getLanguageName(String languageCode) {
    return languageNames[languageCode] ?? languageCode;
  }

  Future<void> _refreshPrayerWidgetLocale() async {
    try {
      if (PrayerWidgetService.readSettings().language !=
          PrayerWidgetLanguage.auto) {
        return;
      }
      await PrayerWidgetService.pushSettings();
    } catch (error) {
      debugPrint('Could not refresh prayer widget locale: $error');
    }
  }

  Future<void> _reconcilePrayerPresentation(String reason) async {
    if (getIt.isRegistered<PrayerNotificationScheduler>()) {
      await getIt<PrayerNotificationScheduler>().reconcile(
        reason: reason,
        force: true,
      );
      if (PlatformUtils.isMacOS) {
        await _refreshMacPrayerMenuLocale();
      }
      return;
    }
    if (PlatformUtils.isMacOS) {
      await _refreshMacPrayerMenuLocale();
      return;
    }
    await _refreshPrayerWidgetLocale();
  }

  Future<void> _refreshMacPrayerMenuLocale() async {
    try {
      await PrayerWidgetService.pushSettings();
    } catch (error) {
      debugPrint('Could not refresh macOS prayer menu locale: $error');
    }
  }

  Future<void> _persistSelectedLocale(String languageCode) async {
    final cache = getIt<CacheHelper>();
    if (cache.getDataString(key: _localeKey) == languageCode &&
        cache.getDataString(key: 'locale') == languageCode) {
      return;
    }

    Future<void> write() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_localeKey, languageCode);
      await prefs.setString('locale', languageCode);
    }

    if (getIt.isRegistered<PrayerLocationRepository>()) {
      await getIt<PrayerLocationRepository>().synchronized((_) => write());
    } else {
      await write();
    }
  }
}
