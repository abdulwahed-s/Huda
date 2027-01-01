import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A long illness: cracked, dry land. Between two stones a spring begins to
/// run, and with the words "So We responded to him" the green spreads from it.
class SpringPage extends CardPage {
  SpringPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa86f38,
          gleam: 0xffefc8,
          ink: 0x3c2417,
          accent: 0x9c3c1a,
          sheet: [0xfcf0dc, 0xf2d6ae, 0xc99a6c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x3a2216,
    lit: 0xaa3310,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x573a28,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x3b2316, second: 0x5e402c, accent: 0x9c3a16);
  @override
  (double, double) get coverRoom => (54, 440);
  @override
  (double, double) get ayahRoom => (46, 604);
  @override
  (double, double) get letterRoom => (48, 600);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.stream);

  double get _down => mix(mix(0, 132, rise), 118, back);
  late final double _answer = recited && text.ayat.length > 1
      ? voiceAt + text.ayat.first.seconds
      : duration * .4;

  static const _top = 650.0;
  static double _crest(double x) =>
      _top - 9 * sin(x * .010 + .4) - 5 * sin(x * .027 + 1);
  static double _y(double v) => 738 + 262 * pow(v, 1.35).toDouble();
  static double _cx(double v) =>
      350 - 214 * pow(v, .85).toDouble() + 46 * sin(v * 4.6);
  static double _w(double v) => 5 + 74 * pow(v, 1.25).toDouble();
  static Offset _brook(double u, double v) => Offset(_cx(v) + u * _w(v), _y(v));

  Path _water(double to, [double more = 0]) {
    final f = Path();
    const n = 44;
    for (int i = 0; i <= n; i++) {
      final v = to * i / n, q = _brook(-1, v);
      i == 0
          ? f.moveTo(q.dx - more * (.3 + v), q.dy - more * .4)
          : f.lineTo(q.dx - more * (.3 + v), q.dy);
    }
    final a = _brook(0, to);
    f.quadraticBezierTo(
      a.dx,
      a.dy + _w(to) * .55 + more,
      _brook(1, to).dx + more,
      a.dy,
    );
    for (int i = n; i >= 0; i--) {
      final v = to * i / n, q = _brook(1, v);
      f.lineTo(q.dx + more * (.3 + v), q.dy);
    }
    return f..close();
  }

  /// The brook at a few places: height, middle, width and how far its water
  /// reaches there.
  static final _along = [
    for (int i = 0; i <= 26; i++)
      (_y(i / 26), _cx(i / 26), _w(i / 26), 1 / (70 + 210 * i / 26)),
  ];

  /// How far a place is from the water, seen in perspective.
  static double _off(double x, double y) {
    double best = 1e9;
    for (final (cy, cx, w, reach) in _along) {
      final side = (x - cx).abs() - w;
      final dx = side < 0 ? 0.0 : side * reach, dy = (y - cy) * 2.4 * reach;
      final d = dx * dx + dy * dy;
      if (d < best) best = d;
    }
    return sqrt(best);
  }

  /// The middles of the plates of earth, side by side in rows of [_row].
  static const _row = 64;
  static List<Offset>? _plates;
  static List<Offset> _middles(Noise n) => [
    for (int z = 0; z < _row; z++)
      for (int x = 0; x < _row; x++)
        Offset(
          x + .5 + .85 * (n.at(x * 7.31 + .5, z * 3.77 + .5) - .5),
          z + .5 + .85 * (n.at(x * 5.13 + 40.5, z * 9.17 + .5) - .5),
        ),
  ];

  static final _earth = [
    for (final k in const [0xf3d6a4, 0xd9a670, 0xfbe6bd, 0x8a5a38, 0xffe3b6])
      Rgb.hex(k),
  ];
  static const _steps = 10;

  /// The dry ground that is left at every step while the green comes.
  static void _dry(
    Noise n,
    double x,
    double y,
    void Function(int step, Rgb ink, double a) put,
  ) {
    if (y < _crest(x) - 1) return;
    final s = 62 / (y - 596), px = (x - 270) * s * .055, pz = s * 2.6;
    // Cracks: the borders between plates of earth.
    final middles = _plates ??= _middles(n);
    double plates(double a, double b) {
      double one = 81, two = 81;
      final ia = a.floor(), ib = b.floor();
      for (int z = ib - 1; z <= ib + 1; z++) {
        for (int x = ia - 1; x <= ia + 1; x++) {
          final q = middles[z * _row + x];
          final dx = a - q.dx, dy = b - q.dy, d = dx * dx + dy * dy;
          if (d < one) {
            two = one;
            one = d;
          } else if (d < two) {
            two = d;
          }
        }
      }
      return sqrt(two) - sqrt(one);
    }

    final near = smooth(690, 900, y),
        edge = plates(px * 1.5 + 30, pz * 3.4 + 30),
        crack = 1 - smooth(.02, .11 + .05 * (1 - near), edge);
    final tone = n.fbm(x * .012, y * .03, 4),
        rim = smooth(.09, .16, edge) * (1 - smooth(.16, .30, edge));
    final k = _earth[0]
        .mix(_earth[1], smooth(.35, .75, tone))
        .mix(_earth[2], rim * .6)
        .mix(_earth[3], crack * mix(.35, .85, near))
        .mix(_earth[4], .45 * (1 - smooth(650, 720, y)));
    final here = smooth(-1, 1.5, y - _crest(x));
    put(0, k, here);
    final gone = clamp(
      .05 +
          .42 * n.fbm(x * .02, y * .045, 4, .55) +
          .42 * clamp(_off(x, y) / 1.5),
    );
    for (int i = 1; i < _steps; i++) {
      final left = gone - .10 - .78 * i / _steps;
      if (left <= -.012) return;
      put(i, k, here * smooth(-.012, .028, left));
    }
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -150, 560, 900), const [
        (0, 0xe9c79c),
        (.26, 0xf4d9ae),
        (.50, 0xfcebc9),
        (.68, 0xffe7bd),
        (.82, 0xffd39c),
        (1, 0xf6b680), //
      ], seed: 121),
      washSky('fresh', box(-10, -150, 560, 900), const [
        (0, 0x9fcfd8),
        (.28, 0xc6e3dc),
        (.52, 0xeaf1da),
        (.70, 0xfff2ce),
        (.84, 0xffddac),
        (1, 0xffc791), //
      ], seed: 122),
      mountains(
        'far',
        box(-10, 560, 560, 180),
        seed: 47,
        top: 646,
        peaks: const [
          Peak(96, 62, 90, 1.3),
          Peak(300, 40, 90),
          Peak(480, 84, 100, 1.3),
        ],
        light: 0xf6cf9a,
        mid: 0xd09c78,
        shade: 0x9a7272,
        haze: 0xffddac,
        rough: 15,
        size: .017,
        sun: 1,
        hazeFrom: 22,
        hazeTo: 100,
      ),
      bake('green', box(-10, 600, 560, 500), _green, 2),
      bake('stones', box(240, 676, 236, 100), _stones, 2.6),
      bake(
        'crown',
        box(-90, -150, 180, 116),
        () => roundTree(
          0,
          0,
          132,
          dark: 0x3f7a4a,
          mid: 0x8ab458,
          hi: 0xf6eb9a,
          seed: 3,
          wide: 1.35,
          side: -1,
        ),
        2.4,
      ),
      bakeLayers(
        this,
        'dry',
        _steps,
        box(-10, _top - 18, 560, 380),
        1.2,
        7,
        _dry,
      ),
    ]);
  }

  void _green() {
    meadow(
      _crest,
      const [0xdfe39c, 0xb0cd74, 0x7db45e, 0x4b8f4e],
      5,
      deep: 260,
      hi: 0xf6f3b4,
      lo: 0x4b8a48,
      strokes: 2200,
      z: 1.2,
    );
    final r = Random(17);
    path(_water(1, 12), 0x9c7a50, 0, .9);
    path(_water(1, 5), 0x6d5a3c);
    path(_water(1), 0x4f93a0);
    for (int j = 0; j < 10; j++) {
      final f = (j + .5) / 10,
          y = _top + 20 + 320 * pow(f, 1.5).toDouble(),
          z = .42 + 1.35 * f;
      grass(
        -10,
        550,
        (x) => y + 7 * sin(x * .04 + j),
        210 + 14 * j,
        j,
        const [0x4f9450, 0x8ebc5c, 0xdce388],
        tall: 12 * z,
        lean: .35,
        w: 1.1 * z,
      );
      for (int i = 0; i < 16; i++) {
        final x = r.nextDouble() * 560 - 10, yy = y + r.nextDouble() * 20 - 8;
        if (_off(x, yy) < .03) continue;
        final h = 15 * z;
        path(
          'M $x $yy Q ${x + 2} ${yy - h * .6} ${x + 1} ${yy - h}',
          0x4b8a48,
          1.4 * z,
        );
        blossom(
          x + 1,
          yy - h,
          5.4 * z,
          i * 1.3,
          turn: .74,
          k: const [
            [0xe4e0f2, 0xffffff, 0xffffff],
            [0xf0a92c, 0xffdf80, 0xfff6cc],
            [0xd8506c, 0xffa2b0, 0xffdfe2],
            [0x7f74cc, 0xbdb2f2, 0xefeaff],
          ][(i + j) % 4],
        );
      }
    }
  }

  /// A weathered stone on ([x], [y]), lit from the left.
  void _stone(double x, double y, double w, double h, int seed) {
    final r = Random(seed), at = <Offset>[];
    const n = 9;
    for (int i = 0; i < n; i++) {
      final a = pi * (1 + i / (n - 1)), k = .86 + .22 * r.nextDouble();
      at.add(Offset(x + cos(a) * w * k, y + sin(a) * h * k));
    }
    final f = Path()
      ..moveTo(at.first.dx + 2, y + 5)
      ..quadraticBezierTo(at.first.dx - 2, y + 1, at.first.dx, at.first.dy - 2);
    for (int i = 1; i < n - 1; i++) {
      final m = (at[i] + at[i + 1]) / 2;
      f.quadraticBezierTo(at[i].dx, at[i].dy, m.dx, m.dy);
    }
    f
      ..quadraticBezierTo(at.last.dx + 2, at.last.dy, at.last.dx - 3, y + 5)
      ..quadraticBezierTo(x, y + 9, at.first.dx + 2, y + 5)
      ..close();
    path(
      f,
      grad(x - w * .8, y - h, x + w * .8, y + h * .2, const [
        0xf8e2b8,
        0xcfa97c,
        0x8d6d54,
        0x634a3c,
      ]),
    );
    mask(f, () {
      for (int i = 0; i < 90; i++) {
        final xx = x + (r.nextDouble() * 2 - 1) * w,
            yy = y - r.nextDouble() * h;
        line(
          xx,
          yy,
          xx + 2 + r.nextDouble() * 6,
          yy - 1 + r.nextDouble() * 3,
          r.nextBool() ? 0xfff0cf : 0x5a4030,
          .7,
          .10 + r.nextDouble() * .16,
        );
      }
      final a = x + w * (.02 + .3 * r.nextDouble());
      path(
        'M $a ${y - h * 1.1} Q ${a + w * .10} ${y - h * .7} ${a + w * .02} ${y - h * .45} Q ${a - w * .03} ${y - h * .25} ${a + w * .14} ${y - h * .1}',
        0x5a4030,
        1,
        .45,
      );
      rect(
        x - w * 1.2,
        y - 3,
        w * 2.4,
        14,
        grad(0, y - 3, 0, y + 8, const [0x3a2416, 0x3a2416], null, [0, .55]),
      );
    });
  }

  void _stones() {
    shade(356, 752, 200, 20, .42, 6, 0x4a2c18);
    _stone(350, 736, 34, 40, 4);
    oval(348, 741, 15, 8, 0x3a2416, 0, .8);
    _stone(300, 748, 33, 28, 12);
    _stone(400, 750, 38, 36, 9);
    _stone(262, 757, 13, 9, 5);
    _stone(446, 759, 15, 11, 7);
    _stone(368, 757, 9, 7, 3);
  }

  @override
  void paintWorld() {
    final down = _down,
        run = mix(.10, 1, e(1.0, _answer + 1.6)),
        green = u(_answer - 1.4, duration - 1.2),
        fresh = e(_answer - 1.5, duration - 1);
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      layer('fresh', fresh);
    });
    final sunY = 566 + down * .8 - 26 * life;
    beams(150, sunY, 660, 0xfff8dc, .13, seed: 5);
    sunOrb(150, sunY, 27, core: 0xfffdf0, halo: 0xffdc9c, glow: .85);
    group(() {
      c.translate(0, down * .88);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('green');
      final at = clamp((green - .02) / .86) * _steps, i = at.floor();
      if (i < _steps) {
        layer('dry$i', 1 - s(at - i));
        if (i + 1 < _steps) layer('dry${i + 1}');
      }
      // A small tree, nearly bare at first: its leaves begin at the tips.
      final full = smooth(.12, 1, green);
      group(() {
        c.translate(470, 706);
        c.skew(.010 * sin(t * 1.0), 0);
        oval(6, 1, 34, 5, 0x6b4a2c, 0, .22);
        const wood =
            'M 0 4 C 3 -16 -4 -32 -1 -48 C 0 -60 -8 -70 -10 -84 M 0 -26 C -8 -44 -22 -52 -36 -64 M -1 -44 C 6 -60 14 -68 18 -80 M 0 -30 C 14 -42 26 -50 38 -60';
        path(wood, 0x6d4a34, 5);
        path(wood, 0xc79a70, 1.4, .7);
        for (int i = 0; i < 5; i++) {
          final (x, y) = const [
            (-36.0, -64.0),
            (38.0, -60.0),
            (-10.0, -86.0),
            (18.0, -82.0),
            (1.0, -66.0),
          ][i];
          place(
            x,
            y,
            .20 + .44 * smooth(i * .07, .72 + i * .07, full),
            .02 * sin(t * 1.3 + i),
            () {
              c.translate(0, 88);
              layer('crown');
            },
          );
        }
      });
      // Wet earth first, then the water.
      path(_water(run, 9), 0x7a5232, 0, .55);
      final water = _water(run);
      path(
        water,
        grad(0, 738, 0, 1000, const [0xd9f1ee, 0x86c9d0, 0x3f9bb0, 0x23748f]),
      );
      mask(water, () {
        final r = Random(3), k = Strokes();
        for (int i = 0; i < 130; i++) {
          final u = r.nextDouble() * 1.8 - .9,
              v = (r.nextDouble() + t * (.07 + .04 * r.nextDouble())) % 1.0;
          if (v > run) continue;
          final a = _brook(u + .04 * sin(t + i), v),
              b = _brook(u + .04 * sin(t + i + .4), min(1, v + .02 + .02 * v));
          k.line(
            a.dx,
            a.dy,
            b.dx,
            b.dy,
            i % 4 == 0 ? 0x176481 : 0xffffff,
            .6 + 2 * v,
            .3 + .3 * v,
          );
        }
        k.paint(this);
        for (int j = 0; j < 3; j++) {
          final f = (t * .6 + j / 3) % 1;
          oval(352, 742, 4 + 22 * f, 1.4 + 6 * f, 0xffffff, 1.2, .8 * (1 - f));
        }
      });
      layer('stones');
    });
  }
}
