import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';

import '../../engine/mesh.dart';
import '../../engine/noise.dart';
import '../../engine/sketch.dart';

/// How the evening sky is coloured, by height over the horizon in leaf units:
/// for the sky itself, and for the water that mirrors it. The blue reaches
/// low, so that light words stay clear of the pink.
class SeaSky {
  static final _ramp = Ramp(const [
    (-20, 0xffc987),
    (4, 0xffce8c),
    (26, 0xfdb983),
    (54, 0xf0a085),
    (84, 0xc78a90),
    (118, 0x84799c),
    (168, 0x57678f),
    (250, 0x385582),
    (370, 0x26446f),
    (540, 0x18325a),
    (900, 0x10243f),
  ]);
  static final _inks = List.generate(1024, (i) => _ramp.read(i - 40.0));

  static Rgb at(double up) => _inks[(up + 40).clamp(0, 1023).toInt()];
}

/// The sea at one moment: the open water, and the small waves on the shore.
class SeaPicture {
  SeaPicture(this.water, this.rolls);
  final Mesh water;

  /// Oldest first: the new wash runs over the one that is draining away.
  final List<SeaRoll> rolls;
}

/// One small wave: it stands up, breaks, runs up the sand and drains away.
class SeaRoll {
  SeaRoll(this.age, this.front, this.bead);

  /// In beats; it breaks at about 1.
  final double age;

  /// Its front in every column, and how thick the bead of foam is there.
  final Float32List front, bead;

  /// How far it stands up.
  double rise = 0;

  /// The standing wave, the thin sheet of water it becomes, the lace of foam
  /// that opens on it, and the froth where it has just broken.
  Mesh? wave, sheet, lace, froth;
}

/// Where the sea is in the picture. It is computed from real waves: every
/// point of the water mirrors the sky it faces, and lets the light through
/// where it is thin.
abstract final class SeaWater {
  static const horizon = 632.0, sunX = 414.0, sunY = 594.0;
  static const _focal = 640.0, _eye = 1.28;

  /// Columns of a small wave.
  static const columns = 181;
  static double column(int q) => -8 + 556 * q / (columns - 1);

  /// The film time of the first wave that breaks.
  static const firstBreak = .35;

  /// The sea at [times], worked out on another isolate. A wave breaks every
  /// [beat] seconds; [fine] is for the finished video.
  static Future<List<SeaPicture>> at(
    List<double> times, {
    required double beat,
    required bool fine,
  }) => Isolate.run(() => _work(times, beat, fine));

  static List<SeaPicture> _work(List<double> times, double beat, bool fine) {
    final n = Noise(41), m = Noise(7);
    final open = fine ? _Open(190, 128, m) : _Open(96, 66, m);
    final shore = _Shore(n, m, beat);
    return [for (final t in times) SeaPicture(open.at(t, n), shore.at(t))];
  }
}

/// The open water.
class _Open {
  _Open(this.cols, this.rows, Noise m)
    : _sin = Float32List(cols * rows * _waves.length),
      _cos = Float32List(cols * rows * _waves.length) {
    int o = 0;
    for (int r = 0; r < rows; r++) {
      final z = _far(r);
      for (int q = 0; q < cols; q++) {
        final x = _aside(q) * z;
        for (final (i, (long, _, head, _)) in _waves.indexed) {
          final k = tau / long;
          final a =
              k * sin(head) * x +
              k * cos(head) * z +
              i * 1.7 +
              m.at(x * .11 + i * 3, z * .11) * 5;
          _sin[o] = sin(a);
          _cos[o] = cos(a);
          o++;
        }
      }
    }
  }
  final int cols, rows;

  /// Where every wave is at every point as the film begins.
  final Float32List _sin, _cos;

  /// Length and height in metres, direction, speed.
  static const _waves = [
    (7.4, .052, .10, 1.0),
    (4.6, .036, -.24, 1.0),
    (2.9, .023, .36, 1.05),
    (1.75, .0135, -.52, 1.1),
    (1.02, .0074, .22, 1.15),
    (.61, .0042, -.18, 1.2),
    (.37, .0024, .61, 1.2),
  ];

