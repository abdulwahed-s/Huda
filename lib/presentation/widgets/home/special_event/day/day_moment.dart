import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

enum DayOpening {
  lattice,

  halo,

  leaf,
}

@immutable
class DayMoment {
  const DayMoment(this.day, this.seconds, {this.again = false})
    : rest = false,
      leaving = 0;

  const DayMoment.rest(this.day)
    : seconds = 0,
      again = false,
      rest = true,
      leaving = 0;

  const DayMoment.leaving(this.day, this.leaving)
    : seconds = 0,
      again = false,
      rest = true;

  final HomeOccasion day;
  final double seconds;

  final bool again;
  final bool rest;
  final double leaving;

  DayMoment withDay(HomeOccasion next) => leaving > 0
      ? DayMoment.leaving(next, leaving)
      : rest
      ? DayMoment.rest(next)
      : DayMoment(next, seconds, again: again);

  double get length => again ? 1.5 : 3.1;

  static double part(double x, double a, double b, [Curve c = Curves.easeInOut]) =>
      c.transform(((x - a) / (b - a)).clamp(0.0, 1.0));

  double _q(double a, double b, [Curve c = Curves.easeInOut]) =>
      rest || again ? 1 : part(seconds, a, b, c);

  double _short(double a, double b, [Curve c = Curves.easeInOut]) =>
      rest ? 1 : part(seconds, a, b, c);

  double get _stays => 1 - part(leaving, 0, .5);

  double get glow => _q(.10, .75);

  double get foot {
    final down = again
        ? _short(0, .8, Curves.easeInOutCubicEmphasized)
        : _q(.35, 1.45, Curves.easeInOutCubicEmphasized);
    return down * (1 - part(leaving, .18, 1, Curves.easeInOutCubic));
  }

  double get open => _q(.55, 2.05, Curves.linear);

  double get rise => again
      ? .74 + .26 * _short(0, 1.4, Curves.easeOutCubic)
      : _q(.95, 3.1, Curves.easeOutCubic);

  double get light => rest
      ? _stays
      : again
      ? _short(0, 1)
      : rise;

  double get bloom => _q(.80, 2.12, Curves.linear);

  double get turn => _q(.66, 2.0, const Cubic(.5, 0, .32, 1));

  double _late(DayOpening o) => o == DayOpening.lattice ? 0 : .34;

  double title(DayOpening o) => _words(o, 1.35);
  double wish(DayOpening o) => _words(o, 1.55);
  double _words(DayOpening o, double from) {
    if (rest) return _stays;
    if (again) return _short(from - 1.0, from - .4);
    if (o == DayOpening.leaf) return turn > .2 ? 1 : 0;
    return _q(from + _late(o), from + .65 + _late(o));
  }

  double run(DayOpening o) =>
      _q(.78 + _late(o), 1.62 + _late(o), const Cubic(.45, 0, .3, 1));

  double stand(DayOpening o) {
    const settle = Cubic(.3, 0, .12, 1);
    final up = again
        ? _short(.36, 1.0, settle)
        : _q(1.46 + _late(o), 2.36 + _late(o), settle);
    return up * _stays;
  }

  double note(DayOpening o) => again
      ? _short(.6, 1.4)
      : _q(1.78 + _late(o), 2.7 + _late(o));

  double petal(int i) {
    if (rest || again) return 0;
    final x = (seconds - .02 - i * .10) / .62;
    return x <= 0 || x >= 1
        ? 0
        : math.pow(math.sin(math.pi * x), 2).toDouble();
  }

  @override
  bool operator ==(Object other) =>
      other is DayMoment &&
      identical(other.day, day) &&
      other.seconds == seconds &&
      other.again == again &&
      other.rest == rest &&
      other.leaving == leaving;

  @override
  int get hashCode => Object.hash(day, seconds, again, rest, leaving);
}
