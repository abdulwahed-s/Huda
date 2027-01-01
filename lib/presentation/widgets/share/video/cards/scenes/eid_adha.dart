import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m7/m7.dart';
import 'eid_garland.dart';

/// The morning of Eid al-Adha on the prayer ground: rows of rugs laid out on
/// the grass, pennants between the palms, the sun coming through the trees.
class EidAdhaPage extends CardPage with EidGarland {
  EidAdhaPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb5701a,
          gleam: 0xfff3a8,
          ink: 0x12352f,
          accent: 0xa8371a,
          sheet: [0xfffbea, 0xf3ecc4, 0xb9c98e],
          night: false,
        ),
      );

  static const _second = 0x2a4a42;

  @override
  WordInk get words => const WordInk(
    ink: 0x103430,
    lit: 0xb5360f,
    glow: 0xffffff,
    glowAlpha: .9,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x103a35, second: _second, accent: 0xa8371a);
  @override
  (double, double) get coverRoom => (96, 500);
  @override
  (double, double) get ayahRoom => (96, 660);
  @override
  (double, double) get letterRoom => (92, 640);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.birds);

  /// The palms, bushes and flowers of the approved Eid card.
  @override
  late final street = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.eid, '11')),
  );

  double get _down => mix(mix(0, 200, rise), 172, back);

  /// The ground as someone standing on it sees it: where the horizon is, how
  /// long the lens, and how high the eye.
  static const _horizon = 640.0, _lens = 620.0, _eye = 1.9;

  static double _aroundWords(double x, double y) =>
      smooth(60, 200, y) *
      (1 - smooth(480, 600, y)) *
      smooth(120, 330, (x - 270).abs() + 70);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -260, 560, 1080), [
        (0, 0x55a9c8),
        (.34, 0x8cccd6),
        (.56, 0xcbe8da),
        (.72, 0xfaf3cc),
        (.86, 0xffe0a2),
        (1, 0xffc584),
      ], seed: 81),
      cloudBank(
        'cloud',
        box(-80, 60, 760, 560),
        seed: 64,
        light: 0xffffff,
        mid: 0xfdf3dc,
        shade: 0xe6dcc0,
        cover: .585,
        size: .0074,
        stretch: 3.4,
        sun: (.4, .9),
        alpha: .9,
        where: _aroundWords,
      ),
      bake('city', box(-10, 480, 560, 250), () {
        oldCity(
          5,
          652,
          wall: 0xf1d9b4,
          dark: 0xd3b092,
          rim: 0xfffbe6,
          z: .72,
          tall: .62,
          lit: 0,
          domes: const [(126, 66), (392, 56)],
          minarets: const [(174, 104), (74, 88), (440, 98)],
        );
        rect(
          -10,
          560,
          560,
          150,
          grad(0, 560, 0, 710, [0xfff0c4, 0xfff0c4], null, [.04, .46]),
        );
      }, 2.2),
      bake('ground', box(-20, 640, 580, 560), _ground, 2.2),
      bake('trees', box(-20, 500, 580, 230), _trees, 2.2),
      bake(
        'left palm',
        box(-60, 480, 300, 300),
        () => _palm(_left, 1.62, .13),
        2.2,
      ),
      bake(
        'right palm',
        box(330, 460, 300, 320),
        () => _palm(_right, 1.74, -.13),
        2.2,
      ),
      bakeGarland(),
      bake('corner', box(-60, 820, 660, 460), _corner, 2.2),
    ]);
  }

  /// Where the two palms stand.
  static const _left = Offset(64, 744), _right = Offset(480, 748);

  void _palm(Offset foot, double z, double tilt) => street
    ..begin(c, 0)
    ..palm(foot.dx, foot.dy, z, 0x1f6a4e, tilt);

  void _trees() {
    final r = Random(8);
    for (int i = 0; i < 46; i++) {
      final x = -14 + r.nextDouble() * 570, mid0 = (x - 270).abs() / 270;
      if (r.nextDouble() > .35 + .65 * mid0) continue;
      final deep = r.nextDouble();
      roundTree(
        x,
        694 + deep * 8,
        30 + 26 * mid0 + r.nextDouble() * 18,
        dark: 0x3d7a5c,
        mid: 0x74a565,
        hi: 0xe2de8e,
        seed: i,
        wide: 1.2,
        side: 1,
      );
    }
    // The imam's place: a tiled niche.
    place(270, 706, 1, 0, () {
      oval(2, 1, 58, 6, 0x2d5a3c, 0, .4);
      Path niche(double w, double h, double y) => Path()
        ..moveTo(-w, y)
        ..lineTo(-w, y - h * .60)
        ..cubicTo(-w, y - h * .80, -w * .42, y - h * .88, 0, y - h)
        ..cubicTo(w * .42, y - h * .88, w, y - h * .80, w, y - h * .60)
        ..lineTo(w, y)
        ..close();
      path(niche(39, 112, 0), 0x9c5a24);
      path(
        niche(38, 110, 0),
        grad(-38, 0, 38, 0, [0xc98a35, 0xffe7a6, 0xe8b455, 0xb87428]),
      );
      path(
        niche(34, 103, -1),
        grad(0, -104, 0, 0, [0x1f6f9c, 0x155084, 0x103a68]),
      );
      mask(niche(34, 103, -1), () {
        for (int j = 0; j < 9; j++) {
          for (int i = -4; i <= 4; i++) {
            final x = i * 9.2 + (j.isOdd ? 4.6 : 0), y = -8.0 - j * 11.4;
            place(x, y, 1, 0, () {
              path(
                star(4.6, 8, .56),
                const [0xf4f1da, 0x57b9b0, 0xf4f1da][(i + j) % 3],
              );
              dot(0, 0, 1.3, 0xd2512e);
            });
          }
        }
      });
      path(niche(23, 82, -1), 0x9c5a24);
      path(
        niche(22, 80, -1),
        grad(0, -80, 0, 0, [0xffe9b8, 0xfffaea, 0xf3dfb6]),
      );
      path(niche(17, 70, -1), 0xc98a35, 1.1);
      line(0, -70, 0, -50, 0x9c5a24, .9);
      path(
        'M 0 -51 C -5 -48 -5.5 -41 -3 -38 L 3 -38 C 5.5 -41 5 -48 0 -51 Z',
        0xe39a35,
      );
      dot(0, -43, 9, radial(0, -43, 9, [0xffe08a, 0xffc860], [.8, 0]));
      dot(0, -115, 3, 0xe9b45c);
    });
  }

  static const _wool = [
    (0xb23529, 0x6d1b24, 0xf6d58c),
    (0x1f7a78, 0x0f4650, 0xffe0a0),
    (0x274a8c, 0x14285a, 0xf4cf86),
    (0xd58a2c, 0x8c4a1e, 0xfff0c0),
    (0x7e2f56, 0x451a3a, 0xf6c9a0),
    (0x3f7d4a, 0x1d4a36, 0xf9e2a2),
    (0xc8553a, 0x7a2a2a, 0xffe6b4),
  ];

  /// One rug, 100 by 172, its niche towards the front.
  void _rug(int k, bool fine) {
    final (field, deep, thread) = _wool[k % _wool.length];
    // Tassels at both ends.
    for (double x = 3; x < 100; x += fine ? 5 : 9) {
      line(x, -5, x, 0, 0xfff0cc, 1.6);
      line(x, 172, x, 177, 0xfff0cc, 1.6);
    }
    rect(0, 0, 100, 172, deep);
    rect(3.4, 3.4, 93.2, 165.2, thread);
    rect(5.2, 5.2, 89.6, 161.6, blend(field, 0x000000, .18));
    if (fine) {
      for (double y = 11; y < 166; y += 9) {
        for (final x in const [10.4, 89.6]) {
          place(
            x,
            y,
            1,
            0,
            () => path('M 0 -3.6 L 3.4 0 L 0 3.6 L -3.4 0 Z', thread),
          );
        }
      }
      for (double x = 19.5; x < 84; x += 9) {
        for (final y in const [10.6, 161.4]) {
          place(
            x,
            y,
            1,
            0,
            () => path('M 0 -3.6 L 3.4 0 L 0 3.6 L -3.4 0 Z', thread),
          );
        }
      }
    }
    rect(15.6, 15.6, 68.8, 140.8, thread);
    rect(17, 17, 66, 138, deep);
    // The niche.
    const niche =
        'M 23 152 L 23 74 C 23 50 40 44 50 26 C 60 44 77 50 77 74 L 77 152 Z';
    path(niche, field);
    path(niche, thread, 2);
    if (!fine) {
      place(50, 104, 1, 0, () => path(star(13, 8), thread));
      return;
    }
    line(50, 28, 50, 48, thread, 1.4);
    path('M 50 47 C 42 52 42 62 45 66 L 55 66 C 58 62 58 52 50 47 Z', thread);
    dot(50, 57, 3.4, field);
    place(50, 106, 1, 0, () {
      path(star(17, 8, .7), thread);
      path(star(13, 8, .66), deep);
      path(star(7.5, 8, .6), 0xfff6dc);
      dot(0, 0, 2.4, field);
    });
    for (final (x, y) in const [
      (34.0, 84.0),
      (66.0, 84.0),
      (34.0, 130.0),
      (66.0, 130.0),
      (50.0, 138.0),
    ]) {
      place(x, y, 1, 0, () {
        for (int i = 0; i < 4; i++) {
          place(
            0,
            0,
            1,
            tau * i / 4,
            () => path('M 0 0 C -4 -3 -3 -8 0 -9 C 3 -8 4 -3 0 0 Z', thread),
          );
        }
        dot(0, 0, 1.8, 0xfff6dc);
      });
    }
    for (final sx in const [-1.0, 1.0]) {
      place(50 + sx * 23.5, 33, 1, 0, () => path(star(6, 6), thread));
    }
  }

  void _ground() {
    // Grass, lighter and warmer towards the sun.
    rect(
      -20,
      690,
      580,
      520,
      grad(0, 690, 0, 1100, [0xc9d27c, 0x8fbb5e, 0x4f9152, 0x2c7049]),
    );
    dot(400, 700, 330, radial(400, 700, 330, [0xfff3a8, 0xffef9a], [.60, 0]));
    final r = Random(14);
    for (int i = 0; i < 2600; i++) {
      final f = pow(r.nextDouble(), 1.5).toDouble(),
          y = 694 + f * 500,
          x = -20 + r.nextDouble() * 580;
      line(
        x,
        y,
        x + (r.nextDouble() - .5) * 5 * (.3 + f),
        y - (2 + r.nextDouble() * 9) * (.25 + f),
        i % 3 == 0
            ? 0xe6e58c
            : i % 3 == 1
            ? 0x3c8250
            : 0x7db55a,
        .5 + f,
        .35,
      );
    }
    // Everything on the ground is drawn flat, then laid down by the lens.
    group(() {
      final m = Float64List(16)
        ..[0] = _lens
        ..[4] = 270
        ..[5] = _horizon
        ..[7] = 1
        ..[10] = 1
        ..[13] = _lens * _eye;
      c.transform(m);
      const wide = .70, long = 1.18, gap = .86, row = 1.60;
      int n = 0;
      for (double z = 21; z > 2.2; z -= row) {
        final span = 330 / _lens * z, first = -(span / gap).ceil();
        for (int i = first; i <= -first; i++) {
          final x = (i + (n.isOdd ? .5 : 0)) * gap;
          if (x.abs() > span + .8) continue;
          final v = r.nextDouble() * .03 - .015;
          group(() {
            c.translate(x - wide / 2 + v, z);
            c.scale(wide / 100, -long / 172);
            // Its own thin shadow, then the rug.
            rect(-3, 3, 107, 176, 0x1f5238, .55);
            _rug((i * 3 + n * 5) % _wool.length, z < 12);
          });
        }
        n++;
      }
    });
    // Sun and haze over the far rows; dew light nearer.
    rect(
      -20,
      690,
      580,
      120,
      grad(0, 690, 0, 810, [0xfff2b8, 0xfff2b8], null, [.50, 0]),
    );
    dot(410, 730, 260, radial(410, 730, 260, [0xfffbd0, 0xfff0a8], [.44, 0]));
    for (int i = 0; i < 4; i++) {
      final x = 430 - i * 60.0;
      path(
        Path()
          ..moveTo(x, 700)
          ..lineTo(x + 26, 700)
          ..lineTo(x - 60 - i * 90, 1190)
          ..lineTo(x - 190 - i * 90, 1190)
          ..close(),
        0xfff8c4,
        0,
        .13,
      );
    }
  }

  void _corner() {
    final s = street..begin(c, 0);
    for (final (x, y, z, k) in const [
      (0.0, 966.0, 62.0, 0x1d6044),
      (66.0, 1000.0, 54.0, 0x267052),
      (540.0, 962.0, 64.0, 0x1a5a44),
      (476.0, 1000.0, 54.0, 0x2a7450),
    ]) {
      s.bush(x, y, z, k, flowers: true);
    }
    for (final (i, (x, y, z)) in const [
      (20.0, 938.0, 14.0),
      (58.0, 962.0, 12.0),
      (92.0, 984.0, 11.0),
      (520.0, 934.0, 15.0),
      (484.0, 960.0, 12.0),
      (450.0, 986.0, 11.0),
      (-2.0, 978.0, 13.0),
      (540.0, 980.0, 14.0),
    ].indexed) {
      s
        ..leaf(x - 6, y + 4, 26, -.9 + i * .3)
        ..leaf(x + 6, y + 4, 24, .9 - i * .2, pale: true)
        ..bloom(x, y, z, i * 1.1, second: i % 3 == 0);
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .52);
      layer('sky');
    });
    const sunX = 404.0;
    final sunY = 628 - 84 * out(life) + down * .84;
    beams(sunX, sunY, 640, 0xfffbd0, .17, seed: 14);
    sunOrb(sunX, sunY, 38, core: 0xfffeee, halo: 0xfff0a8, glow: 1);
    group(() {
      c.translate(-t * 1.6, down * .62);
      layer('cloud');
    });
    farBirds(
      118 + t * 5,
      520 + down * .8 + under(680),
      k: 0x3f6a62,
      away: away,
    );
    group(() {
      c.translate(0, down * .92);
      layer('city');
    });
    group(() {
      c.translate(0, down);
      layer('ground');
      layer('trees');
    });
    group(() {
      c.translate(0, down * 1.04);
      // Pennants between the palms, stirring.
      void flags(
        double x0,
        double y0,
        double x1,
        double y1,
        double sag,
        int n,
        int seed,
      ) => swag(
        x0,
        y0,
        x1,
        y1,
        sag,
        n,
        (i, x, y, a) {
          final v =
              .16 * sin(t * 2.1 + i * .9 + seed) + .06 * sin(t * 3.7 + i * 1.7);
          place(x, y, 1, a + v, () {
            final k = const [
              0xd8412e,
              0xfff7e0,
              0x1f8a80,
              0xf2a93a,
            ][(i + seed) % 4];
            path('M -6.6 0 L 6.6 0 L 0 17 Z', k);
            path('M 0 0 L 6.6 0 L 0 17 Z', 0x5a3a20, 0, .14);
          });
        },
        cord: 0x6b4a30,
        thick: 1,
      );
      flags(80, 604, 270, 588, 26, 14, 0);
      flags(270, 588, 462, 600, 26, 14, 1);
      flags(-30, 566, 80, 604, 12, 8, 2);
      flags(462, 600, 580, 562, 12, 8, 3);
      line(270, 588, 270, 600, 0x6b4a30, 1);
      void palm(Offset foot, String id, double sway) =>
          place(foot.dx, foot.dy, 1, sway, () {
            c.translate(-foot.dx, -foot.dy);
            layer(id);
          });
      palm(_left, 'left palm', .010 * sin(t * .8));
      palm(_right, 'right palm', .011 * sin(t * .74 + 2));
    });
    group(() {
      c.translate(0, down * 1.18);
      layer('corner');
    });
    paintGarland();
  }
}
