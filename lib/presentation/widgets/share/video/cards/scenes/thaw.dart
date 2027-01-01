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

/// Forgiveness: the last day of a long winter. The ice on a brook breaks and
/// drifts away, the snow draws back, and an almond branch comes into flower.
class ThawPage extends CardPage {
  ThawPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x8f7a52,
          gleam: 0xfff3cf,
          ink: 0x1c3247,
          accent: 0x9c3550,
          sheet: [0xf4f8f8, 0xd8e6ec, 0x9dbccb],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1a2f45,
    lit: 0xb03048,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x334b60,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x1c3349, second: 0x3a5268, accent: 0x9c3550);
  @override
  (double, double) get coverRoom => (56, 440);
  @override
  (double, double) get ayahRoom => (52, 610);
  @override
  (double, double) get letterRoom => (50, 610);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.stream);

  double get _down => mix(mix(0, 128, rise), 120, back);

  /// The whole thaw, 0 to 1.
  double get _warm => u(1.2, duration - 3.2);

  // ------------------------------------------------------------- the ground

  static const _top = 650.0;
  static double _crest(double x) =>
      _top - 8 * sin(x * .011 + .6) - 4 * sin(x * .029);
  static double _deep(double y) => clamp((y - _top) / 330);
  static double _middle(double y) =>
      292 + 74 * sin(_deep(y) * 3.1 + .2) - 96 * _deep(y);
  static double _half(double y) => 5 + 150 * pow(_deep(y), 1.35).toDouble();

  /// The brook at [u] of its width, -1 to 1, and [v] of its length.
  static Offset _brook(double u, double v) {
    final y = _top + 330 * pow(v, 1.7).toDouble();
    return Offset(_middle(y) + u * _half(y), y);
  }

  static Path _water([double more = 0]) {
    final f = Path();
    for (int i = 0; i <= 40; i++) {
      final y = _top + 330 * i / 40,
          x = _middle(y) - _half(y) - more * (.2 + _deep(y));
      i == 0 ? f.moveTo(x, y) : f.lineTo(x, y);
    }
    for (int i = 40; i >= 0; i--) {
      final y = _top + 330 * i / 40;
      f.lineTo(_middle(y) + _half(y) + more * (.2 + _deep(y)), y);
    }
    return f..close();
  }

  /// When the snow of a place has gone, 0 to 1: first beside the water.
  static double _gone(Noise n, double x, double y) {
    final d = _deep(y),
        far = ((x - _middle(y)).abs() - _half(y)) / (40 + 230 * d);
    return clamp(
      .12 +
          .52 * n.fbm(x * .017 / (.35 + d), y * .034 / (.35 + d), 4, .55) +
          .36 * clamp(far) -
          .10,
    );
  }

  static const _steps = 11;

  /// The snow that is left at every step of the thaw.
  static void _snow(
    Noise n,
    double x,
    double y,
    void Function(int step, Rgb ink, double a) put,
  ) {
    if (y < _crest(x) - 1) return;
    final off = (x - _middle(y)).abs() - _half(y) - 3 * _deep(y);
    if (off < 0) return;
    // Soft drifts, lit from the left, with a fine sparkle.
    final d = _deep(y), q = .30 + d;
    double lie(double x, double y) =>
        n.fbm(x * .0052 / q, y * .0125 / q, 3, .42);
    final lit = clamp(
      .66 +
          (lie(x - 7 * q, y - 5 * q) - lie(x + 7 * q, y + 5 * q)) * -3.4 +
          (n.at(x * .9, y * .9) - .5) * .07,
    );
    final k = Rgb.hex(0xb9cee2)
        .mix(Rgb.hex(0xe6f0f7), smooth(.12, .58, lit))
        .mix(Rgb.hex(0xffffff), smooth(.58, .98, lit));
    final here = smooth(-1, 1.5, y - _crest(x)) * smooth(0, 2.4, off);
    put(0, k, here);
    final gone = _gone(n, x, y), blue = Rgb.hex(0x9dbdd6);
    for (int i = 1; i < _steps; i++) {
      final left = gone - .12 - .74 * i / _steps;
      if (left <= -.012) return;
      // Its thin edge is blue, like all old snow.
      put(
        i,
        k.mix(blue, .7 * (1 - smooth(0, .07, left))),
        here * smooth(-.012, .022, left),
      );
    }
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('cold', box(-10, -150, 560, 880), const [
        (0, 0x9db4c6),
        (.34, 0xbccdd8),
        (.64, 0xd9e2e6),
        (.86, 0xecefed),
        (1, 0xf3f0e8), //
      ], seed: 81),
      washSky('mild', box(-10, -150, 560, 880), const [
        (0, 0x8cc3da),
        (.32, 0xb8dce3),
        (.58, 0xe1eee4),
        (.78, 0xfdeed6),
        (.92, 0xffdcc0),
        (1, 0xfac9b4), //
      ], seed: 82),
      cloudBank(
        'grey',
        box(-60, -120, 1180, 760),
        seed: 33,
        light: 0xf6f9fa,
        mid: 0xdfe7eb,
        shade: 0xb3c4d0,
        cover: .47,
        size: .0062,
        stretch: 3,
        soft: .08,
        sun: (.4, -.8),
        alpha: .85,
        where: _everywhere,
      ),
      mountains(
        'far',
        box(-10, 540, 560, 180),
        seed: 41,
        top: 640,
        peaks: const [
          Peak(150, 74, 110, 1.4),
          Peak(410, 92, 120, 1.4),
          Peak(290, 30, 60),
        ],
        light: 0xd9e3ea,
        mid: 0xa3b7cb,
        shade: 0x7890ad,
        haze: 0xecebe8,
        rough: 20,
        size: .02,
        sun: -1,
        hazeFrom: 30,
        hazeTo: 110,
        snow: 60,
        snowLight: 0xffffff,
        snowShade: 0xc3d3e4,
      ),
      bake('spring', box(-10, 560, 560, 540), _spring, 2),
      bakeLayers(
        this,
        'snow',
        _steps,
        box(-10, _top - 16, 560, 360),
        1.2,
        7,
        _snow,
      ),
      bake('branch', box(120, 520, 440, 260), _branch, 2.2),
    ]);
  }

  static double _everywhere(double x, double y) => 1 - smooth(470, 620, y);

  /// The meadow as it is when the snow has gone.
  void _spring() {
    final r = Random(17);
    // A wood of firs at the back; their snow is painted over them.
    for (int i = 0; i < 30; i++) {
      final x = i * 19.0 - 6 + r.nextDouble() * 8, h = 34 + r.nextDouble() * 42;
      if ((x - 270).abs() < 46) continue;
      cypress(
        x,
        _crest(x) + 6,
        h,
        dark: 0x3f6470,
        mid: 0x6c9290,
        hi: 0xd7e2cf,
        seed: i,
        side: -1,
      );
    }
    meadow(
      _crest,
      const [0xcfdc9a, 0x9cc276, 0x6ba262, 0x3f8052],
      5,
      deep: 250,
      hi: 0xf2f4bc,
      lo: 0x3f7a4c,
      strokes: 2200,
      z: 1.2,
    );
    final bank = _water(9);
    path(bank, 0x8d7a5c, 0, .9);
    path(_water(4), 0x5f5a4a);
    path(
      _water(),
      grad(0, _top, 0, 980, [0xd8ecee, 0x8fc6d0, 0x3f8fa6, 0x1d6480]),
    );
    // Grass, then crocuses and snowdrops on both banks.
    for (int j = 0; j < 9; j++) {
      final y = _top + 14 + 310 * pow((j + .5) / 9, 1.5).toDouble(),
          z = .4 + 1.5 * _deep(y);
      for (final s in const [-1.0, 1.0]) {
        final edge = _middle(y) + s * (_half(y) + 5 * z),
            out = s < 0 ? -10.0 : 550.0;
        if ((out - edge) * s < 8) continue;
        grass(
          min(edge, out),
          max(edge, out),
          (x) => y + 6 * sin(x * .05 + j),
          (70 * (out - edge).abs() / 270 + 30).round(),
          j * 2 + (s > 0 ? 1 : 0),
          const [0x4f9152, 0x86b85f, 0xc9dc82],
          tall: 13 * z,
          lean: .35,
          w: 1.1 * z,
        );
        for (int i = 0; i < 9 + j; i++) {
          final x = edge + s * r.nextDouble() * (out - edge).abs(),
              yy = y + r.nextDouble() * 20 - 8;
          _crocus(
            x,
            yy,
            z * (.75 + r.nextDouble() * .4),
            const [0x8a5fc0, 0xf0b23a, 0xf4f0ff, 0xc277b4][(i + j) % 4],
            (r.nextDouble() - .5) * .3,
          );
        }
      }
    }
  }

  void _crocus(
    double x,
    double y,
    double z,
    int k,
    double lean,
  ) => place(x, y, z, lean, () {
    path('M 0 0 Q -5 -8 -8 -13 M 0 0 Q 5 -8 7 -14', 0x3f8a50, 1.3);
    line(0, 0, 0, -9, 0xdfeccb, 1.6);
    path(
      'M 0 -8 C -8 -12 -7 -21 -4 -25 C -2 -21 -1 -19 0 -17 C 1 -19 2 -21 4 -25 C 7 -21 8 -12 0 -8 Z',
      grad(-6, -20, 6, -10, [blend(k, 0xffffff, .5), k]),
    );
    path(
      'M 0 -8 C -4 -13 -3 -21 0 -26 C 3 -21 4 -13 0 -8 Z',
      blend(k, 0xffffff, .28),
    );
    line(0, -13, 0, -20, 0xf7c64a, .9);
  });

  // ------------------------------------------------------------- the branch

  static const _wood = [
    'M 560 716 C 500 700 470 664 410 660 C 340 655 300 640 226 598',
    'M 450 672 C 430 640 410 618 372 598',
    'M 350 654 C 320 668 286 672 252 664',
    'M 512 694 C 500 664 490 640 494 610',
  ];

  void _branch() {
    for (final (i, w) in const [11.0, 5.0, 4.4, 4.6].indexed) {
      bough(_wood[i], w, 1.6, dark: 0x3b2830, mid: 0x6d4c4c, hi: 0xb89a8c);
    }
  }

  /// Places on the wood, with the direction there.
  late final _twigs = memo(#twigs, () {
    final out = <(Offset, double)>[];
    for (final (i, n) in const [12, 6, 5, 4].indexed) {
      for (final m in d(_wood[i]).computeMetrics()) {
        for (int j = 0; j < n; j++) {
          final q = m.getTangentForOffset(
            m.length * (.16 + .84 * (j + .5) / n),
          )!;
          out.add((q.position, q.vector.direction));
        }
      }
    }
    return out;
  });

  void _blossoms(double warm) {
    final r = Random(5);
    for (final (i, (o, way)) in _twigs.indexed) {
      final side = i.isEven ? 1.0 : -1.0,
          a = way + side * (1.1 + r.nextDouble() * .5);
      final when = .30 + .52 * (i * 7 % _twigs.length) / _twigs.length,
          size = 13 + r.nextDouble() * 7;
      final open = smooth(when, when + .20, warm);
      final tip = o + Offset(cos(a), sin(a)) * (10 + r.nextDouble() * 7);
      line(o.dx, o.dy, tip.dx, tip.dy, 0x6d4c4c, 1.6);
      // The bud is there from the first moment.
      place(
        tip.dx,
        tip.dy,
        .8 + .5 * smooth(when - .2, when, warm) - .4 * open,
        a + pi / 2,
        () {
          path(
            'M 0 3 C -6 0 -5 -8 0 -13 C 5 -8 6 0 0 3 Z',
            grad(-4, -8, 5, 2, [0xffd3dc, 0xd8597f]),
          );
          path(
            'M 0 3 C -5 2 -5 -2 -3 -4 L 0 0 L 3 -4 C 5 -2 5 2 0 3 Z',
            0x7a4a48,
          );
        },
      );
      if (open > 0) {
        blossom(
          tip.dx,
          tip.dy,
          size * open,
          i * 1.3 + .1 * sin(t * .8 + i),
          turn: .55 + .4 * open,
          k: const [0xe57a9c, 0xffd5de, 0xffffff],
        );
      }
    }
  }

  /// Snow that lies on the wood, until it slides off.
  void _caps(double warm) {
    final r = Random(12);
    for (int i = 0; i < 9; i++) {
      final (o, way) = _twigs[const [1, 3, 5, 7, 9, 11, 14, 17, 25][i]];
      final when = .10 + .055 * ((i * 4) % 9),
          off = clamp((warm - when) / .085),
          thin = smooth(when - .12, when, warm);
      final w = 17 + r.nextDouble() * 13, turn = r.nextDouble() * 2 - 1;
      if (off >= 1) continue;
      final fall = off * off * 380;
      place(
        o.dx + 6 * off * turn,
        o.dy - 3 + fall,
        1 - .35 * off,
        (cos(way) < 0 ? way + pi : way) + off * turn,
        () {
          path(
            Path()
              ..moveTo(-w, 2)
              ..cubicTo(
                -w * .9,
                -9 + 3 * thin,
                -w * .4,
                -13 + 5 * thin,
                0,
                -12 + 4 * thin,
              )
              ..cubicTo(w * .5, -14 + 5 * thin, w * .9, -7 + 3 * thin, w, 2)
              ..quadraticBezierTo(0, 6, -w, 2)
              ..close(),
            grad(0, -13, 0, 5, [0xffffff, 0xf0f7fb, 0xaac6da]),
          );
        },
      );
      // It melts at one end first: a drop swells there and falls.
      final f = (t * .8 + i * .37) % 1,
          then = clamp((t - f / .8 - 1.2) / (duration - 4.4));
      if (then > when - .08 && then < when && f > .08) {
        final z = smooth(.08, .35, f), y = pow(max(0, f - .35), 2) * 620;
        oval(
          o.dx + w * .6,
          o.dy + 4 + y,
          1.5 * z,
          2.5 * z,
          0xe6f4fb,
          0,
          .95 * (1 - smooth(.8, 1, f)),
        );
      }
    }
  }

  // ------------------------------------------------------------- the ice

  static const _across = 4, _along = 10;

  void _ice(double warm) {
    final r = Random(29);
    final at = [
      for (int j = 0; j <= _along; j++)
        [
          for (int i = 0; i <= _across; i++)
            (
              i == 0 || i == _across
                  ? (i == 0 ? -1.02 : 1.02)
                  : -1 + 2 * i / _across + (r.nextDouble() - .5) * .30,
              j == 0 ? 0.0 : j / _along * 1.06 + (r.nextDouble() - .5) * .07,
            ),
        ],
    ];
    for (int j = _along - 1; j >= 0; j--) {
      for (int i = 0; i < _across; i++) {
        final four = [at[j][i], at[j][i + 1], at[j + 1][i + 1], at[j + 1][i]];
        double cu = 0, cv = 0;
        for (final (a, b) in four) {
          cu += a / 4;
          cv += b / 4;
        }
        // The nearest pieces leave first and make room for the others.
        final when = .10 + .46 * (1 - cv) + .05 * ((i * 3 + j) % 4),
            go = max(0.0, warm - when);
        final dv = 2.1 * go * go + .55 * go,
            small = 1 - .10 * smooth(0, .03, go) - .45 * smooth(.03, .34, go);
        if (small < .1 || cv + dv > 1.35) continue;
        final turn = go * (i.isEven ? 1.5 : -1.2),
            cs = cos(turn),
            sn = sin(turn);
        final wob = .012 * sin(t * 1.4 + i * 2 + j) * smooth(0, .05, go);
        Path piece(double lift) {
          final f = Path();
          for (final (k, (a, b)) in four.indexed) {
            final x = (a - cu) * small, y = (b - cv) * small * 3;
            final u =
                    (cu + x * cs - y * sn) * (1 - .25 * smooth(0, .3, go)) +
                    wob,
                v = cv + dv + (x * sn + y * cs) / 3;
            final q =
                _brook(u, max(0, v)) +
                Offset(
                  0,
                  lift *
                      (.3 +
                          1.1 *
                              _deep(
                                _top + 330 * pow(max(0, v), 1.7).toDouble(),
                              )),
                );
            k == 0 ? f.moveTo(q.dx, q.dy) : f.lineTo(q.dx, q.dy);
          }
          return f..close();
        }

        final shade = .5 + .5 * sin(i * 2.7 + j * 1.9);
        path(piece(3.6), 0x5f93ad, 0, .95);
        path(piece(0), blend(0xd3e7f0, 0xf7fcfe, shade));
        path(piece(0), 0xffffff, .9, .8);
      }
    }
  }

  void _flow(double warm) {
    final r = Random(3), s = Strokes(), fast = .5 + .5 * smooth(.1, .6, warm);
    for (int i = 0; i < 150; i++) {
      final u = r.nextDouble() * 1.9 - .95,
          v = (r.nextDouble() + t * (.05 + .035 * r.nextDouble()) * fast) % 1.0;
      final a = _brook(u + .03 * sin(t + i), v),
          b = _brook(u + .02 * sin(t + i + 1), min(1, v + .018 + .02 * v));
      s.line(
        a.dx,
        a.dy,
        b.dx,
        b.dy,
        i % 4 == 0 ? 0x0f4f6c : 0xf2fbfb,
        .5 + 2.1 * v,
        (.22 + .3 * v) * smooth(0, .08, v),
      );
    }
    s.paint(this);
  }

  @override
  void paintWorld() {
    final down = _down, warm = _warm, mild = smooth(.05, .75, warm);
    group(() {
      c.translate(0, down * .5);
      layer('cold');
      layer('mild', mild);
    });
    final sunY = 520 + down * .7;
    dot(
      150,
      sunY,
      330,
      radial(
        150,
        sunY,
        330,
        [0xfffaf0, 0xffe6cc, 0xffe6cc],
        [.35 + .5 * mild, .12 + .2 * mild, 0],
      ),
    );
    beams(150, sunY, 640, 0xfffaea, .16 * mild, seed: 14);
    dot(150, sunY, 25, 0xfffdf6, .75 + .25 * mild);
    group(() {
      c.translate(-t * 1.6 - 380 * mild * mild, down * .55);
      layer('grey', 1 - .55 * mild);
    });
    group(() {
      c.translate(0, down * .88);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('spring');
      // The snow draws back step by step, each a little smaller than the last.
      final at = clamp((warm - .04) / .80) * _steps, i = at.floor();
      if (i < _steps) {
        if (i + 1 < _steps) layer('snow${i + 1}');
        layer('snow$i', 1 - s(at - i));
      }
      mask(_water(), () {
        _flow(warm);
        _ice(warm);
      });
    });
    group(() {
      c.translate(0, down * 1.06);
      final sway = .010 * sin(t * .9) + .005 * sin(t * 2.3);
      c.translate(560, 716);
      c.rotate(sway);
      c.translate(-560, -716);
      layer('branch');
      _blossoms(warm);
      _caps(warm);
    });
    // It still snows a little when the film opens.
    final r = Random(77), flakes = <int, Path>{};
    for (int i = 0; i < 80; i++) {
      final v = .045 + r.nextDouble() * .05,
          f = (r.nextDouble() + t * v) % 1,
          x0 = r.nextDouble() * 600 - 30;
      if (i / 80 >= 1 - smooth(-3, 6, t - f / v)) continue;
      (flakes[i % 3] ??= Path()).dot(
        x0 + 16 * sin(t * .8 + i),
        f * 1000 - 20,
        1.1 + (i % 3) * .75,
      );
    }
    flakes.forEach((k, f) => path(f, 0xffffff, 0, .75 + k * .08));
  }
}
