import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:bloc/bloc.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/cache/quran_content_store.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/diagnostics/diagnostics_reporter.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/audio_progress_service.dart';
import 'package:huda/core/services/bookmark_service.dart';
import 'package:huda/core/services/download_service.dart';
import 'package:huda/core/services/gemini_service.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/core/services/islamic_event_service.dart';
import 'package:huda/core/services/khatma_service.dart';
import 'package:huda/core/services/quran_audio_progress_service.dart';
import 'package:huda/core/services/quran_radio_progress_service.dart';
import 'package:huda/core/services/reading_position_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/speech_service.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/athkar/athkar_cubit.dart';
import 'package:huda/cubit/athkar_details/athkar_details_cubit.dart';
import 'package:huda/cubit/audio/audio_cubit.dart';
import 'package:huda/cubit/audio_detail/audio_detail_cubit.dart';
import 'package:huda/cubit/audiobook_download/audiobook_download_cubit.dart';
import 'package:huda/cubit/audiobook_player/audiobook_player_cubit.dart';
import 'package:huda/cubit/audios/audio_languages_cubit.dart';
import 'package:huda/cubit/audios/audios_cubit.dart';
import 'package:huda/cubit/book_detail/book_detail_cubit.dart';
import 'package:huda/cubit/book_languages/book_languages_cubit.dart';
import 'package:huda/cubit/bookmark/bookmarks_cubit.dart';
import 'package:huda/cubit/books/books_cubit.dart';
import 'package:huda/cubit/books/languages_cubit.dart';
import 'package:huda/cubit/chapters/chapters_cubit.dart';
import 'package:huda/cubit/chat/chat_cubit.dart';
import 'package:huda/cubit/checklist/checklist_cubit.dart';
import 'package:huda/cubit/download_manager/download_manager_cubit.dart';
import 'package:huda/cubit/error/error_cubit.dart';
import 'package:huda/cubit/hadith/hadith_cubit.dart';
import 'package:huda/cubit/hadith_details/hadith_details_cubit.dart';
import 'package:huda/cubit/home/home_cubit.dart';
import 'package:huda/cubit/home_customization/home_customization_cubit.dart';
import 'package:huda/cubit/islamic_event/islamic_event_cubit.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:huda/cubit/memorization/memorization_cubit.dart';
import 'package:huda/cubit/miqaat_lock/miqaat_lock_cubit.dart';
import 'package:huda/cubit/miqaat_lock/miqaat_lock_platform.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/cubit/offline_books/offline_books_cubit.dart';
import 'package:huda/cubit/qiblah/qiblah_cubit.dart';
import 'package:huda/cubit/quran_player/download_progress_cubit.dart';
import 'package:huda/cubit/quran_player/quran_player_cubit.dart';
import 'package:huda/cubit/quran_radio/quran_radio_cubit.dart';
import 'package:huda/cubit/ramadan/ramadan_cubit.dart';
import 'package:huda/cubit/rating/rating_cubit.dart';
import 'package:huda/cubit/tafsir/tafsir_cubit.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/cubit/translation/translation_cubit.dart';
import 'package:huda/cubit/zakat_calculator/zakat_calculator_cubit.dart';
import 'package:huda/data/api/metal_price_service.dart';
import 'package:huda/data/models/audio_detail_model.dart';
import 'package:huda/data/models/audios_response.dart';
import 'package:huda/data/models/book_chapters_model.dart';
import 'package:huda/data/models/bookmark_model.dart';
import 'package:huda/data/models/books_detail_model.dart';
import 'package:huda/data/models/checklist_item.dart';
import 'package:huda/data/models/edition_model.dart';
import 'package:huda/data/models/hadith_books_model.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/data/models/islamic_event_config.dart';
import 'package:huda/data/models/miqaat_lock/miqaat_lock_session.dart';
import 'package:huda/data/models/miqaat_lock/miqaat_lock_settings.dart';
import 'package:huda/data/models/offline_book_model.dart';
import 'package:huda/data/models/reciter_model.dart';
import 'package:huda/data/models/tafsir_model.dart';
import 'package:huda/data/repository/audio_repository.dart';
import 'package:huda/data/repository/audios_repository.dart';
import 'package:huda/data/repository/chapter_repository.dart';
import 'package:huda/data/repository/chat_history_repository.dart';
import 'package:huda/data/repository/checklist_repository.dart';
import 'package:huda/data/repository/hadith_repository.dart';
import 'package:huda/data/repository/miqaat_lock_repository.dart';
import 'package:huda/data/repository/radio_repository.dart';
import 'package:huda/data/repository/tafsir_repository.dart';
import 'package:huda/data/repository/translation_repository.dart';
import 'package:huda/data/services/audiobook_download_service.dart';
import 'package:huda/data/services/book_download_service.dart';
import 'package:huda/data/services/offline_audiobooks_service.dart';
import 'package:huda/data/services/offline_books_service.dart';
import 'package:huda/data/zakat/zakat_price_snapshot.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final class _Connection extends IOOverrides {
  _Connection(this.ready, {this.online = false});

  final Future<void> ready;
  final bool online;

  @override
  Future<Socket> socketConnect(
    dynamic host,
    int port, {
    dynamic sourceAddress,
    int sourcePort = 0,
    Duration? timeout,
  }) async {
    await ready;
    if (online) return _Socket();
    throw const SocketException('Offline test');
  }
}

