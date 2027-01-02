import 'dart:async';

import 'package:huda/core/services/prayer_iqamah_settings.dart';
import 'package:huda/core/services/prayer_iqamah_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:huda/core/diagnostics/nav_observer.dart';
import 'package:huda/core/notifications/notification_taps.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/routes/page_router.dart';
import 'package:huda/core/services/quick_actions_service.dart';
import 'package:huda/core/services/mac_prayer_menu_bridge.dart';
import 'package:huda/core/services/linux_prayer_tray_bridge.dart';
import 'package:huda/core/services/linux_prayer_notification_gateway.dart';
import 'package:huda/core/services/mac_prayer_bridge.dart';
import 'package:huda/core/services/ios_fold_bridge.dart';
import 'package:huda/core/theme/huda_text_scale.dart';
import 'package:huda/core/services/ios_prayer_bridge.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/windows_prayer_taskbar_bridge.dart';
import 'package:huda/core/services/desktop_prayer_settings_navigation.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_location_monitor.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/widget_deep_link_handler.dart';
import 'package:huda/core/services/native_alarm_look.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/services/gemini_service.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/cubit/rating/rating_cubit.dart';
import 'package:huda/cubit/miqaat_lock/miqaat_lock_cubit.dart';
import 'package:huda/cubit/quran_player/quran_player_cubit.dart';
import 'package:huda/cubit/quran_player/download_progress_cubit.dart';
import 'package:huda/cubit/quran_player/player_bar_cubit.dart';
import 'package:huda/cubit/audiobook_player/audiobook_player_cubit.dart';
import 'package:huda/cubit/audiobook_player/audiobook_bar_cubit.dart';
import 'package:huda/core/services/audio_progress_service.dart';
import 'package:huda/core/services/android_prayer_notification_state_service.dart';
import 'package:huda_notifications/huda_notifications.dart';
import 'package:huda/data/services/offline_audiobooks_service.dart';
import 'package:huda/cubit/quran_radio/quran_radio_cubit.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/chat/chat_cubit.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/presentation/widgets/windows_exit/windows_exit_dialog.dart';
import 'package:huda/presentation/widgets/home/windows_tray_glyphs.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/data/api/radio_services.dart';
import 'package:huda/data/repository/radio_repository.dart';
import 'package:huda/data/repository/chat_history_repository.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/presentation/widgets/living_light/download_light.dart';
import 'package:huda/presentation/widgets/living_light/light_routes.dart';
import 'package:huda/presentation/widgets/living_light/light_source.dart';
import 'package:huda/presentation/widgets/living_light/living_light.dart';
import 'package:huda/presentation/widgets/living_light/recitation_light.dart';
import 'package:huda/presentation/widgets/living_light/video_light.dart';
import 'package:just_audio/just_audio.dart' show AudioPlayer;
import 'package:huda/presentation/widgets/share/video/ui/video_job_view.dart'
    show canMakeVideos;

class App extends StatefulWidget {
  const App({super.key, required this.initialRoute});

  final String initialRoute;

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  State<App> createState() => _AppState();
}

/// Everything the light at the foot of the page can show.
List<LightSource> _lightSources(BuildContext context) => [
  if (canMakeVideos) VideoLight(),
  DownloadLight(
    packs: [
      if (!kIsWeb)
        for (final pack in MushafPack.values)
          getIt<MushafPackService>(instanceName: pack.name),
    ],
  ),
  RecitationLight(
    player: getIt<AudioPlayer>(),
    coordinator: getIt<AudioCoordinator>(),
    quran: context.read<QuranPlayerCubit>(),
    quranBar: context.read<PlayerBarCubit>(),
    audiobook: context.read<AudiobookPlayerCubit>(),
    audiobookBar: context.read<AudiobookBarCubit>(),
    radio: context.read<QuranRadioCubit>(),
  ),
];

class _AppState extends State<App> {
  final _navObserver = DiagnosticsNavigatorObserver();

