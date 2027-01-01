import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A child you love: a large kite and a small one that follows it wherever it
/// goes, both tied to the same garden gate.
class KitePage extends CardPage {
  KitePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb07a34,
          gleam: 0xffe9b0,
          ink: 0x17324a,
          accent: 0xb23a22,
          sheet: [0xf4f8ee, 0xd6e8e4, 0x8fbccb],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x12304b,
    lit: 0xb43a18,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x27465c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x14334d, second: 0x2a4a60, accent: 0xa93a1e);
  @override
  (double, double) get coverRoom => (56, 440);
  @override
  (double, double) get ayahRoom => (58, 610);
  @override
  (double, double) get letterRoom => (56, 590);
  @override
  double get coverSize => 104;

  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 196, rise), 158, back);

  static double _low(double x, double y) =>
      smooth(330, 470, y) * (1 - smooth(640, 720, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -230, 560, 1090), const [
        (0, 0x5fa9c9), (.24, 0x8cc6d6), (.46, 0xbfe0dc), (.64, 0xe6efd6),
        (.78, 0xfdebc4), (.90, 0xffd9a6), (1, 0xf9c38f), //
      ], seed: 21),
      cloudBank(
        'cloud',
        box(-120, 300, 860, 440),
        seed: 31,
        light: 0xffffff,
        mid: 0xfdeedb,
        shade: 0xc3d3da,
        cover: .50,
        size: .0088,
        stretch: 2.3,
        soft: .035,
        sun: (-.5, -.9),
        alpha: .95,
        where: _low,
      ),
      mountains(
        'far',
        box(-10, 590, 560, 220),
        seed: 14,
        top: 676,
        peaks: const [Peak(96, 44, 90), Peak(420, 58, 120), Peak(268, 16, 60)],
        light: 0xcfe0c0,
        mid: 0x9dbfb4,
        shade: 0x6f9ca6,
        haze: 0xf6e6c8,
        rough: 7,
        size: .012,
        sun: -1,
        hazeFrom: 20,
        hazeTo: 96,
      ),
      bake('land', box(-10, 640, 560, 460), _land, 2),
      bake('gate', box(380, 700, 170, 200), _gate, 2.4),
      for (int i = 0; i < 3; i++)
        bake('grass$i', box(-70, 740, 680, 400), () => _grass(i), 1.9),
      bake(
        'kite',
        box(-70, -80, 140, 170),
        () => _kite(const [0xd8432c, 0xf5b43e, 0x1f7d8b, 0xfdf0d4]),
        3,
      ),
      bake(
        'small',
        box(-70, -80, 140, 170),
        () => _kite(const [0xf2a93b, 0xfdf0d4, 0xd8432c, 0x2f8f8a]),
        2.4,
      ),
    ]);
  }

  static double _crest(double x) =>
      726 - 26 * sin(x * .0085 + .5) + 5 * sin(x * .031);
  static double _near(double x) => 806 + 34 * sin(x * .0072 + 3.6);

  void _land() {
    meadow(
      (x) => 700 - 13 * sin(x * .012 + 2.2),
      [0xd9dfa0, 0xa9c288, 0x86ab78],
      3,
      deep: 90,
    );
    final r = Random(5);
    for (int i = 0; i < 26; i++) {
      final x = r.nextDouble() * 560 - 10;
      roundTree(
        x,
        703 - 13 * sin(x * .012 + 2.2),
        12 + r.nextDouble() * 12,
        dark: 0x4f7d5c,
        mid: 0x86a866,
        hi: 0xe0d98c,
        seed: i,
        wide: 1.25,
        side: -1,
      );
    }
    meadow(_crest, [0xd7dc86, 0x9dbb62, 0x6c9a55], 4, deep: 120);
    // A small white house in its trees.
    for (final (i, x) in const [92.0, 108.0, 176.0, 192.0].indexed) {
      cypress(
        x,
        _crest(x) + 5,
        40 + (i % 2) * 14,
        dark: 0x2c6350,
        mid: 0x5b9060,
        hi: 0xd9d882,
        seed: i,
        side: -1,
      );
    }
    final y = _crest(140) + 3;
    rect(
      118,
      y - 27,
      44,
      28,
      grad(118, 0, 162, 0, [0xfffaf0, 0xf1dfc6, 0xd9bfa6]),
    );
    path(
      'M 113 ${y - 26} L 140 ${y - 40} L 167 ${y - 26} Z',
      grad(113, 0, 167, 0, [0xe08a5c, 0xb85a3c]),
    );
    rect(134, y - 17, 11, 18, 0x2b7d8e);
    rect(123, y - 19, 6, 7, 0x4a8fa0);
    rect(151, y - 19, 6, 7, 0x4a8fa0);
    roundTree(
      206,
      _crest(206) + 4,
      40,
      dark: 0x3f7650,
      mid: 0x7ba55a,
      hi: 0xe6dc85,
      seed: 9,
      side: -1,
    );
    roundTree(
      74,
      _crest(74) + 5,
      34,
      dark: 0x3f7650,
      mid: 0x7ba55a,
      hi: 0xe6dc85,
      seed: 12,
      side: -1,
    );
    // The path to the gate.
    final way = Path()
      ..moveTo(138, y + 1)
      ..cubicTo(150, 760, 300, 744, 352, 780)
      ..cubicTo(400, 812, 430, 850, 440, 1100)
      ..lineTo(540, 1100)
      ..cubicTo(520, 850, 440, 790, 372, 764)
      ..cubicTo(310, 740, 170, 742, 146, y + 1)
      ..close();
    path(way, grad(0, 740, 0, 900, [0xfff4d8, 0xf5dcb0]));
    path(way, 0xffffff, 1, .6);
    meadow(
      _near,
      [0xc9d36f, 0x7fae54, 0x4b8449],
      6,
      deep: 190,
      z: 1.4,
      strokes: 1300,
    );
  }

  static const _post = Offset(452, 778);

  void _gate() {
    void post(double x, double top, double w) {
      rect(
        x - w / 2,
        top,
        w,
        900 - top,
        grad(x - w / 2, 0, x + w / 2, 0, [0xe6bd85, 0xa9744a, 0x6b4330]),
      );
      oval(x, top, w / 2, 3.2, 0xf3d6a4);
      line(x - w * .2, top + 6, x - w * .16, 890, 0x7a4d34, .8, .5);
    }

    void rail(double y, double x0, double x1) => path(
      Path()
        ..moveTo(x0, y)
        ..lineTo(x1, y + 6)
        ..lineTo(x1, y + 15)
        ..lineTo(x0, y + 8)
        ..close(),
      grad(0, y, 0, y + 14, [0xdcae78, 0x8a5a3c]),
    );
    rail(804, 456, 552);
    rail(836, 456, 552);
    rail(868, 456, 552);
    line(462, 868, 548, 822, 0x8a5a3c, 7);
    line(462, 866, 548, 820, 0xdcae78, 2.4);
    post(452, 776, 17);
    // Where both strings are tied.
    for (int i = 0; i < 4; i++) {
      line(
        443.5,
        788.0 + i * 2.6,
        460.5,
        790.0 + i * 2.6,
        i.isEven ? 0xfff4dc : 0xc9a06c,
        2,
      );
    }
    path(
      'M 452 799 Q 436 812 440 830 M 452 799 Q 462 816 457 826',
      0xfff4dc,
      1.6,
    );
  }

  void _grass(int band) {
    final r = Random(40 + band);
    double y(double x) =>
        _near(x) + 14 + band * 52 + 10 * sin(x * .02 + band * 2);
    grass(
      -70,
      610,
      (x) => y(x) + 18,
      330,
      7 + band,
      [
        [0x5f9450, 0x8fb657, 0xd2d873],
        [0x3f7e49, 0x74a850, 0xc3cf62],
        [0x276344, 0x4d8d48, 0xa4bd55],
      ][band],
      tall: 30.0 + band * 16,
      lean: .35,
      w: 1.8 + band * .7,
    );
    const inks = [
      [0xd8402c, 0xff7a52, 0xffc09a],
      [0xf0a62e, 0xffd968, 0xfff6c4],
      [0xe0769a, 0xffc2d2, 0xffffff],
      [0x5a83cc, 0xa9c6f2, 0xf0f6ff],
    ];
    for (int i = 0; i < 22 + band * 5; i++) {
      final x = -40 + r.nextDouble() * 640,
          foot = y(x) + 10 + r.nextDouble() * 18,
          h = 26 + band * 13 + r.nextDouble() * 24;
      final lean = (r.nextDouble() - .5) * 12;
      line(
        x,
        foot,
        x + lean,
        foot - h,
        [0x5f9450, 0x3f7e49, 0x2c6b46][band],
        1.3 + band * .4,
      );
      blossom(
        x + lean,
        foot - h,
        6.0 + band * 2.6 + r.nextDouble() * 4,
        r.nextDouble() * 6,
        turn: .74,
        k: inks[(i * 7 + band) % 4],
        heart: 0xa0522a,
      );
    }
  }

  /// Paper on two sticks, with a star where they cross.
  void _kite(List<int> k) {
    const top = Offset(0, -56),
        right = Offset(46, -10),
        foot = Offset(0, 74),
        left = Offset(-46, -10),
        mid = Offset(0, -10);
    Path panel(Offset a, Offset b) => Path()
      ..moveTo(mid.dx, mid.dy)
      ..lineTo(a.dx, a.dy)
      ..quadraticBezierTo(
        (a.dx + b.dx) / 2 * .92,
        (a.dy + b.dy) / 2 * .92,
        b.dx,
        b.dy,
      )
      ..close();
    for (final (i, f) in [
      panel(top, left),
      panel(top, right),
      panel(foot, left),
      panel(foot, right),
    ].indexed) {
      path(f, k[i]);
      mask(f, () {
        final r = Random(i + 3);
        for (int j = 0; j < 60; j++) {
          final x = r.nextDouble() * 92 - 46, y = r.nextDouble() * 130 - 56;
          line(x, y, x + 10, y + 7, j.isEven ? 0xffffff : 0x3a1a10, .5, .12);
        }
        rect(
          -50,
          -60,
          100,
          140,
          grad(
            -40,
            -50,
            40,
            60,
            [0xffffff, 0xffffff, 0x301820],
            null,
            [.34, 0, .22],
          ),
        );
      });
    }
    final rim = Path()
      ..addPath(panel(top, left), Offset.zero)
      ..addPath(panel(top, right), Offset.zero)
      ..addPath(panel(foot, left), Offset.zero)
      ..addPath(panel(foot, right), Offset.zero);
    path(rim, 0x7a3a22, 1.1, .75);
    line(0, -56, 0, 74, 0x8a5230, 2);
    line(-.5, -56, -.5, 74, 0xf0cf98, .7);
    path('M -46 -10 Q 0 -17 46 -10', 0x8a5230, 2);
    path('M -46 -10.6 Q 0 -17.6 46 -10.6', 0xf0cf98, .7);
    place(0, -12, 1, 0, () {
      path(star(18, 8, .66), 0xfff6df);
      path(star(18, 8, .66), 0x7a3a22, .8, .7);
      path(star(12, 8, .62), k[0]);
      path(star(6.4, 8, .6), 0xfff6df);
      dot(0, 0, 2, k[1]);
    });
    // Tassels at both ends of the bow.
    for (final s in const [-1.0, 1.0]) {
      for (int i = 0; i < 5; i++) {
        path(
          'M ${s * 46} -10 Q ${s * (49 + i)} ${-2 + i * 2} ${s * (47 + i * 1.6 - 3)} ${8 + i * 1.4}',
          i.isEven ? k[0] : k[1],
          1.3,
        );
      }
    }
  }

  /// Where the kite is at [at]; the small one is there a little later.
  Offset _flight(double at, double wide) => p(
    wide * (.62 * sin(at * .52 + .4) + .38 * sin(at * .93 + 2)),
    wide * .46 * (.6 * sin(at * .86 + 1.1) + .4 * sin(at * 1.37)),
  );

  void _fly(
    String id,
    double x,
    double y,
    double z,
    double late,
    double wide,
    List<int> bows,
  ) {
    final at = t - late, q = _flight(at, wide), was = _flight(at - .12, wide);
    final speed = (q - was) / .12;
    final lean = -.20 + (speed.dx / 260).clamp(-.45, .45) + .05 * sin(at * 2.1);
    final o = p(x, y) + q;
    // The string runs down to the gate and hangs a little.
    final gate = _post + Offset(0, _down + 14);
    final tie = o + Offset(6 * z, 4 * z), m = (tie + gate) / 2;
    path(
      Path()
        ..moveTo(tie.dx, tie.dy)
        ..quadraticBezierTo(
          m.dx - 6,
          m.dy + 34 + 7 * sin(at * 1.2),
          gate.dx,
          gate.dy,
        ),
      0x5c4a44,
      .9,
      .75,
    );
    // The tail follows the way the kite has flown.
    final foot = o + Offset(-sin(lean) * 74 * z, cos(lean) * 74 * z);
    final tail = <Offset>[];
    for (int i = 0; i <= 26; i++) {
      final f = i / 26, back = _flight(at - f * .85, wide) - q;
      tail.add(
        foot +
            back * (.55 * f) +
            Offset(
              -58 * z * f * (1 + .25 * sin(at * .8)) -
                  15 * z * f * sin(f * 7.2 - at * 3.3),
              150 * z * pow(f, 1.05) + 6 * z * f * sin(f * 9 - at * 2.7),
            ),
      );
    }
    path(through(tail), 0xfff3dc, 2.2 * z);
    path(through(tail), 0x9a4a30, .8 * z, .8);
    for (int i = 4; i < 26; i += 4) {
      final way = tail[i + 1] - tail[i - 1];
      place(tail[i].dx, tail[i].dy, z * (1.25 - i * .016), way.direction, () {
        final k = bows[(i ~/ 4) % bows.length],
            open = .8 + .2 * sin(at * 4 + i);
        path(
          'M 0 0 L -5 ${-11 * open} L 5 ${-10 * open} Z M 0 0 L -5 ${11 * open} L 5 ${10 * open} Z',
          k,
        );
        dot(0, 0, 1.8, 0xfff3dc);
      });
    }
    place(o.dx, o.dy, z, lean, () {
      c.skew(.10 * sin(at * 1.3), 0);
      layer(id);
    });
  }

  @override
  void paintWorld() {
    final down = _down, wind = .5 + .3 * sin(t * .6) + .2 * sin(t * 1.7 + 1);
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    final sunY = 640 + down * .7 - 40 * life;
    beams(92, sunY, 640, 0xfff8dc, .13, seed: 5);
    sunOrb(92, sunY, 25, core: 0xfffdf0, halo: 0xffe9b8, glow: .75);
    group(() {
      c.translate(t * 2.6 - 50, down * .58);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .86);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('land');
    });
    final y = mix(mix(548, 712, rise), 694, back) - 10 * e(letter, duration);
    _fly('small', 372, y + 34, .56, .75, 40, const [
      0xd8432c,
      0x2f8f8a,
      0xf2a93b,
    ]);
    _fly('kite', 236, y, 1.02, 0, 40, const [0xd8432c, 0xf5b43e, 0x1f7d8b]);
    group(() {
      c.translate(0, down);
      layer('gate');
      for (int i = 0; i < 3; i++) {
        group(() {
          c.translate(0, down * .05 * i);
          swayed(
            'grass$i',
            860.0 + i * 52,
            -.05 * wind * (1 + i * .3) + .012 * sin(t * 2.3 + i * 1.7),
          );
        });
      }
    });
  }
}