class _Socket extends Fake implements Socket {
  @override
  void destroy() {}
}

class _EventService extends Fake implements IslamicEventService {
  final result = Completer<IslamicEventConfig?>();
  @override
  Future<IslamicEventConfig?> getActiveEvent() => result.future;
}

class _HadithRepository extends Fake implements HadithRepository {
  final started = Completer<void>();
  final result = Completer<HadithBooksModel>();
  @override
  Future<HadithBooksModel> getAllBooks() {
    started.complete();
    return result.future;
  }
}

class _AudiosRepository extends Fake implements AudiosRepository {
  final started = Completer<void>();
  final result = Completer<AudiosResponse>();
  @override
  Future<AudiosResponse> getAllAudios(String lang, int page, String respLang) {
    started.complete();
    return result.future;
  }
}

class _TafsirRepository extends Fake implements TafsirRepository {
  final editions = Completer<EditionModel>();
  final full = Completer<TafsirModel>();
  final fullStarted = Completer<void>();
  @override
  Future<EditionModel> getTafsir() => editions.future;
  @override
  Future<TafsirModel> getFullQuranTafsir(String identifier) {
    fullStarted.complete();
    return full.future;
  }
}

class _DelayedConsent extends DiagnosticsReporter {
  _DelayedConsent()
    : super(
        ReporterEnvironment(
          directory: () async => null,
          requiresConsent: true,
          loadConsent: () async => false,
          endpoint: Uri.parse('https://example.invalid'),
          apiKey: '',
        ),
      );

  final result = Completer<bool>();
  @override
  Future<bool> canReport() => result.future;
}

class _BookDownload extends BookDownloadService {
  final result = Completer<void>();
  @override
  Future<void> downloadBook(BookDetailModel book, String language) =>
      result.future;
}

class _AudiobookDownload extends AudiobookDownloadService {
  final result = Completer<void>();
  @override
  Future<void> downloadAudiobook(AudioDetailModel book, String language) =>
      result.future;
}

class _DelayedCache extends CacheHelper {
  Completer<bool>? save;
  @override
  Future<bool> saveData({required String key, required dynamic value}) =>
      save?.future ?? super.saveData(key: key, value: value);
}

class _BookmarkService extends Fake implements BookmarkService {
  final load = Completer<List<BookmarkModel>>();
  @override
  Future<List<BookmarkModel>> getAllBookmarks() => load.future;
  @override
  Future<Map<String, int>> getBookmarkStats() async => {};
}

