import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:huda/core/services/prayer_iqamah_settings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/notifications/reminder_rule_store.dart';
import 'package:huda/core/services/prayer_country_names.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/windows_prayer_experience.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/core/theme/huda_engraving.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:synchronized/synchronized.dart';
import 'package:just_audio/just_audio.dart';

enum WindowsPrayerTaskbarStyle { iconOnly, iconNameCountdown, iconNameClock }

enum WindowsPrayerTaskbarTextColor { automatic, light, dark, appColor }

enum WindowsPrayerTaskbarTextSize { small, medium, large }

@immutable
class WindowsPrayerTaskbarPreferences {
  const WindowsPrayerTaskbarPreferences({
    this.iqamahMinutes = PrayerIqamahSettings.defaults,
    this.showTaskbarCountdown = true,
    this.startWithWindows = false,
    this.style = WindowsPrayerTaskbarStyle.iconNameCountdown,
    this.showSeconds = true,
    this.transparentBackground = true,
    this.textColor = WindowsPrayerTaskbarTextColor.automatic,
    this.textSize = WindowsPrayerTaskbarTextSize.medium,
    this.showIcon = true,
    this.confirmExit = true,
  });

  final Map<String, int> iqamahMinutes;

  /// Exit asks first, naming what would stop. Turned off here or by the
  /// dialog's "Don't ask again".
  final bool confirmExit;
  final bool showTaskbarCountdown, startWithWindows;
  final WindowsPrayerTaskbarStyle style;
  final bool showSeconds;
  final bool transparentBackground, showIcon;
  final WindowsPrayerTaskbarTextColor textColor;
  final WindowsPrayerTaskbarTextSize textSize;
  // Keep the schema-1 wire fields for older installations. The tray is now
  // part of Huda's lifecycle and can only be closed through Exit.
  bool get enabled => true;
  bool get showTrayIcon => true;

  WindowsPrayerTaskbarPreferences copyWith({
    Map<String, int>? iqamahMinutes,
    bool? showTaskbarCountdown,
    bool? startWithWindows,
    WindowsPrayerTaskbarStyle? style,
    bool? showSeconds,
    bool? transparentBackground,
    WindowsPrayerTaskbarTextColor? textColor,
    WindowsPrayerTaskbarTextSize? textSize,
    bool? showIcon,
    bool? confirmExit,
  }) => WindowsPrayerTaskbarPreferences(
    iqamahMinutes: iqamahMinutes ?? this.iqamahMinutes,
    showTaskbarCountdown: showTaskbarCountdown ?? this.showTaskbarCountdown,
    startWithWindows: startWithWindows ?? this.startWithWindows,
    style: style ?? this.style,
    showSeconds: showSeconds ?? this.showSeconds,
    transparentBackground: transparentBackground ?? this.transparentBackground,
    textColor: textColor ?? this.textColor,
    textSize: textSize ?? this.textSize,
    showIcon: showIcon ?? this.showIcon,
    confirmExit: confirmExit ?? this.confirmExit,
  );

  Map<String, Object> toMap() => {
    'iqamahMinutes': iqamahMinutes,
    'enabled': enabled,
    'showTaskbarCountdown': showTaskbarCountdown,
    'showTrayIcon': showTrayIcon,
    'startWithWindows': startWithWindows,
    'style': style.name,
    'showSeconds': showSeconds,
    'transparentBackground': transparentBackground,
    'textColor': textColor.name,
    'textSize': textSize.name,
    'showIcon': showIcon,
    'confirmExit': confirmExit,
  };

  factory WindowsPrayerTaskbarPreferences.fromMap(Map<Object?, Object?> map) =>
      WindowsPrayerTaskbarPreferences(
        iqamahMinutes: PrayerIqamahSettings.sanitize(
          map['iqamahMinutes'],
        ).toMap(),
        showTaskbarCountdown: map['showTaskbarCountdown'] != false,
        startWithWindows: map['startWithWindows'] == true,
        style: WindowsPrayerTaskbarStyle.values.firstWhere(
          (style) => style.name == map['style'],
          orElse: () => WindowsPrayerTaskbarStyle.iconNameCountdown,
        ),
        showSeconds: map['showSeconds'] != false,
        transparentBackground: map['transparentBackground'] != false,
        textColor: WindowsPrayerTaskbarTextColor.values.firstWhere(
          (color) => color.name == map['textColor'],
          orElse: () => WindowsPrayerTaskbarTextColor.automatic,
        ),
        textSize: WindowsPrayerTaskbarTextSize.values.firstWhere(
          (size) => size.name == map['textSize'],
          orElse: () => WindowsPrayerTaskbarTextSize.medium,
        ),
        showIcon: map['showIcon'] != false,
        confirmExit: map['confirmExit'] != false,
      );
}

