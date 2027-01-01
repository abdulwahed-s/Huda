import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

/// What opens onto the day: each Home its own pattern.
enum DayOpening {
  /// Classic: the stars of the band's girih.
  lattice,

  /// Prayer today: the petals of its halo.
  halo,

  /// Quran journey: a leaf that turns.
  leaf,
}

/// Home's special day and how far its arrival has come. One time drives the
/// whole choreography, so any frame can be drawn.
@immutable
class DayMoment {
  /// [seconds] since the opening began; 0 looks like Home without a day.
  const DayMoment(this.day, this.seconds, {this.again = false})
    : rest = false,
      leaving = 0;

  /// The day is open; only its view still moves.
  const DayMoment.rest(this.day)
    : seconds = 0,
      again = false,
      rest = true,
      leaving = 0;

  /// The day has ended: 0 is still open, 1 is Home without it.
  const DayMoment.leaving(this.day, this.leaving)
    : seconds = 0,
      again = false,
      rest = true;

  final HomeOccasion day;
  final double seconds;

  /// A later visit on the same occasion: the day is already open behind the
  /// band, and its light only comes up the last little way.
  final bool again;
  final bool rest;
  final double leaving;

  DayMoment withDay(HomeOccasion next) => leaving > 0
      ? DayMoment.leaving(next, leaving)
      : rest
      ? DayMoment.rest(next)
      : DayMoment(next, seconds, again: again);

  /// How long the arrival takes.
  double get length => again ? 1.5 : 3.1;

  static double part(double x, double a, double b, [Curve c = Curves.easeInOut]) =>
      c.transform(((x - a) / (b - a)).clamp(0.0, 1.0));

  double _q(double a, double b, [Curve c = Curves.easeInOut]) =>
      rest || again ? 1 : part(seconds, a, b, c);

  /// The short arrival's own beats.
  double _short(double a, double b, [Curve c = Curves.easeInOut]) =>
      rest ? 1 : part(seconds, a, b, c);

  double get _stays => 1 - part(leaving, 0, .5);

  /// Light finds the lattice.
  double get glow => _q(.10, .75);

  /// The band's foot lowers and carries the page.
  double get foot {
    final down = again
        ? _short(0, .8, Curves.easeInOutCubicEmphasized)
        : _q(.35, 1.45, Curves.easeInOutCubicEmphasized);
    return down * (1 - part(leaving, .18, 1, Curves.easeInOutCubic));
  }

  /// The lattice opens outwards from the light.
  double get open => _q(.55, 2.05, Curves.linear);

  /// The sun or the moon comes up.
  double get rise => again
      ? .74 + .26 * _short(0, 1.4, Curves.easeOutCubic)
      : _q(.95, 3.1, Curves.easeOutCubic);

  /// How strongly the day lights the page under it.
  double get light => rest
      ? _stays
      : again
      ? _short(0, 1)
      : rise;

  /// Prayer today: the halo's petals open onto the day.
  double get bloom => _q(.80, 2.12, Curves.linear);

  /// Quran journey: the leaf turns.
  double get turn => _q(.66, 2.0, const Cubic(.5, 0, .32, 1));

  /// Each opening uncovers the greeting's side at its own moment.
  double _late(DayOpening o) => o == DayOpening.lattice ? 0 : .34;

  double title(DayOpening o) => _words(o, 1.35);
  double wish(DayOpening o) => _words(o, 1.55);
  double _words(DayOpening o, double from) {
    if (rest) return _stays;
    // The foot uncovers their place first.
    if (again) return _short(from - 1.0, from - .4);
    if (o == DayOpening.leaf) return turn > .2 ? 1 : 0;
    return _q(from + _late(o), from + .65 + _late(o));
  }

  /// Light runs along the gilt rule from the day and lays down a line.
  double run(DayOpening o) =>
      _q(.78 + _late(o), 1.62 + _late(o), const Cubic(.45, 0, .3, 1));

  /// The card stands up out of that line.
  double stand(DayOpening o) {
    const settle = Cubic(.3, 0, .12, 1);
    final up = again
        ? _short(.36, 1.0, settle)
        : _q(1.46 + _late(o), 2.36 + _late(o), settle);
    return up * _stays;
  }

  /// Its envelope opens.
  double note(DayOpening o) => again
      ? _short(.6, 1.4)
      : _q(1.78 + _late(o), 2.7 + _late(o));

  /// How strongly the halo's petal [i] answers before the flower opens.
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