  /// How far under the horizon a row is, how far away, and how far to the side
  /// a column is for one metre of that.
  double _under(int r) => .35 + 218 * pow(r / (rows - 1), 1.5).toDouble();
  double _far(int r) => SeaWater._eye * SeaWater._focal / _under(r);
  double _x(int q) => -8 + 556 * q / (cols - 1);
  double _aside(int q) => (_x(q) - 270) / SeaWater._focal;

  Mesh at(double t, Noise n) {
    const focal = SeaWater._focal, eye = SeaWater._eye;
    const waves = _waves, sunA = (SeaWater.sunX - 270) / focal;
    const sunB = (SeaWater.horizon - SeaWater.sunY) / focal;
    final sun = sqrt(1 + sunA * sunA + sunB * sunB);
    final count = waves.length;
    // Each wave has turned this far since the film began.
    final turnS = Float64List(count), turnC = Float64List(count);
    final alongX = Float64List(count), alongZ = Float64List(count);
    for (final (i, (long, _, head, speed)) in waves.indexed) {
      final k = tau / long, a = sqrt(9.81 * k) * speed * t * .62;
      turnS[i] = sin(a);
      turnC[i] = cos(a);
      alongX[i] = k * sin(head);
      alongZ[i] = k * cos(head);
    }
    final high = Float64List(count);
    final out = Mesh(cols, rows), haze2 = SeaSky.at(2);
    int o = 0;
    for (int r = 0; r < rows; r++) {
      final v = r / (rows - 1), under = _under(r), z = _far(r);
      // Waves too far to be seen one by one only roughen the mirror.
      final foot = z * z / (eye * focal) * (2.2 + 2.4 * v);
      double lost = 0;
      for (final (i, (long, tall, _, _)) in waves.indexed) {
        final seen = smooth(1.6, 4.2, long / foot);
        high[i] = tall * seen;
        lost += tall * tau / long * (1 - seen);
      }
      final rough = 1 + lost * 9, sharp = 1500 / (rough * rough);
      final bright = 1.5 / sqrt(rough);
      final haze = exp(-under / 9) * .55;
      final alpha = 1 - smooth(120, 208, under);
      for (int q = 0; q < cols; q++) {
        final px = _x(q), x = _aside(q) * z;
        double h = 0, gx = 0, gz = 0;
        for (int i = 0; i < count; i++, o++) {
          final a = high[i];
          if (a == 0) continue;
          final sn = _sin[o] * turnC[i] + _cos[o] * turnS[i];
          final cs = _cos[o] * turnC[i] - _sin[o] * turnS[i];
          h += a * sn;
          // The crests are a little sharper than the troughs.
          final steep = a * cs * (1 + .5 * sn);
          gx += alongX[i] * steep;
          gz += alongZ[i] * steep;
        }
        final nl = sqrt(1 + gx * gx + gz * gz);
        final nx = -gx / nl, ny = 1 / nl, nz = -gz / nl;
        final dl = sqrt(x * x + eye * eye + z * z);
        final vx = x / dl, vy = -eye / dl, vz = z / dl;
        final facing = vx * nx + vy * ny + vz * nz;
        final rx = vx - 2 * facing * nx;
        final ry = vy - 2 * facing * ny;
        final rz = vz - 2 * facing * nz;
        final away = 1 - clamp(-facing), away2 = away * away;
        final mirror = .03 + .97 * away2 * away2 * away;
        final sky = SeaSky.at(
          ry.abs() / max(.12, rz.abs()) * focal + lost * 160,
        );
        Rgb ink = const Rgb(.035, .165, .245)
            .mix(const Rgb(.09, .36, .40), clamp(.4 + h * 7))
            .mix(sky, clamp(mirror * 1.12 + .13));
        final toSun = clamp((rx * sunA + ry * sunB + rz) / sun);
        if (toSun > .9) {
          final glint =
              pow(toSun, sharp) * bright + pow(toSun, 90).toDouble() * .22;
          ink = ink.screen(const Rgb(1, .80, .52), clamp(glint));
        }
        // Fine, flat streaks where single waves are too far to see.
        final streak = n.at(px * .021 + t * .05, under * 1.5 + 4) - .5;
        ink = (ink * (1 + streak * .20 * (1 - v * .5))).mix(haze2, haze);
        out.put(
          q,
          r,
          px,
          SeaWater.horizon + under - h * focal / z,
          ink.argb(alpha),
        );
      }
    }
    return out;
  }
}

