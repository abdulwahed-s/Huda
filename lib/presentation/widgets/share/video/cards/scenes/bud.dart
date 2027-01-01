import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';

/// You left it for Allah: close to us a branch holds its last golden leaf. It
/// lets go. In its place a bud swells, opens, and then the whole branch does.
class BudPage extends CardPage {
  BudPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8843c,
          gleam: 0xfff2cc,
          ink: 0x33362a,
          accent: 0x9c4a1c,
          sheet: [0xf7f3e6, 0xe3e2c6, 0xb4bb92],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x2e3226,
    lit: 0xa8460f,
    glow: 0xffffff,
    glowAlpha: .88,
    second: 0x4c5242,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x30342a, second: 0x5a5f4c, accent: 0x9c4712);
  @override
  (double, double) get coverRoom => (54, 440);
  @override
  (double, double) get ayahRoom => (46, 590);
  @override
  (double, double) get letterRoom => (46, 590);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.leaves);

  double get _down => mix(mix(0, 96, rise), 88, back);
  double get _spring => e(2, duration * .9);

  /// A garden far out of focus: only its colours and light.
  static PixelField _far(List<int> k, int seed) => (n, x, y) {
    final a = n.fbm(x * .0046 + seed, y * .0036, 3),
        b = n.fbm(x * .012 + 7, y * .009 + seed, 3),
        v = clamp(.5 + (a - .5) * 1.9 + (b - .5) * .3),
        down = smooth(260, 860, y);
    final Rgb top = Rgb.hex(k[0]).mix(Rgb.hex(k[1]), smooth(.25, .75, v)),
        low = Rgb.hex(k[2]).mix(Rgb.hex(k[3]), smooth(.25, .75, v));
    return (top.mix(low, down) * (1 + (n.at(x * .9, y * .9) - .5) * .02), 1);
  };

  static const _wood =
      'M -24 838 C 60 812 122 822 196 786 C 262 754 300 752 366 706 C 420 668 470 664 566 610';
  static const _twigs = [
    'M 196 786 C 214 740 206 712 232 676',
    'M 366 706 C 396 712 424 736 470 742',
    'M 104 818 C 128 856 170 870 206 892',
    'M 300 748 C 296 712 316 688 312 654',
  ];

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(
        this,
        'autumn',
        box(-10, -110, 560, 1110),
        .6,
        4,
        _far(const [0xfaf5e8, 0xf1e8cf, 0xf4dda4, 0xdcb978], 3),
      ),
      bakePixels(
        this,
        'spring',
        box(-10, -110, 560, 1110),
        .6,
        4,
        _far(const [0xf9fbee, 0xe3f0d8, 0xd6e99c, 0x97c884], 3),
      ),
      bake('branch', box(-30, 580, 600, 340), _branch, 2.4),
    ]);
  }

  void _branch() {
    for (final f in _twigs) {
      bough(f, 5, 1.8, dark: 0x4a3830, mid: 0x86695a, hi: 0xe8cdb0);
    }
    bough(_wood, 15, 5.4, dark: 0x4a3830, mid: 0x86695a, hi: 0xe8cdb0);
    final r = Random(5);
    for (final m in d(_wood).computeMetrics()) {
      for (int i = 0; i < 46; i++) {
        final q = m.getTangentForOffset(m.length * r.nextDouble())!,
            side = (r.nextDouble() - .5) * 12;
        oval(
          q.position.dx,
          q.position.dy + side,
          2 + r.nextDouble() * 3,
          1,
          i.isEven ? 0xf4dcc0 : 0x3a2a24,
          0,
          .5,
        );
      }
    }
  }

  /// Every place where something opens: on which wood, how far along, on
  /// which side, when, and whether it is a flower or a leaf.
  late final List<(Offset, double, double, bool, double)> _places = () {
    final out = <(Offset, double, double, bool, double)>[], r = Random(17);
    // The first one: where the old leaf was.
    out.add((p(312, 652), -.15, 0, true, 1.25));
    void along(String f, int n, double z) {
      for (final m in d(f).computeMetrics()) {
        for (int i = 0; i < n; i++) {
          final at = (i + .5 + (r.nextDouble() - .5) * .5) / n,
              q = m.getTangentForOffset(m.length * at)!,
              s = i.isEven ? -1.0 : 1.0;
          final far = (q.position - p(312, 652)).distance / 420;
          out.add((
            q.position,
            q.vector.direction + s * (1.2 + r.nextDouble() * .4) + pi / 2,
            clamp(far * .8 + .14 + r.nextDouble() * .14),
            i % 3 != 1,
            z * (.8 + .4 * r.nextDouble()),
          ));
        }
      }
    }

    along(_wood, 17, 1);
    for (final f in _twigs) {
      along(f, 5, .86);
    }
    return out;
  }();

  void _leaf(double l, double open, int dark, int hi) {
    if (open <= 0) return;
    final h = l * open, w = l * .30 * open * (.4 + .6 * open);
    path(
      'M 0 0 C ${-w * 1.2} ${-h * .30} ${-w * .9} ${-h * .78} 0 ${-h} C ${w * .9} ${-h * .78} ${w * 1.2} ${-h * .30} 0 0 Z',
      grad(-w, 0, w, 0, [hi, blend(hi, dark, .5), dark]),
    );
    path(
      'M 0 0 Q ${w * .1} ${-h * .5} 0 ${-h * .92}',
      blend(hi, 0xffffff, .5),
      1.1,
      .8,
    );
  }

  /// A bud on its way to an open flower: the petals grow out of it while its
  /// green opens and stays behind them.
  void _flower(double z, double open) {
    final g = clamp((open - .30) / .70), wide = s(smooth(0, .46, g));
    void bud(double f) => group(() {
      c.translate(0, 2);
      c.scale(mix(1, .62, wide), mix(1, .22, wide));
      c.translate(0, -2);
      path(
        'M 0 2 C ${-9 * z * f} ${-4 * z * f} ${-8 * z * f} ${-17 * z * f} 0 ${-25 * z * f} C ${8 * z * f} ${-17 * z * f} ${9 * z * f} ${-4 * z * f} 0 2 Z',
        grad(-8 * z, 0, 8 * z, 0, const [0xfff4f0, 0xf4b8c0, 0xd98a9c]),
      );
      path(
        'M 0 3 C ${-9 * z * f} ${-1 * z * f} ${-8 * z * f} ${-9 * z * f} ${-3 * z * f} ${-13 * z * f} C ${-1 * z * f} ${-7 * z * f} ${1 * z * f} ${-7 * z * f} ${3 * z * f} ${-13 * z * f} C ${8 * z * f} ${-9 * z * f} ${9 * z * f} ${-1 * z * f} 0 3 Z',
        grad(-9, 0, 9, 0, const [0xb9d47c, 0x7fa850, 0x4f7a3a]),
      );
    });
    // It swells out of the wood.
    if (g <= 0) return bud(pow(open / .30, .45).toDouble());
    if (wide >= 1) bud(1);
    final f = s(g);
    for (int ring = 1; ring >= 0; ring--) {
      for (int i = 0; i < 5; i++) {
        final a = tau * i / 5 + ring * tau / 10,
            turn = mix(.05, 1, f),
            l =
                (ring == 1 ? 27.0 : 22.0) *
                z *
                mix(.42, 1, s(smooth(0, .8, g))),
            w = l * mix(.20, .52, f);
        place(0, -9 * z * (1 - f), 1, a * turn + (a > pi ? -tau * turn : 0), () {
          path(
            'M 0 0 C ${-w * 1.3} ${-l * .35} ${-w} ${-l * 1.02} ${-w * .12} ${-l * .97} L 0 ${-l * .88} L ${w * .12} ${-l * .97} C $w ${-l * 1.02} ${w * 1.3} ${-l * .35} 0 0 Z',
            grad(
              0,
              0,
              0,
              -l,
              [
                0xf08aa0,
                blend(0xf4b8c0, 0xffdce0, f),
                blend(0xf9d6d8, 0xffffff, f),
              ],
              const [0, .42, 1],
            ),
          );
        });
      }
    }
    for (int i = 0; i < 13; i++) {
      final a = i * 2.4, l = (5 + (i % 3) * 2.6) * z * f;
      line(0, 0, cos(a) * l, sin(a) * l, 0xe87f98, .9, .8);
      dot(cos(a) * l, sin(a) * l, 1.5 * z * smooth(.15, .6, g), 0xf0b43c);
    }
    dot(0, 0, 2.6 * z * smooth(.15, .6, g), 0xc9dc7c);
    if (wide < 1) bud(1);
  }

  @override
  void paintWorld() {
    final down = _down,
        spring = _spring,
        wind = sin(t * .8) + .4 * sin(t * 1.9 + 1);
    layer('autumn');
    layer('spring', spring);
    // Light through far leaves: large soft rounds that drift.
    final r = Random(8);
    for (int i = 0; i < 17; i++) {
      final x = r.nextDouble() * 580 - 20 + 12 * sin(t * .22 + i),
          y = 470 + r.nextDouble() * 500 + 9 * sin(t * .27 + i * 2) + down * .3,
          z = 20 + r.nextDouble() * 44,
          a = (.10 + .12 * r.nextDouble()) * (.75 + .25 * sin(t * .5 + i));
      dot(
        x,
        y,
        z,
        radial(
          x,
          y,
          z,
          [
            0xffffff,
            blend(0xffeab8, 0xf6ffd0, spring),
            blend(0xffeab8, 0xf6ffd0, spring),
          ],
          [a * .8, a, 0],
        ),
      );
    }
    beams(430, 330, 700, 0xfffbe6, .10 + .10 * spring, seed: 4);
    group(() {
      c.translate(0, down);
      c.translate(-20, 838);
      c.rotate(.006 * wind);
      c.translate(20, -838);
      layer('branch');
      final open0 = duration * .20, long = duration * .62;
      for (final (i, (at, a, late, flower, z)) in _places.indexed) {
        final from = open0 + late * long,
            f = u(from, from + (i == 0 ? 5.0 : 4.2));
        if (f <= 0) continue;
        place(at.dx, at.dy, 1, a + .05 * sin(t * 1.4 + i), () {
          if (flower) {
            _flower(z * 1.12, s(f));
          } else {
            _leaf(44 * z, out(f), 0x5f9a48, 0xd9ec94);
          }
        });
      }
      // The last leaf: it trembles, lets go, and sails down.
      final go = duration * .125, fall = u(go, go + 6.5);
      if (fall < 1) {
        final f = s(fall),
            x = 312 - 150 * f + 46 * sin(f * 9.5) * f,
            y = 652 + 380 * pow(f, 1.25),
            turn =
                2.5 +
                .16 * wind * (1 - f) +
                .05 * sin(t * 7) * (1 - f) +
                1.5 * sin(f * 9.5 + 1.2) * f;
        place(x, y.toDouble(), 1, turn, () {
          c.scale(mix(1, .35 + .65 * cos(f * 13).abs(), min(1, f * 3)), 1);
          path('M 0 0 L 0 -13', 0x7a4a24, 2.2);
          path(
            'M 0 -12 C -27 -24 -25 -62 0 -86 C 25 -62 27 -24 0 -12 Z',
            grad(-24, 0, 24, 0, const [0xf6c65c, 0xe08c2c, 0xb0561c]),
          );
          path('M 0 -12 L 0 -80', 0xfff0c0, 1.5, .8);
          for (int i = 0; i < 5; i++) {
            path(
              'M 0 ${-22 - i * 11} L ${-14 + i * 1.6} ${-34 - i * 10} M 0 ${-22 - i * 11} L ${14 - i * 1.6} ${-34 - i * 10}',
              0xfff0c0,
              .9,
              .6,
            );
          }
          path(
            'M 0 -12 C -27 -24 -25 -62 0 -86 C 25 -62 27 -24 0 -12 Z',
            0x8a3f14,
            1,
            .5,
          );
        });
      }
    });
  }
}
