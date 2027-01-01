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

/// To my father: the wall of an old garden with three gateways. The sun rises
/// behind the one in the middle, and its light comes down the water to us.
class ArchesPage extends CardPage {
  ArchesPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa87a3a,
          gleam: 0xfff1c8,
          ink: 0x2c3040,
          accent: 0x9c431c,
          sheet: [0xfaf4e6, 0xecdcc0, 0xc2a585],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x2a2e3e,
    lit: 0xad3a12,
    glow: 0xffffff,
    glowAlpha: .88,
    second: 0x4c4c58,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x2b2f3f, second: 0x545462, accent: 0x9c4016);
  @override
  (double, double) get coverRoom => (50, 440);
  @override
  (double, double) get ayahRoom => (42, 600);
  @override
  (double, double) get letterRoom => (48, 594);
  @override
  double get coverSize => 128;
  @override
  FilmNature get nature => around(NatureSound.fountain);

  double get _down => mix(mix(0, 126, rise), 114, back);
  double get _sun => e(.5, duration * .85);
  static const _wallTop = 522.0, _foot = 846.0;

  static double _soft(double x, double y) =>
      smooth(40, 220, y) * (1 - smooth(470, 570, y));

  static Path _gate(double x, double half, double top, double g) => Path()
    ..moveTo(x - half - g, _foot)
    ..lineTo(x - half - g, top + 74)
    ..cubicTo(
      x - half - g - 7,
      top + 26 - g * .4,
      x - half * .5,
      top + 8 - g,
      x,
      top - g * 1.2,
    )
    ..cubicTo(
      x + half * .5,
      top + 8 - g,
      x + half + g + 7,
      top + 26 - g * .4,
      x + half + g,
      top + 74,
    )
    ..lineTo(x + half + g, _foot)
    ..close();
  static const _gates = [
    (92.0, 50.0, 622.0),
    (448.0, 50.0, 622.0),
    (270.0, 70.0, 580.0),
  ];

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -150, 560, 900), const [
        (0, 0xa9c6d8),
        (.28, 0xcfdedd),
        (.52, 0xf2ebda),
        (.70, 0xffe6bd),
        (.84, 0xffd19a),
        (1, 0xffb884), //
      ], seed: 151),
      cloudBank(
        'soft',
        box(-120, 20, 820, 580),
        seed: 71,
        light: 0xfffcf4,
        mid: 0xfdeede,
        shade: 0xd9d2d2,
        cover: .57,
        size: .008,
        stretch: 4.6,
        soft: .07,
        sun: (.1, .9),
        alpha: .8,
        where: _soft,
      ),
      bake('behind', box(-10, 400, 560, 200), _behind, 2),
      bake('view', box(-10, 560, 560, 300), _view, 2.2),
      bake(
        'wall',
        box(-10, _wallTop - 26, 560, _foot - _wallTop + 34),
        _wall,
        2.6,
      ),
      bake('floor', box(-10, _foot - 2, 560, 260), _floor, 2.2),
    ]);
  }

  void _behind() {
    final r = Random(5);
    for (final (x, h) in const [
      (28.0, 130.0),
      (52.0, 104.0),
      (490.0, 100.0),
      (516.0, 134.0),
    ]) {
      cypress(
        x,
        560,
        h,
        dark: 0x3f6654,
        mid: 0x7f9d66,
        hi: 0xffe7a2,
        seed: x.round(),
        side: x < 270 ? 1 : -1,
      );
    }
    for (int i = 0; i < 9; i++) {
      final x = 84 + i * 46.0 + r.nextDouble() * 14;
      roundTree(
        x,
        566,
        60 + r.nextDouble() * 26,
        dark: 0x567c50,
        mid: 0x9ab565,
        hi: 0xffeaa6,
        seed: i + 3,
        wide: 1.25,
        fruit: i.isEven ? 0xef8a2e : null,
        side: x < 270 ? 1 : -1,
      );
    }
  }

  void _view() {
    rect(
      -10,
      560,
      560,
      300,
      grad(0, 560, 0, 800, const [0xfff0cc, 0xffe2a8, 0xffcf90]),
    );
    meadow(
      (x) => 760 - 10 * sin(x * .02),
      const [0xe6d68e, 0xb5c374, 0x86a95e],
      4,
      deep: 70,
      strokes: 500,
    );
    final r = Random(8);
    for (final x0 in const [92.0, 448.0]) {
      for (int i = 0; i < 4; i++) {
        roundTree(
          x0 - 46 + i * 31,
          782 + r.nextDouble() * 12,
          96 + r.nextDouble() * 34,
          dark: 0x3f6a4a,
          mid: 0x7fa055,
          hi: 0xfbe59a,
          seed: i + x0.round(),
          wide: 1.05,
          fruit: i.isOdd ? 0xef8a2e : null,
          side: x0 < 270 ? 1 : -1,
        );
      }
      for (int i = 0; i < 26; i++) {
        final x = x0 - 54 + r.nextDouble() * 108,
            y = 806 + r.nextDouble() * 42,
            z = .7 + (y - 800) / 80;
        path('M $x $y L ${x + 1} ${y - 14 * z}', 0x4f7f48, 1.3 * z);
        blossom(
          x + 1,
          y - 15 * z,
          5.6 * z,
          i * 1.0,
          turn: .8,
          k: const [
            [0xd8506c, 0xffa2b0, 0xffe2e4],
            [0xeae6f2, 0xffffff, 0xffffff],
            [0xf0a92c, 0xffdf80, 0xfff6cc],
          ][i % 3],
        );
      }
    }
    // Behind the middle one: a long way, trees at both sides.
    path(
      'M 262 762 L 278 762 L 372 862 L 168 862 Z',
      grad(0, 762, 0, 860, const [0xfff6da, 0xfbe4b4, 0xe9c68e]),
    );
    for (int i = 0; i < 5; i++) {
      final f = i / 4, y = 764 + f * f * 60, h = 50 + f * f * 160;
      for (final s in const [-1.0, 1.0]) {
        cypress(
          270 + s * (17 + f * f * 60 + f * 14),
          y,
          h,
          dark: 0x3f6a4a,
          mid: 0x8a9c58,
          hi: 0xffe59a,
          seed: i,
          side: -s,
        );
      }
    }
  }

  void _wall() {
    Path holes = Path();
    for (final (x, half, top) in _gates) {
      holes = Path.combine(PathOperation.union, holes, _gate(x, half, top, 0));
    }
    final body = Path.combine(
      PathOperation.difference,
      Path()..addRect(box(-10, _wallTop, 560, _foot - _wallTop)),
      holes,
    );
    path(
      body,
      grad(0, _wallTop, 0, _foot, const [0xf2d9b0, 0xe3bf90, 0xc79a70]),
    );
    final r = Random(13);
    mask(body, () {
      for (int j = 0; j < 18; j++) {
        for (int i = -1; i < 13; i++) {
          final x = i * 46.0 + (j.isOdd ? 23 : 0) - 10, y = _wallTop + j * 18.4;
          path(
            Path()..addRRect(
              RRect.fromRectAndRadius(
                box(x + 1, y + 1, 44, 16.4),
                const Radius.circular(3),
              ),
            ),
            const [0xfff0d0, 0xbb8d64, 0xe9c99a, 0xd6ad7e][r.nextInt(4)],
            0,
            .42,
          );
          line(x + 4, y + 2.4, x + 42, y + 2.4, 0xfff8e6, .9, .5);
        }
      }
    });
    // Its crown.
    for (double x = -4; x < 552; x += 25) {
      path(
        'M $x ${_wallTop - 4} L $x ${_wallTop - 14} L ${x + 5} ${_wallTop - 14} L ${x + 5} ${_wallTop - 21} L ${x + 13} ${_wallTop - 21} L ${x + 13} ${_wallTop - 14} L ${x + 18} ${_wallTop - 14} L ${x + 18} ${_wallTop - 4} Z',
        grad(x, 0, x + 18, 0, const [0xfff0d0, 0xcfa678]),
      );
    }
    rect(
      -10,
      _wallTop - 6,
      560,
      11,
      grad(0, _wallTop - 6, 0, _wallTop + 5, const [0xfff6de, 0xc99c6e]),
    );
    for (final (i, (x, half, top)) in _gates.indexed) {
      final mid = i == 2;
      path(
        Path.combine(
          PathOperation.difference,
          _gate(x, half, top, mid ? 25 : 15),
          _gate(x, half, top, 0),
        ),
        0xfdf0d6,
      );
      path(
        Path.combine(
          PathOperation.difference,
          _gate(x, half, top, mid ? 21 : 12),
          _gate(x, half, top, 5),
        ),
        mid ? 0x1f6470 : 0x5f7f78,
      );
      for (final m in _gate(x, half, top, mid ? 13 : 8.5).computeMetrics()) {
        final step = mid ? 16.8 : 11.6;
        for (double l = 7; l < m.length; l += step) {
          final q = m.getTangentForOffset(l)!.position;
          if (q.dy > _foot - 5) continue;
          place(q.dx, q.dy, mid ? 1 : .66, 0, () {
            path(star(8, 8, .68), 0xf9e8be);
            path(star(5, 8, .62), mid ? 0xe2953c : 0xd9b070);
            dot(0, 0, 1.5, 0x7e2a1c);
          });
        }
      }
      path(_gate(x, half, top, 2), 0x8a6040, 2.4);
      group(() {
        c.clipPath(_gate(x, half, top, 0));
        path(_gate(x, half, top, 0), 0x6a4630, 13, .5);
      });
    }
    // Two small lamps in niches.
    for (final x in const [172.0, 368.0]) {
      path(
        'M ${x - 9} 712 L ${x - 9} 684 Q ${x - 9} 672 $x 666 Q ${x + 9} 672 ${x + 9} 684 L ${x + 9} 712 Z',
        0x8a6040,
      );
      dot(x, 697, 11, radial(x, 697, 11, const [0xffe9a8, 0xe89a4c], [1, .0]));
      dot(x, 699, 3.6, 0xfff6d2);
    }
  }

  void _floor() {
    rect(
      -10,
      _foot,
      560,
      260,
      grad(0, _foot, 0, _foot + 180, const [0xf3dab0, 0xdcb98a, 0xb48c66]),
    );
    final r = Random(4);
    double x(double k, double y) => 270 + k * (54 + (y - _foot) * .62);
    for (int j = 0; j < 6; j++) {
      final y = _foot + j * j * 6.0 + j * 9,
          y1 = _foot + (j + 1) * (j + 1) * 6.0 + (j + 1) * 9;
      for (int i = -8; i < 9; i++) {
        final o = j.isOdd ? .5 : 0.0;
        final f = Path()
          ..moveTo(x(i + o, y), y)
          ..lineTo(x(i + 1 + o, y), y)
          ..lineTo(x(i + 1 + o, y1), y1)
          ..lineTo(x(i + o, y1), y1)
          ..close();
        path(f, const [0xfff0d0, 0xc79f72, 0xe9cc9c][r.nextInt(3)], 0, .5);
        path(f, 0x8a6446, 1, .4);
      }
    }
    // The channel.
    path('M 246 $_foot L 294 $_foot L 372 1110 L 168 1110 Z', 0xfdf0d6);
    path('M 251 $_foot L 289 $_foot L 356 1110 L 184 1110 Z', 0x9a7450);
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
        const [0x5a3c28, 0x5a3c28],
        null,
        const [.42, 0],
      ),
    );
  }

  @override
  void paintWorld() {
    final down = _down, sun = _sun;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      group(() {
        c.translate(t * 1.8 - 40, 0);
        layer('soft');
      });
    });
    final sunY = 742 - 92 * sun;
    dot(
      270,
      _wallTop + down * .9,
      330,
      radial(
        270,
        _wallTop + down * .9,
        330,
        const [0xfff6d8, 0xffdc9c, 0xffdc9c],
        [.20 + .55 * sun, .06 + .16 * sun, 0],
      ),
    );
    group(() {
      c.translate(0, down * .97);
      swayed('behind', 600, .006 * sin(t * .8));
    });
    group(() {
      c.translate(0, down);
      group(() {
        Path holes = Path();
        for (final (x, half, top) in _gates) {
          holes = Path.combine(
            PathOperation.union,
            holes,
            _gate(x, half, top, 1),
          );
        }
        c.clipPath(memo(#holes, () => holes));
        c.clipRect(box(-10, 540, 560, 320));
        layer('view');
        // The sides lie in the shade of their trees; the middle is all light.
        rect(-10, 560, 170, 300, 0x3a4a58, .30 * (1 - .45 * sun));
        rect(380, 560, 170, 300, 0x3a4a58, .30 * (1 - .45 * sun));
        dot(
          270,
          sunY,
          150,
          radial(
            270,
            sunY,
            150,
            const [0xffffff, 0xfff0bc, 0xffdf94],
            [1, .75, 0],
          ),
        );
        dot(270, sunY, 21, 0xfffef6);
      });
      layer('wall');
      layer('floor');
      // Water, with the light in it.
      final bed = d('M 253 $_foot L 287 $_foot L 352 1110 L 188 1110 Z');
      path(bed, grad(0, _foot, 0, 1040, const [0xfff0c4, 0x9cd0cc, 0x4d9fae]));
      mask(bed, () {
        final r = Random(3), k = Strokes();
        for (int i = 0; i < 130; i++) {
          final v = (r.nextDouble() + t * .06) % 1,
              y = _foot + 250 * pow(v, 1.5),
              w = 17 + (y - _foot) * .245,
              x = 270 + (r.nextDouble() - .5) * 2 * w,
              warm = exp(-pow((x - 270) / (w * .5), 2).toDouble());
          k.line(
            x - 4 - 9 * v,
            y,
            x + 4 + 9 * v,
            y,
            i % 4 == 0 ? 0x2f8294 : blend(0xffffff, 0xffe2a0, warm),
            .7 + 1.8 * v,
            (.30 + .5 * warm * sun) *
                (.6 + .4 * sin(t * 2.2 + i)) *
                smooth(0, .05, v),
          );
        }
        k.paint(this);
      });
      // The light over the stones.
      for (int i = 0; i < 4; i++) {
        path(
          Path()
            ..moveTo(204 - i * 3, _foot)
            ..lineTo(336 + i * 3, _foot)
            ..lineTo(500 + i * 26, 1110)
            ..lineTo(40 - i * 26, 1110)
            ..close(),
          grad(
            0,
            _foot,
            0,
            1100,
            const [0xfff4cc, 0xffe4a4],
            null,
            [.20 * sun, .05 * sun],
          ),
        );
      }
      dot(
        270,
        700,
        330,
        radial(270, 700, 330, const [0xfff0c0, 0xffdf9c], [.30 * sun, 0]),
      );
      beams(270, sunY, 520, 0xfff6d2, .13 * sun, seed: 9);
    });
  }
}
