import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/cubit/onboarding/onboarding_environment.dart';

part 'onboarding_state.dart';

class OnboardingCubit extends Cubit<OnboardingState> {
  OnboardingCubit({required this.environment})
    : super(
        OnboardingState(
          steps: _stepsFor(
            privacy: environment.isFoss,
            panel: environment.showPrayerPanel,
            reliability: false,
            reminders: false,
          ),
          current: OnboardingStep.welcome,
        ),
      );

  final OnboardingEnvironment environment;

  static const completedKey = 'onboarding_completed';
  static const setupVersionKey = 'onboarding_setup_version';
  static const whatsNewKey = 'whats_new_last_seen_version';

  static const setupVersion = 1;

  bool _reliability = false;
  bool _reminders = false;

  static List<OnboardingStep> _stepsFor({
    required bool privacy,
    required bool panel,
    required bool reliability,
    required bool reminders,
  }) => [
    for (final step in OnboardingStep.values)
      if ((step != OnboardingStep.privacy || privacy) &&
          (step != OnboardingStep.prayerPanel || panel) &&
          (step != OnboardingStep.reliability || reliability) &&
          (step != OnboardingStep.reminders || reminders))
        step,
  ];

  void setAvailability({bool? reliability, bool? reminders}) {
    _reliability = reliability ?? _reliability;
    _reminders = reminders ?? _reminders;
    final keep = {
      state.current,
      for (final entry in state.outcomes.entries)
        if (entry.value != StepOutcome.pending) entry.key,
    };
    final steps = [
      for (final step in OnboardingStep.values)
        if (keep.contains(step) ||
            _stepsFor(
              privacy: environment.isFoss,
              panel: environment.showPrayerPanel,
              reliability: _reliability,
              reminders: _reminders,
            ).contains(step))
          step,
    ];
    if (!listEquals(steps, state.steps)) emit(state.copyWith(steps: steps));
  }

  void next([StepOutcome outcome = StepOutcome.done]) {
    if (state.finishing || state.isLast) return;
    final outcomes = {...state.outcomes, state.current: outcome};
    if (state.reviewing) {
      emit(
        state.copyWith(
          current: OnboardingStep.summary,
          outcomes: outcomes,
          direction: 1,
          reviewing: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        current: state.steps[state.index + 1],
        outcomes: outcomes,
        direction: 1,
      ),
    );
  }

  void skip() => next(StepOutcome.skipped);

  bool back() {
    if (state.finishing) return false;
    if (state.reviewing) {
      final outcomes = state.current.appliesAtOnce
          ? {...state.outcomes, state.current: StepOutcome.done}
          : state.outcomes;
      emit(
        state.copyWith(
          current: OnboardingStep.summary,
          outcomes: outcomes,
          direction: 1,
          reviewing: false,
        ),
      );
      return true;
    }
    if (state.isFirst) return false;
    emit(
      state.copyWith(current: state.steps[state.index - 1], direction: -1),
    );
    return true;
  }

  void goTo(OnboardingStep step) {
    if (state.finishing || !state.steps.contains(step)) return;
    final target = state.steps.indexOf(step);
    if (target == state.index) return;
    emit(
      state.copyWith(
        current: step,
        direction: target > state.index ? 1 : -1,
        reviewing:
            state.current == OnboardingStep.summary ? true : state.reviewing,
      ),
    );
  }

  Future<void> finish() async {
    if (state.finishing) return;
    emit(state.copyWith(finishing: true));
    try {
      await _writeCompletion();
    } catch (_) {
      if (!isClosed) emit(state.copyWith(finishing: false));
      rethrow;
    }
  }

  Future<void> _writeCompletion() async {
    final cache = environment.cache;
    if (!await cache.saveData(key: setupVersionKey, value: setupVersion)) {
      throw StateError('Setup version was not saved');
    }
    try {
      final version = await environment.appVersion();
      if (version.isNotEmpty) {
        await cache.saveData(key: whatsNewKey, value: version);
      }
    } catch (error) {
      debugPrint('Onboarding: no app version: $error');
    }
    if (!await cache.saveData(key: completedKey, value: true)) {
      throw StateError('Setup completion was not saved');
    }
  }
}
