import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/slider_semantics.dart';
import 'package:huda/presentation/widgets/settings/settings_layout.dart';

class TextSizeControl extends StatelessWidget {
  const TextSizeControl({super.key});

  static const double _min = 0.5;
  static const double _max = 2.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scale = context.select<ThemeCubit, double>(
      (cubit) => cubit.state.textScaleFactor,
    );
    final value = context.hudaFormat.percent(scale);
    final isDefault = (scale - 1).abs() < 0.001;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SettingsLabel(
          l10n.textSize,
          value: value,
          valueKey: const ValueKey('settings-text-size-value'),
          // Keeps its room, so the slider stays under the finger.
          action: Visibility(
            visible: !isDefault,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: TextButton(
              key: const ValueKey('settings-text-size-reset'),
              onPressed: () {
                HudaHaptics.light(context);
                context.read<ThemeCubit>().setTextScaleFactor(1.0);
              },
              child: Text(l10n.reset),
            ),
          ),
        ),
        Row(
          children: [
            ExcludeSemantics(
              child: Text(
                'A',
                textDirection: TextDirection.ltr,
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
            ),
            Expanded(
              child: SliderSemantics(
                child: Slider(
                  key: const ValueKey('settings-text-size'),
                  value: scale.clamp(_min, _max),
                  min: _min,
                  max: _max,
                  divisions: 30,
                  label: value,
                  semanticFormatterCallback: context.hudaFormat.percent,
                  onChanged: (next) {
                    HudaHaptics.selection(context);
                    context.read<ThemeCubit>().setTextScaleFactor(next);
                  },
                ),
              ),
            ),
            ExcludeSemantics(
              child: Text(
                'A',
                textDirection: TextDirection.ltr,
                style: theme.textTheme.titleLarge?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