@immutable
class WindowsPrayerTaskbarStatus {
  const WindowsPrayerTaskbarStatus({
    this.helperAvailable = false,
    this.running = false,
    this.appliedRevision = 0,
    this.taskbarPlacement = 'hidden',
    this.startupState = 'disabled',
    this.error,
    this.prayerAudioPlaying = false,
    this.prayerFocusActive = false,
    this.prayerFocusCanDismiss = true,
    this.prayerSessionId,
    this.prayerAudioSessionId,
    this.prayerAudioError,
    this.prayerQueueError,
    this.prayerToastCoverageUntilUtc,
    this.prayerExperienceVersion = 1,
  });

  final bool helperAvailable, running;
  final int appliedRevision;
  final String taskbarPlacement, startupState;
  final String? error;
  final bool prayerAudioPlaying, prayerFocusActive, prayerFocusCanDismiss;
  final String? prayerSessionId,
      prayerAudioSessionId,
      prayerAudioError,
      prayerQueueError;
  final DateTime? prayerToastCoverageUntilUtc;

  /// 3 and later: per-prayer settings and reminders before prayers.
  final int prayerExperienceVersion;
  bool get startupEnabled => startupState == 'enabled';
  bool get startupBlocked =>
      startupState == 'disabledByUser' || startupState == 'disabledByPolicy';

  factory WindowsPrayerTaskbarStatus.fromMap(Map<String, dynamic> map) =>
      WindowsPrayerTaskbarStatus(
        helperAvailable: map['helperAvailable'] == true,
        running: map['running'] == true,
        appliedRevision: (map['appliedRevision'] as num?)?.toInt() ?? 0,
        taskbarPlacement: map['taskbarPlacement'] as String? ?? 'unavailable',
        startupState: map['startupState'] as String? ?? 'unavailable',
        error: map['error'] as String?,
        prayerAudioPlaying: map['prayerAudioPlaying'] == true,
        prayerFocusActive: map['prayerFocusActive'] == true,
        prayerFocusCanDismiss: map['prayerFocusCanDismiss'] != false,
        prayerSessionId: map['prayerSessionId'] as String?,
        prayerAudioSessionId: map['prayerAudioSessionId'] as String?,
        prayerAudioError: map['prayerAudioError'] as String?,
        prayerQueueError: map['prayerQueueError'] as String?,
        prayerToastCoverageUntilUtc: DateTime.tryParse(
          map['prayerToastCoverageUntilUtc'] as String? ?? '',
        ),
        prayerExperienceVersion:
            (map['prayerExperienceVersion'] as num?)?.toInt() ?? 1,
      );
}

abstract final class WindowsPrayerTaskbarBridge {
  static const channel = MethodChannel('com.aw.huda/windows_prayer_taskbar');
  static const preferencesKey = 'windows_prayer_taskbar_preferences_v1';

  /// Set once reminders have turned on "Start with Windows", so it is never
  /// turned on again against the user's choice.
  static const reminderStartupKey = 'windows_reminder_startup_enabled_v1';
  static const experienceApplyJournalKey = 'windows_prayer_experience_apply_v1';
  static final status = ValueNotifier(const WindowsPrayerTaskbarStatus());
  static final _lock = Lock();
  static final _experienceLock = Lock();
  static final experience = ValueNotifier(const WindowsPrayerExperience());
  static DateTime? _experienceActiveFrom;
  static Map<String, Object?>? _notificationContract;
  static Future<void>? _installation;

  /// The companion's own folder (`%LOCALAPPDATA%\Huda\PrayerTaskbar`).
  static String? _storagePath;
  static CacheHelper? _cache;
  static PrayerDisplaySnapshot? _display;
  static Map<String, Object?>? _presentation;
  static WindowsPrayerTaskbarPreferences _preferences =
      const WindowsPrayerTaskbarPreferences();
  static int _revision = 0;
  static String? _published;
  static bool _displayLoadFailed = false;

  static Future<void> install({
    required Future<void> Function() openSettings,
    required Future<void> Function() openPrayerPage,
    required Future<void> Function() openQuran,
    required Future<void> Function() openAthkar,
    required Future<void> Function() openHuda,
    Future<void> Function(bool exit)? requestExit,
    CacheHelper? cacheHelper,
    Future<PrayerDisplaySnapshot?> Function()? loadDisplay,
  }) {
    if (!PlatformUtils.isWindows) return Future.value();
    return _installation ??= _install(
      openSettings,
      openPrayerPage,
      openQuran,
      openAthkar,
      openHuda,
      requestExit,
      cacheHelper ?? getIt<CacheHelper>(),
      loadDisplay,
    );
  }

