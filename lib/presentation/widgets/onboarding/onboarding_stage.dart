import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/art/illustration.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_steps.dart';

class OnboardingStage extends StatelessWidget {
  const OnboardingStage({
    super.key,
    required this.step,
    required this.art,
    this.artOnly = false,
  });

  final OnboardingStep step;
  final OnboardingArt art;
  final bool artOnly;

  @override
  Widget build(BuildContext context) => Theme(
    data: context.tokens.night(),
    child: Builder(builder: _build),
  );

  Widget _build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final media = MediaQuery.of(context);
    final visual = OnboardingIllustration(
      key: ValueKey(step),
      ambient: OnboardingScope.of(context).ambient,
      step: step,
      art: art,
    );
    if (artOnly) {
      return Center(
        child: AspectRatio(aspectRatio: 390 / 228, child: visual),
      );
    }

    final state = context.watch<OnboardingCubit>().state;
    final choices = state.steps.where((step) => step.isChoice).toList();
    final l10n = AppLocalizations.of(context)!;
    final eyebrow = state.reviewing
        ? step.label(l10n)
        : step.isChoice
        ? context.hudaFormat.localize(
            l10n.prayerSetupStepLabel(
              choices.indexOf(step) + 1,
              choices.length,
            ),
          )
        : null;
    final textTheme = Theme.of(context).textTheme;
    final slim = media.size.height < 480;
    final gutter = space.gutter(media.size.width);
    final words = FadeTransition(
      opacity: OnboardingScope.of(context).veil,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (eyebrow != null) ...[
            Text(
              context.capitals(eyebrow),
              textAlign: slim ? TextAlign.start : TextAlign.center,
              style: context.type.eyebrow.copyWith(
                color: tokens.gilt,
                fontFamilyFallback: textTheme.labelSmall?.fontFamilyFallback,
              ),
            ),
            SizedBox(height: space.xxs),
          ],
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              step.title(l10n),
              textAlign: slim ? TextAlign.start : TextAlign.center,
              style:
                  (slim
                          ? textTheme.titleLarge
                          : media.size.width >= 600
                          ? textTheme.headlineMedium
                          : textTheme.headlineSmall)
                      ?.copyWith(color: tokens.onChrome),
            ),
          ),
          if (step == OnboardingStep.welcome && !slim) ...[
            SizedBox(height: space.xxs),
            Text(
              l10n.setupWelcomeMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(color: tokens.onChromeMuted),
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final top = constraints.minHeight;
        final inset = EdgeInsets.fromLTRB(
          media.padding.left + gutter,
          0,
          media.padding.right + gutter,
          space.md,
        );
        if (slim && width > 350) {
          return ConstrainedBox(
            constraints: BoxConstraints(minHeight: top),
            child: Padding(
              padding: inset,
              child: Row(
                children: [
                  Expanded(child: words),
                  SizedBox(width: space.sm),
                  SizedBox(
                    width: math.min(174, width * .34),
                    height: 98,
                    child: visual,
                  ),
                ],
              ),
            ),
          );
        }
        // Let the heading take as many lines as its language and scale need.
        // Only the illustration shrinks on short screens. The whole header
        // scrolls with the fields, leaving the actions within reach.
        final compact =
            media.size.height < 735 || media.textScaler.scale(16) > 20;
        final maxWidth = math.min(680.0, width);
        final desired = math.min(maxWidth * .585, compact ? 145.0 : 222.0);
        final minimum = switch (step) {
          OnboardingStep.welcome => desired * .8,
          // On larger portrait screens keep the size tied to the
          // viewport, independent of the selection below the painting.
          OnboardingStep.alerts ||
          OnboardingStep.mushaf when !compact && width >= 600 => math.max(
            desired,
            math.min(
              maxWidth * .585,
              media.size.height * (step == OnboardingStep.mushaf ? .24 : .34),
            ),
          ),
          OnboardingStep.focus => math.max(
            desired,
            math.min(maxWidth * .58, 202.0),
          ),
          _ => desired,
        };
        final height = math.max(minimum, math.min(maxWidth * .73, top - 96));
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: top),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: maxWidth, height: height, child: visual),
              SizedBox(height: space.xs),
              Padding(padding: inset, child: words),
            ],
          ),
        );
      },
    );
  }
}

class OnboardingStepHeading extends StatelessWidget {
  const OnboardingStepHeading({super.key, required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final state = context.watch<OnboardingCubit>().state;
    final choices = state.steps.where((step) => step.isChoice).toList();
    final number = choices.indexOf(step) + 1;
    final size = MediaQuery.sizeOf(context);
    final wide = size.height >= 600;
    final large = size.width >= 700 && size.height >= 700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (step.isChoice || state.reviewing) ...[
          Text(
            context.capitals(
              state.reviewing
                  ? step.label(l10n)
                  : context.hudaFormat.localize(
                      l10n.prayerSetupStepLabel(number, choices.length),
                    ),
            ),
            style: context.type.eyebrow.copyWith(
              color: theme.colorScheme.tertiary,
              fontFamilyFallback:
                  theme.textTheme.labelSmall?.fontFamilyFallback,
            ),
          ),
          SizedBox(height: space.xs),
        ],
        Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            step.title(l10n),
            style: large
                ? theme.textTheme.displaySmall
                : wide
                ? theme.textTheme.headlineLarge
                : size.height < 480
                ? theme.textTheme.titleLarge
                : theme.textTheme.headlineSmall,
          ),
        ),
        if (step == OnboardingStep.welcome) ...[
          SizedBox(height: space.xs),
          Text(
            l10n.setupWelcomeMessage,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        SizedBox(height: space.xl),
      ],
    );
  }
}
