import 'dart:math' hide e;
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
import 'scene_kit.dart';

/// A child far away: the window of a house stays lit through the night, and
/// its road runs to the small lights of a town at the edge of the sky.
class LitHousePage extends CardPage {
  LitHousePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb48a58,
          gleam: 0xffdf9f,
          ink: 0xf8f1e4,
          accent: 0xffcf8a,
          sheet: [0x2c335e, 0x1a2148, 0x0c1130],
          night: true,
        ),
      );

  static const _shade = 0x090e2a;

  @override
  WordInk get words => const WordInk(
    ink: 0xf8f3e8,
    lit: 0xffd287,
    glow: 0xffbe6c,
    glowAlpha: .25,
    second: 0xdfe0ec,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfaf3e4,
    second: 0xdadcea,
    accent: 0xffcd86,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (60, 460);
  @override
  (double, double) get ayahRoom => (50, 640);
  @override
  (double, double) get letterRoom => (56, 610);
  @override
  double get coverSize => 124;

  @override
  FilmNature get nature => around(NatureSound.night);

  double get _down => mix(mix(0, 172, rise), 138, back);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'night',
        box(-10, -190, 560, 960),
        const [
          (0, 0x080c2a),
          (.3, 0x121a45),
          (.56, 0x25306a),
          (.76, 0x474a86),
          (.9, 0x7c6496),
          (1, 0xb08098), //
        ],
        seed: 44,
        stroke: 0xd3d2ff,
        strokeAlpha: .035,
      ),
      galaxy(
        'stars',
        box(-10, -190, 560, 900),
        seed: 12,
        centre: p(300, 260),
        lean: -1.08,
        glow: .44,
        fade: .85,
        small: 4200,
        large: 70,
      ),
      cloudBank(
        'cloud',
        box(-160, 470, 900, 220),
        seed: 19,
        light: 0xc89ab0,
        mid: 0x7e6a98,
        shade: 0x3c3a70,
        cover: .55,
        size: .011,
        stretch: 5,
        soft: .06,
        sun: (-.4, .9),
        alpha: .8,
        where: _low,
      ),
      mountains(
        'far',
        box(-10, 560, 560, 220),
        seed: 27,
        top: 676,
        peaks: const [
          Peak(330, 66, 110, 1.3),
          Peak(520, 88, 100, 1.3),
          Peak(196, 20, 60),
        ],
        light: 0x8d7fae,
        mid: 0x5b568f,
        shade: 0x343766,
        haze: 0x9a7fa6,
        rough: 20,
        size: .02,
        sun: -1,
        hazeFrom: 20,
        hazeTo: 110,
      ),
      bake('land', box(-10, 640, 560, 480), _land, 2),
      bake('house', box(230, 560, 330, 340), _house, 2.4),
      bake(
        'lantern',
        box(-40, -2, 80, 130),
        () => fanoos(
          glass: const [0xc9862f, 0xe7b257, 0xf3cf86, 0xe7b257, 0xc9862f],
        ),
        1.6,
      ),
      bake('front', box(-60, 800, 660, 320), _front, 2),
    ]);
  }

  static double _low(double x, double y) =>
      smooth(480, 560, y) * (1 - smooth(640, 690, y));
  static double _far(double x) => 704 + 7 * sin(x * .014 + 1);
  static double _mid(double x) => 752 + 20 * sin(x * .0082 + 3.9);

  static const _town = 92.0;

  void _land() {
    meadow(
      _far,
      [0x5c5a92, 0x46477e, 0x353a6b],
      2,
      deep: 70,
      hi: 0xb69cc0,
      lo: 0x272b57,
      strokes: 500,
    );
    // The far town: roofs no larger than grains.
    final r = Random(3);
    for (int i = 0; i < 24; i++) {
      final x = _town - 52 + i * 4.6, h = 4 + r.nextDouble() * 9;
      rect(
        x,
        _far(x) - h,
        5.4,
        h + 3,
        blend(0x3a3c70, 0x7c6fa0, r.nextDouble()),
      );
    }
    rect(_town + 6, _far(_town) - 22, 2.4, 22, 0x54538a);
    path(
      'M ${_town - 14} ${_far(_town) - 8} Q ${_town - 14} ${_far(_town) - 18} ${_town - 6} ${_far(_town) - 19} Q ${_town + 2} ${_far(_town) - 18} ${_town + 2} ${_far(_town) - 8} Z',
      0x54538a,
    );
    meadow(
      _mid,
      [0x3f4a72, 0x2c3a5e, 0x1c2a4a],
      6,
      deep: 120,
      hi: 0x9a94c0,
      lo: 0x151d3c,
      z: 1.2,
    );
    for (int i = 0; i < 18; i++) {
      final x = r.nextDouble() * 230 - 4;
      roundTree(
        x,
        _mid(x) + 5,
        15 + r.nextDouble() * 14,
        dark: 0x1a2446,
        mid: 0x32406a,
        hi: 0x6f719f,
        seed: i,
        wide: 1.25,
        side: -1,
      );
    }
    // The road: from the door to the town.
    final road = Path()
      ..moveTo(_town + 2, _far(_town) + 2)
      ..cubicTo(120, 726, 40, 736, 60, 756)
      ..cubicTo(90, 786, 330, 770, 330, 826)
      ..cubicTo(330, 880, 160, 930, 110, 1110)
      ..lineTo(420, 1110)
      ..cubicTo(400, 960, 440, 900, 424, 836)
      ..cubicTo(400, 768, 130, 780, 92, 752)
      ..cubicTo(74, 736, 136, 728, _town + 6, _far(_town) + 2)
      ..close();
    path(road, grad(0, 704, 0, 960, [0x8f86ae, 0x9a92b6, 0x77749e, 0x4c5080]));
    mask(road, () {
      for (int i = 0; i < 420; i++) {
        final f = r.nextDouble(), y = 706 + f * 330, x = r.nextDouble() * 540;
        line(
          x,
          y,
          x + 4 + 20 * f,
          y,
          i.isEven ? 0xc9c0dc : 0x3a3c6c,
          .5 + 1.2 * f,
          .22,
        );
      }
    });
    path(road, 0xd8cfe6, 1, .35);
  }

  static const _window = Rect.fromLTWH(352, 690, 54, 76);

  void _house() {
    const wall = [0x7d7299, 0x5b5682, 0x3b3c68];
    // The house and its roof line, moonlit from the left.
    rect(306, 640, 244, 250, grad(306, 0, 550, 0, wall));
    final r = Random(14);
    mask(Path()..addRect(box(306, 640, 244, 250)), () {
      for (int j = 0; j < 15; j++) {
        for (int i = -1; i < 9; i++) {
          final x = 306 + i * 32.0 + (j.isOdd ? 16 : 0), y = 642.0 + j * 17;
          path(
            Path()..addRRect(
              RRect.fromRectAndRadius(
                box(x + 1.2, y + 1.2, 29.6, 14.6),
                const Radius.circular(4),
              ),
            ),
            [0x9a8db4, 0x4a4874, 0x6f688f, 0x857aa2][r.nextInt(4)],
            0,
            .34,
          );
          line(x + 3, y + 2.4, x + 28, y + 2.2, 0xc9bcdc, .8, .35);
        }
      }
    });
    rect(298, 630, 262, 13, grad(0, 630, 0, 643, [0xb5a6c8, 0x5d5784]));
    line(298, 630.6, 560, 630.6, 0xe3d6ea, 1.2, .8);
    for (double x = 304; x < 560; x += 22) {
      rect(x, 619, 12, 12, grad(x, 0, x + 12, 0, [0xa396bc, 0x565280]));
      line(x, 619.4, x + 12, 619.4, 0xe3d6ea, 1, .7);
    }
    // The window: an arch with a lattice, and a lamp behind it.
    final hole = Path()
      ..moveTo(_window.left, _window.bottom)
      ..lineTo(_window.left, _window.top + 24)
      ..quadraticBezierTo(
        _window.left,
        _window.top + 4,
        _window.center.dx,
        _window.top - 6,
      )
      ..quadraticBezierTo(
        _window.right,
        _window.top + 4,
        _window.right,
        _window.top + 24,
      )
      ..lineTo(_window.right, _window.bottom)
      ..close();
    path(hole, 0xcdbdd6, 9);
    path(hole, 0x8d7fa8, 5);
    path(
      hole,
      radial(_window.center.dx + 5, _window.bottom - 24, 74, [
        0xfffbe2,
        0xffd98a,
        0xf0a04e,
        0xb8642f,
      ]),
    );
    mask(hole, () {
      // Curtains, and the sill with a pot of basil.
      for (final s in const [-1.0, 1.0]) {
        path(
          Path()
            ..moveTo(_window.center.dx + s * 30, _window.top - 8)
            ..quadraticBezierTo(
              _window.center.dx + s * 10,
              _window.top + 30,
              _window.center.dx + s * 22,
              _window.bottom + 2,
            )
            ..lineTo(_window.center.dx + s * 34, _window.bottom + 2)
            ..close(),
          0xffe9bd,
          0,
          .62,
        );
        line(
          _window.center.dx + s * 21,
          _window.top + 6,
          _window.center.dx + s * 25,
          _window.bottom,
          0xc98a4a,
          .8,
          .5,
        );
      }
      place(_window.center.dx + 13, _window.bottom, 1, 0, () {
        for (final (lean, l) in const [
          (-.95, 13.0),
          (.95, 13.0),
          (-.58, 18.0),
          (.58, 18.0),
          (-.24, 22.0),
          (.24, 22.0),
          (0.0, 24.0),
        ]) {
          place(
            0,
            -9,
            1,
            lean,
            () => path(
              'M 0 0 C ${-l * .24} ${-l * .4} ${-l * .16} ${-l * .8} 0 ${-l} C ${l * .16} ${-l * .8} ${l * .24} ${-l * .4} 0 0 Z',
              grad(-3, 0, 3, 0, const [0x8fae55, 0x4f7d45]),
            ),
          );
        }
        path(
          'M -7 -10 L 7 -10 L 5.2 0 L -5.2 0 Z',
          grad(-7, 0, 7, 0, const [0xe08a5a, 0xa8522f]),
        );
        rect(-8, -11.6, 16, 3, 0xe8996a);
      });
    });
    line(
      _window.center.dx,
      _window.top - 4,
      _window.center.dx,
      _window.bottom,
      0x7a4a34,
      2.4,
    );
    line(
      _window.left,
      _window.top + 36,
      _window.right,
      _window.top + 36,
      0x7a4a34,
      2.2,
    );
    rect(
      _window.left - 9,
      _window.bottom,
      _window.width + 18,
      8,
      grad(0, _window.bottom, 0, _window.bottom + 8, [0xffe0a6, 0x9a7f9c]),
    );
    // The door, a step before it.
    final door = Path()
      ..moveTo(446, 880)
      ..lineTo(446, 736)
      ..quadraticBezierTo(446, 706, 478, 696)
      ..quadraticBezierTo(510, 706, 510, 736)
      ..lineTo(510, 880)
      ..close();
    path(door, 0xcdbdd6, 9);
    path(door, 0x7f749f, 5);
    path(door, grad(446, 0, 510, 0, [0x2f6a80, 0x1f4c66, 0x173850]));
    for (int i = 1; i < 4; i++) {
      line(446 + i * 16.0, 704, 446 + i * 16.0, 880, 0x10293f, 1.4);
    }
    for (int j = 0; j < 5; j++) {
      for (int i = 0; i < 4; i++) {
        dot(454 + i * 16.0, 742 + j * 28.0, 1.7, 0xd9b070);
      }
    }
    oval(500, 806, 3.6, 4.6, 0xe9c07a, 1.6);
    rect(430, 878, 96, 14, grad(0, 878, 0, 892, [0xbfb0cc, 0x67618c]));
    // Jasmine climbs beside the door and over it.
    final at = bough(
      'M 428 892 C 420 840 436 800 428 752 C 422 706 452 676 496 678 C 520 680 536 690 552 684',
      5,
      1.4,
      dark: 0x1e2140,
      mid: 0x4a4468,
      hi: 0x9a88a8,
    );
    for (int i = 0; i < 90; i++) {
      final (o, a) = at[(i * at.length ~/ 90).clamp(0, at.length - 1)];
      blade(
        o.dx,
        o.dy,
        9 + r.nextDouble() * 9,
        a + (i.isEven ? 1.1 : 2.4) + r.nextDouble() * .8,
        dark: 0x203558,
        hi: 0x7d86ac,
      );
    }
    for (int i = 0; i < 44; i++) {
      final (o, _) = at[(i * at.length ~/ 44).clamp(0, at.length - 1)];
      blossom(
        o.dx + r.nextDouble() * 16 - 8,
        o.dy + r.nextDouble() * 14 - 8,
        3.6 + r.nextDouble() * 2,
        r.nextDouble() * 6,
        k: const [0xd6c4e6, 0xf6f0ff, 0xffffff],
        heart: 0xe0b45c,
      );
    }
    path('M 508 722 Q 524 716 526 724', 0x231f3e, 2);
  }

  void _front() {
    final r = Random(31);
    for (final (x, h) in const [(24.0, 210.0), (58.0, 168.0), (-14.0, 170.0)]) {
      cypress(
        x,
        962,
        h,
        dark: 0x0b1230,
        mid: 0x1d2a52,
        hi: 0x56608f,
        seed: x.round() + 50,
        side: -1,
      );
    }
    double y(double x) =>
        930 -
        26 * smooth(200, -20, x) -
        20 * smooth(420, 560, x) +
        60 * exp(-pow((x - 270) / 90, 2).toDouble());
    grass(
      -60,
      175,
      (x) => y(x) + 22,
      260,
      3,
      const [0x111b3c, 0x23325c, 0x4a578a],
      tall: 40,
      lean: .35,
      w: 2.2,
    );
    grass(
      395,
      610,
      (x) => y(x) + 24,
      230,
      4,
      const [0x111b3c, 0x2b3560, 0x6a6a94],
      tall: 38,
      lean: .35,
      w: 2.2,
    );
    for (int i = 0; i < 26; i++) {
      final x = i.isEven
              ? r.nextDouble() * 190 - 30
              : 400 + r.nextDouble() * 170,
          yy = y(x) - 6 - r.nextDouble() * 18;
      blossom(
        x,
        yy,
        5 + r.nextDouble() * 3,
        r.nextDouble() * 6,
        turn: .7,
        k: const [0xa99ccc, 0xdcd2ee, 0xf6f2ff],
        heart: 0xe0b45c,
      );
    }
  }

  @override
  void paintWorld() {
    final down = _down, dawn = e(letter - 3, duration + 1.5);
    group(() {
      c.translate(0, down * .5);
      layer('night');
      stars('stars', 1 - .35 * dawn);
    });
    // First light over the town.
    final hy = 700 + down * .9;
    rect(
      -10,
      hy - 330,
      560,
      340,
      radial(
        _town,
        hy,
        330,
        [0xffb48e, 0xd48aa4, 0xd48aa4],
        [.62 * dawn, .26 * dawn, 0],
      ),
    );
    group(() {
      c.translate(t * 1.7 - 30, down * .8);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .9);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('land');
      // The lights of the town, one a little warmer than the others.
      final r = Random(8);
      for (int i = 0; i < 17; i++) {
        final x = _town - 48 + r.nextDouble() * 100,
            y = _far(x) - 1.5 - r.nextDouble() * 6;
        final v = .6 + .4 * sin(t * (.8 + r.nextDouble()) + i * 2);
        dot(x, y, .9, 0xffd795, .55 + .4 * v);
      }
      final v = .85 + .15 * sin(t * 1.3);
      dot(
        _town + 21,
        _far(_town) - 7,
        13,
        radial(
          _town + 21,
          _far(_town) - 7,
          13,
          [0xffd48a, 0xffb060],
          [.55 * v, 0],
        ),
      );
      dot(_town + 21, _far(_town) - 7, 1.7, 0xfff0c4);
      // The window's light on the ground and in the air.
      final lamp = .92 + .05 * sin(t * 2.7) + .03 * sin(t * 6.1);
      layer('house');
      path(
        Path()
          ..moveTo(344, 892)
          ..lineTo(412, 892)
          ..lineTo(372, 1010)
          ..lineTo(196, 1010)
          ..close(),
        grad(370, 890, 300, 1010, [0xffd58c, 0xffb765], null, [.42 * lamp, 0]),
      );
      dot(
        _window.center.dx,
        _window.center.dy + 6,
        190,
        radial(
          _window.center.dx,
          _window.center.dy + 6,
          190,
          [0xffcd80, 0xffa850, 0xffa850],
          [.42 * lamp, .13 * lamp, 0],
        ),
      );
      place(526, 724, .42, .06 * sin(t * 1.4), () {
        layer('lantern');
        lanternLight(.75, 1);
      });
      group(() {
        c.translate(0, down * .08);
        swayed('front', 960, .012 * sin(t * .9) + .006 * sin(t * 2.1));
      });
    });
  }
}
