import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/cubit/islamic_event/islamic_event_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/presentation/widgets/cards/card_timing.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

import 'day_moment.dart';
import 'day_scene.dart';

class DayClock extends ValueNotifier<double> {
  DayClock([super.value = 5]);
  static const _step = Duration(microseconds: Duration.microsecondsPerSecond ~/ 30);
  double _from = 0;
  late final _beat = HudaBeat(
    (elapsed) => value = _from + elapsed.inMicroseconds / 1e6,
    every: () => HudaBeat.refreshes(_step),
  );

  static double get step => HudaBeat.refreshes(_step) / HudaBeat.hz;

  void run(bool on) {
    if (on == _beat.isActive) return;
    if (!on) return _beat.stop();
    _from = value;
    _beat.start();
  }

  @override
  void dispose() {
    _beat.stop();
    super.dispose();
  }
}

class _Arrivals {
  static const _key = 'home.occasion.arrivals.v2';
  static final _session = <String>{};

  static bool played(String occasion) {
    if (_session.contains(occasion)) return true;
    try {
      return CacheHelper.sharedPreferences.getStringList(_key)?.contains(
            occasion,
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static void record(String occasion) {
    if (!_session.add(occasion)) return;
    if (_session.length > 24) _session.remove(_session.first);
    try {
      final prefs = CacheHelper.sharedPreferences;
      final previous = prefs.getStringList(_key) ?? const <String>[];
      if (previous.contains(occasion)) return;
      unawaited(
        prefs
            .setStringList(_key, [occasion, ...previous.take(23)])
            .catchError((Object _) => false),
      );
    } catch (_) {
    }
  }

  @visibleForTesting
  static void forget() => _session.clear();
}

@visibleForTesting
void forgetDayArrivals() => _Arrivals.forget();

class HomeDayController extends ChangeNotifier
    implements ValueListenable<DayMoment?> {
  static const patience = Duration(milliseconds: 1600);
  static const _leave = .9;

  late final _beat = HudaBeat.fitting(_tick, motion: HomeDayController, slowest: DayClock._step);
  bool _playing = false, _hidden = false;
  double _played = 0, _begun = 0;

  void _play() {
    _playing = true;
    _played = _begun = 0;
    if (!_hidden) _beat.start();
  }

  void _halt() {
    _playing = false;
    _beat.stop();
  }

  final clock = DayClock();

  bool get ready => _painted;
  DayMoment? _value;
  HomeOccasion? _next;
  Timer? _wait;
  double _clockAt = 0;
  bool _painted = false;
  bool _clear = false, _seen = false, _awake = true, _still = false;

  @override
  DayMoment? get value => _value;

  bool get _waiting =>
      _value != null && !_value!.rest && _value!.seconds == 0 && !_playing;
  bool _leaving = false;

  void _set(DayMoment? next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }

  void offer(HomeOccasion? day) {
    final now = _value;
    if (_leaving) {
      _next = day;
      return;
    }
    if (now == null) {
      if (day != null) _arrive(day);
      return;
    }
    if (day != null && day.window.event == now.day.window.event) {
      if (!day.sameAs(now.day)) _set(now.withDay(day));
      return;
    }
    if (_waiting) {
      _drop();
      if (day != null) _arrive(day);
      return;
    }
    _next = day;
    _leaving = true;
    _halt();
    _go();
  }

  void _arrive(HomeOccasion day) {
    _painted = false;
    _wait?.cancel();
    _wait = Timer(patience, painted);
    _set(DayMoment(day, 0, again: _Arrivals.played(day.arrival)));
  }

  void _drop() {
    _wait?.cancel();
    _halt();
    _leaving = false;
    clock.run(false);
    _set(null);
  }

  void painted() {
    _wait?.cancel();
    if (_painted) return;
    _painted = true;
    _go();
  }

  void sight({required bool clear, required bool seen}) {
    if (clear == _clear && seen == _seen) return;
    _clear = clear;
    _seen = seen;
    _go();
  }

  void hide(bool hidden) {
    if (hidden == _hidden) return;
    _hidden = hidden;
    if (!_playing) return;
    if (hidden) return _beat.stop();
    _begun = _played;
    _beat.start();
  }

  void attend({required bool awake, required bool still}) {
    if (awake == _awake && still == _still) return;
    _awake = awake;
    _still = still;
    _go();
  }

  void _go() {
    final now = _value;
    if (now == null) return;
    if (_leaving) {
      clock.run(false);
      if (_playing) return;
      if (!_awake || _still) {
        _left();
      } else if (_clear) {
        _play();
      }
      return;
    }
    if (_waiting) {
      if (!_painted || !_clear || !_awake) return;
      _Arrivals.record(now.day.arrival);
      if (_still) {
        _rest(now.day);
      } else {
        _clockAt = clock.value;
        _play();
      }
      return;
    }
    if (_playing && _still) _rest(now.day);
    clock.run(_value!.rest && _seen && _awake && !_still);
  }

  void _tick(Duration elapsed) {
    final now = _value;
    if (now == null) return _halt();
    final s = _played = _begun + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    if (_leaving) {
      if (s >= _leave) {
        _left();
      } else {
        _set(DayMoment.leaving(now.day, s / _leave));
      }
      return;
    }
    clock.value = _clockAt + s;
    if (s >= now.length) {
      _rest(now.day);
    } else if (s > 0) {
      _set(DayMoment(now.day, s, again: now.again));
    }
  }

  void _rest(HomeOccasion day) {
    _halt();
    _set(DayMoment.rest(day));
    clock.run(_seen && _awake && !_still);
  }

  void _left() {
    final next = _next;
    _next = null;
    _drop();
    if (next != null) _arrive(next);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _halt();
    clock.dispose();
    super.dispose();
  }
}

class _HomeDayScope extends InheritedWidget {
  const _HomeDayScope({required this.day, required super.child});
  final HomeDayController day;
  @override
  bool updateShouldNotify(_HomeDayScope old) => old.day != day;
}

class HomeDayStage extends StatefulWidget {
  const HomeDayStage({super.key, required this.theme, required this.child});
  final HomeThemeId theme;
  final Widget child;

  static HomeDayController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HomeDayScope>()?.day;

  static HomeDayController? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HomeDayScope>()?.day;

  @override
  State<HomeDayStage> createState() => _HomeDayStageState();
}

class _HomeDayStageState extends State<HomeDayStage> {
  final day = HomeDayController();
  late final AppLifecycleListener _life;
  bool _resumed = true, _overdue = false, _queued = false;
  Timer? _settle;
  HomeOccasion? _latest;

  @override
  void initState() {
    super.initState();
    final state = SchedulerBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
    _life = AppLifecycleListener(
      onStateChange: (state) {
        final resumed = state == AppLifecycleState.resumed;
        if (resumed == _resumed || !mounted) return;
        _resumed = resumed;
        _attend();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attend();
  }

  void _attend() {
    final shown = TickerMode.valuesOf(context).enabled;
    final awake = _resumed && shown && (ModalRoute.isCurrentOf(context) ?? true);
    final still = MediaQuery.disableAnimationsOf(context);
    _later(() {
      day
        ..hide(!shown)
        ..attend(awake: awake, still: still);
    });
  }

  void _later(VoidCallback tell) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      tell();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) tell();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _offer(HomeOccasion? next) {
    _latest = next;
    if (_queued) return;
    _queued = true;
    _later(() {
      _queued = false;
      day.offer(_latest);
    });
  }

  @override
  void dispose() {
    _settle?.cancel();
    _life.dispose();
    day.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IslamicEventCubit>().state;
    final preview = HomeSpecialEventPreview.selectedFixture;
    final event =
        preview ??
        switch (state) {
          IslamicEventActive(:final event) => event,
          _ => null,
        };
    final known =
        _overdue ||
        preview != null ||
        state is IslamicEventActive ||
        state is IslamicEventNone;
    if (known) {
      _settle?.cancel();
    } else {
      _settle ??= Timer(const Duration(milliseconds: 2500), () {
        if (mounted) setState(() => _overdue = true);
      });
    }
    return _HomeDayScope(
      day: day,
      child: CardTiming(
        clock: HomeClock.now,
        builder: (context, windows) {
          if (known) {
            _offer(
              HomeOccasion.resolve(
                theme: widget.theme,
                event: event,
                windows: windows,
                now: HomeClock.now(),
              ),
            );
          }
          return widget.child;
        },
      ),
    );
  }
}
