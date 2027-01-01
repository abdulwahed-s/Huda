import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../../engine/water.dart';
import '../card_page.dart';

/// The du'a of Yunus: a dark, restless sea under closed clouds. With the words
/// "So We responded to him" they open; the moon comes out from behind them,
/// its light runs over the water, and the waves grow calm.
class NightSeaPage extends CardPage {
  NightSeaPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb9a274,
          gleam: 0xffecc0,
          ink: 0xf4f1e6,
          accent: 0xffd894,
          sheet: [0x1b3550, 0x10233c, 0x081427],
          night: true,
        ),
      );

  static const _shade = 0x050d1e;

  @override
  WordInk get words => const WordInk(
    ink: 0xf5f2e8,
    lit: 0xffd889,
    glow: 0xf2c77c,
    glowAlpha: .22,
    second: 0xd9e2ea,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xf6f2e6,
    second: 0xd6dfe8,
    accent: 0xf2cf8e,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (70, 500);
  @override
  (double, double) get ayahRoom => (52, 660);
  @override
  (double, double) get letterRoom => (56, 620);
  @override
  double get coverSize => 116;

  @override
  FilmNature get nature => around(NatureSound.waves);

  static const _line = 648.0;
  double get _down => mix(mix(0, 176, rise), 140, back);

  /// The first word of the answer. Without a recitation the film is short,
  /// and the clouds leave with the first words.
  late final double _answer = recited && text.ayat.length > 1
      ? voiceAt + text.ayat.first.seconds
      : duration * .25;

  /// All clouds are away.
  late final double _clear = min(_answer + 8.5, duration - 1);
  double get _open => e(_answer - .4, _clear);
  double get _calm => e(_answer - 1, duration - 2);

  static double _high(double y) => 1 - smooth(430, 640, y);
  static double _leftSide(double x, double y) =>
      (1 - smooth(380, 640, x)) * _high(y);
  static double _rightSide(double x, double y) =>
      smooth(-100, 160, x) * _high(y);
  static double _bank(double x, double y) =>
      smooth(470, 566, y) *
      (1 - smooth(650, 676, y)) *
      (1 - smooth(520, 800, x));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'dark',
        box(-10, -190, 560, 990),
        const [
          (0, 0x060d1f),
          (.28, 0x0b1830),
          (.55, 0x142a47),
          (.74, 0x24425f),
          (.86, 0x45657c),
          (1, 0x5f7f92), //
        ],
        seed: 61,
        stroke: 0xc9dcf2,
        strokeAlpha: .03,
      ),
      starSheet('stars', box(-10, -120, 560, 780), seed: 23, count: 420),
      moonDisc('moon', 33, seed: 5),
      for (final (id, seed, x, gate) in const [
        ('left', 71, -330.0, _leftSide),
        ('right', 86, -110.0, _rightSide),
      ])
        cloudBank(
          id,
          box(x, -180, 980, 860),
          seed: seed,
          light: 0x55708e,
          mid: 0x2a405c,
          shade: 0x101d34,
          cover: .40,
          size: .0052,
          stretch: 2.5,
          soft: .07,
          sun: (id == 'left' ? .5 : -.5, .9),
          alpha: .97,
          where: gate,
        ),
      cloudBank(
        'bank',
        box(-60, 440, 900, 250),
        seed: 9,
        light: 0x8299b0,
        mid: 0x3a5270,
        shade: 0x16273f,
        cover: .245,
        size: .0115,
        stretch: 3.4,
        soft: .05,
        sun: (.5, -.9),
        alpha: 1,
        where: _bank,
      ),
    ]);
  }

  static const _rows = 15;

  /// The height of one row of waves; their tops are narrower than their beds.
  double _wave(int i, double x, double amp) {
    final f = i / _rows, long = mix(46, 400, f), a = x / long * tau;
    double top(double a) => pow((sin(a) + 1) / 2, 1.9) * 2 - .75;
    final swell = .55 + .45 * sin(a * .23 + i * 1.7 - t * .21);
    return -amp *
        (.80 * swell * top(a + t * mix(.5, .85, f) + i * 2.3) +
            .34 * top(a * 1.87 - t * mix(.6, 1.0, f) + i * 4.1) +
            .16 * sin(a * 4.3 + t * 1.6 + i));
  }

  void _sea(double y, double moonX, double open, double dawn) {
    final wild = mix(1, .36, _calm), marks = Strokes(), r = Random(18);
    final far = blend(blend(0x274059, 0x55778f, open), 0xc39a9c, dawn * .55);
    final near = blend(0x071326, 0x0f2b45, open);
    rect(
      -10,
      y - 1,
      560,
      420,
      grad(0, y, 0, y + 330, [far, blend(far, near, .6), near]),
    );
    for (int i = 0; i <= _rows; i++) {
      final f = i / _rows,
          base = y + 4 + pow(f, 1.6) * 300,
          amp = mix(1.1, 23, f) * wild;
      final f0 = Path()..moveTo(-10, 1000), crest = <Offset>[];
      for (double x = -10; x <= 551; x += mix(4, 9, f)) {
        final q = p(x, base + _wave(i, x, amp));
        crest.add(q);
        f0.lineTo(q.dx, q.dy);
      }
      f0
        ..lineTo(551, 1000)
        ..close();
      final k = blend(far, near, pow(f, .62).toDouble()),
          up = max(3.0, amp * 1.5);
      path(
        f0,
        grad(
          0,
          base - up,
          0,
          base + up * 1.7 + 8,
          [
            blend(k, 0xa9c8dc, .24 + .12 * open),
            blend(k, 0x7fa3bd, .07),
            blend(k, 0x030a18, .42),
            k,
          ],
          const [0, .34, .72, 1],
        ),
      );
      for (int j = 1; j < crest.length; j++) {
        final a = crest[j - 1], b = crest[j];
        final high = clamp((base - b.dy) / max(1, amp) - .15);
        final glow =
            exp(-pow((b.dx - moonX) / (34 + 120 * f), 2).toDouble()) * open;
        final v = .06 + .42 * high * high + .55 * glow * (.35 + .65 * high);
        marks.line(
          a.dx,
          a.dy,
          b.dx,
          b.dy,
          blend(0xc3dae9, 0xfff1cf, clamp(glow * 1.4)),
          .5 + (1.2 + 1.2 * wild * high) * f,
          v,
        );
        // The wind tears a little foam off the highest tops.
        if (wild > .5 && high > .75 && r.nextInt(3) == 0) {
          marks.line(
            b.dx - 5 * f,
            b.dy + 2 * f,
            b.dx + 9 * f,
            b.dy + 3.4 * f,
            0xdceaf2,
            .6 + 1.1 * f,
            .3 * (wild - .5) * 2,
          );
        }
      }
      for (int j = 0; j < 26; j++) {
        final x = r.nextDouble() * 560 - 10 + 8 * sin(t * .5 + j),
            d = 2 + r.nextDouble() * mix(6, 44, f);
        final yy = base + _wave(i, x, amp) + d,
            l = mix(3, 24, f) * (.4 + r.nextDouble());
        marks.line(
          x - l / 2,
          yy,
          x + l / 2,
          yy + .5,
          j % 3 == 0 ? 0x030d1c : 0x7fa1bb,
          .5 + .9 * f,
          .08 + .13 * r.nextDouble(),
        );
      }
    }
    marks.paint(this);
    // Its light lies on the water, strongest under it.
    for (int k = 0; k < 6; k++) {
      final w = 26.0 + k * 17;
      path(
        Path()
          ..moveTo(moonX - w * .35, y)
          ..lineTo(moonX + w * .35, y)
          ..lineTo(moonX + w * 1.7, y + 330)
          ..lineTo(moonX - w * 1.7, y + 330)
          ..close(),
        grad(
          0,
          y,
          0,
          y + 330,
          [0xeaf1f4, 0xcfe0ea, 0xcfe0ea],
          const [0, .45, 1],
          [.10 * open, .045 * open, 0],
        ),
      );
    }
    lightPath(
      moonX,
      y + 1,
      300,
      blend(0xfff3d6, 0xffd2ae, dawn * .5),
      a: 1.25 * open,
      narrow: 26,
      wide: 128,
      count: 300,
    );
  }

  @override
  void paintWorld() {
    final down = _down, open = _open, y = _line + down;
    final dawn = e(max(_clear - 2.5, letter - 1.5), duration + .6);
    group(() {
      c.translate(0, down * .5);
      layer('dark');
      stars('stars', .2 + .8 * open);
    });
    if (dawn > 0) {
      // The first light at the edge of the sea.
      rect(
        -10,
        y - 300,
        560,
        302,
        grad(
          0,
          y - 300,
          0,
          y,
          [0x8a6a92, 0xb07a92, 0xe9a38c, 0xffd6a2],
          const [0, .45, .8, 1],
          [0, .22 * dawn, .55 * dawn, .85 * dawn],
        ),
      );
    }
    // The moon stands low; the clouds leave it.
    const moonX = 292.0;
    final moonY =
        y - 14 - 64 * e(_answer - .4, _clear + .5) - 12 * e(_answer, duration);
    dot(
      moonX,
      moonY,
      300,
      radial(
        moonX,
        moonY,
        300,
        [0xdfeaf6, 0x9fbcd8, 0x9fbcd8],
        [.46 * open, .14 * open, 0],
      ),
    );
    place(moonX, moonY, 1, 0, () => layer('moon'));
    group(() {
      c.translate(0, down * .55);
      group(() {
        c.translate(-8 * sin(t * .07) - 420 * open - t * .8, -12 * open);
        layer('left');
      });
      group(() {
        c.translate(8 * sin(t * .06 + 1) + 430 * open + t * .8, -20 * open);
        layer('right');
      });
    });
    // The bank over the horizon slides aside.
    group(() {
      c.translate(-t * 1.2 - 560 * open, down + 3 + 14 * open);
      layer('bank');
    });
    _sea(y, moonX, open, dawn);
    rect(
      -10,
      760,
      560,
      220,
      grad(0, 760, 0, 960, [0x030916, 0x030916], null, [0, .45]),
    );
  }
}
