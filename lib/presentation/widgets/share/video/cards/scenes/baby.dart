import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m7/m7.dart';

/// A new baby: two roses at dawn, and the small one between them opening.
class BabyPage extends CardPage {
  BabyPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb57149,
          gleam: 0xffedb1,
          ink: 0x4a2340,
          accent: 0xa9405a,
          sheet: [0xfff7e6, 0xffe3cd, 0xe4a391],
          night: false,
        ),
      );

  static const _second = 0x5d3a4c;

  @override
  WordInk get words => const WordInk(
    ink: 0x44203c,
    lit: 0xb8325a,
    glow: 0xffffff,
    glowAlpha: .85,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x4a2340, second: _second, accent: 0xb03a5c);
  @override
  (double, double) get coverRoom => (64, 420);
  @override
  (double, double) get ayahRoom => (62, 640);
  @override
  (double, double) get letterRoom => (60, 590);
  @override
  double get coverSize => 124;

  @override
  FilmNature get nature => around(NatureSound.birds);

  /// The rose and its leaves from the approved card for a new baby.
  late final _garden = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.baby, '19')),
  );

  double get _down => mix(mix(0, 224, rise), 160, back);

  static double _aroundWords(double x, double y) =>
      smooth(30, 200, y) *
      (1 - smooth(520, 640, y)) *
      smooth(130, 330, (x - 270).abs() + 60);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -240, 560, 1220), [
        (0, 0x8fc4d2),
        (.26, 0xb9d9d6),
        (.46, 0xe6e3cf),
        (.62, 0xfde3c4),
        (.76, 0xffcfae),
        (.9, 0xf9ae9a),
        (1, 0xf09a92),
      ], seed: 23),
      cloudBank(
        'cloud',
        box(-80, 20, 760, 600),
        seed: 88,
        light: 0xfffaf0,
        mid: 0xffe1cc,
        shade: 0xf0b3a8,
        cover: .57,
        size: .0072,
        stretch: 3.4,
        sun: (.5, .8),
        alpha: .82,
        where: _aroundWords,
      ),
      bake('far', box(-60, 540, 660, 460), _hills, 1.6),
      bake('stems', box(-60, 430, 660, 620), _stems, 2.2),
      bake('rose', box(-130, -160, 260, 220), () => _rose(1), 3.6),
      bake('spray', box(250, -60, 340, 420), _spray, 2.2),
      bake('foot', box(-60, 760, 660, 300), _foot, 2.2),
    ]);
  }

  void _hills() {
    final r = Random(12);
    for (int j = 0; j < 4; j++) {
      final y = 620 + j * 46.0;
      final f = Path()..moveTo(-60, 1000);
      for (double x = -60; x <= 600; x += 4) {
        f.lineTo(
          x,
          y +
              26 * sin(x * .011 + j * 1.9) +
              9 * sin(x * .031 + j) +
              rand(r, -.8, .8),
        );
      }
      f
        ..lineTo(600, 1000)
        ..close();
      final k = [0xf2b59b, 0xdba08f, 0x9fae93, 0x5e9184][j];
      path(f, grad(0, y - 30, 0, y + 120, [k, blend(k, 0xffe6c6, .55)]));
      path(f, 0xfff3d4, 1, .5);
    }
  }

  /// The rose of this card's world, [open] from bud to full flower.
  void _rose(double open) {
    // It opens with its card's clock, between these two moments.
    _garden.begin(c, mix(4.0, 18.7, open));
    group(() {
      c.translate(-217, -288);
      _garden.firstRose();
    });
  }

  /// Where the three stand: place, size and lean.
  static const _left = (166.0, 640.0, 1.72, -.13);
  static const _right = (384.0, 604.0, 1.58, .13);
  static const _small = (286.0, 706.0, .92, .03);

  void _stem(
    double x0,
    double y0,
    double x1,
    double y1,
    double bend,
    double w,
  ) {
    final q = Path()
      ..moveTo(x0, y0)
      ..quadraticBezierTo((x0 + x1) / 2 + bend, (y0 + y1) / 2, x1, y1);
    path(q, 0x12333a, w + 2.4);
    path(q, 0x2f7a66, w);
    path(q.shift(p(-w * .22, 0)), 0xc9cf7e, w * .28, .9);
  }

  void _stems() {
    _garden.begin(c, 0);
    _stem(_right.$1 + 2, _right.$2 + 10, 322, 1010, 34, 9);
    _stem(_left.$1 - 2, _left.$2 + 10, 236, 1010, -40, 9.5);
    for (final (x, y, z, a, b) in const [
      (356.0, 812.0, 1.45, 1.25, true),
      (338.0, 872.0, 1.7, 1.75, true),
      (404.0, 742.0, 1.2, 2.2, true),
      (178.0, 800.0, 1.45, -1.25, true),
      (196.0, 862.0, 1.75, -1.72, true),
      (146.0, 744.0, 1.1, -2.2, true),
      (372.0, 838.0, 1.5, .55, false),
      (168.0, 846.0, 1.5, -.55, false),
      (308.0, 900.0, 1.5, 1.05, false),
      (240.0, 908.0, 1.5, -1.1, false),
    ]) {
      _garden.roseLeaf(x, y, z, a, back: b, wet: !b);
    }
  }

  void _foot() {
    _garden.begin(c, 0);
    for (final (x, y, z, a) in const [
      (66.0, 1010.0, 1.7, -.45),
      (138.0, 1020.0, 1.5, .1),
      (414.0, 1020.0, 1.5, -.1),
      (486.0, 1010.0, 1.75, .42),
      (276.0, 1026.0, 1.3, .06),
    ]) {
      _garden.roseLeaf(x, y, z, a, wet: true);
    }
    for (final (i, (x, y, z)) in const [
      (40.0, 916.0, 19.0),
      (96.0, 944.0, 15.0),
      (500.0, 914.0, 20.0),
      (446.0, 946.0, 15.0),
      (12.0, 950.0, 16.0),
      (530.0, 954.0, 15.0),
    ].indexed) {
      _garden.bloom(x, y, z, i * .9, second: i.isEven);
    }
  }

  /// A branch of almond in flower, from the near corner.
  void _spray() {
    _garden.begin(c, 0);
    const wood =
        'M 580 10 C 520 26 470 14 428 -14 M 566 60 C 540 80 520 124 524 168 M 580 24 C 556 60 546 110 552 230 M 500 20 C 480 36 462 40 440 34';
    path(wood, 0x6a3430, 6);
    path(wood, 0xc78a5a, 1.8);
    final r = Random(44);
    for (final m in d(wood).computeMetrics()) {
      for (double i = 6; i < m.length; i += 13) {
        final q = m.getTangentForOffset(i)!;
        _garden.leaf(
          q.position.dx,
          q.position.dy,
          rand(r, 18, 30),
          -q.angle + pi / 2 + (r.nextBool() ? 1 : -1) * rand(r, .5, 1.4),
          pale: r.nextInt(3) == 0,
        );
      }
    }
    for (final (i, (x, y, z)) in const [
      (520.0, 22.0, 20.0),
      (474.0, 8.0, 17.0),
      (440.0, 30.0, 13.0),
      (548.0, 72.0, 19.0),
      (526.0, 120.0, 15.0),
      (552.0, 168.0, 17.0),
      (524.0, 170.0, 12.0),
      (548.0, 226.0, 13.0),
      (500.0, 40.0, 12.0),
    ].indexed) {
      _garden.bloom(x, y, z, i * 1.3, second: i % 3 == 0);
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .45);
      layer('sky');
    });
    final sunY = 640 - 116 * out(life) + down * .8;
    beams(276, sunY, 640, 0xfff6d6, .15, seed: 9);
    sunOrb(276, sunY, 42, core: 0xfffbea, halo: 0xffe6b0, glow: .95);
    group(() {
      c.translate(-t * 1.3, down * .55);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .82);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      final sway = .010 * sin(t * .8);
      layer('stems');
      // The bud opens while the ayah is recited.
      final open = mix(.05, .93, e(1.2, duration - 4.5));
      place(
        _right.$1,
        _right.$2,
        _right.$3,
        _right.$4 + sway,
        () => layer('rose'),
      );
      _stem(_small.$1, _small.$2 + 8, 282, 1000, 10, 6.5);
      _garden
        ..begin(c, t)
        ..roseLeaf(284, 846, .72, .95, back: true)
        ..roseLeaf(284, 862, .72, -.95, back: true);
      place(
        _left.$1,
        _left.$2,
        _left.$3,
        _left.$4 - sway * .8,
        () => layer('rose'),
      );
      place(
        _small.$1,
        _small.$2,
        _small.$3,
        _small.$4 + .018 * sin(t * .95 + 1),
        () => _rose(open),
      );
    });
    group(() {
      c.translate(0, down * 1.16);
      layer('foot');
    });
    place(560, 0, 1, .010 * sin(t * .7), () {
      c.translate(-560, 0);
      layer('spray');
    });
  }
}
