import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Rain in a courtyard: rings run over a stone basin, a clay spout fills it,
/// and everything in the pots drinks and comes into flower.
class YardPage extends CardPage {
  YardPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x8f8a5a,
          gleam: 0xfff3cf,
          ink: 0x183832,
          accent: 0x9a3a2a,
          sheet: [0xf2f6ee, 0xd3e2d8, 0x8fb0a4],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x15342e,
    lit: 0xad3a1a,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x2f4f48,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x173630, second: 0x3a5851, accent: 0x9d3a22);
  @override
  (double, double) get coverRoom => (54, 440);
  @override
  (double, double) get ayahRoom => (44, 578);
  @override
  (double, double) get letterRoom => (50, 590);
  @override
  double get coverSize => 128;
  @override
  FilmNature get nature => around(NatureSound.rain);

  double get _down => mix(mix(0, 118, rise), 106, back);
  double get _after => e(duration * .42, duration * .96);
  double _raining(double at) => 1 - .90 * e(duration * .45, duration * .92, at);
  static const _wallTop = 548.0,
      _foot = 734.0,
      _bx = 270.0,
      _by = 842.0,
      _rx = 176.0,
      _ry = 50.0;

  static (Rgb, double) _plaster(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .008, y * .010, 5) - .5) * .12 +
            (n.fbm(x * .06, y * .06, 3) - .5) * .04,
        wet =
            smooth(.40, .70, n.fbm(x * .02 + 9, y * .006, 4)) *
            smooth(560, 734, y);
    return (
      Rgb.hex(0xe9eee0)
              .mix(Rgb.hex(0xc5d3c4), smooth(560, 734, y))
              .mix(Rgb.hex(0x93a99c), wet * .55) *
          (1 + v),
      1,
    );
  }

  static double _soft(double x, double y) => 1 - smooth(420, 600, y);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('grey', box(-10, -140, 560, 800), const [
        (0, 0x9fb9b6),
        (.32, 0xbfd1ca),
        (.62, 0xdbe5da),
        (1, 0xeef1e2),
      ], seed: 161),
      washSky('clear', box(-10, -140, 560, 800), const [
        (0, 0x97c6d0),
        (.32, 0xc3dfd9),
        (.60, 0xeaf0d8),
        (.82, 0xfff0c6),
        (1, 0xffe2a8),
      ], seed: 162),
      cloudBank(
        'cloud',
        box(-60, -140, 1100, 740),
        seed: 52,
        light: 0xeef3ee,
        mid: 0xd0dcd6,
        shade: 0x9fb3b0,
        cover: .44,
        size: .0054,
        stretch: 2.8,
        soft: .10,
        sun: (.3, .9),
        alpha: .85,
        where: _soft,
      ),
      bake('trees', box(-10, 430, 560, 140), _trees, 2),
      bakePixels(
        this,
        'wall',
        box(-10, _wallTop, 560, _foot - _wallTop + 4),
        1.4,
        8,
        _plaster,
      ),
      bake('yard', box(-10, _wallTop - 16, 560, 580), _yard, 2.2),
      bake('pots', box(-10, 560, 560, 460), _pots, 2.2),
    ]);
  }

  void _trees() {
    final r = Random(6);
    for (int i = 0; i < 13; i++) {
      final x = i * 45.0 - 4 + r.nextDouble() * 14;
      roundTree(
        x,
        566,
        72 + r.nextDouble() * 38,
        dark: 0x2f6a50,
        mid: 0x6d9f68,
        hi: 0xd6e2a2,
        seed: i,
        wide: 1.25,
        fruit: i % 3 == 1 ? 0xe8772c : null,
        side: 1,
      );
    }
  }

  void _yard() {
    // The wall's crown of old tiles.
    for (double x = -8; x < 552; x += 17) {
      path(
        'M $x ${_wallTop + 6} Q ${x + 8.5} ${_wallTop - 13} ${x + 17} ${_wallTop + 6} Z',
        grad(x, 0, x + 17, 0, const [0x5f8f86, 0x9cc4b4, 0x3f6f6a]),
      );
    }
    rect(-10, _wallTop + 5, 560, 6, 0x48685f, .55);
    // A tiled arch in the wall with a clay spout.
    path(
      'M 214 $_foot L 214 648 Q 214 612 270 596 Q 326 612 326 648 L 326 $_foot Z',
      0xf7f2de,
    );
    path(
      'M 222 $_foot L 222 650 Q 222 618 270 604 Q 318 618 318 650 L 318 $_foot Z',
      0x1f6a68,
    );
    mask(
      d(
        'M 222 $_foot L 222 650 Q 222 618 270 604 Q 318 618 318 650 L 318 $_foot Z',
      ),
      () {
        for (int j = 0; j < 6; j++) {
          for (int i = 0; i < 5; i++) {
            place(226 + i * 22.0, 616 + j * 22.0, 1, 0, () {
              path(star(11, 8, .765), 0xf3e6c2);
              path(star(9, 8, .765), (i + j).isEven ? 0x2f8f86 : 0xd98a44);
              path(star(5, 8, .6), 0xfff4d6);
            });
          }
        }
      },
    );
    path(
      'M 258 668 L 282 668 L 287 690 L 253 690 Z',
      grad(253, 0, 287, 0, const [0xd98a5c, 0xb0603c, 0x7c3f2a]),
    );
    oval(270, 690, 17, 4.6, 0x5a2c1e);
    oval(270, 690, 17, 4.6, 0xeab088, 1.4);
    // Wet stone floor.
    rect(
      -10,
      _foot,
      560,
      380,
      grad(0, _foot, 0, _foot + 230, const [0xaebcb0, 0x8aa098, 0x5f7a78]),
    );
    final r = Random(4);
    double x(double k, double y) => 270 + k * (70 + (y - _foot) * .52);
    for (int j = 0; j < 8; j++) {
      final y = _foot + j * j * 4.2 + j * 9,
          y1 = _foot + (j + 1) * (j + 1) * 4.2 + (j + 1) * 9;
      for (int i = -6; i < 7; i++) {
        final o = j.isOdd ? .5 : 0.0,
            f = Path()
              ..moveTo(x(i + o, y), y)
              ..lineTo(x(i + 1 + o, y), y)
              ..lineTo(x(i + 1 + o, y1), y1)
              ..lineTo(x(i + o, y1), y1)
              ..close();
        path(f, const [0xcfd9cc, 0x6f8a84, 0x9fb3a6][r.nextInt(3)], 0, .5);
        path(f, 0x48625f, 1.1, .5);
      }
    }
    rect(
      -10,
      _foot,
      560,
      14,
      grad(
        0,
        _foot,
        0,
        _foot + 14,
        const [0x2f4a46, 0x2f4a46],
        null,
        const [.45, 0],
      ),
    );
    // Gleams of wet.
    for (int i = 0; i < 26; i++) {
      final y = _foot + 14 + r.nextDouble() * 230, xx = r.nextDouble() * 540;
      oval(
        xx,
        y,
        20 + r.nextDouble() * 40,
        2 + r.nextDouble() * 4,
        0xf4fbf4,
        0,
        .16,
      );
    }
    // The basin.
    shade(_bx, _by + 40, _rx * 2 + 60, 56, .40, 10, 0x1c3430);
    path(
      Path()..addOval(
        Rect.fromCenter(
          center: p(_bx, _by + 26),
          width: _rx * 2 + 30,
          height: _ry * 2 + 20,
        ),
      ),
      grad(_bx - _rx, 0, _bx + _rx, 0, const [0x8fa39a, 0xe6ebdc, 0x9fb0a6]),
    );
    path(
      Path()..addOval(
        Rect.fromCenter(
          center: p(_bx, _by),
          width: _rx * 2 + 34,
          height: _ry * 2 + 20,
        ),
      ),
      0xf6f6e8,
    );
    path(
      Path()..addOval(
        Rect.fromCenter(
          center: p(_bx, _by + 1),
          width: _rx * 2 + 34,
          height: _ry * 2 + 20,
        ),
      ),
      0x9fb0a4,
      1.4,
    );
    for (int i = 0; i < 40; i++) {
      final a = tau * i / 40,
          q = p(_bx + cos(a) * (_rx + 8.6), _by + sin(a) * (_ry + 5));
      place(
        q.dx,
        q.dy,
        .9,
        0,
        () =>
            path('M 0 -4 L 5 0 L 0 4 L -5 0 Z', i.isEven ? 0x2f8f86 : 0xd98a44),
        .62,
      );
    }
    path(
      Path()..addOval(
        Rect.fromCenter(
          center: p(_bx, _by + 3),
          width: _rx * 2,
          height: _ry * 2,
        ),
      ),
      grad(0, _by - _ry, 0, _by + _ry, const [0x2a6a6c, 0x4f9a98, 0x9fd0c6]),
    );
  }

  void _pots() {
    void pot(double x, double y, double w, int k) {
      shade(x + 4, y + 3, w * 2.2, 14, .42, 5, 0x1c3430);
      path(
        'M ${x - w} ${y - w * 1.3} L ${x + w} ${y - w * 1.3} L ${x + w * .74} $y L ${x - w * .74} $y Z',
        grad(x - w, 0, x + w, 0, [
          blend(k, 0xffffff, .25),
          k,
          blend(k, 0x20140c, .4),
        ]),
      );
      rect(
        x - w * 1.1,
        y - w * 1.5,
        w * 2.2,
        w * .32,
        grad(x - w, 0, x + w, 0, [
          blend(k, 0xffffff, .4),
          k,
          blend(k, 0x20140c, .35),
        ]),
      );
      line(
        x - w * 1.08,
        y - w * 1.5 + 1,
        x + w * 1.08,
        y - w * 1.5 + 1,
        0xffe6cc,
        1.2,
        .7,
      );
    }

    pot(66, 838, 32, 0xb8643f);
    pot(478, 832, 34, 0xc0704a);
    pot(28, 906, 26, 0x3f7f86);
    pot(516, 902, 28, 0x3f7f86);
  }

  /// A leaf that nods when a drop meets it.
  void _leaves(double x, double y, double size, int n, int seed) {
    final r = Random(seed);
    for (int i = 0; i < n; i++) {
      final a = (i - (n - 1) / 2) * 2.3 / n + (r.nextDouble() - .5) * .2,
          l = size * (.7 + r.nextDouble() * .4),
          nod =
              .07 * sin(t * 2.6 + i * 1.7 + seed) * _raining(t) +
              .02 * sin(t * .9 + i);
      blade(
        x + a * 7,
        y,
        l,
        a * 1.05 + nod,
        dark: i.isEven ? 0x1f5a44 : 0x2f7a4e,
        hi: i.isEven ? 0x9ccf8a : 0xc6e09a,
        wide: 1.5,
      );
    }
  }

  void _flowers(
    double x,
    double y,
    double wide,
    double high,
    int n,
    int seed,
    List<int> k,
  ) {
    final r = Random(seed);
    for (int i = 0; i < n; i++) {
      final dx = (r.nextDouble() - .5) * 2 * wide,
          h = high * (.5 + .5 * r.nextDouble()) * (1 - .3 * (dx / wide).abs()),
          from = r.nextDouble() * duration * .62,
          open = out(u(from, from + 4)),
          nod = 2.4 * sin(t * 2.3 + i * 1.3) * _raining(t);
      path(
        'M ${x + dx * .3} $y Q ${x + dx * .6} ${y - h * .6} ${x + dx + nod} ${y - h}',
        0x3f7f4e,
        1.6,
      );
      // The flower grows out of its bud.
      final bud = .5 * (1 - smooth(.06, .34, open));
      if (bud > .01) {
        place(
          x + dx + nod,
          y - h,
          bud,
          dx * .02,
          () => path('M 0 6 C -8 0 -6 -12 0 -20 C 6 -12 8 0 0 6 Z', k[0]),
        );
      }
      if (open > .01) {
        blossom(
          x + dx + nod,
          y - h,
          12.5 * smooth(0, 1, open),
          i * 1.2,
          turn: .5 + .34 * open,
          k: k,
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down, after = _after, r = Random(21);
    group(() {
      c.translate(0, down * .5);
      layer('grey');
      layer('clear', after);
      group(() {
        c.translate(-t * 2.4 - 430 * after, 0);
        layer('cloud', 1 - .4 * after);
      });
    });
    dot(
      420,
      560 + down * .8,
      330,
      radial(
        420,
        560 + down * .8,
        330,
        const [0xfff4cc, 0xffe2a0, 0xffe2a0],
        [.75 * after, .22 * after, 0],
      ),
    );
    group(() {
      c.translate(0, down * .97);
      swayed('trees', 570, .010 * sin(t * .9));
    });
    group(() {
      c.translate(0, down);
      layer('wall');
      layer('yard');
      // The sun reaches the wall after the rain.
      rect(
        -10,
        _wallTop,
        560,
        330,
        radial(
          420,
          _wallTop,
          520,
          const [0xfff0be, 0xffe09a],
          [.42 * after, 0],
        ),
      );
      final inside = memo(
        #inside,
        () => Path()
          ..addOval(
            Rect.fromCenter(
              center: p(_bx, _by + 3),
              width: _rx * 2,
              height: _ry * 2,
            ),
          ),
      );
      mask(inside, () {
        rect(
          90,
          780,
          360,
          130,
          radial(
            _bx + 70,
            _by - 30,
            170,
            const [0xfff6d2, 0xffeab0],
            [.55 * after, 0],
          ),
        );
        // Rings, each from one drop.
        for (int i = 0; i < 26; i++) {
          final long = 1.5 + r.nextDouble() * .7,
              n = t / long + r.nextDouble(),
              f = n % 1,
              at = Random(i * 97 + n.floor());
          if (i / 26 >= _raining(t - f * long)) continue;
          final a = at.nextDouble() * tau,
              l = sqrt(at.nextDouble()),
              x = _bx + cos(a) * l * _rx,
              y = _by + 3 + sin(a) * l * _ry;
          for (final d in const [0.0, .22]) {
            final g = f - d;
            if (g <= 0) continue;
            oval(
              x,
              y,
              4 + 34 * g,
              1.2 + 9.6 * g,
              0xffffff,
              1.3 * (1 - g) + .3,
              .75 * (1 - g),
            );
          }
        }
        // Where the spout's water falls in.
        for (int k = 0; k < 4; k++) {
          final f = (t * .8 + k / 4) % 1;
          oval(
            _bx,
            _by - 30,
            12 + 74 * f,
            3 + 18 * f,
            0xffffff,
            1.6 * (1 - f) + .3,
            .8 * (1 - f),
          );
        }
      });
      // The spout.
      final s = Strokes();
      for (int i = 0; i < 46; i++) {
        final f = (r.nextDouble() + t * 1.7) % 1,
            x = _bx + (r.nextDouble() - .5) * mix(15, 8, f),
            y = mix(691, _by - 30, f * f * .7 + f * .3);
        s.line(
          x,
          y,
          x,
          min(_by - 28, y + 9 + 16 * f),
          i % 4 == 0 ? 0x8fc6c8 : 0xffffff,
          1.6,
          .7,
        );
      }
      s.paint(this);
      // What grows in the pots.
      _leaves(66, 792, 92, 9, 3);
      _flowers(66, 790, 46, 92, 8, 5, const [0xc9344c, 0xf5808c, 0xffd2d2]);
      _leaves(478, 784, 98, 9, 4);
      _flowers(478, 782, 50, 100, 8, 6, const [0xe6a02c, 0xffd968, 0xfff4bc]);
      layer('pots');
      _leaves(28, 870, 66, 7, 8);
      _flowers(28, 868, 34, 60, 6, 9, const [0xdfe4f2, 0xffffff, 0xffffff]);
      _leaves(516, 862, 70, 7, 9);
      _flowers(516, 860, 34, 62, 6, 10, const [0xd87aa0, 0xffbfd2, 0xffffff]);
      // Drops that jump on the stones.
      final k = Strokes();
      for (int i = 0; i < 60; i++) {
        final long = .55 + r.nextDouble() * .3,
            n = t / long + r.nextDouble(),
            f = n % 1,
            at = Random(i * 31 + n.floor());
        if (i / 60 >= _raining(t - f * long)) continue;
        final x = at.nextDouble() * 540, y = _foot + 12 + at.nextDouble() * 210;
        if (pow((x - _bx) / (_rx + 20), 2) + pow((y - _by) / (_ry + 14), 2) <
            1) {
          continue;
        }
        for (final q in const [-1.0, 0.0, 1.0]) {
          final x1 = x + q * 8 * f, y1 = y - 13 * f + 15 * f * f;
          k.line(x1, y1, x1 + q, y1 - 1.6, 0xf6fffb, 1.2, .8 * (1 - f));
        }
      }
      k.paint(this);
    });
    // The rain itself; it is soft behind the words.
    final s = Strokes(), q = Random(40);
    for (int i = 0; i < 190; i++) {
      final v = 1.15 + q.nextDouble() * .5,
          f = (q.nextDouble() + t * v) % 1,
          x = q.nextDouble() * 580 - 20;
      if (i / 190 >= _raining(t - f / v)) continue;
      final y = f * 1040 - 60;
      s.line(
        x,
        y,
        x - 1.6,
        y + 30 + 14 * v,
        0xffffff,
        1.2,
        y < 600 ? .26 : .42,
      );
    }
    s.paint(this);
  }
}
