import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/services/audio_progress_service.dart';
import 'package:huda/core/services/hijri_calendar_service.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/services/quran_audio_progress_service.dart';
import 'package:huda/core/services/quran_radio_progress_service.dart';
import 'package:huda/core/services/reading_position_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';

/// What an app-icon shortcut opens. The id is the native shortcut's type.
enum AppShortcut {
  quran,
  kahf,
  prayer,
  athkar,
  recitation,
  radio,
  audiobook,
  tasbih,
  ramadan;

  static AppShortcut? fromId(String id) => switch (id) {
    // The old quick_actions types, still on screen until first replaced.
    'action_quran' => quran,
    'action_prayer_time' => prayer,
    'action_athkar' => athkar,
    _ => values.where((s) => s.name == id).firstOrNull,
  };
}

/// Runs a shortcut tap; Home registers one (it owns the resume flows).
typedef AppShortcutOpener = void Function(AppShortcut shortcut);

/// Huda's app-icon shortcuts (long-press menu), owned natively on each
/// platform (`HudaShortcuts` in Swift and Kotlin).
///
/// Four items: continue the Quran, prayer times, athkar, and one slot that
/// resumes recent listening (or Ramadan, or Tasbih). Labels only say what
/// can't go stale: iOS rewrites them only while Huda runs, so nothing there
/// follows the clock; Android fills in the next prayer, which athkar, Friday's
/// Al-Kahf and Ramadan's iftar/sahur at each prayer, natively. What a tap
/// opens is decided at the tap ([athkarRoute], the latest reading place…).
class QuickActionsService {
  static const _channel = MethodChannel('com.aw.huda/shortcuts');

  /// Listening older than this no longer takes the slot.
  static const recentListening = Duration(days: 7);

  static bool _initialized = false;
  static AppLocalizations? _l10n;
  static Locale? _locale;
  static String? _lastSent;
  static AppLifecycleListener? _lifecycle;
  static AppShortcutOpener? _opener;
  static final _pending = <AppShortcut>[];

  static bool get _supported => Platform.isAndroid || Platform.isIOS;

  static void initialize() {
    if (_initialized || !_supported) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'pending') await _takePending();
    });
    // The menu is only reachable from outside Huda: refresh as Huda leaves,
    // when reading and listening places are final.
    _lifecycle = AppLifecycleListener(onHide: () => unawaited(sync()));
    unawaited(_takePending());
  }

  /// Called from the app's builder: picks up the app's words and language.
  static void updateLocalizedLabels(BuildContext context) {
    if (_pending.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _flush());
    }
    if (!_supported) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    final locale = Localizations.localeOf(context);
    _l10n = l10n;
    if (_locale == locale) return;
    _locale = locale;
    initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(sync()));
  }

  /// Home runs the taps; any that arrived before it are run now.
  static void attach(AppShortcutOpener opener) {
    _opener = opener;
    WidgetsBinding.instance.addPostFrameCallback((_) => _flush());
  }

  static void detach(AppShortcutOpener opener) {
    if (identical(_opener, opener)) _opener = null;
  }

  /// Opens one launcher selection after validating its external identifier.
  static void open(String id) {
    final shortcut = AppShortcut.fromId(id);
    if (shortcut == null) return;
    CrashReporter.noteLaunch(
      LaunchSource.quickAction,
      'shortcut ${shortcut.name}',
    );
    _pending.add(shortcut);
    _flush();
  }

  static void _flush() {
    final opener = _opener;
    if (opener == null || _pending.isEmpty) return;
    final taps = [..._pending];
    _pending.clear();
    for (final tap in taps) {
      opener(tap);
    }
  }

  static Future<void> _takePending() async {
    try {
      final ids = await _channel.invokeListMethod<String>('takePending');
      for (final id in ids ?? const <String>[]) {
        open(id);
      }
    } on MissingPluginException {
      // A background engine without an activity or scene.
    } on PlatformException catch (e) {
      debugPrint('Shortcuts takePending failed: $e');
    }
  }

  /// Sends the current words to the platform.
  static Future<void> sync({DateTime? now}) async {
    final l10n = _l10n;
    if (l10n == null || !_supported) return;
    try {
      final words = ShortcutWords.read(l10n, now ?? DateTime.now());
      final Object payload = Platform.isIOS
          ? words.iosItems()
          : words.androidSpec();
      final key = jsonEncode(payload);
      // Android recomposes its timed labels on every send (the prayer place
      // may have changed); iOS items only change with their words.
      if (Platform.isIOS && key == _lastSent) return;
      await _channel.invokeMethod<Object?>(
        'update',
        Platform.isIOS ? payload : key,
      );
      _lastSent = key;
    } on MissingPluginException {
      // No native side in this engine.
    } catch (e) {
      debugPrint('Shortcuts update failed: $e');
    }
  }

  /// Morning athkar from Fajr to Dhuhr, evening from Asr to Isha, else the
  /// athkar list. The same windows name the Android shortcut.
  static String athkarRoute(DailyPrayerTimes? times, DateTime now) {
    if (times == null) return AppRoute.athkar;
    bool within(DateTime? from, DateTime? to) =>
        from != null && to != null && !now.isBefore(from) && now.isBefore(to);
    if (within(
      times.fajrInstantUtc ?? times.fajr,
      times.dhuhrInstantUtc ?? times.dhuhr,
    )) {
      return AppRoute.morningAthkar;
    }
    if (within(
      times.asrInstantUtc ?? times.asr,
      times.ishaInstantUtc ?? times.isha,
    )) {
      return AppRoute.eveningAthkar;
    }
    return AppRoute.athkar;
  }

  @visibleForTesting
  static void resetForTest() {
    _lifecycle?.dispose();
    _lifecycle = null;
    _initialized = false;
    _l10n = null;
    _locale = null;
    _lastSent = null;
    _opener = null;
    _pending.clear();
  }
}

