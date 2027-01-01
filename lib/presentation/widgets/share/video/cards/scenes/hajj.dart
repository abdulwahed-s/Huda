import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m9/m9.dart';

/// Hajj: the plain of Arafah at sunrise, white tents row behind row, and the
/// hill of mercy with its pillar.
class HajjPage extends CardPage {
  HajjPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb87a34,
          gleam: 0xffefaf,
          ink: 0x412435,
          accent: 0x82321b,
          sheet: [0xfff9e9, 0xf9e3bf, 0xd69f78],
          night: false,
        ),
      );

  /// The day of Arafah is about its last hour, and the days after it end the
  /// same way: the plain before sunset.
  late final bool _late = const {'10', '26'}.contains(text.entry.id);

  @override
  WordInk get words => const WordInk(
    ink: 0x3f2033,
    lit: 0xb23a16,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x553444,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x44223a, second: 0x583648, accent: 0xa23a1c);
  @override
  (double, double) get coverRoom => (64, 450);
  @override
  (double, double) get ayahRoom => (60, 640);
  @override
  (double, double) get letterRoom => (58, 590);
  @override
  double get coverSize => 122;

  @override
  FilmNature get nature => around(NatureSound.plain);

  /// The stones and the hill of the approved Hajj card.
  late final _stones = borrow(
    M9Stage(const CardFilmSpec.pieces(CardWorld.hajj, '27')),
  );

  double get _down => mix(mix(0, 168, rise), 132, back);

  static double _aroundWords(double x, double y) =>
      smooth(50, 200, y) *
      (1 - smooth(500, 600, y)) *
      smooth(130, 330, (x - 270).abs() + 60);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'sky',
        box(-10, -220, 560, 1000),
        _late
            ? [
                (0, 0x8fb6c4),
                (.30, 0xc3cfc4),
                (.52, 0xf3dcb4),
                (.70, 0xffc78c),
                (.86, 0xf99a72),
                (1, 0xe87a68),
              ]
            : [
                (0, 0x83c0d3),
                (.28, 0xb3d8d8),
                (.50, 0xe4e6cf),
                (.66, 0xfde6bd),
                (.80, 0xffd096),
                (.92, 0xfdb282),
                (1, 0xf39c7e),
              ],
        seed: 37,
      ),
      cloudBank(
        'cloud',
        box(-80, 40, 760, 560),
        seed: 47,
        light: 0xfffaf0,
        mid: 0xffdfc0,
        shade: 0xeeb3a0,
        cover: .58,
        size: .0072,
        stretch: 3.8,
        sun: (.3, .9),
        alpha: .8,
        where: _aroundWords,
      ),
      mountains(
        'far range',
        box(-10, 480, 560, 300),
        seed: 6,
        top: 622,
        peaks: const [Peak(96, 58, 84, 1.4), Peak(470, 44, 80, 1.4)],
        light: 0xf6c1a2,
        mid: 0xdc9a95,
        shade: 0xb47d93,
        haze: 0xffdcb4,
        rough: 20,
        sun: -1,
        hazeFrom: 30,
        hazeTo: 150,
      ),
      mountains(
        'near range',
        box(-10, 520, 560, 300),
        seed: 14,
        top: 666,
        peaks: const [Peak(510, 56, 96, 1.4), Peak(14, 64, 92, 1.4)],
        light: 0xeea27c,
        mid: 0xb8706e,
        shade: 0x7c4c6a,
        haze: 0xffcf9e,
        rough: 24,
        sun: -1,
        hazeFrom: 40,
        hazeTo: 140,
      ),
      bake('hill', const Rect.fromLTWH(60, 190, 440, 180), _hill, 2.8),
      bake('plain', box(-20, 690, 600, 460), _plain, 1.8),
      for (final open in [true, false])
        bake(
          open ? 'open tent' : 'tent',
          box(-62, -98, 126, 112),
          () => _tent(open),
          4.2,
        ),
    ]);
  }

  void _hill() {
    final s = _stones..begin(c, 0);
    // The hill without its plain.
    final cut = Path()
      ..moveTo(60, 190)
      ..lineTo(500, 190)
      ..lineTo(500, 344)
      ..lineTo(100, 344)
      ..close();
    s.mask(cut, () {
      const shape =
          'M 105 344 L 136 318 L 167 310 L 196 289 L 215 283 L 234 263 L 266 246 L 271 233 L 305 230 L 351 265 L 377 288 L 411 301 L 472 345 Z';
      s
        ..path(shape, 0x844336)
        ..stipple(d(shape), 0x2c1935, 740, 33);
    });
    final r = Random(91);
    for (int i = 0; i < 24; i++) {
      final y = 235 + i * 4.36;
      for (
        double x = 286 - i * 6.96 - 19 * sin(i * .27);
        x < 302 + i * 6.7 + 12 * sin(i * .83);
        x += rand(r, 6, 16)
      ) {
        final k = (x - 282) * .009 + sin(x * .12 + y * .06) * .21;
        s.boulder(
          x,
          y + rand(r, -3, 4),
          rand(r, .33, 1.45),
          blend(0xd98652, 0x6a3a4c, clamp(.42 - k)),
          i,
        );
      }
    }
    for (int i = 0; i < 38; i++) {
      final x = 282 + 17 * sin(i * .15) + i * 1.26, y = 237 + i * 2.61;
      line(x - 3.6, y, x + 5.4, y - .8, 0x8a5040, 3.4, .55);
      line(x - 3.6, y - 1, x + 5, y - 1.6, 0xffdfab, 1.3, .8);
    }
    rect(282, 197, 10, 35, 0xfffaea);
    rect(289, 197, 4, 35, 0xd7a08a);
    rect(280, 196, 14, 2, 0xfffcdc);
    rect(279, 229, 16, 4, 0xfff5d6);
  }

  static const _hillSize = 1.28;

  /// A white tent, 100 wide and about 86 tall, standing on (0, 0), its light
  /// from behind on the left.
  void _tent(bool open) {
    const light = 0xfffaf0, mid = 0xf2dccb, shade = 0xb99aa6, warm = 0xffcf96;
    oval(6, 1, 62, 7, 0x6b3b3f, 0, .28);
    // Walls: the front turned to us, the side in shade.
    path(
      'M -48 -34 L 14 -30 L 14 0 L -46 0 Z',
      grad(-48, 0, 14, 0, [light, mid]),
    );
    path(
      'M 14 -30 L 50 -35 L 48 0 L 14 0 Z',
      grad(14, 0, 50, 0, [shade, blend(shade, 0x4a3550, .25)]),
    );
    if (open) {
      path(
        'M -24 0 L -24 -24 Q -17 -31 -10 -24 L -10 0 Z',
        grad(0, -28, 0, 0, [0xd58a4a, warm, 0xffedc4]),
      );
      path('M -24 0 L -24 -25 Q -29 -13 -30 0 Z', light);
      path('M -10 0 L -10 -25 Q -5 -13 -4 0 Z', mid);
    }
    // Roof, its cloth sagging between the poles.
    path(
      'M -52 -33 Q -22 -44 -4 -84 Q 2 -46 16 -29 Q -18 -28 -52 -33 Z',
      grad(-52, -40, 10, -50, [warm, light, mid]),
    );
    path(
      'M -4 -84 Q 24 -50 55 -36 Q 34 -29 16 -29 Q 2 -46 -4 -84 Z',
      grad(0, -60, 50, -30, [
        blend(shade, light, .25),
        shade,
        blend(shade, 0x4a3550, .3),
      ]),
    );
    path('M -4 -84 Q 24 -50 55 -36', 0xfff3d6, 1.3, .9);
    path('M -52 -33 Q -22 -44 -4 -84', 0xfffdf2, 1.4, .9);
    for (final v in const [
      'M -34 -34 Q -14 -48 -4 -84',
      'M -16 -31 Q -6 -50 -4 -84',
      'M 0 -30 Q -1 -52 -4 -84',
    ]) {
      path(v, 0xc9a08f, .7, .55);
    }
    for (final v in const [
      'M 30 -31 Q 14 -50 -4 -84',
      'M 43 -33 Q 20 -50 -4 -84',
    ]) {
      path(v, 0x7d5d74, .7, .5);
    }
    // A scalloped edge.
    for (int i = 0; i < 11; i++) {
      final x = -51 + i * 6.1, y = -33 + i * .42;
      path(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 3, y + 5, x + 6.1, y + .4),
        0xc79a86,
        .9,
        .8,
      );
    }
    line(-4, -84, -4, -92, 0x9b6b4a, 1.6);
    dot(-4, -92.6, 1.9, 0xe9b45c);
  }

  void _plain() {
    rect(
      -20,
      720,
      600,
      430,
      grad(0, 720, 0, 1000, [0xffdfa8, 0xf4b87c, 0xe09a66, 0xc97e56]),
    );
    final r = Random(5);
    for (int i = 0; i < 1500; i++) {
      final f = r.nextDouble(),
          y = 724 + f * f * 400,
          x = r.nextDouble() * 600 - 20;
      line(
        x,
        y,
        x + (3 + r.nextDouble() * 20) * (.4 + f * 1.6),
        y + r.nextDouble() - .5,
        i % 3 == 0 ? 0xfff0c8 : 0x9c5640,
        .5 + f * 1.2,
        .10 + r.nextDouble() * .18,
      );
    }
    // The way through the middle.
    final road = Path()
      ..moveTo(292, 724)
      ..cubicTo(300, 780, 236, 800, 250, 860)
      ..cubicTo(262, 930, 190, 1000, 150, 1160)
      ..lineTo(420, 1160)
      ..cubicTo(370, 1000, 356, 930, 322, 860)
      ..cubicTo(300, 800, 326, 780, 304, 724)
      ..close();
    path(road, grad(0, 724, 0, 1100, [0xfff3cf, 0xffdca0, 0xf6c486]), 0, .9);
    mask(road, () {
      for (int i = 0; i < 300; i++) {
        final f = r.nextDouble(),
            y = 724 + f * 420,
            x = 130 + r.nextDouble() * 300;
        line(
          x,
          y,
          x + 4 + 14 * f,
          y,
          i.isEven ? 0xfffbe8 : 0xcf9260,
          .5 + f,
          .28,
        );
      }
    });
  }

  /// Rows of tents, far to near. Each: y, size, gap, how far the way opens.
  static const _rows = [
    (728.0, .20, 21.0, 10.0),
    (738.0, .27, 28.0, 14.0),
    (752.0, .36, 38.0, 22.0),
    (772.0, .50, 53.0, 34.0),
    (802.0, .72, 77.0, 52.0),
    (850.0, 1.06, 112.0, 74.0),
    (926.0, 1.55, 164.0, 112.0),
  ];

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 214.0;
    final sunY = (_late ? 552 + 52 * life : 634 - 96 * life) + down * .74;
    beams(sunX, sunY, 640, 0xfff4c8, .15, seed: 21);
    sunOrb(sunX, sunY, 33, core: 0xfffce8, halo: 0xffe2a0, glow: .95);
    group(() {
      c.translate(12 - t * 2.4, down * .58);
      layer('cloud');
    });
    farBirds(
      330 + t * 4,
      470 + down * .66 + under(581),
      k: 0x7a4a52,
      count: 4,
      z: .8,
      a: .7,
      away: away,
    );
    group(() {
      c.translate(0, down * .84);
      layer('far range');
    });
    group(() {
      c.translate(0, down * .9);
      layer('near range');
    });
    group(() {
      c.translate(0, down * .96);
      // Morning air, then the hill.
      rect(
        0,
        640,
        540,
        110,
        grad(0, 640, 0, 750, [0xffe0b0, 0xffe6bc], null, [0, .75]),
      );
      c.translate(318 - 286 * _hillSize, 738 - 344 * _hillSize);
      c.scale(_hillSize);
      layer('hill');
    });
    group(() {
      c.translate(0, down);
      layer('plain');
      final r = Random(77);
      for (final (j, (y, z, gap, way)) in _rows.indexed) {
        final n = (300 / gap).ceil() + 1;
        for (int side = -1; side <= 1; side += 2) {
          for (int i = 0; i < n; i++) {
            final x =
                284 -
                (y - 728) * .10 +
                side * (way + gap * (i + .5)) +
                (r.nextDouble() - .5) * gap * .12;
            final yy = y + 5 * z * sin(x * .02 + j) + (down * .16) * (j / 6);
            if (x < -80 || x > 620) continue;
            group(() {
              c.translate(x, yy);
              c.scale(side < 0 ? z : -z, z);
              layer(i.isEven ? 'open tent' : 'tent');
            });
          }
        }
        // Warm air between the rows.
        if (j < 5) {
          rect(
            0,
            y - 20 * z,
            540,
            26 * z + 6,
            grad(
              0,
              y - 20 * z,
              0,
              y + 6 * z + 6,
              [0xffe3b4, 0xffdca6, 0xffdca6],
              null,
              [0, .34 - j * .05, 0],
            ),
          );
        }
      }
      // Low sun over the canvas.
      dot(
        sunX,
        720,
        420,
        radial(sunX, 720, 420, [0xfff0c0, 0xffe0a0], [.30, 0]),
      );
    });
  }
}
