import 'package:flutter/material.dart';
import 'package:huda/core/services/desktop_quit_state.dart';
import 'package:huda/core/services/windows_prayer_experience.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_dialog.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';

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
}

/// What closing would stop. [exit] is the tray's Exit, which also stops the
/// companion; otherwise the window's close button, after which the companion
/// keeps prayers going and only the app's own audio and downloads stop.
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
  if (state.downloads) losses.add(WindowsExitLoss.downloads);
  return losses;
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

  static IconData _icon(WindowsExitLoss loss) => switch (loss) {
    WindowsExitLoss.focus => Icons.center_focus_strong_rounded,
    WindowsExitLoss.adhan => Icons.volume_up_rounded,
    WindowsExitLoss.notifications => Icons.notifications_active_outlined,
    WindowsExitLoss.taskbar => Icons.timer_outlined,
    WindowsExitLoss.quran => Icons.menu_book_rounded,
    WindowsExitLoss.radio => Icons.radio_rounded,
    WindowsExitLoss.audiobook => Icons.headphones_rounded,
    WindowsExitLoss.audio => Icons.music_note_rounded,
    WindowsExitLoss.downloads => Icons.downloading_rounded,
  };

  String _text(
    WindowsExitLoss loss,
    AppLocalizations l10n,
    HudaFormat format,
  ) => switch (loss) {
    WindowsExitLoss.focus => l10n.macPrayerQuitFocus,
    WindowsExitLoss.adhan => l10n.macPrayerQuitAdhan,
    WindowsExitLoss.notifications => l10n.macPrayerQuitNotifications(
      format.date(widget.notificationsUntil!.toLocal(), 'MMMMEEEEd'),
    ),
    WindowsExitLoss.taskbar => l10n.windowsExitTaskbar,
    WindowsExitLoss.quran => l10n.macPrayerQuitQuran,
    WindowsExitLoss.radio => l10n.macPrayerQuitRadio,
    WindowsExitLoss.audiobook => l10n.macPrayerQuitAudiobook,
    WindowsExitLoss.audio => l10n.macPrayerQuitAudio,
    WindowsExitLoss.downloads => l10n.macPrayerQuitDownloads,
  };
}

class _LossRow extends StatelessWidget {
  const _LossRow({required this.icon, required this.text});

  final IconData icon;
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
            child: Icon(icon, size: 16, color: scheme.primary),
          ),
          SizedBox(width: tokens.space.sm),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
