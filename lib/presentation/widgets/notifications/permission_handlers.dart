import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/notifications/notification_permissions.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/notifications/permission_explainer_sheet.dart';

class PermissionHandlers {
  static final ValueNotifier<int> accessSettingsChanges = ValueNotifier(0);

  static void _notifyAccessSettingsChanged() {
    accessSettingsChanges.value++;
  }

  static void _showToast(
    BuildContext context, {
    required String message,
    required HudaToastKind kind,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showHudaToast(
      context,
      message: message,
      kind: kind,
      actionLabel: actionLabel,
      onAction: actionLabel == null ? null : (onAction ?? () {}),
      // Time to read the way to Settings and reach it.
      duration: Duration(seconds: actionLabel == null ? 4 : 6),
    );
  }

  static Future<bool> requestNotificationPermission(
    BuildContext context, {
    bool explain = true,
    bool announceGranted = true,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    var state = await NotificationPermissions.state();
    if (!context.mounted) return false;
    if (state == NotificationPermissionState.granted ||
        state == NotificationPermissionState.provisional) {
      _notifyAccessSettingsChanged();
      return true;
    }

    if (state == NotificationPermissionState.promptable) {
      if (explain &&
          !await showPermissionExplainer(
            context,
            icon: Icons.notifications_active_outlined,
            title: l10n.permissionExplainerNotificationsTitle,
            message: l10n.permissionExplainerNotificationsMessage,
          )) {
        return false;
      }
      final granted = await NotificationPermissions.request();
      _notifyAccessSettingsChanged();
      if (!context.mounted) return granted;
      if (granted) {
        if (announceGranted) {
          _showToast(
            context,
            message: l10n.notificationsEnabled,
            kind: HudaToastKind.done,
          );
        }
        return true;
      }
      state = await NotificationPermissions.state();
      if (!context.mounted) return false;
    }

    _showToast(
      context,
      message: l10n.enableNotificationsSettings,
      kind: HudaToastKind.failed,
      actionLabel: state == NotificationPermissionState.settingsOnly
          ? l10n.openSettings
          : null,
      onAction: () async {
        await NotificationPermissions.openSettings();
        _notifyAccessSettingsChanged();
      },
    );
    return false;
  }

  static Future<bool> requestBatteryOptimization(
    BuildContext context, {
    bool announceGranted = true,
  }) async {
    final cubit = context.read<NotificationsCubit>();
    final granted = await cubit.requestBatteryOptimizationExemption();
    _notifyAccessSettingsChanged();

    if (context.mounted && (announceGranted || !granted)) {
      _showToast(
        context,
        message: granted
            ? AppLocalizations.of(context)!.batteryOptimizationExemptionGranted
            : AppLocalizations.of(context)!.batteryOptimizationExemptionDenied,
        kind: granted ? HudaToastKind.done : HudaToastKind.failed,
      );
    }
    return granted;
  }

  static Future<bool> requestExactAlarmsPermission(BuildContext context) async {
    final cubit = context.read<NotificationsCubit>();
    final granted = await cubit.requestExactAlarmsPermission();
    _notifyAccessSettingsChanged();
    return granted;
  }
}
