import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_time_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';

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
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final format = context.hudaFormat;
    // The device's own choice, which Automatic follows. The app's
    // MediaQuery already carries the setting, so read the platform.
    final device24Hour = View.of(
      context,
    ).platformDispatcher.alwaysUse24HourFormat;

    final sampleStyle = format.style(
      theme.textTheme.titleSmall!.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    );
    String sampleText(HudaTimeFormat timeFormat) => HudaClock(
      l10n,
      use24Hour: timeFormat.use24Hour(device: device24Hour),
      digits: format.digitSystem,
    ).hm(17, 30);
    // Every sample gets the widest one's width, so the titles line up and
    // long day periods (অপরাহ্ণ) aren't cut.
    final scaler = MediaQuery.textScalerOf(context);
    var sampleWidth = 56.0;
    for (final value in HudaTimeFormat.values) {
      final painter = TextPainter(
        text: TextSpan(text: sampleText(value), style: sampleStyle),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      sampleWidth = math.max(sampleWidth, painter.width.ceilToDouble() + 2);
      painter.dispose();
    }

    Widget sample(HudaTimeFormat timeFormat) {
      return SizedBox(
        width: sampleWidth,
        child: Text(
          sampleText(timeFormat),
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.fade,
          style: sampleStyle,
        ),
      );
    }

    final options = [
      (HudaTimeFormat.automatic, l10n.numeralsAutomatic),
      (HudaTimeFormat.twelveHour, l10n.prayerWidgetTwelveHour),
      (HudaTimeFormat.twentyFourHour, l10n.prayerWidgetTwentyFourHour),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (timeFormat, title)) in options.indexed) ...[
          if (i > 0) SizedBox(height: space.xs),
          HudaChoiceRow(
            key: ValueKey('settings-time-format-${timeFormat.name}'),
            title: format.localize(title),
            subtitle: timeFormat == HudaTimeFormat.automatic
                ? l10n.timeFormatAutomaticDescription
                : null,
            leading: ExcludeSemantics(child: sample(timeFormat)),
            selected: selected == timeFormat,
            onTap: () {
              if (timeFormat == selected) return;
              HudaHaptics.selection(context);
              onSelected(timeFormat);
            },
          ),
        ],
      ],
    );
  }
}