  static Future<void> _install(
    Future<void> Function() openSettings,
    Future<void> Function() openPrayerPage,
    Future<void> Function() openQuran,
    Future<void> Function() openAthkar,
    Future<void> Function() openHuda,
    Future<void> Function(bool exit)? requestExit,
    CacheHelper cache,
    Future<PrayerDisplaySnapshot?> Function()? loadDisplay,
  ) async {
    _cache = cache;
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'prayerAudioStarted':
          if (getIt.isRegistered<AudioPlayer>()) {
            await getIt<AudioPlayer>().pause();
          }
        case 'openPrayerSettings':
          await openSettings();
        case 'openPrayerPage':
          await openPrayerPage();
        case 'openQuran':
          await openQuran();
        case 'openAthkar':
          await openAthkar();
        case 'openHuda':
          await openHuda();
        case 'requestExit':
          // Without a handler the native side closes at once.
          if (requestExit == null) throw MissingPluginException();
          // The question stays open after this call returns.
          unawaited(requestExit(call.arguments == true));
      }
    });
    Map<String, dynamic>? persisted;
    try {
      final bootstrap = await channel.invokeMapMethod<String, dynamic>(
        'initialize',
      );
      final raw = bootstrap?['configuration'] as String?;
      _storagePath = bootstrap?['storagePath'] as String?;
      status.value = WindowsPrayerTaskbarStatus(
        helperAvailable: bootstrap?['helperAvailable'] == true,
      );
      if (raw != null && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            persisted = decoded;
            final revision = decoded['revision'];
            if (revision is int &&
                revision > 0 &&
                revision <= 9007199254740991) {
              _revision = revision;
            }
          }
        } on FormatException {
          /* Publish a complete revision to repair the file. */
        }
      }
    } catch (error) {
      _recordError(error);
    }
    try {
      var loadedExperience = WindowsPrayerExperience.read(cache);
      final journalRaw = cache.getDataString(key: experienceApplyJournalKey);
      if (journalRaw != null) {
        Map? journal;
        try {
          journal = jsonDecode(journalRaw) as Map;
        } catch (_) {}
        final previous = WindowsPrayerExperience.tryParse(journal?['previous']);
        final intended = WindowsPrayerExperience.tryParse(journal?['intended']);
        final native = WindowsPrayerExperience.tryParse(
          persisted?['prayerExperience'],
        );
        // The exchange may have committed just before the process terminated.
        loadedExperience =
            native != null &&
                intended != null &&
                jsonEncode(native.toMap()) == jsonEncode(intended.toMap())
            ? native
            : previous ?? native ?? const WindowsPrayerExperience();
        if (!await cache.saveData(
          key: WindowsPrayerExperience.preferencesKey,
          value: jsonEncode(loadedExperience.toMap()),
        )) {
          throw StateError(
            'Interrupted prayer settings could not be recovered.',
          );
        }
        await cache.removeData(key: experienceApplyJournalKey);
      }
      if (!loadedExperience.configured &&
          persisted?['prayerExperience'] != null) {
        loadedExperience =
            WindowsPrayerExperience.tryParse(persisted!['prayerExperience']) ??
            loadedExperience;
        await cache.saveData(
          key: WindowsPrayerExperience.preferencesKey,
          value: jsonEncode(loadedExperience.toMap()),
        );
      }
      experience.value = loadedExperience;
      _experienceActiveFrom = DateTime.tryParse(
        persisted?['prayerExperienceActiveFromUtc'] as String? ?? '',
      );
      if (persisted?['notificationContract'] is Map) {
        _notificationContract = Map<String, Object?>.from(
          persisted!['notificationContract'] as Map,
        );
      }
      final cached = cache.getDataString(key: preferencesKey);
      Map? preferences;
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached);
          if (decoded is Map) preferences = decoded;
        } on FormatException {
          /* Recover preferences from the shared exchange. */
        }
      }
      if (preferences == null &&
          persisted?['schemaVersion'] == 1 &&
          persisted?['preferences'] is Map) {
        // Migrate between MSIX and Inno installations through Huda's exchange.
        preferences = persisted!['preferences'] as Map;
      }
      if (preferences != null) {
        _preferences = WindowsPrayerTaskbarPreferences.fromMap(preferences);
        await cache.saveData(
          key: preferencesKey,
          value: jsonEncode(_preferences.toMap()),
        );
      }
    } catch (error) {
      _recordError(error);
    }
    if (cache.getDataString(key: PrayerIqamahSettings.cacheKey) == null) {
      await PrayerIqamahSettings.sanitize(
        _preferences.iqamahMinutes,
      ).save(cache);
    }
    _preferences = _preferences.copyWith(
      iqamahMinutes: PrayerIqamahSettings.fromCache(cache).toMap(),
    );
    // Navigation remains available even if one persisted input needs repair.
    try {
      await channel.invokeMethod<void>('ready');
    } catch (error) {
      _recordError(error);
    }
    try {
      _display = loadDisplay != null
          ? await loadDisplay()
          : await PrayerLocationRepository(
              cacheHelper: cache,
            ).readCommittedDisplay();
    } catch (error) {
      _displayLoadFailed = true;
      _recordError(error);
    }
  }

  /// The companion's folder, once installed; null elsewhere.
  static String? get storagePath => _storagePath;

  /// The preferences as they are now, without waiting for the companion.
  static WindowsPrayerTaskbarPreferences get currentPreferences =>
      _preferences;

  static Future<WindowsPrayerTaskbarPreferences> getPreferences() async {
    await _installation;
    return _preferences;
  }

  static Future<void> setPreferences(
    WindowsPrayerTaskbarPreferences next,
  ) async {
    await _installation;
    next = next.copyWith(
      iqamahMinutes: PrayerIqamahSettings.fromCache(
        _cache ?? getIt<CacheHelper>(),
      ).toMap(),
    );
    await _lock.synchronized(() async {
      final saved = await (_cache ?? getIt<CacheHelper>()).saveData(
        key: preferencesKey,
        value: jsonEncode(next.toMap()),
      );
      if (!saved) {
        throw StateError('Windows prayer preferences could not be saved.');
      }
      final previous = _preferences;
      _preferences = next;
      try {
        await _publish(force: true, updateStartup: true);
      } catch (error) {
        // Windows did not accept the change: keep showing what is applied,
        // not a preview of a setting that never took effect.
        _preferences = previous;
        try {
          await (_cache ?? getIt<CacheHelper>()).saveData(
            key: preferencesKey,
            value: jsonEncode(previous.toMap()),
          );
        } catch (_) {}
        _recordError(error);
        rethrow;
      }
    });
  }

  static Future<void> publishIqamah(PrayerIqamahSettings settings) async {
    if (!PlatformUtils.isWindows) return;
    await _installation;
    await _lock.synchronized(() async {
      _preferences = _preferences.copyWith(iqamahMinutes: settings.toMap());
      await _publish(force: true);
    });
  }

  static Future<void> publishDisplay(PrayerDisplaySnapshot display) async {
    if (!PlatformUtils.isWindows) return;
    await _installation;
    await _lock.synchronized(() async {
      if (_display != null &&
          (_display!.location.revision > display.location.revision ||
              (_display!.location.revision == display.location.revision &&
                  _display!.revision > display.revision))) {
        return;
      }
      _display = display;
      _displayLoadFailed = false;
      try {
        await _publish();
      } catch (error) {
        _recordError(error);
      }
    });
  }

  /// Publishes the reminder rules saved in [ReminderRuleStore] so the
  /// companion renews their toasts while Huda is closed. Huda schedules the
  /// toasts itself too, so false only means renewal waits for a later publish.
  ///
  /// The first time repeating reminders exist, "Start with Windows" is turned
  /// on so renewal survives restarts. This happens once: a user who turns it
  /// off afterwards, or blocks it in Windows settings, keeps that choice.
  static Future<bool> publishReminderRules() async {
    if (!PlatformUtils.isWindows || _installation == null) return false;
    await _installation;
    return _lock.synchronized(() async {
      try {
        final cache = _cache ?? getIt<CacheHelper>();
        final repeating = ReminderRuleStore.read(
          cache,
        ).any((rule) => rule['kind'] != 'once');
        var startup = false;
        if (repeating && cache.getData(key: reminderStartupKey) != true) {
          if (!_preferences.startWithWindows) {
            final next = _preferences.copyWith(startWithWindows: true);
            startup = await cache.saveData(
              key: preferencesKey,
              value: jsonEncode(next.toMap()),
            );
            if (startup) _preferences = next;
          }
          await cache.saveData(key: reminderStartupKey, value: true);
        }
        await _publish(force: startup, updateStartup: startup);
        return true;
      } catch (error) {
        _recordError(error);
        return false;
      }
    });
  }

  static Future<void> publishNotificationContract({
    required int locationRevision,
    required int scheduleRevision,
    required String configurationSignature,
  }) async {
    if (!PlatformUtils.isWindows) return;
    await _installation;
    await _lock.synchronized(() async {
      _notificationContract = {
        'locationRevision': locationRevision,
        'scheduleRevision': scheduleRevision,
        'configurationSignature': configurationSignature,
      };
      try {
        await _publish();
      } catch (error) {
        _recordError(error);
      }
    });
  }

  static Future<void> applyExperience(
    WindowsPrayerExperience next, {
    required Future<PrayerScheduleResult> Function() reconcile,
  }) => _experienceLock.synchronized(() async {
    await _installation;
    next.validate();
    final cache = _cache ?? getIt<CacheHelper>();
    final previous = experience.value;
    final previousCutover = _experienceActiveFrom;
    final hasCompanion = status.value.helperAvailable;
    if (!hasCompanion &&
        next.enabled &&
        next.mode != WindowsPrayerReminderMode.silent) {
      throw StateError('The Windows prayer companion is unavailable.');
    }
    if (hasCompanion) await experienceCommand('suspendRenewal');
    try {
      if (!await cache.saveData(
        key: experienceApplyJournalKey,
        value: jsonEncode({
          'previous': previous.toMap(),
          'intended': next.toMap(),
        }),
      )) {
        throw StateError('Prayer settings recovery state could not be saved.');
      }
      if (!await cache.saveData(
        key: WindowsPrayerExperience.preferencesKey,
        value: jsonEncode(next.toMap()),
      )) {
        throw StateError('Prayer reminder settings could not be saved.');
      }
      final result = await reconcile();
      if (!result.isSuccess) {
        throw StateError(
          result.message ?? 'Prayer reminders could not be reconciled.',
        );
      }
      await _lock.synchronized(() async {
        experience.value = next;
        _experienceActiveFrom = DateTime.now().toUtc().add(
          const Duration(seconds: 31),
        );
        if (hasCompanion) await _publish(force: true);
      });
      await cache.removeData(key: experienceApplyJournalKey);
    } catch (_) {
      experience.value = previous;
      _experienceActiveFrom = previousCutover;
      await cache.saveData(
        key: WindowsPrayerExperience.preferencesKey,
        value: jsonEncode(previous.toMap()),
      );
      // Recover any partial toast replacement before allowing companion renewal.
      await reconcile();
      if (hasCompanion) {
        try {
          await _lock.synchronized(() => _publish(force: true));
          await cache.removeData(key: experienceApplyJournalKey);
        } catch (error) {
          _recordError(error);
        }
      } else {
        await cache.removeData(key: experienceApplyJournalKey);
      }
      rethrow;
    } finally {
      if (hasCompanion) {
        try {
          await experienceCommand('resumeRenewal');
        } catch (error) {
          _recordError(error);
        }
      }
    }
  });

  static Future<WindowsPrayerTaskbarStatus> experienceCommand(
    String command, {
    String? sessionId,
    String? prayer,
    WindowsPrayerExperience? settings,
    double? volume,
  }) async {
    final raw = await channel
        .invokeMethod<String>('experienceCommand', {
          'json': jsonEncode({
            'command': command,
            if (sessionId != null) 'sessionId': sessionId,
            if (prayer != null) 'prayer': prayer,
            if (settings != null) 'settings': settings.toMap(),
            if (volume != null) 'volume': volume,
          }),
        })
        .timeout(const Duration(seconds: 10));
    final map = jsonDecode(raw!) as Map<String, dynamic>;
    if (map['error'] != null && map['helperAvailable'] != true) {
      throw StateError(map['error'] as String);
    }
    final updated = WindowsPrayerTaskbarStatus.fromMap(map);
    status.value = updated;
    return updated;
  }

  static Future<void> syncPresentation(
    AppLocalizations l10n, {
    required Color primaryColor,
    required ThemeMode themeMode,
    required bool use24HourClock,
    required DigitSystem digits,
    AppColorTheme? colorTheme,
    HudaDetails? details,
    bool pureBlack = false,
    String fontFamily = AppFonts.amiri,
  }) async {
    if (!PlatformUtils.isWindows) return;
    await _installation;
    unawaited(
      _publishEngravings().catchError((Object error) {
        debugPrint('Windows prayer engravings failed: $error');
      }),
    );
    await _lock.synchronized(() async {
      _presentation = presentationPayload(
        l10n,
        primaryColor: primaryColor,
        themeMode: themeMode,
        use24HourClock: use24HourClock,
        fontFamily: fontFamily,
        digits: digits,
        palette: colorTheme == null
            ? null
            : {
                'light': paletteTokens(
                  colorTheme,
                  Brightness.light,
                  details: details,
                ),
                'dark': paletteTokens(
                  colorTheme,
                  Brightness.dark,
                  details: details,
                  pureBlack: pureBlack,
                ),
              },
      );
      try {
        await _publish();
      } catch (error) {
        _recordError(error);
      }
    });
  }

  /// The Numerals setting on the wire: "arabic" is Arabic-Indic and
  /// "easternArabic" the Urdu digits, the names older companions know.
  static String digitSystemToken(DigitSystem digits) => switch (digits) {
    DigitSystem.western => 'western',
    DigitSystem.arabicIndic => 'arabic',
    DigitSystem.urdu => 'easternArabic',
    DigitSystem.bengali => 'bengali',
  };

  /// The flyout and Focus engrave the day's pattern, as the app's surfaces
  /// do. The lattices live in Dart, so each is rendered once per size as a
  /// white mask (2x) into the companion's folder, `engravings/pattern@reach.png`,
  /// and tinted there: 58 for the flyout, 150 for Focus. Files, not the pipe:
  /// they're large and change only with this version.
  static const _engravingVersion = 1;
  static const _engravingReaches = [58, 150];
  static bool _engravingsPublished = false;

  static Future<void> _publishEngravings() async {
    final root = _storagePath;
    if (_engravingsPublished || root == null || root.isEmpty) return;
    _engravingsPublished = true;
    final folder = Directory('$root${Platform.pathSeparator}engravings');
    final stamp = File('${folder.path}${Platform.pathSeparator}version');
    if (await stamp.exists() &&
        (await stamp.readAsString()).trim() == '$_engravingVersion') {
      return;
    }
    await folder.create(recursive: true);
    const scale = 2.0;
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
        if (bytes == null) continue;
        final name = '${pattern.name}@$reach.png';
        final temporary = File(
          '${folder.path}${Platform.pathSeparator}$name.tmp',
        );
        await temporary.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
        await temporary.rename('${folder.path}${Platform.pathSeparator}$name');
      }
    }
    await stamp.writeAsString('$_engravingVersion', flush: true);
  }

  /// The Lantern tokens the flyout and Focus are drawn with.
  static Map<String, Object> paletteTokens(
    AppColorTheme colorTheme,
    Brightness brightness, {
    HudaDetails? details,
    bool pureBlack = false,
  }) {
    final theme = HudaTheme.build(
      colorTheme: colorTheme,
      details: details,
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

  static Map<String, Object?> presentationPayload(
    AppLocalizations l10n, {
    required Color primaryColor,
    required ThemeMode themeMode,
    required bool use24HourClock,
    DigitSystem digits = DigitSystem.western,
    String fontFamily = AppFonts.amiri,
    Map<String, Object>? palette,
  }) => {
    'locale': l10n.localeName,
    'rtl': const ['ar', 'ur'].contains(l10n.localeName.split('_').first),
    'themeMode': themeMode.name,
    'primaryColor': primaryColor.toARGB32(),
    // Names every companion accepts; one from an earlier launch may still be
    // running and rejects a value it doesn't know.
    'numerals': switch (digits) {
      DigitSystem.arabicIndic => 'arabic',
      DigitSystem.urdu => 'easternArabic',
      DigitSystem.western || DigitSystem.bengali => 'western',
    },
    // The full choice, Bengali included; older companions ignore it.
    'digitSystem': digitSystemToken(digits),
    'use24HourClock': use24HourClock,
    'fontFamily': AppFonts.sanitize(fontFamily),
    // The user's palette, light and dark; older companions ignore it.
    'palette': ?palette,
    'strings': {
      'prayerTimes': l10n.prayerTimes,
      'prayerSettings': l10n.macPrayerMenuSettings,
      'openHuda': l10n.windowsPrayerOpenHuda,
      'quran': l10n.quran,
      'athkar': l10n.athkar,
      'quitHuda': l10n.exitDialog,
      'needsSetup': l10n.macPrayerMenuNeedsSetup,
      'verifyLocation': l10n.macPrayerMenuVerifyLocation,
      'calendarUnavailable': l10n.windowsPrayerCalendarUnavailable,
      'noNextPrayer': l10n.windowsPrayerNoNextPrayer,
      'fajr': l10n.fajr,
      'sunrise': l10n.prayerSunriseLabel,
      'dhuhr': l10n.dhuhr,
      'asr': l10n.asr,
      'maghrib': l10n.maghrib,
      'isha': l10n.isha,
      // Friday's Dhuhr; the native side picks it by date.
      'jumuah': l10n.jumuah,
      // Huda's own day periods, never the culture's.
      'am': l10n.timeAm,
      'pm': l10n.timePm,
      'timeWithPeriod': l10n.timeWithPeriod('{time}', '{period}'),
      // The almanac (flyout, taskbar text and Focus), as on the Mac.
      'nextPrayer': l10n.nextPrayer,
      'now': l10n.macPrayerMenuNow,
      'nameCountdown': l10n.macPrayerMenuNameCountdown('{prayer}', '{time}'),
      'nameElapsed': l10n.macPrayerMenuNameElapsed('{prayer}', '{time}'),
      'hourUnit': l10n.macPrayerMenuHourShort,
      'minuteUnit': l10n.macPrayerMenuMinuteShort,
      'secondUnit': l10n.macPrayerMenuSecondShort,
      'until': l10n.macPrayerMenuUntil('{prayer}', '{time}'),
      'since': l10n.macPrayerMenuSince('{prayer}', '{time}'),
      'untilIqamah': l10n.macPrayerMenuUntilIqamah('{prayer}', '{time}'),
      'arrived': l10n.macPrayerMenuArrived('{prayer}', '{time}'),
      'adhanPlaying': l10n.macPrayerMenuAdhanPlaying('{prayer}'),
      'stop': l10n.macPrayerMenuStop,
      'openSettings': l10n.macPrayerMenuOpenSettings,
      'attention': l10n.macPrayerMenuAttention,
      'emergencyExit': l10n.macPrayerEmergencyExit,
      // An-Nisa 4:103, always in Arabic.
      'verse': l10n.macPrayerVerse,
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
      'prayerStopAdhan': l10n.windowsPrayerStopAdhan,
      'prayerDismissFocus': l10n.windowsPrayerDismissFocus,
      'prayerFocusMessage': l10n.windowsPrayerFocusMessage,
      'prayerFocusMode': l10n.windowsPrayerFocusMode,
      'prayerFocusVerseReference': l10n.windowsPrayerFocusVerseReference,
      'prayerFocusTimeRemaining': l10n.windowsPrayerFocusTimeRemaining,
      'prayerFocusExitHint': l10n.windowsPrayerFocusExitHint,
      'prayerFocusLockedHint': l10n.windowsPrayerFocusLockedHint,
      'prayerNotificationTitle': l10n.notificationPrayerTimeTitle('{prayer}'),
      'prayerNotificationBody': l10n.notificationPrayerTimeBody('{prayer}'),
      'prayerAdvanceBody': l10n.iosPrayerAdvanceBody('{prayer}', '{minutes}'),
      'prayerNextNotification': l10n.windowsPrayerNextNotification(
        '{prayer}',
        '{duration}',
      ),
    },
  };

  static Map<String, Object?> configurationPayload({
    required int revision,
    required WindowsPrayerTaskbarPreferences preferences,
    required Map<String, Object?> presentation,
    PrayerDisplaySnapshot? display,
    DateTime? publishedAtUtc,
    WindowsPrayerExperience? prayerExperience,
    DateTime? prayerExperienceActiveFromUtc,
    Map<String, Object?>? notificationContract,
  }) {
    final location = display?.location;
    final params = display == null
        ? null
        : PrayerTimesCalculator.buildParameters(
            methodToken: display.method,
            countryCode: location!.countryCode ?? '',
            madhab: PrayerTimesCalculator.madhabFromToken(display.madhab),
            highLatitudeRule: PrayerTimesCalculator.highLatitudeRuleFromToken(
              display.highLatitude,
            ),
            customAngles: display.angles,
          );
    // Explicit keys are the wire contract; enum names are local implementation details.
    final highLatitude = switch (display?.highLatitude) {
      'middleOfTheNight' => 'middle_of_night',
      'seventhOfTheNight' => 'seventh_of_night',
      'twilightAngle' => 'twilight_angle',
      'none' => 'none',
      _ => 'automatic',
    };
    final locale = presentation['locale'] as String;
    return {
      'schemaVersion': 1,
      'revision': revision,
      'publishedAtUtc': (publishedAtUtc ?? DateTime.now())
          .toUtc()
          .toIso8601String(),
      'preferences': preferences.toMap(),
      'presentation': presentation,
      if (prayerExperience != null)
        'prayerExperience': prayerExperience.toMap(),
      if (prayerExperienceActiveFromUtc != null)
        'prayerExperienceActiveFromUtc': prayerExperienceActiveFromUtc
            .toUtc()
            .toIso8601String(),
      if (notificationContract != null)
        'notificationContract': notificationContract,
      'location': location == null
          ? null
          : {
              'revision': location.revision,
              'latitude': location.latitude,
              'longitude': location.longitude,
              'altitude': 0,
              'timeZoneId': location.timeZoneId,
              'countryCode': location.countryCode ?? '',
              'mode': location.mode.name,
              'verified': !display!.provisional,
              'verificationReasons': location.verificationReasons,
              'locality': location.locality,
              'countryName':
                  PrayerCountryNames.localized(location.countryCode, locale) ??
                  location.countryName,
            },
      'calculation': display == null
          ? null
          : {
              'methodChoice': display.method,
              'methodKey': PrayerTimesCalculator.resolveMethod(
                display.method,
                location!.countryCode ?? '',
              ).key,
              'madhab': display.madhab == 'hanafi' ? 'hanafi' : 'shafi',
              'highLatitudeRule': highLatitude,
              'fajrAngle': params!.fajrAngle,
              'maghribIsInterval': params.maghribIsInterval,
              'maghribValue': params.maghribValue,
              'ishaIsInterval': params.ishaIsInterval,
              'ishaValue': params.ishaValue,
              'manualOffsets': PrayerTimesCalculator.sanitizeOffsets(
                display.offsets,
              ),
            },
    };
  }

  static Future<void> _publish({
    bool force = false,
    bool updateStartup = false,
  }) async {
    final presentation = _presentation;
    if (presentation == null) return;
    if (_displayLoadFailed && _display == null) {
      throw StateError('The saved prayer configuration could not be loaded.');
    }
    final content = configurationPayload(
      revision: 1,
      preferences: _preferences,
      presentation: presentation,
      display: _display,
      publishedAtUtc: DateTime.utc(2000),
      prayerExperience: experience.value,
      prayerExperienceActiveFromUtc: _experienceActiveFrom,
      notificationContract: _notificationContract,
    );
    // Repeating reminders whose toasts the companion keeps topped up.
    content['reminderRules'] = [
      for (final rule
          in _cache == null
              ? const <Map<String, Object?>>[]
              : ReminderRuleStore.read(_cache!))
        if (rule['kind'] != 'once') rule,
    ];
    final fingerprint = jsonEncode(content);
    if (!force && _published == fingerprint) return;
    _revision = PrayerDisplaySnapshot.nextRevision(_revision);
    content['revision'] = _revision;
    content['publishedAtUtc'] = DateTime.now().toUtc().toIso8601String();
    final raw = await channel.invokeMethod<String>('publishConfiguration', {
      'json': jsonEncode(content),
      'revision': _revision,
      'enabled': _preferences.enabled,
      'startWithWindows': _preferences.enabled && _preferences.startWithWindows,
      'updateStartup': updateStartup || _published == null,
    });
    final applied = WindowsPrayerTaskbarStatus.fromMap(
      jsonDecode(raw!) as Map<String, dynamic>,
    );
    status.value = applied;
    if (applied.error != null ||
        (_preferences.enabled &&
            (!applied.running || applied.appliedRevision != _revision))) {
      throw StateError(
        applied.error ?? 'The countdown has not applied the saved revision.',
      );
    }
    _published = fingerprint;
  }

  static Future<void> refreshStatus() async {
    if (!PlatformUtils.isWindows) return;
    await _installation;
    try {
      final raw = await channel.invokeMethod<String>('getStatus');
      final refreshed = WindowsPrayerTaskbarStatus.fromMap(
        jsonDecode(raw!) as Map<String, dynamic>,
      );
      status.value = refreshed;
      if (_preferences.enabled &&
          (!refreshed.running || refreshed.appliedRevision < _revision)) {
        _recordError(
          StateError('The countdown has not applied the saved revision.'),
        );
      }
    } catch (error) {
      _recordError(error);
    }
  }

  /// Stops the companion (taskbar, tray, Focus and the adhan) until Huda
  /// opens again. Scheduled prayer notifications stay.
  static Future<void> stopCompanion() =>
      channel.invokeMethod<void>('stopCompanion');

  /// Closes Huda without asking again.
  static Future<void> closeWindow() => channel.invokeMethod<void>('close');

  /// Hides Huda's window; opening Huda again shows it.
  static Future<void> hideWindow() => channel.invokeMethod<void>('hide');

  /// Brings Huda's window back and to the front.
  static Future<void> showWindow() => channel.invokeMethod<void>('show');

  static Future<void> openStartupSettings() =>
      channel.invokeMethod<void>('openStartupSettings');

  static void _recordError(Object error) {
    final current = status.value;
    status.value = WindowsPrayerTaskbarStatus(
      helperAvailable: current.helperAvailable,
      running: current.running,
      appliedRevision: current.appliedRevision,
      taskbarPlacement: current.taskbarPlacement,
      startupState: current.startupState,
      error: error.toString(),
      prayerAudioPlaying: current.prayerAudioPlaying,
      prayerFocusActive: current.prayerFocusActive,
      prayerFocusCanDismiss: current.prayerFocusCanDismiss,
      prayerSessionId: current.prayerSessionId,
      prayerAudioSessionId: current.prayerAudioSessionId,
      prayerAudioError: current.prayerAudioError,
      prayerQueueError: current.prayerQueueError,
      prayerToastCoverageUntilUtc: current.prayerToastCoverageUntilUtc,
    );
  }

  @visibleForTesting
  static void resetForTesting({CacheHelper? cacheHelper}) {
    _installation = null;
    _cache = cacheHelper;
    _display = null;
    _presentation = null;
    _revision = 0;
    _published = null;
    _displayLoadFailed = false;
    experience.value = const WindowsPrayerExperience();
    _experienceActiveFrom = null;
    _notificationContract = null;
    _preferences = const WindowsPrayerTaskbarPreferences();
    status.value = const WindowsPrayerTaskbarStatus();
    channel.setMethodCallHandler(null);
  }
}
