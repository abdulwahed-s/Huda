import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/crash_reporter.dart';
import 'package:huda/core/services/crash_reporting_consent.dart';
import 'package:huda/core/services/home_preferences_service.dart';
import 'package:huda/core/services/linux_prayer_tray_bridge.dart'
    show linuxPrayerPanelSupported;
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/prayer_alerts/prayer_alerts.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/presentation/widgets/notifications/notification_access_controller.dart';
import 'package:package_info_plus/package_info_plus.dart';

typedef OnboardingAccessFactory =
    NotificationAccessController Function(
      NotificationsCubit cubit,
      Future<void> Function() onAccessGained,
    );

@immutable
class OnboardingEnvironment {
  const OnboardingEnvironment({
    required this.cache,
    required this.homePreferences,
    required this.appVersion,
    required this.onWifi,
    required this.downloadMushaf,
    required this.setCrashConsent,
    required this.createAccess,
    this.isFoss = false,
    this.isAndroid = false,
    this.canOpenSettings = true,
    this.showPrayerPanel = false,
    this.alerts,
  });

  factory OnboardingEnvironment.live() => OnboardingEnvironment(
    cache: getIt<CacheHelper>(),
    homePreferences: getIt<HomePreferencesService>(),
    isFoss: CrashReportingConsent.requiresExplicitConsent,
    isAndroid: PlatformUtils.isAndroid,
    canOpenSettings: !PlatformUtils.isLinux,
    showPrayerPanel: PlatformUtils.isLinux && linuxPrayerPanelSupported(),
    appVersion: () async => (await PackageInfo.fromPlatform()).version,
    onWifi: () async {
      final links = await Connectivity().checkConnectivity();
      return links.contains(ConnectivityResult.wifi) ||
          links.contains(ConnectivityResult.ethernet);
    },
    downloadMushaf: (pack) {
      final service = getIt<MushafPackService>(instanceName: _instance(pack));
      unawaited(
        service.downloadAndInstall().catchError(
          (Object error) => debugPrint('Mushaf download failed: $error'),
        ),
      );
    },
    setCrashConsent: CrashReporter.setFossConsent,
    createAccess: (cubit, onAccessGained) => NotificationAccessController(
      cubit: cubit,
      onAccessGained: onAccessGained,
      announceGranted: false,
    ),
    alerts: () => PrayerAlerts.shared,
  );

  static String _instance(MushafPack pack) => switch (pack) {
    MushafPack.hafs => 'hafs',
    MushafPack.tajweed => 'tajweed',
    MushafPack.indopak => 'indopak',
  };

  final CacheHelper cache;
  final HomePreferencesService homePreferences;

  final bool isFoss;

  final bool isAndroid;

  final bool canOpenSettings;

  final bool showPrayerPanel;

  final Future<String> Function() appVersion;

  final Future<bool> Function() onWifi;

  final void Function(MushafPack pack) downloadMushaf;

  final Future<void> Function(bool allowed) setCrashConsent;
  final OnboardingAccessFactory createAccess;

  final PrayerAlertController<Object?> Function()? alerts;

  bool mushafInstalled(MushafPack pack) =>
      cache.getData(key: pack.cacheKey) == true;
}