class _Checklist extends Fake implements ChecklistRepository {
  final load = Completer<DailyChecklist>();
  @override
  Future<DailyChecklist> getDailyChecklist(DateTime date) => load.future;
  @override
  Future<int> getStreakCount() async => 0;
}

class _ReadingPosition extends ReadingPositionService {
  final clearing = Completer<void>();
  @override
  Future<void> clearLastReadPosition() => clearing.future;
}

class _History extends Fake implements ChatHistoryRepository {
  final ready = Completer<void>();
  @override
  bool get isAvailable => false;
  @override
  Future<void> initialize() => ready.future;
}

class _Ai extends Fake implements HudaAiClient {}

class _Radio extends Fake implements RadioRepository {}

class _Player extends Fake implements AudioPlayer {
  final stopped = Completer<void>();
  @override
  Future<void> stop() => stopped.future;
  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();
}

class _Geo extends GeolocatorPlatform {
  final permission = Completer<LocationPermission>();
  @override
  Future<LocationPermission> checkPermission() => permission.future;
}

class _LockRepository extends Fake implements MiqaatLockRepository {
  final authorization = Completer<bool>();
  @override
  Future<bool> isScreenTimeAuthorized() => authorization.future;
  @override
  MiqaatLockSettings loadSettings() => const MiqaatLockSettings();
  @override
  Set<String> getCompletedTimeSlotIds() => {};
  @override
  MiqaatLockSession? getCurrentSession() => null;
}

class _Speech extends Fake implements SpeechService {
  final initializeResult = Completer<bool>();
  @override
  Stream<String> get statusStream => const Stream.empty();
  @override
  Stream<dynamic> get errorStream => const Stream.empty();
  @override
  Future<void> stop() async {}
  @override
  Future<bool> initialize() => initializeResult.future;
}

class _Prices implements MetalPriceSource {
  final result = Completer<MetalPrices>();
  @override
  Future<MetalPrices> fetch() => result.future;
}

class _DownloadService extends Fake implements DownloadService {}

class _AudioRepository extends Fake implements AudioRepository {}

class _Chapters extends Fake implements ChapterRepository {
  final result = Completer<BookChaptersModel>();
  @override
  Future<BookChaptersModel> getChaptersByBook(String bookName) => result.future;
}

class _OfflineBooks extends Fake implements OfflineBooksService {
  final result = Completer<OfflineBookModel?>();
  @override
  Future<OfflineBookModel?> getBook(int bookId) => result.future;
}

class _Translations extends Fake implements TranslationRepository {
  final result = Completer<EditionModel>();
  @override
  Future<EditionModel> getTranslation() => result.future;
}