/// The recent listening that takes the slot.
enum ListeningKind { recitation, radio, audiobook }

class RecentListening {
  const RecentListening(this.kind, this.title, this.subtitle);

  final ListeningKind kind;
  final String title;
  final String subtitle;
}

/// The shortcuts' words at one moment, in the app's language and format.
class ShortcutWords {
  ShortcutWords({
    required this.l10n,
    required this.format,
    required this.language,
    required this.reading,
    required this.listening,
    required this.ramadan,
    required this.inRamadan,
  });

  factory ShortcutWords.read(AppLocalizations l10n, DateTime now) {
    final format = HudaFormat.fromSettings(l10n, getIt<CacheHelper>());
    final language = l10n.localeName.split(RegExp('[_-]')).first;
    final ramadan = ramadanWindow(now, getIt<HijriCalendarService>());
    final today = DateUtils.dateOnly(now);
    return ShortcutWords(
      l10n: l10n,
      format: format,
      language: language,
      reading: _reading(l10n, format, language),
      listening: _listening(l10n, now),
      ramadan: ramadan,
      inRamadan:
          ramadan != null &&
          !today.isBefore(ramadan.start) &&
          !today.isAfter(ramadan.end),
    );
  }

  final AppLocalizations l10n;
  final HudaFormat format;
  final String language;

  /// "Al-Mulk · Page 562", or null with nothing read yet.
  final String? reading;
  final RecentListening? listening;

  /// This Ramadan's fasting days (or the coming one's), if known.
  final DateTimeRange? ramadan;
  final bool inRamadan;

  static String? _reading(
    AppLocalizations l10n,
    HudaFormat format,
    String language,
  ) {
    final summary = getIt<ReadingPositionService>().getLastReadSummary();
    if (summary == null) return null;
    final surah = summary['surahNumber'] as int;
    final ayah = summary['ayahNumber'] as int? ?? 1;
    final String place;
    try {
      place = l10n.pageLabel(format.number(quran.getPageNumber(surah, ayah)));
    } catch (_) {
      return quran.getSurahNameLocalized(surah, language);
    }
    return '${quran.getSurahNameLocalized(surah, language)}'
        '${format.separator}$place';
  }

  static RecentListening? _listening(AppLocalizations l10n, DateTime now) {
    final candidates = <(DateTime, RecentListening)>[];
    final recitation = getIt<QuranAudioProgressService>().getLastPlayed();
    if (recitation != null) {
      candidates.add((
        recitation.updatedAt,
        RecentListening(
          ListeningKind.recitation,
          l10n.continueListening,
          recitation.reciterName,
        ),
      ));
    }
    final station = getIt<QuranRadioProgressService>().getLastStation();
    if (station != null) {
      candidates.add((
        station.updatedAt,
        RecentListening(
          ListeningKind.radio,
          l10n.continueRadio,
          station.stationName,
        ),
      ));
    }
    final book = getIt<AudioProgressService>().getLastPlayed();
    final bookTitle = book?.title;
    if (book != null && bookTitle != null && bookTitle.isNotEmpty) {
      candidates.add((
        book.updatedAt,
        RecentListening(
          ListeningKind.audiobook,
          l10n.continueListening,
          bookTitle,
        ),
      ));
    }
    final recent =
        candidates
            .where(
              (c) =>
                  now.difference(c.$1) <= QuickActionsService.recentListening,
            )
            .toList()
          ..sort((a, b) => b.$1.compareTo(a.$1));
    return recent.firstOrNull?.$2;
  }

