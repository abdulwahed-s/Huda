import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/desktop_quit_state.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/windows_prayer_experience.dart';
import 'package:huda/core/services/windows_prayer_taskbar_bridge.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_dialog.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/share/video/ui/huda_slate.dart';
import 'package:just_audio/just_audio.dart';

/// Something that stops when Huda closes, in the order the dialog lists it.
enum WindowsExitLoss {
  focus,
  adhan,
  notifications,
  taskbar,
  quran,
  radio,
  audiobook,
  audio,
  downloads,
  video,
}

/// What closing would stop. [exit] is the tray's Exit, which stops everything.
/// Otherwise the window's close button: the companion keeps prayers going, and
/// a video (with any downloads) carries on without the window, so only the
/// app's own audio, and downloads when no video is being made, stop.
@visibleForTesting
List<WindowsExitLoss> windowsExitLosses({
  required bool exit,
  required WindowsPrayerExperience experience,
  required DesktopQuitState state,
  DateTime? notificationsUntil,
}) {
  final losses = <WindowsExitLoss>[];
  if (exit) {
    final prayers = [
      for (final key in windowsPrayerKeys) experience.forPrayer(key),
    ].where((prayer) => prayer.configured && prayer.enabled).toList();
    if (prayers.any((p) => p.mode == WindowsPrayerReminderMode.focus)) {
      losses.add(WindowsExitLoss.focus);
    }
    if (prayers.any((p) => p.playsAudio)) losses.add(WindowsExitLoss.adhan);
    // Scheduled toasts outlive the companion, up to the date it covered.
    if (notificationsUntil != null) losses.add(WindowsExitLoss.notifications);
    losses.add(WindowsExitLoss.taskbar);
  }
  switch (state.audio) {
    case 'quran':
      losses.add(WindowsExitLoss.quran);
    case 'radio':
      losses.add(WindowsExitLoss.radio);
    case 'audiobook':
      losses.add(WindowsExitLoss.audiobook);
    case final String _:
      losses.add(WindowsExitLoss.audio);
  }
  if (state.downloads && (exit || !state.video)) {
    losses.add(WindowsExitLoss.downloads);
  }
  if (state.video && exit) losses.add(WindowsExitLoss.video);
  return losses;
}

/// Windows has no quit confirmation of its own, so Huda asks in Flutter, as
/// macOS does natively: the native side holds the close until this answers.
abstract final class WindowsExitConfirmation {
  static bool _asking = false;

  /// The window was closed while a video was being made.
  static bool _inBackground = false;
  static AppLifecycleListener? _shown;

  static Future<void> request(
    bool exit, {
    required GlobalKey<NavigatorState> navigatorKey,
  }) async {
    // A second Exit or close while the question is open: it's already in front.
    if (_asking) return;
    _asking = true;
    try {
      final preferences = WindowsPrayerTaskbarBridge.currentPreferences;
      // The close button asks only when something would stop.
      if (preferences.confirmExit && (exit || _closeStopsSomething())) {
        WindowsExitAnswer? answer;
        try {
          answer = await _ask(exit, navigatorKey);
        } on _CannotAsk {
          // Never leave a window that can't be closed.
          answer = const WindowsExitAnswer(dontAskAgain: false);
        }
        if (answer == null) return;
        if (answer.dontAskAgain) {
          try {
            await WindowsPrayerTaskbarBridge.setPreferences(
              preferences.copyWith(confirmExit: false),
            ).timeout(const Duration(seconds: 3));
          } catch (error) {
            debugPrint('Windows exit preference was not saved: $error');
          }
        }
      }
      if (exit) {
        try {
          await WindowsPrayerTaskbarBridge.stopCompanion();
        } catch (error) {
          // Still exit: the user asked to, and the next launch restarts it.
          debugPrint('Windows prayer companion did not stop: $error');
        }
      }
      if (!exit && DesktopQuitState.read().video) {
        await _finishInBackground();
      } else {
        await WindowsPrayerTaskbarBridge.closeWindow();
      }
    } finally {
      _asking = false;
    }
  }