Future<void> _closeBeforeCompletion(
  BlocBase<Object?> cubit,
  Future<void> operation,
  void Function() complete,
) async {
  final checked = expectLater(operation, completes);
  await cubit.close();
  final lastState = cubit.state;
  complete();
  await checked;
  expect(cubit.state, same(lastState));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _DelayedCache cache;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = _DelayedCache();
    await cache.init();
    getIt.registerSingleton<CacheHelper>(cache);
    getIt.registerSingleton<QuranContentStore>(QuranContentStore(cache: cache));
    addTearDown(getIt.reset);
  });

  test(
    'IslamicEventCubit ignores completion of a pending event load',
    () async {
      final service = _EventService();
      final cubit = IslamicEventCubit(service: service, loadOnCreate: false);
      await _closeBeforeCompletion(
        cubit,
        cubit.loadActiveEvent(),
        () => service.result.complete(null),
      );
    },
  );

  test('HadithCubit ignores books returned after close', () async {
    final repository = _HadithRepository();
    final cubit = HadithCubit()..hadithRepository = repository;
    await IOOverrides.runWithIOOverrides(() async {
      final loading = cubit.fetchHadithBooks();
      await repository.started.future;
      await _closeBeforeCompletion(
        cubit,
        loading,
        () => repository.result.complete(HadithBooksModel()),
      );
    }, _Connection(Future.value(), online: true));
  });

  test('AudiosCubit ignores its response after close', () async {
    final repository = _AudiosRepository();
    final cubit = AudiosCubit()..audiosRepository = repository;
    await IOOverrides.runWithIOOverrides(() async {
      final loading = cubit.fetchAudios('en', 1, 'en');
      await repository.started.future;
      await _closeBeforeCompletion(
        cubit,
        loading,
        () => repository.result.complete(
          AudiosResponse.fromJson({'data': [], 'links': <String, dynamic>{}}),
        ),
      );
    }, _Connection(Future.value(), online: true));
  });

  test(
    'NotificationsCubit ignores a preference save completed after close',
    () async {
      final cubit = NotificationsCubit();
      final pending = cache.save = Completer<bool>();
      await _closeBeforeCompletion(
        cubit,
        cubit.setQuranReminderTime('20:00'),
        () => pending.complete(true),
      );
    },
  );

  test('TafsirCubit ignores a source list completed after close', () async {
    final repository = _TafsirRepository();
    final cubit = TafsirCubit(repository);
    await _closeBeforeCompletion(
      cubit,
      cubit.fetchTafsirInfo(),
      () => repository.editions.complete(EditionModel()),
    );
  });

  test(
    'TafsirCubit ignores a full edition download failure after close',
    () async {
      final repository = _TafsirRepository();
      final cubit = TafsirCubit(repository);
      await IOOverrides.runWithIOOverrides(() async {
        final download = cubit.downloadFullQuranTafsir('fixture');
        await repository.fullStarted.future;
        await _closeBeforeCompletion(
          cubit,
          download,
          () => repository.full.completeError(StateError('offline')),
        );
      }, _Connection(Future.value(), online: true));
    },
  );

  test('ErrorCubit ignores consent returned after close', () async {
    final reporter = _DelayedConsent();
    CrashReporter.debugReplaceInstance(reporter);
    addTearDown(() => CrashReporter.debugReplaceInstance(null));
    final cubit = ErrorCubit(debugMode: false);
    await _closeBeforeCompletion(
      cubit,
      cubit.sendFlutterError(
        FlutterErrorDetails(exception: StateError('fixture')),
      ),
      () => reporter.result.complete(false),
    );
  });

  test(
    'DownloadManagerCubit ignores a download completed after close',
    () async {
      final service = _BookDownload();
      final cubit = DownloadManagerCubit(downloadService: service);
      await _closeBeforeCompletion(
        cubit,
        cubit.downloadBook(
          BookDetailModel.fromJson({
            'id': 1,
            'locales': [],
            'locales-types': <String, dynamic>{},
            'prepared_by': [],
            'attachments': [],
          }),
          'en',
        ),
        service.result.complete,
      );
    },
  );

  test(
    'AudiobookDownloadCubit ignores a download completed after close',
    () async {
      final service = _AudiobookDownload();
      final cubit = AudiobookDownloadCubit(
        downloadService: service,
        offlineService: OfflineAudiobooksService(),
      );
      await _closeBeforeCompletion(
        cubit,
        cubit.download(AudioDetailModel.fromJson({'id': 1}), 'en'),
        service.result.complete,
      );
    },
  );

  void testOffline<T extends BlocBase<Object?>>(
    String name,
    T Function() create,
    Future<void> Function(T) load,
  ) {
    test('$name ignores a connectivity result after close', () async {
      final gate = Completer<void>();
      await IOOverrides.runWithIOOverrides(() async {
        final cubit = create();
        await _closeBeforeCompletion(cubit, load(cubit), gate.complete);
      }, _Connection(gate.future));
    });
  }

  testOffline('AthkarCubit', AthkarCubit.new, (cubit) => cubit.loadAthkar());
  testOffline(
    'AthkarDetailsCubit',
    AthkarDetailsCubit.new,
    (cubit) => cubit.loadAthkarDetail('fixture'),
  );
  testOffline(
    'BookLanguagesCubit',
    BookLanguagesCubit.new,
    (cubit) => cubit.fetchBookLanguages(1, 'en'),
  );
  testOffline(
    'AudioLanguagesCubit',
    AudioLanguagesCubit.new,
    (cubit) => cubit.fetchLanguages('en'),
  );
  testOffline(
    'AudioDetailCubit',
    AudioDetailCubit.new,
    (cubit) => cubit.fetchAudioDetail(1, 'en'),
  );
  testOffline(
    'BooksCubit',
    BooksCubit.new,
    (cubit) => cubit.fetchBooks('en', 1, 'en'),
  );
  testOffline(
    'LanguagesCubit',
    LanguagesCubit.new,
    (cubit) => cubit.fetchLanguages('en'),
  );

  test(
    'HomeCustomizationCubit returns the save result even after close',
    () async {
      final cubit = HomeCustomizationCubit(
        HomePreferencesService(cache: cache),
      );
      final gate = cache.save = Completer<bool>();
      final saving = cubit.apply(HomePreferences.defaults());
      await _closeBeforeCompletion(cubit, saving, () => gate.complete(true));
      expect(await saving, isTrue);
    },
  );

  test(
    'OfflineBooksCubit ignores a preferences-backed load after close',
    () async {
      final cubit = OfflineBooksCubit();
      await _closeBeforeCompletion(cubit, cubit.fetchOfflineBooks(), () {});
    },
  );

  test('RatingCubit ignores a reminder save completed after close', () async {
    final cubit = RatingCubit();
    await _closeBeforeCompletion(cubit, cubit.callNever(), () {});
  });

  test('ThemeCubit ignores a persistence result after close', () async {
    final cubit = ThemeCubit();
    await _closeBeforeCompletion(cubit, cubit.setTextScaleFactor(1.2), () {});
  });

  test(
    'LocalizationCubit ignores a locale change completed after close',
    () async {
      final cubit = LocalizationCubit();
      await _closeBeforeCompletion(
        cubit,
        cubit.setLocale(const Locale('fr')),
        () {},
      );
    },
  );

  test(
    'BookmarksCubit ignores a bookmark query completed after close',
    () async {
      final service = _BookmarkService();
      final cubit = BookmarksCubit(bookmarkService: service);
      await _closeBeforeCompletion(
        cubit,
        cubit.loadBookmarks(),
        () => service.load.complete([]),
      );
    },
  );

  test('ChecklistCubit ignores a checklist returned after close', () async {
    final repository = _Checklist();
    final cubit = ChecklistCubit(repository: repository);
    final date = DateTime.utc(2026, 1, 15);
    await _closeBeforeCompletion(
      cubit,
      cubit.loadChecklist(date),
      () => repository.load.complete(
        DailyChecklist(date: date, items: [], completedItems: {}),
      ),
    );
  });

  test('HomeCubit ignores a cleared reading position after close', () async {
    final position = _ReadingPosition();
    final cubit = HomeCubit(
      readingPositionService: position,
      quranAudioProgressService: QuranAudioProgressService(),
      quranRadioProgressService: QuranRadioProgressService(),
      khatmaService: KhatmaService(cache: cache),
    );
    await _closeBeforeCompletion(
      cubit,
      cubit.clearLastReadPosition(),
      position.clearing.complete,
    );
  });

  test(
    'ChatCubit ignores a failed history initialization after close',
    () async {
      final history = _History();
      final cubit = ChatCubit(_Ai(), history);
      await _closeBeforeCompletion(
        cubit,
        cubit.initialize(),
        history.ready.complete,
      );
    },
  );

  test(
    'PrayerTimesCubit ignores location eligibility returned after close',
    () async {
      final entered = Completer<void>();
      final eligibility = Completer<bool>();
      final cubit = PrayerTimesCubit(
        cache,
        connectivityChanges: const Stream<List<ConnectivityResult>>.empty(),
        connectivityCheck: () async => [ConnectivityResult.none],
        silentLocationCheck: () {
          entered.complete();
          return eligibility.future;
        },
      );
      final loading = cubit.loadPrayerTimes();
      await entered.future;
      await _closeBeforeCompletion(
        cubit,
        loading,
        () => eligibility.complete(false),
      );
    },
  );

  test(
    'QiblahCubit ignores location permission returned after close',
    () async {
      final previous = GeolocatorPlatform.instance;
      final geo = _Geo();
      GeolocatorPlatform.instance = geo;
      addTearDown(() => GeolocatorPlatform.instance = previous);
      final cubit = QiblahCubit();
      await _closeBeforeCompletion(
        cubit,
        cubit.loadQiblah(),
        () => geo.permission.complete(LocationPermission.deniedForever),
      );
    },
  );

  test('MiqaatLockCubit ignores authorization returned after close', () async {
    MiqaatLockPlatform.debugOverride = MiqaatLockPlatform.ios;
    addTearDown(() => MiqaatLockPlatform.debugOverride = null);
    final repository = _LockRepository();
    final cubit = MiqaatLockCubit(repository);
    await _closeBeforeCompletion(
      cubit,
      cubit.loadSettings(),
      () => repository.authorization.complete(false),
    );
  });

  test(
    'MemorizationCubit ignores speech initialization returned after close',
    () async {
      final speech = _Speech();
      getIt.registerSingleton<SpeechService>(speech);
      final cubit = MemorizationCubit();
      await _closeBeforeCompletion(
        cubit,
        cubit.toggleMemorizationMode(['verse'], 1),
        () => speech.initializeResult.complete(false),
      );
    },
  );

  test('AudioCubit ignores connectivity returned after close', () async {
    final connectivity = Completer<bool>();
    getIt.registerSingleton<DownloadService>(_DownloadService());
    final cubit = AudioCubit(
      _AudioRepository(),
      isConnected: () => connectivity.future,
    );
    await _closeBeforeCompletion(
      cubit,
      cubit.fetchAudioInfo(),
      () => connectivity.complete(false),
    );
  });

  test('BookDetailCubit ignores an offline book lookup after close', () async {
    final books = _OfflineBooks();
    final cubit = BookDetailCubit()..offlineBooksService = books;
    await _closeBeforeCompletion(
      cubit,
      cubit.fetchOfflineBookDetail(1),
      () => books.result.complete(null),
    );
  });

  test('ChaptersCubit ignores chapters returned after close', () async {
    final chapters = _Chapters();
    final cubit = ChaptersCubit()..chapterRepository = chapters;
    cubit.fetchChaptersByBook('fixture');
    await cubit.close();
    final lastState = cubit.state;
    chapters.result.complete(BookChaptersModel(data: []));
    // The public method is async void. Drain the continuation from the result.
    await Future<void>.value();
    expect(cubit.state, same(lastState));
  });

  test('HadithDetailsCubit ignores details returned after close', () async {
    final requested = Completer<void>();
    final response = Completer<http.Response>();
    final supabase = await Supabase.initialize(
      url: 'https://example.invalid',
      publishableKey: 'fixture',
      httpClient: MockClient((request) {
        expect(request.url.path, '/functions/v1/hadith-proxy');
        requested.complete();
        return response.future;
      }),
      authOptions: const FlutterAuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(supabase.dispose);
    final cubit = HadithDetailsCubit();
    final loading = cubit.fetchHadithDetails('1', 'bukhari', 1);
    await requested.future;
    await _closeBeforeCompletion(cubit, loading, () {
      response.complete(
        http.Response(
          '{"data":[]}',
          200,
          headers: {'content-type': 'application/json'},
        ),
      );
    });
  });

  test('TranslationCubit ignores sources returned after close', () async {
    final repository = _Translations();
    final cubit = TranslationCubit(repository);
    await _closeBeforeCompletion(
      cubit,
      cubit.fetchTranslationInfo(),
      () => repository.result.complete(EditionModel(data: [])),
    );
  });

  test(
    'RamadanCubit ignores unavailable location returned after close',
    () async {
      final previous = GeolocatorPlatform.instance;
      final geo = _Geo();
      GeolocatorPlatform.instance = geo;
      addTearDown(() => GeolocatorPlatform.instance = previous);
      final cubit = RamadanCubit(cache);
      await _closeBeforeCompletion(
        cubit,
        cubit.loadRamadanData(),
        () => geo.permission.complete(LocationPermission.deniedForever),
      );
    },
  );

  test(
    'ZakatCalculatorCubit ignores market prices returned after close',
    () async {
      final source = _Prices();
      final cubit = ZakatCalculatorCubit(
        priceSource: source,
        locales: const [Locale('en', 'US')],
        fetchPrices: false,
      );
      await _closeBeforeCompletion(
        cubit,
        cubit.retryPrices(),
        () => source.result.complete(zakatPriceSnapshot),
      );
    },
  );

  test(
    'QuranRadioCubit ignores a pending connection probe after close',
    () async {
      getIt.registerSingleton<AudioPlayer>(_Player());
      getIt.registerSingleton<AudioCoordinator>(AudioCoordinator());
      final gate = Completer<void>();
      await IOOverrides.runWithIOOverrides(() async {
        final cubit = QuranRadioCubit(_Radio());
        await _closeBeforeCompletion(
          cubit,
          cubit.fetchRadios('en'),
          gate.complete,
        );
      }, _Connection(gate.future));
    },
  );

  test(
    'AudiobookPlayerCubit ignores a stopped-player failure after close',
    () async {
      final player = _Player();
      getIt.registerSingleton<AudioPlayer>(player);
      getIt.registerSingleton<AudioCoordinator>(AudioCoordinator());
      final cubit = AudiobookPlayerCubit(
        progressService: AudioProgressService(),
        offlineService: OfflineAudiobooksService(),
      );
      final loading = cubit.startPlaying(
        audiobookId: 1,
        tracks: [
          AudioTrack.fromJson({
            'order': 1,
            'url': 'https://example.invalid/fixture.mp3',
          }),
        ],
        title: 'Fixture',
        author: 'Fixture',
        isOffline: false,
      );
      await _closeBeforeCompletion(
        cubit,
        loading,
        () => player.stopped.completeError(StateError('player disposed')),
      );
    },
  );

  test('QuranPlayerCubit ignores a path lookup failure after close', () async {
    final player = _Player()..stopped.complete();
    getIt.registerSingleton<AudioPlayer>(player);
    getIt.registerSingleton<AudioCoordinator>(AudioCoordinator());
    final downloads = DownloadProgressCubit();
    addTearDown(downloads.close);
    final cubit = QuranPlayerCubit(downloadProgressCubit: downloads);
    final moshaf = Moshaf(
      id: 1,
      name: 'Fixture',
      server: 'https://example.invalid',
      surahTotal: 1,
      moshafType: 0,
      surahList: '1',
    );
    final reciter = Reciter(
      id: 1,
      name: 'Fixture',
      letter: '',
      moshaf: [moshaf],
    );
    final loading = cubit.startPlaying(
      moshaf: moshaf,
      reciter: reciter,
      suraNumber: 1,
      initialIndex: 0,
      jsonData: [],
    );
    // The unregistered documents-directory channel completes with an error.
    await _closeBeforeCompletion(cubit, loading, () {});
  });
}