/// The small waves that break on the shore.
class _Shore {
  _Shore(this._n, this._m, this.beat);
  final Noise _n, _m;
  final double beat;

  static const _cols = SeaWater.columns, _sun = SeaWater.sunX;

  /// Waves are numbered by their arrival.
  List<SeaRoll> at(double t) {
    final now = (t - SeaWater.firstBreak) / beat + 1, last = now.floor();
    return [for (int n = last - 2; n <= last; n++) _roll(n, now - n, t)];
  }

  static double _own(int n) {
    final v = sin(n * 12.9898 + 4.1) * 43758.5453;
    return v - v.floorToDouble();
  }

  /// How high wave [n] stands along the shore, 0 to 1.
  double _crest(int n, double x) {
    final v = _n.at(x * .0074 + n * 3.1, n * 1.7);
    return .16 + .84 * v * v * (3 - 2 * v);
  }

  /// Where the front of wave [n] is at age [a].
  double _front(int n, double a, double x) {
    final reach = 890 + 34 * _own(n);
    final double y;
    if (a < 1.12) {
      y = mix(752, 828, pow(a / 1.12, 1.3).toDouble());
    } else if (a < 1.95) {
      final f = 1 - (a - 1.12) / .83;
      y = mix(828, reach, 1 - f * f);
    } else {
      final f = (a - 1.95) / 1.05;
      y = mix(reach, reach - 54, f * f * (2 - f));
    }
    final open = smooth(.6, 1.7, a);
    // Lobes that point up the sand, with small notches between them.
    final large = (_n.at(x * .0105 + n * 5.3, a * .3) * 2 - 1).abs();
    final small = (_m.at(x * .034 + n * 2.1, a * .45) * 2 - 1).abs();
    return y +
        (_n.at(x * .0062 + n * 9.7, a * .2) - .5) * mix(8, 50, open) +
        (.4 - large) * mix(2, 25, open) +
        (.4 - small) * mix(1, 9, open) +
        (_m.at(x * .13 + n, a) - .5) * mix(1, 3.2, open);
  }

  static double _near(double x, double wide) =>
      exp(-pow((x - _sun) / wide, 2)).toDouble();

  SeaRoll _roll(int n, double a, double t) {
    final front = Float32List(_cols), crest = Float32List(_cols);
    final broken = Float32List(_cols), bead = Float32List(_cols);
    final gone = 1 - smooth(2.2, 3.0, a), old = smooth(1.2, 2.7, a);
    for (int q = 0; q < _cols; q++) {
      final x = SeaWater.column(q);
      front[q] = _front(n, a, x);
      crest[q] = _crest(n, x);
      // It breaks at its peaks first, then along its length.
      broken[q] = smooth(0, .30, a - 1.02 + .42 * crest[q]);
      bead[q] =
          (.9 + 2.6 * (1 - old)) *
          (.25 + 1.25 * _m.at(x * .075 + n * 3, a * .9)) *
          broken[q];
    }
    final out = SeaRoll(a, front, bead)
      ..rise = smooth(.02, 1.0, a) * (1 - smooth(1.18, 1.6, a));
    if (out.rise > .01) out.wave = _wave(a, out.rise, front, crest);
    final wash = smooth(1.05, 1.5, a) * gone;
    if (wash > 0) out.sheet = _sheet(n, t, wash, front);
    if (a > 1.05) {
      out.lace = _foam(n, a, front, crest, broken, gone, old, froth: false);
    }
    if (a >= .55 && a < 1.95) {
      out.froth = _foam(n, a, front, crest, broken, gone, old, froth: true);
    }
    return out;
  }

  static const _profile = [
    -3.4, -2.3, -1.5, -.9, -.45, -.16, .0, .10, //
    .22, .38, .56, .76, .94, 1.2, 1.6, 2.2,
  ];

