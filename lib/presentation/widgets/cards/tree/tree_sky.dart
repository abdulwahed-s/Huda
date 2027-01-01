import 'dart:ui' show Color, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/services/prayer_calendar_data.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/data/models/cards/card_shelves.dart';

import 'tree_shape.dart';

Color treeColor(int v, [double a = 1]) =>
    Color(0xff000000 | v).withValues(alpha: a);
Color treeMix(Color a, Color b, double k) => Color.lerp(a, b, k)!;

/// The colours of the place at one hour of the day. The hours run Fajr 0,
/// day 1, Asr 2, Maghrib 3, night 4 and round to Fajr again at 5.
@immutable
class SkyInk {
  const SkyInk._(
    this.low,
    this.sun,
    this.far,
    this.water,
    this.ground,
    this.bark,
    this.leaf,
    this.rim,
    this.stars,
  );
  final List<Color> low, far, water, ground, bark, leaf;
  final Color sun, rim;
  final double stars;

  static double wrap(double hour) => ((hour % 5) + 5) % 5;

  static SkyInk at(double hour) {
    final h = wrap(hour), i = h.floor() % 5;
    final a = _hours[i], b = _hours[(i + 1) % 5], k = treeEase(h - h.floor());
    if (k == 0) return a;
    List<Color> all(List<Color> x, List<Color> y) => [
      for (var i = 0; i < x.length; i++) treeMix(x[i], y[i], k),
    ];
    return SkyInk._(
      all(a.low, b.low),
      treeMix(a.sun, b.sun, k),
      all(a.far, b.far),
      all(a.water, b.water),
      all(a.ground, b.ground),
      all(a.bark, b.bark),
      all(a.leaf, b.leaf),
      treeMix(a.rim, b.rim, k),
      lerpDouble(a.stars, b.stars, k)!,
    );
  }

  /// How far it is night (the moon), day (the sun's light) and whether the
  /// sun's disc is up.
  static ({double night, double day, double disc}) light(double hour) {
    final h = wrap(hour);
    return (
      night: h > 4.55 ? 1 - treePart(h, 4.55, 5) : treePart(h, 3.45, 4),
      day: h > 4.7 ? treePart(h, 4.7, 5) : 1 - treePart(h, 3.1, 3.6),
      disc: h > 4 ? 0 : treePart(h, .3, .9),
    );
  }

  static final _hours = [
    _of([0x3f6f86, 0xb58a93, 0xf6b98c, 0xffe0ae], 0xffe2b0, [0x5a6f86, 0x46617a, 0x2f5068], [0xf7c79a, 0x7f9aa4, 0x2f6278], [0x2c5a5a, 0x0d3036], [0x2a2027, 0x6a4a44, 0xd99a6c], [0x0b3034, 0x15494a, 0x2a6e64, 0x5a9a7c, 0xb7c98c], 0xffdcae, .5),
    _of([0x4f9fa6, 0xa3cdbc, 0xf6e0a4, 0xffd79a], 0xfff3bf, [0x7fa7a2, 0x5e918f, 0x3f7a78], [0xfbe3ae, 0x86c0b4, 0x2c8a90], [0x3f7f62, 0x0f4644], [0x3a241f, 0x7d5238, 0xe2ab6c], [0x0d3f3c, 0x1b5f52, 0x358466, 0x74ac6c, 0xd2d98a], 0xffedb4, 0),
    _of([0x4c8792, 0xc6b48c, 0xffc873, 0xff9f58], 0xffe9a4, [0x9a7f7a, 0x74686f, 0x4c5e68], [0xffc983, 0x87a79c, 0x27707c], [0x4a7350, 0x113f3e], [0x38211d, 0x855035, 0xf0a860], [0x0e3a37, 0x1f594b, 0x43805a, 0x8ba356, 0xdcc668], 0xffdf98, 0),
    _of([0x5a5470, 0xb9606a, 0xf58c5a, 0xffc36e], 0xffd98a, [0x7a4a5e, 0x573f58, 0x363a50], [0xf9a368, 0x86657a, 0x24485f], [0x35564c, 0x0d2f35], [0x2c1a1f, 0x74403a, 0xf59a5c], [0x0c2c31, 0x184643, 0x376552, 0x84874f, 0xd8a45e], 0xffc98a, .25),
    _of([0x123c55, 0x24566c, 0x4d7d88, 0x86a8a0], 0xffefca, [0x27485c, 0x1b3a4e, 0x122d40], [0x86a8a2, 0x2d5a6e, 0x123850], [0x17454a, 0x082229], [0x17191f, 0x41383a, 0xb99a70], [0x06222a, 0x0d383c, 0x18504e, 0x2f7066, 0x6da088], 0xf3e2b4, 1),
  ];

