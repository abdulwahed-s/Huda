import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/screens/app.dart';

class QuickActionsService {
  static const QuickActions _quickActions = QuickActions();
  static const _androidActions = MethodChannel('com.aw.huda/quick_actions');

  static const String _quranAction = 'action_quran';
  static const String _prayerTimeAction = 'action_prayer_time';
  static const String _athkarAction = 'action_athkar';
  static const String _androidNoActivityError =
      'quick_action_getlaunchaction_no_activity';

  static Future<void>? _initializing;
  static bool _initialized = false;
  static Locale? _lastShortcutLocale;
  static final _pendingRoutes = <String>[];

  static void initialize() {
    if (!Platform.isAndroid && !Platform.isIOS) return;

    _initializing ??= _initialize();
    unawaited(_initializing);
  }

  static Future<void> _initialize() async {
    try {
      if (Platform.isAndroid) {
        _androidActions.setMethodCallHandler((call) async {
          if (call.method == 'pending') await _takeAndroidActions();
        });
      }
      await _quickActions.initialize((String shortcutType) {
        if (Platform.isAndroid) {
          unawaited(_takeAndroidActions());
        } else {
          open(shortcutType);
        }
      });
      if (Platform.isAndroid) await _takeAndroidActions();
      _initialized = true;
    } on PlatformException catch (e) {
      if (_isAndroidNoActivityError(e)) {
        debugPrint('QuickActions initialize skipped: ${e.code}');
      } else {
        debugPrint('QuickActions initialize failed: $e');
      }
    } catch (e) {
      debugPrint('QuickActions initialize failed: $e');
    } finally {
      if (!_initialized) {
        _initializing = null;
      }
    }
  }

  static void updateLocalizedLabels(BuildContext context) {
    if (_pendingRoutes.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingRoutes());
    }

    if (!Platform.isAndroid && !Platform.isIOS) return;

    final localizations = AppLocalizations.of(context);
    if (localizations == null) return;

    final locale = Localizations.localeOf(context);
    if (_lastShortcutLocale == locale) return;

    initialize();

    unawaited(
      _setShortcutItems(locale, <ShortcutItem>[
        ShortcutItem(
          type: _quranAction,
          localizedTitle: localizations.quran,
          icon: Platform.isAndroid ? 'quranicon' : 'QuranIcon',
        ),
        ShortcutItem(
          type: _prayerTimeAction,
          localizedTitle: localizations.prayerTimes,
          icon: Platform.isAndroid ? 'prayertimeicon' : 'PrayerTimeIcon',
        ),
        ShortcutItem(
          type: _athkarAction,
          localizedTitle: localizations.athkar,
          icon: Platform.isAndroid ? 'athkaricon' : 'AthkarIcon',
        ),
      ]),
    );
  }

  static Future<void> _setShortcutItems(
    Locale locale,
    List<ShortcutItem> items,
  ) async {
    try {
      await _quickActions.setShortcutItems(items);
      _lastShortcutLocale = locale;
    } catch (e) {
      debugPrint('QuickActions setShortcutItems skipped: $e');
    }
  }

  static bool _isAndroidNoActivityError(PlatformException error) {
    return Platform.isAndroid && error.code == _androidNoActivityError;
  }

  // Both plugin callbacks can signal the same Android intent. MainActivity
  // returns each selection once, in the order the launcher delivered it.
  static Future<void> _takeAndroidActions() async {
    try {
      final actions = await _androidActions.invokeListMethod<String>(
        'takePending',
      );
      for (final action in actions ?? const <String>[]) {
        open(action);
      }
    } on MissingPluginException {
      // A background audio engine may still be waiting for an activity.
    } on PlatformException catch (e) {
      debugPrint('QuickActions takePending failed: $e');
    }
  }

  /// Opens one launcher selection after validating its external identifier.
  static void open(String shortcutType) {
    final route = switch (shortcutType) {
      _quranAction => AppRoute.homeQuran,
      _prayerTimeAction => AppRoute.prayerTimes,
      _athkarAction => AppRoute.athkar,
      _ => null,
    };
    if (route == null) return;
    CrashReporter.noteLaunch(
      LaunchSource.quickAction,
      'quick action $route',
    );
    _pendingRoutes.add(route);
    _openPendingRoutes();
  }

  static void _openPendingRoutes() {
    final navigator = App.navigatorKey.currentState;
    if (navigator == null) return;
    for (final route in _pendingRoutes) {
      unawaited(navigator.pushNamed(route));
    }
    _pendingRoutes.clear();
  }
}
