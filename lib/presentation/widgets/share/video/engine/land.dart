import 'dart:isolate';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'ground.dart';
import 'noise.dart';
import 'sketch.dart';

/// One rise in a line of mountains: where it stands, how high and how wide
/// it is. A lower [power] makes it more pointed.
class Peak {
  const Peak(this.x, this.height, this.width, [this.power = 2]);
  final double x, height, width, power;
}

/// The ground a film stands on: mountains, an old city, grass.
extension LandBrush on Sketch {
  /// A range of mountains, computed as real ground: ridges that branch on
  /// their way down, the shadows they throw on each other, and snow where it
  /// can lie.
  ///
  /// [top] is the height of the land between its [peaks]. [sun] is the side
  /// of the light, -1 left and 1 right. The foot fades into [haze] between
  /// [hazeFrom] and [hazeTo] under the crest, [hazeMost] of it. A [rough]ness
  /// below 12 makes soft hills. [snow] reaches that far down from the crest.
  Future<void> mountains(
    String id,
    Rect area, {
    required int seed,
    required double top,
    required List<Peak> peaks,
    required int light,
    required int mid,
    required int shade,
    required int haze,
    required double rough,
    double size = .021,
    required double sun,
    required double hazeFrom,
    required double hazeTo,
    double hazeMost = 1,
    double snow = 0,
    int snowLight = 0xfffaf0,
    int snowShade = 0xb9c6dc,
    double? foot,
    double scale = 1.25,
  }) async {
    final range = _Range(
      left: area.left,
      top: area.top,
      width: (area.width * scale).round(),
      height: (area.height * scale).round(),
      scale: scale,
      seed: seed,
      land: top,
      peaks: peaks,
      ramp: Ramp([(0, shade), (.46, mid), (1, light)]),
      haze: Rgb.hex(haze),
      hazeFrom: hazeFrom,
      hazeTo: hazeTo,
      hazeMost: hazeMost,
      rough: rough,
      size: size,
      sun: sun,
      snow: snow,
      snowLight: Rgb.hex(snowLight),
      snowShade: Rgb.hex(snowShade),
      foot: foot ?? area.bottom,
    );
    final bytes = await _Range.run(range);
    keep(id, area, await imageOf(bytes, range.width, range.height));
  }

