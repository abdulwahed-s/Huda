import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A daughter is born: the first morning. A white curtain breathes in front of
/// the open window, and the roses on the sill open.
class CurtainPage extends CardPage {
  CurtainPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb08050,
          gleam: 0xfff2da,
          ink: 0x4a2c3c,
          accent: 0xb04066,
          sheet: [0xfffaf5, 0xf8e6e4, 0xdcb8bc],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x472a3a,
    lit: 0xb82f58,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x64485a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x4a2c3c, second: 0x6e5262, accent: 0xb03c62);
  @override
  (double, double) get coverRoom => (50, 420);
  @override
  (double, double) get ayahRoom => (44, 582);
  @override
  (double, double) get letterRoom => (44, 578);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 130, rise), 116, back);
  static const _l = 64.0, _r = 476.0, _top = 492.0, _sill = 846.0;

  static (Rgb, double) _wall(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .007, y * .009, 5) - .5) * .06 +
            (n.fbm(x * .06, y * .06, 3) - .5) * .024,
        d = sqrt(pow((x - 270) / 420, 2) + pow((y - 720) / 700, 2));
    return (
      Rgb.hex(0xfffbf4)
              .mix(Rgb.hex(0xfbeae6), smooth(.25, .95, d))
              .mix(Rgb.hex(0xe9ccd2), smooth(.95, 1.6, d)) *
          (1 + v),
      1,
    );
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(this, 'wall', box(-10, -150, 560, 1270), 1, 9, _wall),
      bake(
        'view',
        box(_l - 6, _top - 6, _r - _l + 12, _sill - _top + 12),
        _view,
        2.2,
      ),
      bake('frame', box(-10, _top - 40, 560, 660), _frame, 2.2),
      bake('vase', box(-60, -150, 120, 160), _vase, 2.8),
    ]);
  }

  void _view() {
    rect(
      _l - 6,
      _top - 6,
      _r - _l + 12,
      300,
      grad(0, _top, 0, 760, const [0xaedcec, 0xdcefee, 0xfff3dc, 0xffe2c4]),
    );
    dot(
      360,
      640,
      170,
      radial(
        360,
        640,
        170,
        const [0xffffff, 0xfff2d2, 0xfff2d2],
        const [1, .5, 0],
      ),
    );
    meadow(
      (x) => 700 - 20 * sin(x * .012 + .4),
      const [0xe3ddb8, 0xb9cda2, 0x9dbd90],
      3,
      deep: 70,
      strokes: 300,
      left: _l - 6,
      right: _r + 6,
    );
    meadow(
      (x) => 748 + 14 * sin(x * .010 + 2),
      const [0xe0e8a6, 0xafd084, 0x82b56e],
      4,
      deep: 90,
      strokes: 700,
      left: _l - 6,
      right: _r + 6,
    );
    final r = Random(5);
    for (int i = 0; i < 12; i++) {
      final x = _l + i * 37.0;
      roundTree(
        x,
        742 + 12 * sin(x * .010 + 2),
        26 + r.nextDouble() * 20,
        dark: 0x6f9f72,
        mid: 0xa6c887,
        hi: 0xfff2b8,
        seed: i,
        wide: 1.2,
        side: 1,
      );
    }
    for (int i = 0; i < 70; i++) {
      final x = _l + r.nextDouble() * (_r - _l),
          y = 776 + r.nextDouble() * 76,
          z = .5 + (y - 770) / 90;
      path('M $x $y L ${x + 1} ${y - 11 * z}', 0x5f9f5c, 1.2 * z);
      blossom(
        x + 1,
        y - 12 * z,
        5 * z,
        i * 1.0,
        turn: .76,
        k: const [
          [0xe87f9e, 0xffc6d4, 0xffffff],
          [0xf0b24a, 0xffe49a, 0xfffadc],
          [0xe6e4f4, 0xffffff, 0xffffff],
        ][i % 3],
      );
    }
    // A blossoming bough reaches into the picture.
    final at = bough(
      'M 484 540 C 430 552 400 588 350 584 C 326 582 312 594 296 612',
      8,
      1.6,
      dark: 0x6a4646,
      mid: 0x9a7068,
      hi: 0xe6c0ac,
    );
    for (int i = 0; i < 74; i++) {
      final (o, _) = at[(i * at.length ~/ 74).clamp(0, at.length - 1)];
      blossom(
        o.dx + r.nextDouble() * 44 - 22,
        o.dy + r.nextDouble() * 40 - 22,
        7 + r.nextDouble() * 5,
        r.nextDouble() * 6,
        turn: .85,
        k: const [0xe88aa6, 0xffd5de, 0xffffff],
      );
    }
  }

  void _frame() {
    // White wood round the opening, the sill, and the wall under it.
    final hole = Path()..addRect(box(_l, _top, _r - _l, _sill - _top));
    path(
      Path.combine(
        PathOperation.difference,
        Path()
          ..addRect(box(_l - 18, _top - 18, _r - _l + 36, _sill - _top + 24)),
        hole,
      ),
      grad(_l - 18, 0, _r + 18, 0, const [0xe9dcd8, 0xffffff, 0xf3e6e2]),
    );
    rule(
      _l - 18,
      _top - 18,
      _r - _l + 36,
      _sill - _top + 20,
      0xcdb0b2,
      1.2,
      .8,
    );
    rule(_l, _top, _r - _l, _sill - _top, 0xb89a9e, 1.4, .8);
    rule(_l - 9, _top - 9, _r - _l + 18, _sill - _top + 14, 0xffffff, 1.6, .9);
    shade(270, _sill + 26, 500, 18, .20, 7, 0x5a3440);
    rect(
      _l - 34,
      _sill,
      _r - _l + 68,
      20,
      grad(0, _sill, 0, _sill + 20, const [0xffffff, 0xf3e4e0, 0xd3b7b8]),
    );
    line(_l - 34, _sill + 1, _r + 34, _sill + 1, 0xffffff, 1.6);
    // The pole.
    line(_l - 44, _top - 24, _r + 44, _top - 24, 0xb98a58, 7);
    line(_l - 44, _top - 26, _r + 44, _top - 26, 0xffe6bc, 1.6, .9);
    for (final x in const [_l - 46, _r + 46]) {
      dot(
        x,
        _top - 24,
        7.5,
        radial(x - 2, _top - 26, 10, const [0xffeac4, 0xb07c48]),
      );
    }
  }

  void _vase() {
    shade(4, 3, 84, 12, .30, 5, 0x5a3440);
    path(
      'M -15 -62 C -13 -48 -34 -36 -32 -16 C -30 0 -16 4 0 4 C 16 4 30 0 32 -16 C 34 -36 13 -48 15 -62 Z',
      grad(-32, 0, 32, 0, const [0xffffff, 0xeef3f6, 0xb9c8d6]),
    );
    path('M -31 -20 Q 0 -10 31 -20 M -30 -12 Q 0 -2 30 -12', 0x6f9ac0, 1.6, .8);
    for (int i = -2; i <= 2; i++) {
      place(
        i * 11.4,
        -29 + i.abs() * -1.4,
        1,
        0,
        () => path(star(5.4, 8, .6), 0x6f9ac0),
      );
    }
    path('M -15 -62 Q 0 -57 15 -62', 0xffffff, 2);
  }

  /// One curtain that hangs from [x0] to [x1] and moves more, the lower it is.
  void _cloth(double x0, double x1, double side, double breath) {
    const n = 26;
    double at(double u, double v) {
      final folds = 1 + .10 * sin(u * 29 + 1);
      final pull =
          side * breath * (46 + 60 * (side < 0 ? u : 1 - u)) * pow(v, 1.7);
      return mix(x0, x1, u * folds.clamp(0, 1.1)) +
          pull +
          (3 + 11 * v) * sin(u * 21 + t * 1.1 + v * 2.2) * .55 +
          7 * v * sin(t * .9 + u * 5 - v * 3);
    }

    double foot(double u) =>
        1 + .012 * sin(u * 23 + t) - .055 * breath * (side < 0 ? u : 1 - u);
    const h = 398.0, y0 = _top - 21;
    for (int i = 0; i < n; i++) {
      final a = i / n, b = (i + 1) / n + .004, f = Path();
      for (int j = 0; j <= 8; j++) {
        final v = j / 8, x = at(a, v), y = y0 + h * v * foot(a);
        j == 0 ? f.moveTo(x, y) : f.lineTo(x, y);
      }
      for (int j = 8; j >= 0; j--) {
        final v = j / 8;
        f.lineTo(at(b, v), y0 + h * v * foot(b));
      }
      f.close();
      // The slope of the fold decides how much light it holds.
      final m = .5 + .5 * sin(a * 21 + t * 1.1 + 1.2) * .8 + .1 * sin(a * 47),
          k = blend(0xe2c9d2, 0xffffff, clamp(m));
      path(
        f,
        grad(
          0,
          y0,
          0,
          y0 + h,
          [k, blend(k, 0xfff6ea, .4), blend(k, 0xffe9e2, .3)],
          null,
          const [.93, .78, .88],
        ),
      );
    }
    // Its lace hem.
    for (int i = 0; i < 40; i++) {
      final u = (i + .5) / 40, x = at(u, .985), y = y0 + h * .985 * foot(u);
      dot(x, y, 2.6, 0xffffff, .95);
      dot(x, y, 1, 0xe3b9c4, .9);
    }
  }

  @override
  void paintWorld() {
    final down = _down,
        breath = .30 + .34 * sin(t * .55 - .5) + .12 * sin(t * 1.23 + 1);
    group(() {
      c.translate(0, down);
      layer('wall');
      group(() {
        c.clipRect(box(_l, _top, _r - _l, _sill - _top));
        layer('view');
        final r = Random(4);
        for (int i = 0; i < 14; i++) {
          final long = 7.0 + r.nextDouble() * 4,
              f = (r.nextDouble() + t / long) % 1,
                  // From beyond the window to behind its sill.
                  x =
                  524 - 400 * f - 40 * r.nextDouble(),
              y = 560 + 60 * r.nextDouble() + 310 * f + 14 * sin(f * 9 + i);
          place(
            x,
            y,
            .8,
            f * 9 + i,
            () => path(
              'M -5 0 C -4 -5 3 -5 5.4 -1 C 4 3.6 -3 4 -5 0 Z',
              0xffc6d4,
            ),
            .4 + .6 * sin(f * 9 + i).abs(),
          );
        }
      });
      layer('frame');
      // Morning light on the sill and the wall.
      dot(
        270,
        700,
        400,
        radial(270, 700, 400, const [0xfffbee, 0xfff0dc], [.36, 0]),
      );
      _cloth(_l - 34, 232, -1, breath);
      _cloth(318, _r + 34, 1, breath * .9 + .04 * sin(t * .8));
      place(270, _sill + 6, 1.02, 0, () {
        // Roses in a jug: two open, one still a bud that opens now.
        const stems = [
          (-30.0, -118.0, 17.0, -2.0, [0xe07a96, 0xffb9c8, 0xffe9ec]),
          (28.0, -124.0, 18.0, -1.0, [0xf0b7a2, 0xffe2d2, 0xffffff]),
          (0.0, -142.0, 21.0, 2.0, [0xd85a7e, 0xff9ab0, 0xffdbe2]),
          (-52.0, -88.0, 12.0, 5.0, [0xf0b7a2, 0xffe2d2, 0xffffff]),
          (50.0, -90.0, 12.0, 7.0, [0xe07a96, 0xffb9c8, 0xffe9ec]),
        ];
        final sway = .8 * sin(t * .9);
        for (final (x, y, _, _, _) in stems) {
          path(
            'M ${x * .12} -58 Q ${x * .3} ${y * .7} ${x + sway} $y',
            0x6fa066,
            2,
          );
        }
        final r = Random(8);
        for (int i = 0; i < 16; i++) {
          final (x, y, _, _, _) = stems[i % 5];
          final f = .35 + r.nextDouble() * .4;
          blade(
            x * f * f + 2,
            mix(-58, y, f),
            20 + r.nextDouble() * 7,
            (i.isEven ? 1.0 : -1.0) * (.7 + r.nextDouble() * .7),
            dark: 0x3f7a50,
            hi: 0xb4d088,
            wide: 1.15,
          );
        }
        for (final (x, y, z, late, k) in stems) {
          final open = out(u(late, late + 7)), q = .42 + .58 * open;
          place(x + sway, y, 1, x * .012, () => _rose(z * q, k, open));
        }
        layer('vase');
      });
    });
  }

  void _rose(double r, List<int> k, double open) {
    for (int j = 0; j < 4; j++) {
      final n = 7 - j, l = r * (1.12 - j * .24);
      for (int i = 0; i < n; i++) {
        place(
          0,
          0,
          1,
          tau * i / n + j * .5,
          () => path(
            'M 0 1 C ${-l * .72} ${-l * .2} ${-l * .66} ${-l * .98} 0 ${-l} C ${l * .66} ${-l * .98} ${l * .72} ${-l * .2} 0 1 Z',
            grad(0, 0, 0, -l, [k[0], blend(k[1], k[0], .16 * j), k[2]]),
          ),
          mix(.62, 1, open),
        );
      }
    }
    dot(0, 0, r * .16, k[0], .8);
  }
}