  /// Hides the window, lets the videos finish, then closes Huda. Opening Huda
  /// meanwhile brings the window back and keeps it open.
  static Future<void> _finishInBackground() async {
    if (getIt.isRegistered<AudioPlayer>() && getIt<AudioPlayer>().playing) {
      await getIt<AudioPlayer>().pause();
    }
    _shown ??= AppLifecycleListener(onShow: () => _inBackground = false);
    await WindowsPrayerTaskbarBridge.hideWindow();
    if (_inBackground) return;
    _inBackground = true;
    unawaited(_closeWhenDone());
  }

  static Future<void> _closeWhenDone() async {
    // Idle this long, the "ready" notification has reached Windows.
    const settle = 5;
    var idle = 0;
    while (_inBackground) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final state = DesktopQuitState.read();
      idle = state.video || state.downloads ? 0 : idle + 1;
      if (_inBackground && idle >= settle) {
        _inBackground = false;
        await WindowsPrayerTaskbarBridge.closeWindow();
      }
    }
  }

  static bool _closeStopsSomething() => windowsExitLosses(
    exit: false,
    experience: WindowsPrayerTaskbarBridge.experience.value,
    state: DesktopQuitState.read(),
  ).isNotEmpty;

  /// Shows the question. Null when the user keeps Huda open.
  static Future<WindowsExitAnswer?> _ask(
    bool exit,
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    final BuildContext context;
    final DateTime? notificationsUntil;
    final List<WindowsExitLoss> losses;
    try {
      if (exit) {
        await WindowsPrayerTaskbarBridge.refreshStatus().timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
      }
      final until =
          WindowsPrayerTaskbarBridge.status.value.prayerToastCoverageUntilUtc;
      notificationsUntil = until != null && until.isAfter(DateTime.now())
          ? until
          : null;
      losses = windowsExitLosses(
        exit: exit,
        experience: WindowsPrayerTaskbarBridge.experience.value,
        state: DesktopQuitState.read(),
        notificationsUntil: notificationsUntil,
      );
      final found = await _context(navigatorKey);
      if (found == null || !found.mounted) throw const _CannotAsk();
      context = found;
      await WindowsPrayerTaskbarBridge.showWindow();
    } on _CannotAsk {
      rethrow;
    } catch (error) {
      debugPrint('Windows exit question failed: $error');
      throw const _CannotAsk();
    }
    if (!context.mounted) throw const _CannotAsk();
    return showHudaDialog<WindowsExitAnswer>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      routeSettings: const RouteSettings(name: '/windowsExit'),
      builder: (_) => WindowsExitDialog(
        exit: exit,
        losses: losses,
        notificationsUntil: notificationsUntil,
      ),
    );
  }

  /// Exit can start Huda, so the first screen may not be built yet.
  static Future<BuildContext?> _context(
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    for (var frame = 0; frame < 600; frame++) {
      final context = navigatorKey.currentState?.overlay?.context;
      if (context != null) return context;
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    return null;
  }
}

/// The question can't be shown, so the close goes ahead.
class _CannotAsk implements Exception {
  const _CannotAsk();
}

class WindowsExitAnswer {
  const WindowsExitAnswer({required this.dontAskAgain});
  final bool dontAskAgain;
}

class WindowsExitDialog extends StatefulWidget {
  const WindowsExitDialog({
    super.key,
    required this.exit,
    required this.losses,
    this.notificationsUntil,
  });

  final bool exit;
  final List<WindowsExitLoss> losses;
  final DateTime? notificationsUntil;

  @override
  State<WindowsExitDialog> createState() => _WindowsExitDialogState();
}

