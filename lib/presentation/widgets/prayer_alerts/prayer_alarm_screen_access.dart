import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/prayer_alerts/android_prayer_alert_platform.dart';
import 'package:huda/core/services/prayer_alerts/prayer_alerts.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/prayer_alerts/prayer_alert_sheet.dart';
import 'package:huda/presentation/widgets/prayer_alerts/prayer_alert_widgets.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_palette.dart';
import 'package:huda_notifications/huda_notifications.dart';

class PrayerAlarmScreenAccess extends StatelessWidget {
  const PrayerAlarmScreenAccess({
    super.key,
    required this.settings,
    this.prayer,
  });

  final PrayerAlertSettings settings;
  final String? prayer;

  @override
  Widget build(BuildContext context) {
    final platform = PrayerAlertScope.of(context).controller.platform;
    if (platform is! AndroidPrayerAlertPlatform || !settings.enabled) {
      return const SizedBox.shrink();
    }
    final usesScreen = settings.prayers.entries.any((entry) {
      if (prayer != null && entry.key != prayer) return false;
      final alert = entry.value;
      final screen =
          alert.tuning['alarmScreenEnabled'] as bool? ??
          settings.toggles['alarmScreenEnabled'] ??
          false;
      return screen &&
          (alert.style == PrayerAlertStyle.full ||
              alert.style == PrayerAlertStyle.short);
    });
    if (!usesScreen) return const SizedBox.shrink();

    final host = platform.state.platform.host;
    return _AccessRow(key: ObjectKey(host), host: host);
  }
}

class _AccessRow extends StatefulWidget {
  const _AccessRow({super.key, required this.host});

  final PrayerHostApi host;

  @override
  State<_AccessRow> createState() => _AccessRowState();
}

class _AccessRowState extends State<_AccessRow> {
  late Future<CapabilityData> _capabilities;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _capabilities = widget.host.getCapabilities();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        setState(() => _capabilities = widget.host.getCapabilities());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    try {
      await widget.host.openSettings('fullScreen');
    } catch (_) {
      if (!mounted) return;
      showHudaToast(
        context,
        kind: HudaToastKind.failed,
        message: AppLocalizations.of(context)!.somethingWentWrong,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CapabilityData>(
      future: _capabilities,
      builder: (context, snapshot) {
        if (snapshot.data?.fullScreen != false) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context)!;
        return PrayerSettingRow(
          key: const ValueKey('prayer-alarm-screen-access'),
          icon: Icons.lock_clock_outlined,
          title: l10n.openSettings,
          subtitle: l10n.prayerAlertAlarmScreenPermission,
          subtitleColor: PrayerPalette.of(context).warning,
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: _openSettings,
        );
      },
    );
  }
}
