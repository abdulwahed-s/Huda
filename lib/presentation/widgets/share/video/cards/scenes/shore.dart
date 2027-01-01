import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/water.dart';
import '../card_page.dart';

/// After a mistake: the sand is all dents and furrows. Wave after wave runs
/// over it, and after the last one it is smooth, as on its first day.
class ShorePage extends CardPage {
  ShorePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb0875a,
          gleam: 0xfff0d0,
          ink: 0x213a4e,
          accent: 0x9c4428,
          sheet: [0xf6f3ec, 0xd9e6e6, 0x9fc0c6],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1e364a,
    lit: 0xad401c,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x3a5264,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x203a4e, second: 0x46606f, accent: 0x9d421e);
  @override
  (double, double) get coverRoom => (52, 420);
  @override
  (double, double) get ayahRoom => (44, 584);
  @override
  (double, double) get letterRoom => (48, 580);
  @override
  double get coverSize => 128;
  @override
  FilmNature get nature => around(NatureSound.shore);

  double get _down => mix(mix(0, 116, rise), 104, back);
  static const _sea = 548.0;
  static double _soft(double x, double y) =>
      smooth(120, 260, y) * (1 - smooth(480, 560, y));

  static (Rgb, double) _sand(Noise n, double x, double y) {
    final f = clamp((y - 640) / 330),
        v =
            (n.fbm(x * .010, y * .026, 5) - .5) * .10 +
            (n.at(x * 1.3, y * 1.3) - .5) * .06 +
            (n.fbm(x * .05, y * .16, 3) - .5) * .05;
    return (
      Rgb.hex(0xd9c3a4)
              .mix(Rgb.hex(0xf0dcb8), smooth(0, .5, f))
              .mix(Rgb.hex(0xe2c49a), smooth(.5, 1, f)) *
          (1 + v),
      1,
    );
  }

  static double _hash(int i, int j, int k) {
    int h = (i * 374761393 + j * 668265263 + k * 1274126177) & 0x7fffffff;
    h = ((h ^ (h >> 13)) * 1103515245) & 0x7fffffff;
    return ((h ^ (h >> 16)) & 0xffff) / 0xffff;
  }

  /// One dent: its middle, and how it is turned and stretched.
  static (double, double, double, double, double, double) _dent(int a, int b) {
    final turn = _hash(a, b, 3) * 3.2;
    final long = .32 + .24 * _hash(a, b, 4), wide = .25 + .17 * _hash(a, b, 5);
    return (
      a + .15 + .7 * _hash(a, b, 1),
      b + .15 + .7 * _hash(a, b, 2),
      cos(turn) / long,
      sin(turn) / long,
      cos(turn) / wide,
      sin(turn) / wide,
    );
  }

  static const _row = 64;
  static final _walked = [
    for (int b = 0; b < _row; b++)
      for (int a = 0; a < _row; a++) _dent(a, b),
  ];

  /// Sand that many have walked over: dents with soft rims.
  static double _dents(double u, double v) {
    final i = u.floor(), j = v.floor();
    double h = 0;
    for (int b = j - 1; b <= j + 1; b++) {
      for (int a = i - 1; a <= i + 1; a++) {
        final (mx, my, cl, sl, cw, sw) = _walked[b * _row + a];
        final x = u - mx, y = v - my, p = x * cl + y * sl, q = y * cw - x * sw;
        final rr = p * p + q * q;
        if (rr >= 2.56) continue;
        final rim = (sqrt(rr) - 1.08) / .22;
        if (rr < 1) h -= (1 - rr) * (1 - rr) * .30;
        h += exp(-rim * rim) * .10;
      }
    }
    return h;
  }

  static (Rgb, double) _rough(Noise n, double x, double y) {
    final far = 150 / (y - 556),
        u = (x - 270) * far * .034 + 40,
        v = far * 16.5,
        bend = .30 * (n.fbm(u * .5, v * .5, 3) - .5);
    double h(double a, double b) =>
        _dents(a + bend, b + bend) + .10 * (n.fbm(a * 1.6, b * 1.6, 4) - .5);
    const s = .035;
    final h0 = h(u, v),
        light = ((h(u + s, v) - h0) * -.55 + (h(u, v + s) - h0) * -.85) / s;
    final k = _sand(n, x, y).$1,
        a = clamp(light * .62),
        b = clamp(-light * .62);
    return (
      k.mix(Rgb.hex(0x8a6a4c), .66 * b).mix(Rgb.hex(0xfff8e4), .74 * a),
      1,
    );
  }

  /// The net of foam that lies on water after a wave.
  static (Rgb, double) _net(Noise n, double x, double y) {
    final f = .5 + (y - 640) / 240,
        u = x / (30 * f) + .8 * (n.fbm(x * .02, y * .04, 3) - .5) + 30,
        v = y / (11 * f) + .8 * (n.fbm(x * .02 + 9, y * .04, 3) - .5);
    final i = u.floor(), j = v.floor();
    double a = 9, b = 9;
    for (int g = i - 1; g <= i + 1; g++) {
      for (int k = j - 1; k <= j + 1; k++) {
        final q = sqrt(
          pow(u - g - _hash(g, k, 1), 2) + pow(v - k - _hash(g, k, 2), 2),
        );
        if (q < a) {
          b = a;
          a = q;
        } else if (q < b) {
          b = q;
        }
      }
    }
    final patch = smooth(.40, .62, n.fbm(x * .010 + 3, y * .022, 4));
    return (
      const Rgb(1, 1, 1),
      (1 - smooth(.03, .15, b - a)) * patch * smooth(640, 700, y) * .85,
    );
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -170, 560, 960), const [
        (0, 0x9fc4da),
        (.30, 0xc6dde2),
        (.54, 0xeaeede),
        (.68, 0xfdeccc),
        (.75, 0xffd9ac),
        (1, 0xffd0a0),
      ], seed: 201),
      cloudBank(
        'clouds',
        box(-120, 180, 820, 390),
        seed: 82,
        light: 0xfffaf0,
        mid: 0xfbe2d0,
        shade: 0xc9c6d0,
        cover: .55,
        size: .0082,
        stretch: 5,
        soft: .07,
        sun: (.3, .9),
        alpha: .85,
        where: _soft,
      ),
      layWater(
        'sea',
        150,
        const [(0, 0xffe2b8), (.16, 0xbfdcd6), (.5, 0x7fbcc4), (1, 0x5fa6b4)],
        light: 0xffffff,
        dark: 0x3f8a9e,
        seed: 6,
        calm: .5,
      ),
      bakePixels(this, 'sand', box(-10, 664, 560, 446), 1.3, 5, _sand),
      bakePixels(this, 'rough', box(-10, 690, 560, 420), 1.6, 5, _rough),
      bakePixels(this, 'net', box(-60, 640, 660, 240), 1.6, 8, _net),
    ]);
  }

  /// How far the water comes up the beach: every wave a little further.
  static const _every = 6.2;
  double _reach(double at) {
    final i = ((at + 2.6) / _every).floor(),
        f = ((at + 2.6) / _every) % 1,
        top = 742.0 + 40 * i.clamp(0, 3) + 10 * sin(i * 2.4);
    final up = f < .36 ? s(f / .36) : 1 - s((f - .36) / .64);
    return 690 + (min(top, 872.0) - 690) * up;
  }

  double _edge(double x, double reach, [double k = 0]) =>
      reach +
      13 * sin(x * .017 + 1.3 + k) +
      6 * sin(x * .041 + 2 + k * 2) +
      3 * sin(x * .11 + t * .6);

  /// The highest the water has come so far, at time [at].
  late final List<double> _highest = () {
    final out = <double>[];
    double most = 0;
    for (double q = 0; q <= duration + .2; q += .1) {
      most = max(most, _reach(q));
      out.add(most);
    }
    return out;
  }();

  @override
  void paintWorld() {
    final down = _down, day = life;
    group(() {
      c.translate(0, down * .6);
      layer('sky');
      group(() {
        c.translate(-t * 1.7 + 14, 0);
        layer('clouds');
      });
    });
    final sx = 396.0, sy = 538 - 30 * day + down * .96;
    dot(
      sx,
      sy,
      250,
      radial(
        sx,
        sy,
        250,
        const [0xfff4d4, 0xffe0a8, 0xffe0a8],
        const [.85, .22, 0],
      ),
    );
    dot(sx, sy, 21, 0xfffef4);
    group(() {
      c.translate(0, down);
      water('sea', _sea);
      lightPath(
        sx,
        _sea,
        104,
        0xfff6da,
        a: .9,
        narrow: 26,
        wide: 110,
        count: 90,
      );
      // Breakers far out: they swell, whiten and run in.
      for (int i = 0; i < 4; i++) {
        final f = (t * .075 + i / 4) % 1,
            y = _sea + 16 + 118 * pow(f, 1.6),
            h = 1 + 7 * f,
            a = sin(pi * f);
        final line0 = Path(), back = Path();
        for (double x = -20; x <= 560; x += 14) {
          final yy =
              y +
              (2 + 5 * f) * sin(x * .012 + i * 2.1 + t * .16) +
              1.4 * sin(x * .05 + i);
          x == -20 ? line0.moveTo(x, yy) : line0.lineTo(x, yy);
          x == -20 ? back.moveTo(x, yy + h) : back.lineTo(x, yy + h);
        }
        path(back, 0x3f8a9e, h * 1.2, .34 * a);
        path(line0, 0xffffff, .8 + 3.6 * f, .85 * a);
      }
      layer('sand');
      // The dents go where the water has been.
      final reach = _reach(t),
          now = max(
            _highest[(t * 10).floor().clamp(0, _highest.length - 1)],
            reach,
          );
      // Wet sand holds the sky, up to the highest line.
      Path upTo(double r0, [double k = 0]) {
        final f = Path()..moveTo(-20, 630);
        for (double x = -20; x <= 560; x += 10) {
          f.lineTo(x, _edge(x, r0, k));
        }
        return f
          ..lineTo(560, 630)
          ..close();
      }

      final wet = upTo(now),
          dry = Path()
            ..addPath(wet, Offset.zero)
            ..addRect(box(-30, 600, 600, 620))
            ..fillType = PathFillType.evenOdd;
      mask(dry, () => layer('rough'));
      path(
        wet,
        grad(
          0,
          672,
          0,
          now + 14,
          const [0xf6e6cc, 0xb79a7a],
          null,
          const [.0, .36],
        ),
      );
      final rim = Path();
      for (double x = -20; x <= 560; x += 10) {
        x == -20 ? rim.moveTo(x, _edge(x, now)) : rim.lineTo(x, _edge(x, now));
      }
      path(rim, 0xe9cda2, 7, .6);
      mask(wet, () {
        dot(
          sx,
          700,
          210,
          radial(sx, 700, 210, const [0xffffff, 0xffeec8], const [.62, 0]),
        );
      });
      // The water itself: thin at its edge, with lace on it.
      final sheet = upTo(reach);
      path(sheet.shift(const Offset(0, 5)), 0x6a5a48, 0, .16);
      path(
        sheet,
        grad(
          0,
          632,
          0,
          reach + 10,
          const [0x62a9b6, 0x62a9b6, 0x9fd0d0, 0xe6f4ee],
          const [0, .16, .62, 1],
          const [0, .97, .78, .46],
        ),
      );
      mask(sheet, () {
        final f = ((t + 2.6) / _every) % 1;
        group(() {
          c.translate(5 * sin(t * .4), reach - 868);
          layer('net', .55 + .45 * sin(pi * f));
        });
        group(() {
          c.translate(
            -30 + 6 * sin(t * .33 + 1),
            660 - 640 + (reach - 868) * .3 - 40,
          );
          layer('net', .4);
        });
      });
      lightPath(
        sx,
        _sea,
        150,
        0xfffbe6,
        a: .8,
        narrow: 26,
        wide: 130,
        count: 110,
      );
      final foam = Path();
      for (double x = -20; x <= 560; x += 7) {
        final y = _edge(x, reach);
        x == -20 ? foam.moveTo(x, y) : foam.lineTo(x, y);
      }
      path(foam, 0xffffff, 7, .55);
      path(foam, 0xffffff, 3.2, .95);
      path(foam.shift(const Offset(0, 4)), 0x7a5f44, 1.6, .20);
      final r = Random(3);
      for (int i = 0; i < 80; i++) {
        final x = r.nextDouble() * 560 - 10,
            y = _edge(x, reach) - r.nextDouble() * 9 + 2;
        dot(x, y, 1 + r.nextDouble() * 2.3, 0xffffff, .85);
      }
    });
  }
}
