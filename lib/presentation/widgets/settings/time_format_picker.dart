import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_time_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/settings/settings_choice_cells.dart';

/// Settings › Numbers and time › Time format: each choice shows 5:30 PM its
/// own way, in the chosen digits.
class TimeFormatPicker extends StatelessWidget {
  const TimeFormatPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final HudaTimeFormat selected;
  final ValueChanged<HudaTimeFormat> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final format = context.hudaFormat;
    // The device's own choice, which Automatic follows. The app's
    // MediaQuery already carries the setting, so read the platform.
    final device24Hour = View.of(context)
        .platformDispatcher
        .alwaysUse24HourFormat;

    SettingsChoiceCell cell(HudaTimeFormat timeFormat, String label) =>
        SettingsChoiceCell(
          key: ValueKey('settings-time-format-${timeFormat.name}'),
          sample: HudaClock(
            l10n,
            use24Hour: timeFormat.use24Hour(device: device24Hour),
            digits: format.digitSystem,
          ).hm(17, 30),
          sampleStyle: format.style(
            theme.textTheme.titleMedium!.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          label: format.localize(label),
          description: timeFormat == HudaTimeFormat.automatic
              ? l10n.timeFormatAutomaticDescription
              : null,
          selected: selected == timeFormat,
          onTap: () => onSelected(timeFormat),
        );

    return SettingsChoiceCells([
      cell(HudaTimeFormat.automatic, l10n.numeralsAutomatic),
      cell(HudaTimeFormat.twelveHour, l10n.prayerWidgetTwelveHour),
      cell(HudaTimeFormat.twentyFourHour, l10n.prayerWidgetTwentyFourHour),
    ]);
  }
}
