import 'package:just_audio/just_audio.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/cache/quran_content_store.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/download_service.dart';
import 'package:huda/core/services/reading_position_service.dart';
import 'package:huda/core/services/audio_progress_service.dart';
import 'package:huda/core/services/book_progress_service.dart';
import 'package:huda/core/services/quran_audio_progress_service.dart';
import 'package:huda/core/services/quran_radio_progress_service.dart';
import 'package:huda/core/services/bookmark_service.dart';
import 'package:huda/data/services/offline_audiobooks_service.dart';
import 'package:huda/data/services/audiobook_download_service.dart';
import 'package:huda/cubit/miqaat_lock/miqaat_lock_cubit.dart';
import 'package:huda/data/repository/miqaat_lock_repository.dart';
import 'package:get_it/get_it.dart';
import 'package:dio/dio.dart';
import 'package:huda/core/services/speech_service.dart';
import 'package:huda/core/services/surah_screen_settings_service.dart';
import 'package:huda/core/services/khatma_service.dart';
import 'package:huda/core/services/islamic_event_service.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/core/services/hijri_calendar_service.dart';
import 'package:huda/core/services/notification_services.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_reliability_storage.dart';
import 'package:huda/core/services/prayer_location_monitor.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/data/repository/chat_history_repository.dart';
import 'package:huda/core/services/android_prayer_experience_service.dart';
import 'package:huda/core/services/android_prayer_notification_state_service.dart';
import 'package:huda_notifications/huda_notifications.dart';

final getIt = GetIt.instance;
void setupServiceLocator({PrayerReliabilityStorage? prayerStorage}) {
  getIt.registerSingleton<AudioPlayer>(AudioPlayer());
  getIt.registerSingleton<AudioCoordinator>(AudioCoordinator());
  getIt.registerSingleton<CacheHelper>(CacheHelper());
  getIt.registerSingleton<QuranContentStore>(
    QuranContentStore(cache: getIt<CacheHelper>()),
  );
  getIt.registerSingleton<ChatHistoryRepository>(HiveChatHistoryRepository());
  getIt.registerSingleton<HijriCalendarService>(
    HijriCalendarService(cache: getIt<CacheHelper>()),
  );
  getIt.registerSingleton<NotificationServices>(NotificationServices());
  getIt.registerSingleton<PrayerLocationRepository>(
    PrayerLocationRepository(
      cacheHelper: getIt<CacheHelper>(),
      storage: prayerStorage,
    ),
  );
  getIt.registerSingleton<PrayerLocationMonitor>(
    PrayerLocationMonitor(cacheHelper: getIt<CacheHelper>()),
  );
  getIt.registerSingleton<PrayerNotificationScheduler>(
    PrayerNotificationScheduler(
      cacheHelper: getIt<CacheHelper>(),
      notifications: getIt<NotificationServices>(),
      locationRepository: getIt<PrayerLocationRepository>(),
    ),
  );
  getIt.registerLazySingleton<AndroidPrayerExperienceService>(
    () => AndroidPrayerExperienceService(
      cache: getIt<CacheHelper>(),
      api: NotificationServices.androidPrayerGateway.api,
      onEligibilityChanged: () async {
        await getIt<PrayerNotificationScheduler>().reconcile(
          reason: 'android-prayer-eligibility',
        );
      },
    ),
  );
  getIt.registerLazySingleton<AndroidPrayerNotificationStateService>(
    () => AndroidPrayerNotificationStateService(
      platform: HudaPrayerNotifications(
        host: NotificationServices.androidPrayerGateway.api,
      ),
      settings: getIt<AndroidPrayerExperienceService>(),
      audioCoordinator: getIt<AudioCoordinator>(),
    ),
  );
  getIt.registerSingleton<Dio>(Dio());
  getIt.registerSingleton<DownloadService>(DownloadService());
  getIt.registerSingleton<ReadingPositionService>(ReadingPositionService());
  getIt.registerSingleton<AudioProgressService>(AudioProgressService());
  getIt.registerSingleton<BookProgressService>(BookProgressService());
  getIt.registerSingleton<QuranAudioProgressService>(
    QuranAudioProgressService(),
  );
  getIt.registerSingleton<QuranRadioProgressService>(
    QuranRadioProgressService(),
  );
  getIt.registerSingleton<OfflineAudiobooksService>(OfflineAudiobooksService());
  getIt.registerSingleton<AudiobookDownloadService>(AudiobookDownloadService());
  getIt.registerSingleton<BookmarkService>(
    BookmarkService(cacheHelper: getIt<CacheHelper>()),
  );

  getIt.registerSingleton<SpeechService>(SpeechService());

  getIt.registerSingleton<SurahScreenSettingsService>(
    SurahScreenSettingsService(),
  );

  getIt.registerSingleton<KhatmaService>(
    KhatmaService(cache: getIt<CacheHelper>()),
  );

  getIt.registerSingleton<IslamicEventService>(
    IslamicEventService(
      cacheHelper: getIt<CacheHelper>(),
      hijriCalendarService: getIt<HijriCalendarService>(),
    ),
  );

  getIt.registerSingleton<HomePreferencesService>(
    HomePreferencesService(cache: getIt<CacheHelper>()),
  );

  getIt.registerLazySingleton<MushafPackService>(
    () => MushafPackService(cache: getIt<CacheHelper>(), pack: MushafPack.hafs),
    instanceName: 'hafs',
  );

  getIt.registerLazySingleton<MushafPackService>(
    () => MushafPackService(
      cache: getIt<CacheHelper>(),
      pack: MushafPack.tajweed,
    ),
    instanceName: 'tajweed',
  );

  getIt.registerLazySingleton<MushafPackService>(
    () => MushafPackService(
      cache: getIt<CacheHelper>(),
      pack: MushafPack.indopak,
    ),
    instanceName: 'indopak',
  );

  getIt.registerSingletonAsync<MiqaatLockRepository>(
    () => MiqaatLockRepository.create(),
  );
  getIt.registerSingletonWithDependencies<MiqaatLockCubit>(
    () => MiqaatLockCubit(getIt<MiqaatLockRepository>())..loadSettings(),
    dependsOn: [MiqaatLockRepository],
  );
}