  static SkyInk _of(List<int> low, int sun, List<int> far, List<int> water, List<int> ground, List<int> bark, List<int> leaf, int rim, double stars) {
    List<Color> all(List<int> v) => [for (final c in v) treeColor(c)];
    return SkyInk._(all(low), treeColor(sun), all(far), all(water), all(ground), all(bark), all(leaf), treeColor(rim), stars);
  }
}

/// A blossom's colours, heart to edge: one flower per occasion.
List<int> petalInk(CardShelf shelf) => switch (shelf) {
  CardShelf.jumuah => const [0xd8b25c, 0xfff3d4, 0xffffff],
  CardShelf.ramadan => const [0xb8761e, 0xf5c65e, 0xfff4c4],
  CardShelf.eid => const [0x2a6a86, 0x7fc4cf, 0xe8faf4],
  CardShelf.life => const [0xa63a56, 0xf298a4, 0xffe9e4],
  CardShelf.kind => const [0xb4532c, 0xf9a878, 0xffead0],
  CardShelf.fasts => const [0x6a4a86, 0xb9a2da, 0xf6eefc],
  CardShelf.dear => const [0x8c2a68, 0xe88ac0, 0xffe7f4],
  CardShelf.loved => const [0x760f2a, 0xd63c5a, 0xffc9c6],
  CardShelf.prophets => const [0xa4401a, 0xef7a4a, 0xffdcc6],
  CardShelf.heavy => const [0x3f5a98, 0x9cb2ee, 0xeef3ff],
  CardShelf.sky => const [0x56809c, 0xcfe4f0, 0xffffff],
};

/// The hour the sky keeps: the saved place's own prayer times, or the
/// clock's usual hours when there is no place yet.
class SkyClock {
  Object? _for;
  List<(double minute, double hour)> _day = const [];

  static const _usual = (fajr: 285.0, sunrise: 370.0, asr: 920.0, maghrib: 1085.0, isha: 1170.0);

  static List<(double, double)> _marks(double fajr, double sunrise, double asr, double maghrib, double isha) => [
    (fajr - 25, 4),
    (fajr + 20, 5),
    (sunrise + 5, 5.35),
    (sunrise + 70, 6),
    (asr - 100, 6),
    (asr + 25, 7),
    (maghrib - 40, 7.6),
    (maghrib - 2, 8),
    (maghrib + 14, 8.2),
    (isha, 9),
  ];

  /// 0 to 5 at [now], a moment on the reader's own clock.
  double read(BuildContext context, DateTime now) {
    PrayerDisplaySnapshot? place;
    try {
      place = context.read<PrayerTimesCubit?>()?.verifiedExportSnapshot;
    } catch (_) {
      // Without a prayer cubit above, the usual hours.
    }
    var clock = now;
    try {
      if (place != null) {
        clock = PrayerTimeZoneService.wallClockAtInstant(now, place.location.timeZoneId);
        final key = (place.revision, clock.year, clock.month, clock.day);
        if (_for != key) {
          _for = key;
          final data = PrayerCalendarData(place);
          final times = data.calculate(clock);
          double? at(String name) {
            final v = data.adjusted(times, name);
            return v == null ? null : v.hour * 60.0 + v.minute;
          }

          final fajr = at('fajr'), sunrise = at('sunrise'), asr = at('asr'), maghrib = at('maghrib'), isha = at('isha');
          _day = fajr != null && sunrise != null && asr != null && maghrib != null && isha != null && fajr < sunrise && sunrise + 180 < asr && asr + 45 < maghrib
              ? _marks(fajr, sunrise, asr, maghrib, isha <= maghrib + 15 ? maghrib + 80 : isha)
              : const [];
        }
      } else {
        _day = const [];
        _for = null;
      }
    } catch (_) {
      // An unknown zone cannot take the sky away.
      _day = const [];
      _for = null;
      clock = now;
    }
    return at(_day.isEmpty ? _marks(_usual.fajr, _usual.sunrise, _usual.asr, _usual.maghrib, _usual.isha) : _day, clock.hour * 60.0 + clock.minute);
  }

  @visibleForTesting
  static double at(List<(double, double)> marks, double minute) {
    if (minute <= marks.first.$1 || minute >= marks.last.$1) return 4;
    for (var i = 1; i < marks.length; i++) {
      final (from, a) = marks[i - 1];
      final (to, b) = marks[i];
      if (minute < to) return SkyInk.wrap(a + (b - a) * ((minute - from) / (to - from)));
    }
    return 4;
  }

  @visibleForTesting
  static List<(double, double)> get usual => _marks(_usual.fajr, _usual.sunrise, _usual.asr, _usual.maghrib, _usual.isha);
}
