import 'dart:io' show ProcessInfo;
import 'dart:ui' as ui;

import '../layout/fold.dart';
import 'app_state.dart';
import 'live_state.dart';

abstract final class RuntimeSnapshot {
  static Map<String, Object?> collect({
    String? lifecycle,
    PreferenceReader? preferences,
    int? rssKb,
  }) {
    final life = lifecycle ?? LiveState.lifecycle;
    final runtime = <String, Object?>{
      'uptime_ms': LiveState.uptimeMs,
      'cold_start':
          LiveState.uptimeMs < LiveState.coldStartWindow.inMilliseconds,
      'launch_source': LiveState.launchSource,
      if (life != null) 'foreground': life == 'resumed',
      if (life != null) 'lifecycle': life,
    };
    try {
      final dispatcher = ui.PlatformDispatcher.instance;
      runtime['locales'] = [
        for (final locale in dispatcher.locales.take(4)) locale.toLanguageTag(),
      ];
      runtime['text_scale'] = dispatcher.textScaleFactor;
      runtime['brightness'] = dispatcher.platformBrightness.name;
      final features = dispatcher.accessibilityFeatures;
      runtime['a11y'] = <String, Object?>{
        'bold_text': features.boldText,
        'reduce_motion': features.disableAnimations,
        'high_contrast': features.highContrast,
        'screen_reader': features.accessibleNavigation,
      };
      final fold = _fold(dispatcher);
      if (fold != null) runtime['fold'] = fold;
    } catch (_) {}
    if (preferences != null) {
      final locale = AppStateSnapshot.appLocale(preferences);
      if (locale != null) {
        runtime['app_locale'] = locale;
        runtime['rtl'] = AppStateSnapshot.isRtl(locale);
      }
    }
    int? rss = rssKb;
    if (rss == null) {
      try {
        rss = ProcessInfo.currentRss ~/ 1024;
      } catch (_) {}
    }
    runtime['memory'] = <String, Object?>{
      'low_memory': LiveState.lowMemory,
      'pressure_events': LiveState.memoryPressureCount,
      if (rss != null) 'rss_kb': rss,
    };
    if (LiveState.network != null) runtime['network'] = LiveState.network;
    runtime['boot_phase'] = LiveState.bootPhase;
    return runtime;
  }

  static String? _fold(ui.PlatformDispatcher dispatcher) {
    final view = dispatcher.views.firstOrNull;
    if (view == null) return null;
    final info = FoldInfo.fromFeatures(view.displayFeatures, view.physicalSize);
    if (!info.hasFold) return 'none';
    if (info.isBook) return 'book';
    if (info.isTabletop) return 'tabletop';
    return 'flat';
  }
}