  /// The fasting days of the Ramadan in progress or starting within two
  /// months, by the app's Hijri calendar (with the user's adjustment).
  static DateTimeRange? ramadanWindow(
    DateTime now,
    HijriCalendarService hijri,
  ) {
    final today = DateUtils.dateOnly(now);
    DateTime? start;
    for (var i = -30; i <= 60; i++) {
      final day = DateUtils.addDaysToDate(today, i);
      final h = hijri.toHijri(day);
      if (h.month != 9) {
        if (start != null) {
          return DateTimeRange(
            start: start,
            end: DateUtils.addDaysToDate(day, -1),
          );
        }
        continue;
      }
      start ??= day;
    }
    return null;
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The slot when it isn't Ramadan's: recent listening, else Tasbih.
  ({String id, String title, String? subtitle, String icon}) get _slot {
    final listening = this.listening;
    if (listening == null) {
      return (id: 'tasbih', title: l10n.tasbih, subtitle: null, icon: 'tasbih');
    }
    final id = listening.kind.name;
    return (
      id: id,
      title: listening.title,
      subtitle: listening.subtitle,
      icon: id,
    );
  }

  /// iOS: finished items, nothing that follows the clock.
  List<Map<String, String>> iosItems() {
    Map<String, String> item(
      String type,
      String title, [
      String? subtitle,
      String? icon,
    ]) => {
      'type': type,
      'title': title,
      if (subtitle != null && subtitle.isNotEmpty) 'subtitle': subtitle,
      'icon': icon ?? type,
    };
    final slot = _slot;
    return [
      reading == null
          ? item('quran', l10n.quran)
          : item('quran', l10n.continueHome, reading),
      item('prayer', l10n.prayerTimes),
      item('athkar', l10n.athkar),
      inRamadan
          ? item('ramadan', l10n.ramadan)
          : item(slot.id, slot.title, slot.subtitle, slot.icon),
    ];
  }

  /// Android: the words and templates; the native side fills in the times.
  Map<String, Object?> androidSpec() {
    Map<String, String> entry(
      String id,
      String label,
      String short, [
      String? icon,
    ]) => {'id': id, 'label': label, 'short': short, 'icon': icon ?? id};
    final slot = _slot;
    final separator = format.separator;
    final ramadan = this.ramadan;
    return {
      'language': language,
      // Launchers show either label (Samsung's menu: the short one), so the
      // live words go in both.
      'quran': entry('quran', reading ?? l10n.quran, reading ?? l10n.quran),
      'kahf': entry('kahf', l10n.suratAlKahf, l10n.suratAlKahf, 'quran'),
      'prayer': entry('prayer', l10n.prayerTimes, l10n.prayerTimes),
      'nextPrayer': l10n.shortcutNextPrayer('{prayer}', '{time}'),
      'nextPrayerShort': '{prayer} {time}',
      'athkar': entry('athkar', l10n.athkar, l10n.athkar),
      'morningAthkar': l10n.morningAthkar,
      'eveningAthkar': l10n.eveningAthkar,
      // Android has one line, so the subtitle (reciter, station, book) is
      // left to the glyph and the label.
      'slot': entry(slot.id, slot.title, slot.title, slot.icon),
      if (ramadan != null)
        'ramadan': {
          'start': _date(ramadan.start),
          'end': _date(ramadan.end),
          'iftar': '${l10n.iftarLabel}$separator{time}',
          'suhoor': '${l10n.sahurLabel}$separator{time}',
        },
      'names': {
        'fajr': l10n.fajr,
        'dhuhr': l10n.dhuhr,
        'asr': l10n.asr,
        'maghrib': l10n.maghrib,
        'isha': l10n.isha,
        'jumuah': l10n.jumuah,
      },
    };
  }
}