  /// Flat roofs, [domes] and [minarets] (each at x, so high) standing on
  /// [base]. [rim] is the light from behind that catches the edges; of the
  /// windows, the part [lit] is warm, and their places are added to [lamps].
  void oldCity(
    int seed,
    double base, {
    required int wall,
    required int dark,
    required int rim,
    double z = 1,
    double tall = 1,
    double lit = .5,
    List<Offset>? lamps,
    List<(double, double)> minarets = const [],
    List<(double, double)> domes = const [],
  }) {
    const window = 0xffc873, deep = 140.0;
    final r = Random(seed);

    void house(double x, double w, double h) {
      final y = base - h;
      rect(
        x,
        y,
        w,
        h + deep,
        grad(x, y, x + w * .4, base + deep * .6, [
          blend(wall, rim, .16),
          wall,
          dark,
        ]),
      );
      rect(x, y, w * .16, h + deep, dark, .35);
      // The parapet and its light.
      final teeth = r.nextInt(3) == 0;
      rect(x - z, y - 2.6 * z, w + 2 * z, 3 * z, blend(wall, rim, .35));
      line(x - z, y - 2.8 * z, x + w + z, y - 2.8 * z, rim, .9 * z, .8);
      if (teeth) {
        for (double i = x + 2 * z; i < x + w - 3 * z; i += 6 * z) {
          rect(i, y - 6 * z, 3 * z, 4 * z, wall);
          line(i, y - 6 * z, i + 3 * z, y - 6 * z, rim, .7 * z, .8);
        }
      }
      final arched = r.nextBool();
      for (double b = y + 8 * z; b < base + deep * .6; b += 15 * z) {
        for (double i = x + 6 * z; i < x + w - 6 * z; i += 10 * z) {
          if (r.nextInt(4) == 0) continue;
          final on = r.nextDouble() < lit;
          final k = on ? window : blend(dark, 0x000010, .25);
          final a = on ? .75 + r.nextDouble() * .25 : .6;
          if (arched) {
            path(
              Path()
                ..moveTo(i - 1.7 * z, b + 6 * z)
                ..lineTo(i - 1.7 * z, b + 2 * z)
                ..quadraticBezierTo(i - 1.7 * z, b, i, b - 1.2 * z)
                ..quadraticBezierTo(i + 1.7 * z, b, i + 1.7 * z, b + 2 * z)
                ..lineTo(i + 1.7 * z, b + 6 * z)
                ..close(),
              k,
              0,
              a,
            );
          } else {
            rect(i - 1.5 * z, b, 3 * z, 5 * z, k, a);
          }
          if (on) lamps?.add(p(i, b + 2.5 * z));
        }
      }
    }

    for (final (x, h) in domes) {
      final w = h * .74, neck = base - h * .42;
      rect(
        x - w * .62,
        neck,
        w * 1.24,
        h * .42 + deep,
        grad(x - w, 0, x + w, 0, [blend(wall, rim, .2), wall, dark]),
      );
      line(x - w * .66, neck, x + w * .66, neck, rim, 1.1 * z, .85);
      final f = Path()
        ..moveTo(x - w * .5, neck)
        ..cubicTo(
          x - w * .66,
          base - h * .72,
          x - w * .26,
          base - h * .90,
          x,
          base - h,
        )
        ..cubicTo(
          x + w * .26,
          base - h * .90,
          x + w * .66,
          base - h * .72,
          x + w * .5,
          neck,
        )
        ..close();
      path(
        f,
        grad(x - w * .5, 0, x + w * .5, 0, [blend(wall, rim, .55), wall, dark]),
      );
      path(f, rim, .9 * z, .7);
      for (int i = -2; i <= 2; i++) {
        path(
          Path()
            ..moveTo(x + i * w * .19, neck)
            ..quadraticBezierTo(x + i * w * .22, base - h * .78, x, base - h),
          rim,
          .5 * z,
          .28,
        );
      }
      line(x, base - h, x, base - h - 9 * z, rim, z);
      crescent(x, base - h - 11 * z, 2.6 * z, rim, z);
    }

    for (final (x, h) in minarets) {
      final w = 5.4 * z;
      final body = grad(x - w, 0, x + w, 0, [
        blend(wall, rim, .55),
        wall,
        dark,
      ]);
      rect(x - w, base - h * .62, w * 2, h * .62 + deep, body);
      rect(x - w * 1.5, base - h * .64, w * 3, 3 * z, body);
      line(
        x - w * 1.5,
        base - h * .64,
        x + w * 1.5,
        base - h * .64,
        rim,
        z,
        .85,
      );
      rect(x - w * .7, base - h * .84, w * 1.4, h * .21, body);
      rect(x - w * 1.15, base - h * .855, w * 2.3, 2.6 * z, body);
      line(
        x - w * 1.15,
        base - h * .855,
        x + w * 1.15,
        base - h * .855,
        rim,
        .9 * z,
        .85,
      );
      path(
        Path()
          ..moveTo(x - w * .75, base - h * .85)
          ..quadraticBezierTo(x - w * .6, base - h * .93, x, base - h)
          ..quadraticBezierTo(
            x + w * .6,
            base - h * .93,
            x + w * .75,
            base - h * .85,
          )
          ..close(),
        body,
      );
      line(x, base - h, x, base - h - 7 * z, rim, .9 * z);
      for (final f in const [.72, .5, .28]) {
        rect(x - 1.1 * z, base - h * f, 2.2 * z, 5 * z, window, .9);
        lamps?.add(p(x, base - h * f + 2.5 * z));
      }
    }

    for (double x = -10 - r.nextDouble() * 20; x < 550;) {
      final w = (20 + r.nextDouble() * 34) * z;
      house(x, w, (14 + r.nextDouble() * 46) * z * tall);
      x += w * (.82 + r.nextDouble() * .22);
    }
  }

  /// The small open crescent on top of a dome.
  void crescent(double x, double y, double r, int k, double w) => path(
    Path()..addArc(Rect.fromCircle(center: p(x, y), radius: r), -.6, 4.3),
    k,
    w,
  );

  /// [n] blades of grass from [x0] to [x1], standing on [y], in the inks [k].
  void grass(
    double x0,
    double x1,
    double Function(double x) y,
    int n,
    int seed,
    List<int> k, {
    required double tall,
    required double lean,
    required double w,
  }) {
    final r = Random(seed);
    for (int i = 0; i < n; i++) {
      final x = mix(x0, x1, r.nextDouble()), foot = y(x) + r.nextDouble() * 5;
      final h = tall * (.45 + r.nextDouble() * .75);
      final b = (r.nextDouble() - .5) * 2 * lean * h;
      path(
        Path()
          ..moveTo(x - w * .5, foot)
          ..quadraticBezierTo(x + b * .25, foot - h * .62, x + b, foot - h)
          ..quadraticBezierTo(
            x + b * .3 + w * .6,
            foot - h * .5,
            x + w * .5,
            foot,
          )
          ..close(),
        k[r.nextInt(k.length)],
      );
    }
  }
}

/// A range of mountains to compute; see [LandBrush.mountains]. It is looked
/// at from the front and a little from above, row after row from the crest
/// to the foot, and nearer rows hide what is behind them.
class _Range {
  _Range({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.scale,
    required int seed,
    required this.land,
    required this.peaks,
    required this.ramp,
    required this.haze,
    required this.hazeFrom,
    required this.hazeTo,
    required this.hazeMost,
    required this.rough,
    required this.size,
    required this.sun,
    required this.snow,
    required this.snowLight,
    required this.snowShade,
    required this.foot,
  }) : _n = Noise(seed),
       _m = Noise(seed + 9);

  final double left, top, scale, land, foot, rough, size, sun, snow;
  final double hazeFrom, hazeTo, hazeMost;
  final int width, height;
  final List<Peak> peaks;
  final Ramp ramp;
  final Rgb haze, snowLight, snowShade;
  final Noise _n, _m;