  Mesh _wave(double a, double rise, Float32List front, Float32List crest) {
    final out = Mesh(_cols, _profile.length), high = SeaSky.at(190);
    for (int q = 0; q < _cols; q++) {
      final x = SeaWater.column(q), near = _near(x, 105);
      final tall = 3 + 33 * crest[q] * rise;
      final show = rise * smooth(.12, .5, crest[q] + a * .2);
      for (final (r, o) in _profile.indexed) {
        final Rgb ink;
        final double alpha;
        if (o < 0) {
          ink = SeaSky.at(96 - o * 60).mix(const Rgb(1, .82, .62), near * .4);
          alpha = smooth(-3.4, -.2, o) * .74 * show;
        } else {
          // Thin near the lip, where the low sun shines through; deep below.
          ink = const Rgb(.33, .55, .54)
              .mix(const Rgb(1, .74, .50), .22 + near * .5)
              .mix(const Rgb(.04, .17, .26), sqrt(clamp(o)))
              .mix(high, smooth(.55, 1.3, o) * .5);
          alpha = show * (1 - smooth(.7, 2.2, o)) * .96;
        }
        out.put(
          q,
          r,
          x,
          front[q] + (o < 0 ? o * tall * .6 : o * tall),
          ink.argb(alpha),
        );
      }
    }
    return out;
  }

  /// A thin sheet of water, clear at its edge.
  Mesh _sheet(int n, double t, double wash, Float32List front) {
    const rows = 16;
    final out = Mesh(_cols, rows);
    for (int q = 0; q < _cols; q++) {
      final x = SeaWater.column(q);
      for (int r = 0; r < rows; r++) {
        final f = r / (rows - 1), y = mix(768, front[q], f);
        final ripple = _n.fbm(x * .011 + 4 + n, y * .06 - t * .42, 3) - .5;
        final ink = SeaSky.at((y - SeaWater.horizon) * .60 - 18 + ripple * 190)
            .mix(const Rgb(.16, .31, .43), .34)
            .screen(
              const Rgb(1, .80, .55),
              _near(x - ripple * 60, 52) * .5 + max(0, ripple) * .3,
            );
        out.put(
          q,
          r,
          x,
          y,
          ink.argb(
            wash * mix(.9, .22, pow(f, 2.6).toDouble()) * smooth(.04, .5, f),
          ),
        );
      }
    }
    return out;
  }

  /// [froth] where the wave breaks, or else the lace that opens and thins.
  Mesh _foam(
    int n,
    double a,
    Float32List front,
    Float32List crest,
    Float32List broken,
    double gone,
    double old, {
    required bool froth,
  }) {
    const rows = 24;
    final out = Mesh(_cols, rows);
    final deep = mix(6, 112, smooth(1.0, 1.95, a));
    final fresh = 1 - smooth(1.15, 1.95, a);
    final falling = 1 - smooth(1.12, 1.5, a);
    final d = froth ? min(deep, 34.0) : deep;
    for (int q = 0; q < _cols; q++) {
      final x = SeaWater.column(q), aside = (x - 270) / SeaWater._focal;
      final fall = (4 + 31 * crest[q]) * falling * broken[q];
      final long = (d + fall) * (.7 + .6 * _n.at(x * .011 + n, 2));
      final steep = smooth(0, 9, fall);
      final rim = _m.at(x * .055 + n * 4, a * 1.4 + 2);
      for (int r = 0; r < rows; r++) {
        // 0 out at sea, 1 at the front.
        final f = r / (rows - 1), y = front[q] + fall - long * (1 - f);
        final z =
            SeaWater._eye * SeaWater._focal / max(1, y - SeaWater.horizon);
        final i = (r * _cols + q) * 2;
        out.uv[i] = (aside * z + n * .77) * 250;
        out.uv[i + 1] =
            (z + (a - 1) * .35) * 250 + fall * 3.2 * f + (froth ? a * 60 : 0);
        final double v;
        if (froth) {
          // Ragged at both rims.
          v =
              smooth(0, .22 + .3 * rim, f) *
              (1 - smooth(.72 + .26 * rim, 1.0, f) * .8 * smooth(0, 7, fall)) *
              broken[q] *
              fresh *
              1.25;
        } else {
          v =
              (pow(f, 3.2) * .95 + .40 * smooth(0, .4, f)) *
              broken[q] *
              smooth(1.05, 1.6, a) *
              (1 - old * .55) *
              gone *
              (.45 + 1.1 * _n.at(x * .013 + n * 2, f * 1.6 + a * .6)) *
              1.5;
        }
        final shade = mix((1 - f) * .5, smooth(.2, 1, f) * .8, steep);
        out.put(
          q,
          r,
          x,
          y,
          const Rgb(1, .95, .89).mix(const Rgb(.70, .62, .76), shade).argb(v),
        );
      }
    }
    return out;
  }
}
