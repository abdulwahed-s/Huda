import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/cubit/islamic_event/islamic_event_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/presentation/widgets/cards/card_timing.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

import 'day_moment.dart';
import 'day_scene.dart';

/// The slow time a day's view moves in while Home rests. It ticks thirty
/// times a second, on a timer: a running [Ticker] would keep a 120 Hz screen
/// at full rate for a view that never needs it.
class DayClock extends ValueNotifier<double> {
  DayClock([super.value = 5]);
  static const _rate = 30;
  Timer? _beat;

  void run(bool on) {
    if (on == (_beat != null)) return;
    _beat?.cancel();
    _beat = null;
    if (!on) return;
    final from = value;
    _beat = Timer.periodic(
      const Duration(microseconds: Duration.microsecondsPerSecond ~/ _rate),
      (beat) => value = from + beat.tick / _rate,
    );
  }

  @override
  void dispose() {
    _beat?.cancel();
    super.dispose();
  }
}

/// Stores only that an occasion's full opening has played, never whether the
/// greeting shows. A small history also covers a restart or an overlap.
class _Arrivals {
  // v1 belonged to the old card: everyone sees the new opening once.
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
      // Home still plays once this session without a writable cache.
    }
  }

  @visibleForTesting
  static void forget() => _session.clear();
}

@visibleForTesting
void forgetDayArrivals() => _Arrivals.forget();

/// Home's special day over time: it waits until its view is painted and in
/// sight, opens, rests, and closes when the occasion ends.
class HomeDayController extends ChangeNotifier
    implements ValueListenable<DayMoment?> {
  HomeDayController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  /// A view that takes longer than this (or fails) never holds the greeting
  /// back: the day opens onto the band's own colour and fades in later.
  static const patience = Duration(milliseconds: 1600);
  static const _leave = .9;

  late final Ticker _ticker;
  final clock = DayClock();

  /// Whether the view behind the opening is ready, or was given up on.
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
      _value != null && !_value!.rest && _value!.seconds == 0 && !_ticker.isActive;
  bool _leaving = false;

  void _set(DayMoment? next) {
    if (next == _value) return;
    _value = next;
    notifyListeners();
  }

  /// The occasion Home should show now, or null.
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
      // The same occasion, an hour or a day further on.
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
    _ticker.stop();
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
    _ticker.stop();
    _leaving = false;
    clock.run(false);
    _set(null);
  }

  /// The view behind the opening is ready, or will not come in time.
  void painted() {
    _wait?.cancel();
    if (_painted) return;
    _painted = true;
    _go();
  }

  /// [clear]: enough of the band is in sight to open without moving what is
  /// being read. [seen]: any of the day's view is.
  void sight({required bool clear, required bool seen}) {
    if (clear == _clear && seen == _seen) return;
    _clear = clear;
    _seen = seen;
    _go();
  }

  /// [awake]: Home is the page being looked at. [still]: motion is reduced.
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
      if (_ticker.isActive) return;
      // Out of sight above the page it would pull the page up: it waits.
      if (!_awake || _still) {
        _left();
      } else if (_clear) {
        _ticker.start();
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
        _ticker.start();
      }
      return;
    }
    if (_ticker.isActive && _still) _rest(now.day);
    clock.run(_value!.rest && _seen && _awake && !_still);
  }

  void _tick(Duration elapsed) {
    final now = _value;
    if (now == null) return _ticker.stop();
    final s = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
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
    _ticker.stop();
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
    _ticker.dispose();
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

/// Follows the occasion for every Home theme, so a change of theme keeps the
/// day open. The band, the strip and the page's light read it with [of].
class HomeDayStage extends StatefulWidget {
  const HomeDayStage({super.key, required this.theme, required this.child});
  final HomeThemeId theme;
  final Widget child;

  static HomeDayController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HomeDayScope>()?.day;

  /// Outside a build.
  static HomeDayController? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HomeDayScope>()?.day;

  @override
  State<HomeDayStage> createState() => _HomeDayStageState();
}

class _HomeDayStageState extends State<HomeDayStage>
    with SingleTickerProviderStateMixin {
  late final day = HomeDayController(this);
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
    final awake =
        _resumed &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    final still = MediaQuery.disableAnimationsOf(context);
    _later(() => day.attend(awake: awake, still: still));
  }

  /// The band and the strip listen, and may be building right now.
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
    // The first answer can take a moment (the place, then the calendar).
    // Friday alone must not open and then give way to Eid.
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