class _WindowsExitDialogState extends State<WindowsExitDialog> {
  bool _dontAskAgain = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final format = context.hudaFormat;
    final rows = [
      for (final loss in widget.losses)
        _LossRow(icon: _icon(loss), text: _text(loss, l10n, format)),
    ];
    return AlertDialog(
      scrollable: true,
      icon: HudaLamp(
        size: 56,
        child: Icon(
          widget.exit ? Icons.power_settings_new_rounded : Icons.close_rounded,
          color: tokens.gilt,
          size: 26,
        ),
      ),
      title: Text(widget.exit ? l10n.windowsExitTitle : l10n.windowsCloseTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: HudaEyebrow(l10n.windowsExitIntro)),
            SizedBox(height: tokens.space.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: tokens.radius.control,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: tokens.space.xxs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: tokens.space.md + 28 + tokens.space.sm,
                          color: scheme.outlineVariant,
                        ),
                      rows[i],
                    ],
                  ],
                ),
              ),
            ),
            if (!widget.exit) ...[
              SizedBox(height: tokens.space.sm),
              Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  SizedBox(width: tokens.space.xs),
                  Expanded(
                    child: Text(
                      l10n.windowsCloseKeepsPrayers,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: tokens.space.xs),
            InkWell(
              borderRadius: tokens.radius.control,
              onTap: () => setState(() => _dontAskAgain = !_dontAskAgain),
              child: Row(
                children: [
                  Checkbox(
                    value: _dontAskAgain,
                    onChanged: (value) =>
                        setState(() => _dontAskAgain = value ?? false),
                  ),
                  Expanded(
                    child: Text(
                      l10n.macPrayerQuitDontAsk,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(WindowsExitAnswer(dontAskAgain: _dontAskAgain)),
          child: Text(
            widget.exit ? l10n.windowsExitConfirm : l10n.windowsCloseConfirm,
          ),
        ),
      ],
    );
  }

  /// Null for a video, which has Huda's own slate.
  static IconData? _icon(WindowsExitLoss loss) => switch (loss) {
    WindowsExitLoss.focus => Icons.center_focus_strong_rounded,
    WindowsExitLoss.adhan => Icons.volume_up_rounded,
    WindowsExitLoss.notifications => Icons.notifications_active_outlined,
    WindowsExitLoss.taskbar => Icons.timer_outlined,
    WindowsExitLoss.quran => Icons.menu_book_rounded,
    WindowsExitLoss.radio => Icons.radio_rounded,
    WindowsExitLoss.audiobook => Icons.headphones_rounded,
    WindowsExitLoss.audio => Icons.music_note_rounded,
    WindowsExitLoss.downloads => Icons.downloading_rounded,
    WindowsExitLoss.video => null,
  };

  String _text(
    WindowsExitLoss loss,
    AppLocalizations l10n,
    HudaFormat format,
  ) => switch (loss) {
    WindowsExitLoss.focus => l10n.macPrayerQuitFocus,
    WindowsExitLoss.adhan => l10n.macPrayerQuitAdhan,
    WindowsExitLoss.notifications => l10n.macPrayerQuitNotifications(
      // A year ahead, the same day without its year would read as today.
      format.date(
        widget.notificationsUntil!.toLocal(),
        widget.notificationsUntil!.toLocal().year == DateTime.now().year
            ? 'MMMMEEEEd'
            : 'yMMMMEEEEd',
      ),
    ),
    WindowsExitLoss.taskbar => l10n.windowsExitTaskbar,
    WindowsExitLoss.quran => l10n.macPrayerQuitQuran,
    WindowsExitLoss.radio => l10n.macPrayerQuitRadio,
    WindowsExitLoss.audiobook => l10n.macPrayerQuitAudiobook,
    WindowsExitLoss.audio => l10n.macPrayerQuitAudio,
    WindowsExitLoss.downloads => l10n.macPrayerQuitDownloads,
    WindowsExitLoss.video => l10n.windowsExitVideo,
  };
}

class _LossRow extends StatelessWidget {
  const _LossRow({required this.icon, required this.text});

  final IconData? icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.space.md,
        vertical: tokens.space.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: icon == null
                ? HudaSlate(size: 16, color: scheme.primary)
                : Icon(icon, size: 16, color: scheme.primary),
          ),
          SizedBox(width: tokens.space.sm),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
