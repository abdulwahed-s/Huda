import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';

import '../../engine/noise.dart';
import '../../engine/sketch.dart';
import '../../engine/solid.dart';

/// The rose at one moment of its opening, as pixels.
class RosePicture {
  RosePicture(this.pixels, this.width, this.height, this.size, this.dew);

  /// Premultiplied, over [roseArea].
  final Uint8List pixels;
  final int width, height;

  /// How large the flower is: the radius of a disc that covers as much.
  final double size;

  /// Where its drops of dew lie, round its middle.
  final List<(double, double)> dew;
}

/// What the picture of the flower covers, in leaf units round its middle.
const roseArea = (left: -250.0, top: -240.0, width: 500.0, height: 440.0);

/// Drops of dew: petal, place across and along it, size, lean.
const roseDew = [
  (40, .42, .74, 6.6, .2),
  (40, .60, .84, 4.2, .1),
  (38, .50, .80, 5.6, -.3),
  (37, .30, .82, 4.4, .3),
  (35, .55, .90, 5.0, -.2),
  (39, .66, .78, 6.0, .3),
  (33, .5, .93, 3.6, .0),
  (41, .35, .70, 5.0, .1),
];

/// Works out the rose [open] (0 a bud, 1 in full bloom) at [res] pixels for a
/// leaf unit, away from the UI.
Future<RosePicture> pictureRose(double open, double res) =>
    Isolate.run(() => _picture(open, res));

const _size = 196.0;
final _eye = Eye(.80, .10);
final _sun = (_eye.right * -.58 + _eye.up * .62 + _eye.to * .53).unit;

RosePicture _picture(double open, double res) {
  final petals = _Petals(42, 11);
  final all = petals.at(open, .35 + open * .10);
  petals.light(all, _eye, _sun);
  final (px, w, h) = paintSolids(all, _eye, roseArea, 0, 0, _size, res);
  int covered = 0;
  for (int i = 3; i < px.length; i += 4) {
    if (px[i] > 127) covered++;
  }
  return RosePicture(px, w, h, sqrt(covered / pi) / res, [
    for (final (petal, across, along, _, _) in roseDew)
      () {
        final o = all[petal];
        final (x, y, _) = _eye.project(
          o.at((across * (o.nu - 1)).round(), (along * (o.nv - 1)).round()),
          _size,
        );
        return (x, y);
      }(),
  ]);
}

class _Petals {
  _Petals(this.count, int seed) : _n = Noise(seed) {
    final r = Random(seed);
    for (int i = 0; i < count; i++) {
      _own.add([for (int k = 0; k < 6; k++) r.nextDouble() * 2 - 1]);
    }
  }
  final int count;
  final Noise _n, _m = Noise(77);

  /// What makes each petal a little different from the next.
  final _own = <List<double>>[];

  static const _nu = 33, _nv = 28, _rows = 72, _steps = 56;

  static final _pink = Ramp(const [
    (.00, 0x640b30),
    (.17, 0x8f1c45),
    (.36, 0xc23f63),
    (.55, 0xe2738a),
    (.73, 0xf4a4ae),
    (.88, 0xfccac9),
    (1.0, 0xffece6),
  ]);

