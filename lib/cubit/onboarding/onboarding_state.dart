part of 'onboarding_cubit.dart';

enum OnboardingStep {
  welcome,
  appearance,
  focus,
  permissions,
  location,
  asr,
  alerts,
  prayerPanel,
  reliability,
  mushaf,
  reminders,
  privacy,
  summary;

  bool get isChoice => this != welcome && this != summary;

  bool get appliesAtOnce =>
      this == welcome || this == appearance || this == reminders;
}

enum StepOutcome { pending, done, skipped }

@immutable
class OnboardingState {
  const OnboardingState({
    required this.steps,
    required this.current,
    this.outcomes = const {},
    this.direction = 1,
    this.finishing = false,
    this.reviewing = false,
  });

  final List<OnboardingStep> steps;
  final OnboardingStep current;
  final Map<OnboardingStep, StepOutcome> outcomes;

  final int direction;

  final bool finishing;

  final bool reviewing;

  int get index => steps.indexOf(current);
  int get total => steps.length;
  bool get isFirst => index <= 0;

  bool get canGoBack => !isFirst || reviewing;
  bool get isLast => index == steps.length - 1;

  StepOutcome outcomeOf(OnboardingStep step) =>
      outcomes[step] ?? StepOutcome.pending;

  OnboardingState copyWith({
    List<OnboardingStep>? steps,
    OnboardingStep? current,
    Map<OnboardingStep, StepOutcome>? outcomes,
    int? direction,
    bool? finishing,
    bool? reviewing,
  }) => OnboardingState(
    steps: steps ?? this.steps,
    current: current ?? this.current,
    outcomes: outcomes ?? this.outcomes,
    direction: direction ?? this.direction,
    finishing: finishing ?? this.finishing,
    reviewing: reviewing ?? this.reviewing,
  );
}
