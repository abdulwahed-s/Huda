import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';

/// A small piece of Home above the color and number choices, so each change
/// shows before the sheet closes: the logo and the real next prayer. Without
/// prayer times it shows the day and the clock, never a made-up prayer.
class SettingsLookBand extends StatelessWidget {
  const SettingsLookBand({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ExcludeSemantics(
      child: BlocBuilder<PrayerTimesCubit, PrayerTimesState>(
        builder: (context, state) {
          Widget today() {
            final now = HomeClock.now();
            return _Band(
              title: context.hudaFormat.weekday(now),
              line: context.hudaFormat.time(now),
            );
          }

          if (state is! PrayerTimesLoaded) return today();
          return HomeNextPrayerBuilder(
            state: state,
            builder: (context, next) => next == null
                ? today()
                : _Band(
                    title: next.started
                        ? l10n.prayerHeroStarted
                        : l10n.nextPrayer,
                    name: next.name,
                    line: next.tomorrow
                        ? l10n.remindersNextTomorrow(next.time)
                        : next.time,
                  ),
          );
        },
      ),
    );
  }
}

class _Band extends StatelessWidget {
  const _Band({required this.title, this.name, required this.line});

  final String title;
  final String? name;
  final String line;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final eyebrow = context.type.eyebrow;
    return Container(
      constraints: const BoxConstraints(minHeight: 88),
      padding: EdgeInsets.symmetric(horizontal: space.lg, vertical: space.md),
      decoration: BoxDecoration(
        gradient: tokens.bandGradient,
        borderRadius: BorderRadius.circular(tokens.radius.lg),
      ),
      child: Row(
        children: [
          const HomeLogo(height: 36),
          SizedBox(width: space.lg),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: context.capitals(title),
                    style: eyebrow.copyWith(color: tokens.gilt),
                    children: [
                      if (name case final name?) ...[
                        const TextSpan(text: ' · '),
                        TextSpan(
                          text: context.capitals(name),
                          style: TextStyle(color: tokens.onChrome),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  line,
                  style: context.hudaFormat.style(
                    Theme.of(context).textTheme.titleMedium!
                        .copyWith(color: tokens.onChrome),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