  /// The petals at [open], facing [turn].
  ///
  /// They are shells inside one another. Each lies on a slow spiral: one side
  /// tucks under its neighbour and the other lies over it, so that no two
  /// surfaces ever cross.
  List<Patch> at(double open, double turn) {
    // One table of nested shells: radius and height, by layer and length.
    const row = _steps + 1;
    final rr = Float64List((_rows + 1) * row), yy = Float64List(rr.length);
    for (int l = 0; l <= _rows; l++) {
      final q = l / _rows;
      final o = clamp(
        pow(q, 1.30 - .30 * open).toDouble() * (.30 + .74 * open),
      );
      final length = mix(.74, 1.22, pow(q, .9).toDouble());
      double r = .012 + .060 * q, y = mix(.06, -.10, q);
      for (int k = 0; k <= _steps; k++) {
        final v = k / _steps;
        rr[l * row + k] = r;
        yy[l * row + k] = y;
        final ph =
            mix(.50, 1.34, pow(q, .55).toDouble()) * (1 - smooth(0, .36, v)) +
            mix(-.16, .60, pow(o, .9).toDouble()) * smooth(.05, .42, v) +
            mix(.05, 1.45, pow(o, 1.5).toDouble()) *
                smooth(mix(.70, .44, o), 1.06, v);
        r += sin(ph) * length / _steps;
        y += cos(ph) * length / _steps;
      }
    }
    (double, double) shell(double q, double v) {
      final a = clamp(q) * _rows, b = clamp(v) * _steps;
      final l = min(_rows - 1, a.floor()), k = min(_steps - 1, b.floor());
      final fa = a - l, fb = b - k, i = l * row + k, j = i + row;
      double read(Float64List f) =>
          (f[i] * (1 - fb) + f[i + 1] * fb) * (1 - fa) +
          (f[j] * (1 - fb) + f[j + 1] * fb) * fa;
      return (max(.004, read(rr)), read(yy));
    }

    final out = <Patch>[];
    for (int i = 0; i < count; i++) {
      final q = i / (count - 1), own = _own[i];
      final az = turn + i * 2.399963 + own[1] * .16;
      // Inner petals wrap most of the way round; outer ones stand apart.
      final span = mix(2.25, .92, pow(q, .75).toDouble()) * (1 + own[3] * .08);
      final tall = 1 + own[2] * .045;
      final s = Patch(_nu, _nv);
      for (int jv = 0; jv < _nv; jv++) {
        final v = mix(.30 * q, 1, _along(jv));
        for (int iu = 0; iu < _nu; iu++) {
          final w = _across(iu), off = w.abs();
          final round = sqrt(max(0, 1 - pow(off, mix(2.1, 2.6, q))));
          final tip =
              tall *
              (mix(mix(.70, .50, q), 1, round) +
                  .035 * q * exp(-pow(w / .15, 2)) +
                  .05 * (_n.at(w * 1.5 + i * 3.1, i * 1.3) - .5) * round);
          final vv = v * tip;
          var (r, y) = shell(q + w * mix(1.9, 1.35, q) / count, vv);
          // The sides roll back, which draws the outer petals to a point.
          final roll =
              pow(off, 3.2) *
              smooth(.45, 1, v) *
              smooth(.30, .95, q) *
              (.35 + .65 * open);
          r += roll * .13;
          y -= roll * .24;
          final wave =
              (_n.fbm(w * 1.7 + i * 5.7, vv * 1.6 + i, 3) - .5) *
                  mix(.03, .17, q * q) *
                  smooth(.25, 1, vv) +
              (_m.at(w * 2.6 + i * 1.9, i * 2.3) - .5) *
                  .07 *
                  q *
                  q *
                  smooth(.6, 1, vv);
          r += wave;
          y += wave * .5;
          final an = az + w * span * (.80 + .20 * smooth(0, .4, vv));
          s.put(iu, jv, V3(cos(an) * r, y, sin(an) * r));
        }
      }
      s.normals();
      out.add(s);
    }
    return out;
  }

  /// Places on a petal, closer together at its rims: 0 to 1 along it, and -1
  /// to 1 across.
  static double _along(int j) => 1 - pow(1 - j / (_nv - 1), 1.35).toDouble();
  static double _across(int i) {
    final g = i / (_nu - 1) * 2 - 1;
    return g.sign * (1 - pow(1 - g.abs(), 1.25));
  }

  void light(List<Patch> petals, Eye eye, V3 sun) {
    final map = LightMap(sun, 1.7);
    petals.forEach(map.add);
    final rim = Rgb.hex(0xffeae6), throat = Rgb.hex(0xf6d3a0);
    final glow = Rgb.hex(0xff8478);
    for (final (i, s) in petals.indexed) {
      final q = i / (petals.length - 1), own = _own[i];
      for (int jv = 0; jv < _nv; jv++) {
        final v = _along(jv);
        for (int iu = 0; iu < _nu; iu++) {
          final w = _across(iu).abs(), pos = s.at(iu, jv);
          V3 n = s.normal(iu, jv);
          double face = n.dot(eye.to);
          if (face < 0) {
            n = n * -1;
            face = -face;
          }
          final nl = n.dot(sun), over = pos + n * .02;
          final open =
              map.lit(over, .035, 1) * .55 + map.lit(over, .05, 3) * .45;
          final fill = clamp(
            face * .7 - n.dot(eye.up) * .45 + n.dot(eye.right) * .35,
          );
          final day = clamp(nl * .62 + .38) * mix(.46, 1, open);
          // Deep between the petals little light arrives.
          final deep =
              mix(.30, 1, smooth(.02, .86, v)) *
              mix(.72, 1, smooth(0, .5, q + v * .4));
          final lum =
              (.10 + .68 * day + .19 * fill) * deep +
              (smooth(.45, 1.0, v) - .5) * .13 +
              (q - .5) * .08 +
              own[5] * .03;
          // A thin petal lets the light through from behind.
          final through = clamp(-nl * .9 + .10) * open;
          final sheen = pow(1 - face, 3).toDouble() * .26 * open * deep;
          final edge = max(
            smooth(.95, 1, v),
            smooth(.95, 1, w) * smooth(.3, .8, v),
          );
          s.ink(
            iu,
            jv,
            _pink
                .read(clamp(lum))
                .screen(glow, through * deep * .40)
                .mix(throat, (1 - smooth(.0, .30, v)) * .42 * q * deep)
                .screen(const Rgb(1, .95, .93), sheen)
                .mix(rim, edge * .55 * mix(.45, 1, open) * mix(.55, 1, deep)),
          );
        }
      }
    }
  }
}
