import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

/// Settings › Color theme › Details: what the logo, small titles, icons and
/// lines are made of. The sheet names the chosen one.
class DetailsPicker extends StatelessWidget {
  const DetailsPicker({
    super.key,
    required this.theme,
    required this.selected,
    required this.onSelected,
  });

  final AppColorTheme theme;
  final HudaDetails selected;
  final ValueChanged<HudaDetails> onSelected;

  static String nameOf(HudaDetails details, AppLocalizations l10n) =>
      switch (details) {
        HudaDetails.own => l10n.detailsMyColor,
        HudaDetails.gold => l10n.goldTheme,
        HudaDetails.silver => l10n.silverTheme,
        HudaDetails.rose => l10n.detailsRoseGold,
        HudaDetails.copper => l10n.detailsCopper,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        for (final details in HudaDetails.values)
          Expanded(
            child: _Metal(
              key: ValueKey('settings-details-${details.name}'),
              name: nameOf(details, l10n),
              tone: HudaTheme.giltFor(
                AppColors.getColorScheme(theme),
                details,
                dark: true,
              ),
              selected: details == selected,
              onTap: () {
                if (details == selected) return;
                HudaHaptics.selection(context);
                onSelected(details);
              },
            ),
          ),
      ],
    );
  }
}

class _Metal extends StatelessWidget {
  const _Metal({
    super.key,
    required this.name,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final Color tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final duration = tokens.motion.of(context, tokens.motion.short);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: name,
      onTap: onTap,
      excludeSemantics: true,
      child: HudaPressable(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(tokens.radius.md),
          child: Tooltip(
            message: name,
            excludeFromSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Center(
                child: AnimatedContainer(
                  duration: duration,
                  width: 44,
                  height: 44,
                  padding: EdgeInsets.all(selected ? 3 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? scheme.primary : scheme.outlineVariant,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: AnimatedContainer(
                    duration: duration,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color.lerp(tone, Colors.white, 0.28)!,
                          Color.lerp(tone, Colors.black, 0.22)!,
                        ],
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: duration,
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              key: ValueKey('check'),
                              size: 20,
                              color: Color(0xFF1B1A17),
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