  @override
  void initState() {
    super.initState();
    WidgetDeepLinkHandler.start();
    unawaited(NotificationTaps.install());
    // Video renders killed with the app are reported as unfinished, and
    // old or shared outputs are deleted (off the first frame).
    if (!kIsWeb && defaultTargetPlatform != TargetPlatform.linux) {
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted) unawaited(VideoRenderJobs.instance.restore());
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && HudaPrayerNotifications.isSupported) {
        unawaited(
          getIt<AndroidPrayerNotificationStateService>()
              .initialize()
              .catchError((Object error) {
                debugPrint(
                  'Android prayer state initialization failed: $error',
                );
              }),
        );
      }
    });
    unawaited(MacPrayerMenuBridge.install(openSettings: _openPrayerSettings));
    final linuxTray = LinuxPrayerTrayBridge.install(
      openSettings: _openPrayerSettings,
    );
    unawaited(linuxTray);
    unawaited(
      LinuxPrayerNotificationGateway.install(
        getIt<AudioCoordinator>(),
      ).catchError((Object error) {
        debugPrint('Linux prayer experience initialization failed: $error');
      }),
    );
    unawaited(
      IOSPrayerBridge.install(
        getIt<AudioCoordinator>(),
        openPrayerTimes: () => _openPrayerPage(openSettings: false),
      ).catchError((Object error) {
        debugPrint('iOS prayer service initialization failed: $error');
      }),
    );
    unawaited(
      MacPrayerBridge.install(getIt<AudioCoordinator>()).catchError((
        Object error,
      ) {
        debugPrint('macOS prayer service initialization failed: $error');
      }),
    );
    final windowsTaskbar = WindowsPrayerTaskbarBridge.install(
      openSettings: _openPrayerSettings,
      openPrayerPage: () => _openPrayerPage(openSettings: false),
      openQuran: () => _openDesktopPage(AppRoute.homeQuran),
      openAthkar: () => _openDesktopPage(AppRoute.athkar),
      openHuda: () => _openDesktopPage(AppRoute.home),
      requestExit: (exit) =>
          WindowsExitConfirmation.request(exit, navigatorKey: App.navigatorKey),
    );
    unawaited(windowsTaskbar);
    if (PlatformUtils.isWindows) {
      unawaited(
        windowsTaskbar
            .then(
              (_) => WindowsTrayGlyphs.publish(
                WindowsPrayerTaskbarBridge.storagePath,
              ),
            )
            .catchError((Object error) {
              debugPrint('Windows tray glyphs failed: $error');
            }),
      );
    }
    unawaited(
      Future.wait([linuxTray, windowsTaskbar])
          .then((_) {
            return PrayerIqamahSync.publish(
              PrayerIqamahSettings.fromCache(getIt<CacheHelper>()),
            );
          })
          .catchError((Object error) {
            debugPrint('Iqamah display sync failed: $error');
          }),
    );
  }

  Future<void> _openPrayerSettings() async {
    if (DesktopPrayerSettingsNavigation.openOnCurrentPage()) return;
    await _openPrayerPage(openSettings: true);
  }

  Future<void> _openPrayerPage({required bool openSettings}) async {
    await _openDesktopPage(AppRoute.prayerTimes, arguments: openSettings);
  }

  Future<void> _openDesktopPage(String page, {Object? arguments}) async {
    final navigator = App.navigatorKey.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openDesktopPage(page, arguments: arguments));
      });
      return;
    }
    navigator.pushNamedAndRemoveUntil(
      page,
      (route) => page != AppRoute.home && route.isFirst,
      arguments: arguments,
    );
  }

  @override
  void dispose() {
    WidgetDeepLinkHandler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ThemeCubit()),
        BlocProvider(create: (_) => LocalizationCubit()),
        BlocProvider(create: (_) => NotificationsCubit()),
        BlocProvider(create: (_) => RatingCubit()),
        BlocProvider(
          lazy: false,
          create: (_) => ChatCubit(
            GeminiService(dio: getIt()),
            getIt<ChatHistoryRepository>(),
          )..initialize(),
        ),
        BlocProvider(
          create: (_) => PrayerTimesCubit(
            getIt<CacheHelper>(),
            notificationScheduler: getIt<PrayerNotificationScheduler>(),
            locationRepository: getIt<PrayerLocationRepository>(),
            locationMonitor: getIt<PrayerLocationMonitor>(),
          ),
        ),
        BlocProvider<MiqaatLockCubit>.value(value: getIt<MiqaatLockCubit>()),
        BlocProvider(create: (_) => DownloadProgressCubit()),
        BlocProvider(
          create: (context) => QuranPlayerCubit(
            downloadProgressCubit: context.read<DownloadProgressCubit>(),
          ),
        ),
        BlocProvider(create: (_) => PlayerBarCubit()),
        BlocProvider(create: (_) => AudiobookBarCubit()),
        BlocProvider(
          create: (_) => AudiobookPlayerCubit(
            progressService: getIt<AudioProgressService>(),
            offlineService: getIt<OfflineAudiobooksService>(),
          ),
        ),
        BlocProvider(
          create: (_) =>
              QuranRadioCubit(RadioRepository(radioServices: RadioServices())),
        ),
      ],
      child: _PrayerLocationLifecycle(
        child: BlocBuilder<ThemeCubit, ThemeState>(
          builder: (context, themeState) {
            return BlocBuilder<LocalizationCubit, LocalizationState>(
              builder: (context, localizationState) {
                return MaterialApp(
                  navigatorKey: App.navigatorKey,
                  navigatorObservers: [_navObserver, LightRoutes.observer],
                  debugShowCheckedModeBanner: false,
                  initialRoute: widget.initialRoute,
                  themeMode: themeState.themeMode,
                  theme: HudaTheme.build(
                    colorTheme: themeState.colorTheme,
                    brightness: Brightness.light,
                    fontFamily: themeState.fontFamily,
                  ),
                  darkTheme: HudaTheme.build(
                    colorTheme: themeState.colorTheme,
                    brightness: Brightness.dark,
                    fontFamily: themeState.fontFamily,
                    pureBlack: themeState.pureBlack,
                  ),
                  themeAnimationStyle: HudaTheme.changeAnimation(context),
                  locale: localizationState.locale,
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  supportedLocales: LocalizationCubit.supportedLocales,
                  localeResolutionCallback: (locale, supportedLocales) {
                    if (locale != null) {
                      for (var supportedLocale in supportedLocales) {
                        if (supportedLocale.languageCode ==
                            locale.languageCode) {
                          return supportedLocale;
                        }
                      }
                    }
                    return const Locale('en', '');
                  },
                  onGenerateRoute: PageRouter().generateRoute,
                  builder: (context, child) {
                    QuickActionsService.updateLocalizedLabels(context);
                    final effectiveTextScale =
                        MediaQuery.textScalerOf(context).scale(14) /
                        14 *
                        themeState.textScaleFactor;
                    final palette = AppColors.getColorScheme(
                      themeState.colorTheme,
                    );
                    final nativeTint =
                        Theme.of(context).brightness == Brightness.dark
                        ? palette.accent
                        : palette.primary;
                    final menuL10n = AppLocalizations.of(context);
                    // The iOS alarm alert is always night, like the
                    // Android alarm screen: the dark Lantern tokens.
                    final alarmLantern = WidgetLanternTokens.of(
                      themeState.colorTheme,
                      Brightness.dark,
                    );
                    // Time format (Settings): resolved here once, and the
                    // MediaQuery below carries it to Material widgets.
                    final use24HourClock = themeState.timeFormat.use24Hour(
                      device: MediaQuery.alwaysUse24HourFormatOf(context),
                    );
                    if (menuL10n != null) {
                      final numerals = getIt<CacheHelper>().getDataString(
                        key: 'prayerWidgetNumerals',
                      );
                      unawaited(
                        LinuxPrayerTrayBridge.syncPresentation(
                          menuL10n,
                          themeMode: themeState.themeMode,
                          colorTheme: themeState.colorTheme,
                          fontFamily: themeState.fontFamily,
                          textScale: effectiveTextScale,
                          use24HourClock: use24HourClock,
                          numerals:
                              numerals == 'arabic' ||
                                  (numerals == 'auto' &&
                                      menuL10n.localeName.startsWith('ar'))
                              ? 'arabic'
                              : 'western',
                        ),
                      );
                      unawaited(
                        IOSPrayerBridge.syncPresentation(
                          menuL10n,
                          alarmTint: alarmLantern.gilt.toARGB32(),
                          alarmInk: alarmLantern.chrome.toARGB32(),
                          use24Hour: use24HourClock,
                          digits: themeState.numerals.resolve(
                            menuL10n.localeName.split('_').first,
                          ),
                        ).catchError((Object error) {
                          debugPrint('iOS prayer presentation failed: $error');
                        }),
                      );
                      // The alarm screen, the Miqaat lock screen and the
                      // iOS shield speak the app's language and Numerals;
                      // sent only when something changed.
                      unawaited(NativeAlarmLook.publish());
                      unawaited(
                        WindowsPrayerTaskbarBridge.syncPresentation(
                          menuL10n,
                          primaryColor: nativeTint,
                          themeMode: themeState.themeMode,
                          fontFamily: themeState.fontFamily,
                          use24HourClock: use24HourClock,
                          digits: themeState.numerals.resolve(
                            menuL10n.localeName.split('_').first,
                          ),
                          colorTheme: themeState.colorTheme,
                          pureBlack: themeState.pureBlack,
                        ),
                      );
                      unawaited(
                        MacPrayerMenuBridge.syncPresentation(
                          menuL10n,
                          primaryColor: nativeTint,
                          colorTheme: themeState.colorTheme,
                          pureBlack: themeState.pureBlack,
                        ),
                      );
                      unawaited(
                        MacPrayerBridge.syncPresentation(
                          menuL10n,
                          primaryColor: nativeTint.toARGB32(),
                          themeMode: themeState.themeMode.name,
                          use24HourClock: use24HourClock,
                          fontFamily: themeState.fontFamily,
                          textScale: effectiveTextScale,
                          numerals: MacPrayerBridge.numeralsToken(
                            themeState.numerals.resolve(
                              menuL10n.localeName.split('_').first,
                            ),
                          ),
                        ).catchError((Object error) {
                          debugPrint(
                            'macOS prayer presentation failed: $error',
                          );
                        }),
                      );
                    }
                    return HudaNumeralsScope(
                      numerals: themeState.numerals,
                      timeFormat: themeState.timeFormat,
                      use24HourClock: use24HourClock,
                      child: MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          alwaysUse24HourFormat: use24HourClock,
                          textScaler: CombinedTextScaler(
                            device: MediaQuery.textScalerOf(context),
                            factor: themeState.textScaleFactor.isFinite
                                ? themeState.textScaleFactor.clamp(0.5, 2.0)
                                : 1.0,
                          ),
                        ),
                        child: IOSFoldDisplayFeatures(
                          // What still goes on stays reachable everywhere.
                          child: LivingLight(
                            navigatorKey: App.navigatorKey,
                            sources: _lightSources,
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PrayerLocationLifecycle extends StatefulWidget {
  const _PrayerLocationLifecycle({required this.child});

  final Widget child;

  @override
  State<_PrayerLocationLifecycle> createState() =>
      _PrayerLocationLifecycleState();
}

class _PrayerLocationLifecycleState extends State<_PrayerLocationLifecycle>
    with WidgetsBindingObserver {
  Timer? _foregroundValidationTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final cubit = context.read<PrayerTimesCubit>();
        final monitor = getIt<PrayerLocationMonitor>();
        unawaited(
          monitor.start(
            mode: cubit.locationMode,
            onForegroundPosition: cubit.submitForegroundPosition,
            onNativeCandidate: cubit.consumeQueuedNativeLocationCandidate,
            onSystemChange: (reason) async {
              await cubit.consumeQueuedNativeLocationCandidate();
              await cubit.refreshAutomaticLocationIfNeeded(force: true);
              await cubit.refreshNotificationSchedule();
            },
          ),
        );
        unawaited(cubit.consumeQueuedNativeLocationCandidate());
        unawaited(cubit.refreshAutomaticLocationIfNeeded());
      }
    });
    _foregroundValidationTimer = Timer.periodic(const Duration(minutes: 30), (
      _,
    ) {
      if (mounted) {
        context.read<PrayerTimesCubit>().refreshAutomaticLocationIfNeeded();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final cubit = context.read<PrayerTimesCubit>();
      unawaited(getIt<PrayerLocationMonitor>().setForegroundActive(true));
      unawaited(cubit.consumeQueuedNativeLocationCandidate());
      unawaited(getIt<PrayerLocationMonitor>().sync(cubit.locationMode));
      unawaited(cubit.refreshAutomaticLocationIfNeeded());
    } else {
      unawaited(getIt<PrayerLocationMonitor>().setForegroundActive(false));
    }
  }

  @override
  void dispose() {
    _foregroundValidationTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(getIt<PrayerLocationMonitor>().dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