  static Future<Uint8List> run(_Range range) => Isolate.run(range._picture);

  /// Rows of ground, how far apart the first and the last are, and how much
  /// of that is seen from above.
  static const _rows = 190, _deep = 150.0, _tilt = .22;

  bool get _soft => rough < 12;

  double _crest(double x) {
    double y = land;
    for (final v in peaks) {
      y -= v.height * exp(-pow((x - v.x).abs() / v.width, v.power));
    }
    return y;
  }

  /// Worn ridges, 0 to about 1. Where the ground is already steep the finer
  /// forms are weaker, as if water had washed them out.
  double _worn(double x, double z) {
    double v = 0, a = 1, sum = 0, dx = 0, dz = 0;
    double qx = x * size * .78 + 31.7, qz = z * size * .78 * .8 + 12.3;
    for (int o = 0; o < (_soft ? 4 : 7); o++) {
      var (k, kx, kz) = _n.slope(qx, qz);
      if (o < 3 && !_soft) {
        // The large forms are sharp along their tops.
        final up = 2 * k - 1, side = up < 0 ? 1.0 : -1.0;
        k = 1 - up.abs();
        k = k * k * (1.6 - .6 * k);
        kx *= 1.7 * side;
        kz *= 1.7 * side;
      }
      dx += kx * .55;
      dz += kz * .55;
      v += a * k / (1 + dx * dx + dz * dz);
      sum += a;
      a *= .47;
      final next = 1.62 * qx + 1.18 * qz;
      qz = -1.18 * qx + 1.62 * qz;
      qx = next;
    }
    return v / sum;
  }

  int get _stride => width + 2;

  /// The height of the ground at every point of every row.
  Float64List _ground() {
    final g = Float64List(_stride * (_rows + 1));
    final amp = rough * (_soft ? 2.2 : 3.3);
    for (int k = 0; k <= _rows; k++) {
      final z = k / _rows;
      for (int i = 0; i < _stride; i++) {
        final x = left + (i - .5) / scale;
        final crest = .66 + .16 * (_m.at(x * .013, 3) - .5);
        final s = z / crest;
        final rise = s < 1 ? s * (.45 + .55 * s) : max(.0, 1 - (s - 1) * 1.5);
        g[k * _stride + i] =
            (foot - _crest(x) - crest * _deep * _tilt) * rise +
            amp * (_worn(x, z * _deep) - .30) * (.30 + .70 * rise);
      }
    }
    return g;
  }

  /// The shadows that ridges throw sideways across the valleys.
  Float64List _shadows(Float64List g) {
    final dark = Float64List(g.length);
    final fall = (_soft ? .34 : .62) / scale;
    for (int k = 0; k <= _rows; k++) {
      double top = -1e9;
      for (int j = 0; j < _stride; j++) {
        final o = k * _stride + (sun < 0 ? j : _stride - 1 - j);
        top = max(top - fall, g[o]);
        dark[o] = smooth(0, _soft ? 9 : 5, top - g[o]);
      }
    }
    return dark;
  }

  Uint8List _picture() {
    final g = _ground(), dark = _shadows(g);
    final out = ColumnPicture(width, height);
    final lx = (_soft ? .62 : .74) * sun, ly = _soft ? .62 : .52;
    const lz = -.36, dz = _deep / _rows;
    for (int i = 0; i < width; i++) {
      final x = left + (i + .5) / scale, crown = _crest(x);
      out.start(i);
      for (int k = 0; k < _rows && !out.full; k++) {
        final o = k * _stride + i + 1;
        final y = (foot - g[o] - k * dz * _tilt - top) * scale;
        if (out.hidden(y)) continue;
        final nx = -(g[o + 1] - g[o - 1]) * scale / 2;
        final nz =
            -(g[o + _stride] - g[k == 0 ? o : o - _stride]) /
            (dz * (k == 0 ? 1 : 2));
        final nn = sqrt(nx * nx + 1 + nz * nz);
        final sunny =
            max(0.0, (nx * lx + ly + nz * lz) / nn) * (1 - dark[o] * .86);
        double v = clamp(
          .10 +
              sunny * 1.05 +
              (_m.fbm(x * .07, k * .09, 3) - .5) * (_soft ? .08 : .20),
        );
        // Six flat tones, a little soft where they meet.
        final q = v * 6, step = q.floorToDouble();
        v = (step + smooth(.25, .75, q - step)) / 6;
        Rgb ink = ramp.read(v);
        final under = top + y / scale - crown;
        if (snow > 0) {
          final lies =
              smooth(
                snow + 26,
                snow - 20,
                under + 40 * (_m.fbm(x * .035, k * .05, 4) - .5) * 2,
              ) *
              smooth(.24, .44, 1 / nn);
          ink = ink.mix(snowShade.mix(snowLight, smooth(.22, .60, v)), lies);
        }
        ink =
            ink.mix(
              haze,
              clamp(
                hazeMost * smooth(hazeFrom, hazeTo, under) + .16 * k / _rows,
              ),
            ) *
            (1 + (_m.at(x * 1.3, k * .9) - .5) * .04);
        out.fill(y, ink);
      }
    }
    return out.pixels;
  }
}
