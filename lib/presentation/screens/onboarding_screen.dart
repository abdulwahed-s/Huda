import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/services/get_current_location.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:huda/cubit/notifications/notifications_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/notifications/notification_access_controller.dart';
import 'package:huda/presentation/widgets/onboarding/home_arrival.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_shell.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_alerts_ready_card.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_setup_checklist.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final OnboardingCubit _cubit = context.read<OnboardingCubit>();
  late final PrayerTimesCubit _prayer = context.read<PrayerTimesCubit>();
  late final NotificationAccessController _access = _cubit.environment
      .createAccess(
        context.read<NotificationsCubit>(),
        _prayer.refreshNotificationSchedule,
      );
  late final Listenable _sources = prayerReadinessSources(_access);

  late final StreamSubscription<OnboardingState> _steps;

  late final AnimationController _veil = AnimationController(
    vsync: this,
    value: 1,
  );
  // A continuous phase keeps the breeze and light in sync between steps.
  // Only the small moving details listen to this clock.
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  bool _visible = false;
  Future<void> _languageChange = Future.value();
  final _sheet = OnboardingSession();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sources.addListener(_syncAvailability);
    _steps = _cubit.stream.listen((_) => _syncAvailability());
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAvailability());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    if (l10n != null) _prayer.setLocalizations(l10n);
    _visible =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _syncMotion(WidgetsBinding.instance.lifecycleState);
  }

  void _syncMotion(AppLifecycleState? state) {
    final active =
        _visible && (state == null || state == AppLifecycleState.resumed);
    if (active == _ambient.isAnimating) return;
    if (active) {
      _ambient.repeat();
    } else {
      _ambient.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sources.removeListener(_syncAvailability);
    _steps.cancel();
    _access.dispose();
    _sheet.paneArt.dispose();
    _ambient.dispose();
    _veil.dispose();
    super.dispose();
  }

  void _syncAvailability() {
    if (!mounted) return;
    final access = _access.access;
    if (access == null) return;
    final l10n = AppLocalizations.of(context)!;
    final items =
        buildPrayerReadinessItems(
          l10n: l10n,
          inputs: currentPrayerReadinessInputs(access),
          actions: prayerReadinessActions(context, _access),
        ).where(
          (item) =>
              item.kind != PrayerReadinessKind.notifications &&
              !PrayerAlertsReadyCard.snoozed(
                _cubit.environment.cache,
                item.kind,
              ),
        );
    final alertsOpen =
        _cubit.state.outcomeOf(OnboardingStep.permissions) ==
            StepOutcome.pending &&
        _cubit.state.outcomeOf(OnboardingStep.alerts) == StepOutcome.pending;
    _cubit.setAvailability(
      reliability:
          (access.notificationsEnabled && items.isNotEmpty) ||
          (alertsOpen && !access.notificationsEnabled),
      reminders: access.notificationsEnabled || alertsOpen,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncMotion(state);
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (_cubit.state.current != OnboardingStep.permissions &&
        _cubit.state.current != OnboardingStep.location) {
      return;
    }
    if (_prayer.state is PrayerTimesLoading) return;
    final issue = prayerLocationIssueOf(
      _prayer.state,
      canOpenSettings: _cubit.environment.canOpenSettings,
    );
    if (issue == PrayerLocationIssue.denied ||
        issue == PrayerLocationIssue.blocked ||
        issue == PrayerLocationIssue.servicesOff) {
      unawaited(_retryLocationIfAccessRestored());
    }
  }

  Future<void> _retryLocationIfAccessRestored() async {
    if (!await canLocateWithoutAsking() || !mounted) return;
    if (_prayer.state is PrayerTimesLoading) return;
    await _prayer.refreshLocationAndPrayerTimes();
  }

  // Sequence the preference writes, never the drawing. A second tap can
  // reverse the language even when the previous reveal is still running.
  Future<void> _switchLanguage(Locale locale) {
    final languages = context.read<LocalizationCubit>();
    return _languageChange = _languageChange.then((_) async {
      if (!mounted ||
          languages.state.locale.languageCode == locale.languageCode) {
        return;
      }
      // setLocale also updates widgets and schedules after emitting. Only
      // the locale itself is needed here.
      final changed = Completer<void>();
      final listener = languages.stream.listen((state) {
        if (state.locale.languageCode == locale.languageCode &&
            !changed.isCompleted) {
          changed.complete();
        }
      });
      try {
        await Future.any<void>([
          changed.future,
          languages.setLocale(locale),
        ]).timeout(const Duration(seconds: 2));
        if (!mounted) return;
        final motion = context.tokens.motion;
        _veil.duration = motion.of(context, motion.medium);
        if (_veil.duration != Duration.zero) _veil.forward(from: .8);
      } catch (error) {
        debugPrint('Onboarding language not saved: $error');
        if (mounted) showOnboardingError(context);
      } finally {
        await listener.cancel();
      }
    });
  }

  Future<void> _finish() async {
    if (_cubit.state.finishing) return;
    HudaHaptics.medium(context);
    // The route transition takes over as soon as the writes finish.
    try {
      await _cubit.finish();
    } catch (error) {
      debugPrint('Onboarding could not finish: $error');
      if (mounted) showOnboardingError(context);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoute.home,
      (route) => false,
      arguments: HomeArrival(
        _cubit.environment.homePreferences.load().selectedTheme,
        reducedMotion: MediaQuery.disableAnimationsOf(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final first = context.select<OnboardingCubit, bool>(
      (cubit) => !cubit.state.canGoBack,
    );
    return PopScope(
      canPop: first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cubit.back();
      },
      child: OnboardingScope(
        environment: _cubit.environment,
        access: _access,
        finish: _finish,
        switchLanguage: _switchLanguage,
        veil: _veil,
        ambient: _ambient.view,
        sheet: _sheet,
        child: OnboardingShell(onSkip: _finish),
      ),
    );
  }
}
