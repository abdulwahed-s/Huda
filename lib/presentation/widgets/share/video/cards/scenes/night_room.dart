import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A child at night: a small pierced lamp throws slow stars over the wall of
/// the room, and outside the window the daybreak comes.
class NightRoomPage extends CardPage {
  NightRoomPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb48a50,
          gleam: 0xffe3a6,
          ink: 0xf7f1e2,
          accent: 0xffd58c,
          sheet: [0x333a72, 0x222858, 0x141836],
          night: true,
        ),
      );

  static const _shade = 0x10143a;
  @override
  WordInk get words => const WordInk(
    ink: 0xf8f3e6,
    lit: 0xffd488,
    glow: 0xffc070,
    glowAlpha: .24,
    second: 0xdfe0f0,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfbf4e4,
    second: 0xdcdeef,
    accent: 0xffd28a,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (56, 440);
  @override
  (double, double) get ayahRoom => (46, 616);
  @override
  (double, double) get letterRoom => (48, 610);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.night);

  double get _down => mix(mix(0, 128, rise), 116, back);
  double get _dawn => e(duration * .30, duration * .98);
  static const _lx = 398.0, _ly = 738.0, _wx = 132.0;

  static (Rgb, double) _wall(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .008, y * .010, 5) - .5) * .12 +
            (n.fbm(x * .07, y * .07, 3) - .5) * .05,
        d = sqrt(pow((x - _lx) / 520, 2) + pow((y - _ly) / 640, 2));
    return (
      Rgb.hex(0x5b5a93)
              .mix(Rgb.hex(0x363d78), smooth(.1, .62, d))
              .mix(Rgb.hex(0x1c2150), smooth(.6, 1.35, d)) *
          (1 + v),
      1,
    );
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(this, 'wall', box(-10, -150, 560, 1050), 1, 9, _wall),
      washSky('night', box(40, 520, 190, 230), const [
        (0, 0x0d1338),
        (.5, 0x1f2c66),
        (1, 0x4a5796),
      ], seed: 4),
      washSky('dawn', box(40, 520, 190, 230), const [
        (0, 0x5c78b8),
        (.4, 0xb0a0c8),
        (.7, 0xffc0a0),
        (1, 0xffe2ae),
      ], seed: 5),
      starSheet('stars', box(40, 520, 190, 200), seed: 9, count: 60),
      moonDisc('moon', 12, seed: 5),
      bake('view', box(40, 640, 190, 110), _view, 2.4),
      bake('window', box(30, 500, 210, 270), _window, 2.6),
      bake('room', box(-10, 760, 560, 330), _room, 2.2),
      bake('lamp', box(-60, -78, 120, 140), _lamp, 2.6),
      bake('spot', box(-24, -24, 48, 48), () {
        c.drawPath(
          star(15, 8, .60),
          brush(0xffd894, 0, .9)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
        );
        c.drawPath(
          star(9, 8, .60),
          brush(0xfff6d8, 0, .8)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
        );
      }, 2),
    ]);
  }

  Path _hole(double g) => Path()
    ..moveTo(_wx - 62 - g, 730 + g)
    ..lineTo(_wx - 62 - g, 600)
    ..cubicTo(_wx - 62 - g, 560 - g * .6, _wx - 34, 552 - g, _wx, 530 - g * 1.2)
    ..cubicTo(_wx + 34, 552 - g, _wx + 62 + g, 560 - g * .6, _wx + 62 + g, 600)
    ..lineTo(_wx + 62 + g, 730 + g)
    ..close();

  void _view() {
    path(
      'M 40 712 Q 84 684 128 704 Q 178 726 232 690 L 232 752 L 40 752 Z',
      0x2c3a6c,
    );
    for (int i = 0; i < 6; i++) {
      roundTree(
        60 + i * 30.0,
        716 + 4 * sin(i * 2.0),
        28 + 9 * sin(i * 1.7).abs(),
        dark: 0x18234e,
        mid: 0x2e3d70,
        hi: 0x56629a,
        seed: i,
        wide: 1.2,
      );
    }
  }

  void _window() {
    path(
      Path.combine(PathOperation.difference, _hole(10), _hole(0)),
      grad(60, 0, 210, 0, const [0xb9b7d8, 0xe6e2ee, 0xcfc6da]),
    );
    path(_hole(0), 0x4a4a80, 1.6);
    path(_hole(10), 0x2a2f62, 1.2, .8);
    line(_wx, 530, _wx, 730, 0xd6d2e6, 4.4);
    line(_wx - 62, 626, _wx + 62, 626, 0xd6d2e6, 4.4);
    rect(
      _wx - 82,
      738,
      164,
      10,
      grad(0, 738, 0, 748, const [0xf0ecf2, 0x8d8bb4]),
    );
    // A pot with a little basil on the sill.
    path(
      'M ${_wx + 30} 714 L ${_wx + 58} 714 L ${_wx + 54} 738 L ${_wx + 34} 738 Z',
      grad(_wx + 30, 0, _wx + 58, 0, const [0xc97a56, 0x8a4c48]),
    );
    final r = Random(3);
    for (int i = 0; i < 26; i++) {
      blade(
        _wx + 44 + r.nextDouble() * 22 - 11,
        712 - r.nextDouble() * 20,
        11 + r.nextDouble() * 5,
        r.nextDouble() * 5 - 2.5,
        dark: 0x2c5a58,
        hi: 0x7fae84,
      );
    }
  }

  void _room() {
    // The floor, a rug and what lies on it.
    rect(
      -10,
      846,
      560,
      250,
      grad(0, 846, 0, 1000, const [0x4a3f63, 0x352e55, 0x221f42]),
    );
    for (int i = 0; i < 9; i++) {
      line(-10, 852 + i * i * 2.6, 550, 852 + i * i * 2.6, 0x7a6a8c, 1, .30);
    }
    rect(-10, 838, 560, 9, grad(0, 838, 0, 847, const [0xa79fc4, 0x514c7c]));
    oval(230, 930, 250, 56, 0x6a3a56);
    oval(230, 930, 236, 51, 0xc98a6c, 2.4);
    oval(230, 930, 210, 44, 0x3f5c86);
    oval(230, 930, 196, 40, 0xe9c48a, 1.6);
    for (int i = 0; i < 26; i++) {
      final a = tau * i / 26;
      place(
        230 + cos(a) * 223,
        930 + sin(a) * 47.5,
        .5,
        0,
        () => path(star(12, 8, .6), 0xe9c48a),
        .55,
      );
    }
    // A stack of wooden rings.
    shade(120, 926, 92, 14, .5, 5, 0x120f2a);
    rect(117, 836, 6, 60, 0xe0b27a);
    for (final (i, k) in const [
      0x4f8fb4,
      0x6fae7a,
      0xe8b34c,
      0xe2804c,
      0xc9506a,
    ].indexed) {
      final w = 40 - i * 6.0, y = 916 - i * 15.0;
      path(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            box(120 - w, y - 8, w * 2, 15),
            const Radius.circular(8),
          ),
        ),
        grad(120 - w, 0, 120 + w, 0, [
          blend(k, 0x1a1840, .35),
          k,
          blend(k, 0xfff0c4, .5),
        ]),
      );
    }
    dot(120, 836, 9, radial(123, 833, 12, const [0xfff0c4, 0xd98a4c]));
    // Two blocks and a ball.
    for (final (x, y, k, ch) in const [
      (214.0, 922.0, 0xd97a52, 0),
      (246.0, 930.0, 0x5a9ab0, 1),
      (230.0, 894.0, 0xe6b455, 2),
    ]) {
      shade(x + 2, y + 4, 40, 9, .45, 4, 0x120f2a);
      path(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            box(x - 15, y - 28, 30, 30),
            const Radius.circular(4),
          ),
        ),
        grad(x - 15, 0, x + 15, 0, [
          blend(k, 0x1a1840, .3),
          k,
          blend(k, 0xfff0c4, .4),
        ]),
      );
      path(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            box(x - 11, y - 24, 22, 22),
            const Radius.circular(3),
          ),
        ),
        0xfff0cc,
        1.4,
        .8,
      );
      place(
        x,
        y - 13,
        1,
        0,
        () => path(switch (ch) {
          0 => star(8, 5, .5),
          1 => star(8, 8, .6),
          _ => d(
            'M 4 -8 C -6 -8 -10 0 -6 6 C -3 10 4 10 7 6 C 0 7 -4 2 -2 -3 C -1 -6 1 -7 4 -8 Z',
          ),
        }, 0xfff0cc),
      );
    }
    shade(330, 940, 58, 11, .5, 5, 0x120f2a);
    dot(
      330,
      918,
      23,
      radial(340, 906, 40, const [0xffe9b8, 0xd9566a, 0x6a2a56]),
    );
    path(
      'M 308 912 Q 330 902 352 912 M 308 924 Q 330 934 352 924',
      0xfff0cc,
      2.4,
      .85,
    );
    // The low table for the lamp.
    shade(_lx, 884, 170, 18, .5, 7, 0x120f2a);
    for (final x in const [-46.0, 46.0]) {
      path(
        'M ${_lx + x - 5} 806 L ${_lx + x + 5} 806 L ${_lx + x * 1.18 + 4} 880 L ${_lx + x * 1.18 - 4} 880 Z',
        grad(_lx + x - 6, 0, _lx + x + 6, 0, const [0x5a3a3c, 0xb47c56]),
      );
    }
    path(
      'M ${_lx - 66} 800 L ${_lx + 66} 800 L ${_lx + 60} 816 L ${_lx - 60} 816 Z',
      grad(_lx - 66, 0, _lx + 66, 0, const [0x7a5048, 0xc98c5e, 0x7a5048]),
    );
    oval(_lx, 800, 66, 9, 0xd9a06c);
    oval(_lx, 800, 66, 9, 0xffd9a0, 1.2, .9);
  }

  /// A brass globe with stars cut into it, 60 high over its foot.
  void _lamp() {
    dot(0, 0, 45, radial(4, 6, 60, const [0xffe9ac, 0xe09a44, 0x8a4c24]));
    mask(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 45)), () {
      for (int j = -2; j <= 2; j++) {
        for (int i = -3; i <= 3; i++) {
          final x = 46 * sin((i + (j.isOdd ? .5 : 0)) * .46),
              y = 45 * sin(j * .40),
              z = cos((i + (j.isOdd ? .5 : 0)) * .46) * cos(j * .4);
          if (z <= .15) continue;
          place(x, y, z, 0, () {
            path(star(10.5, 8, .60), 0x7a4420, 1.8);
            path(star(9.4, 8, .60), 0xfffbe2);
          }, 1);
        }
      }
    });
    oval(0, 0, 45, 45, 0xffe3a0, 1.4);
    path(
      'M -20 40 L 20 40 L 28 58 L -28 58 Z',
      grad(-28, 0, 28, 0, const [0x8a5228, 0xf0bf72, 0x8a5228]),
    );
    path(
      'M -13 -42 Q 0 -66 13 -42 Z',
      grad(-13, 0, 13, 0, const [0x8a5228, 0xf0bf72, 0x8a5228]),
    );
    dot(0, -60, 5, 0xf0bf72);
  }

  @override
  void paintWorld() {
    final down = _down,
        dawn = _dawn,
        v = (1 - .30 * dawn) * (.94 + .04 * sin(t * 2.1) + .02 * sin(t * 5.0));
    group(() {
      c.translate(0, down);
      layer('wall');
      // The lamp's slow stars. They stay away from the words.
      dot(
        _lx,
        _ly,
        420,
        radial(
          _lx,
          _ly,
          420,
          const [0xffc878, 0xffa858, 0xffa858],
          [.60 * v, .16 * v, 0],
        ),
      );
      final r = Random(31);
      for (int i = 0; i < 64; i++) {
        final a = tau * i / 64 * 5 + r.nextDouble() * .5 + t * .055,
            l = 78 + 270 * sqrt(r.nextDouble());
        final x = _lx + cos(a) * l * 1.18, y = _ly - 14 + sin(a) * l * .92;
        final words = smooth(640 - down + 40, 640 - down - 20, y),
            z = .55 + l / 330;
        final alpha = v * (1 - l / 420) * (1 - words) * smooth(826, 780, y);
        if (alpha < .02) continue;
        place(x, y, z, a * .4, () => layer('spot', clamp(alpha)));
      }
      mask(_hole(0), () {
        layer('night');
        stars('stars', 1 - dawn);
        place(
          _wx - 28,
          588 + 16 * dawn,
          1,
          0,
          () => phasedMoon('moon', 0, 0, 12, .16, left: false),
        );
        layer('dawn', dawn);
        dot(
          _wx + 30,
          706,
          110,
          radial(
            _wx + 30,
            706,
            110,
            const [0xffe6b4, 0xffb488],
            [.8 * dawn, 0],
          ),
        );
        layer('view');
        rect(40, 520, 190, 230, 0xffc79c, .14 * dawn);
      });
      layer('window');
      // Thin curtains, moved by the air of the night.
      for (final s in const [-1.0, 1.0]) {
        for (int k = 0; k < 7; k++) {
          final x0 = _wx + s * (86 - k * 5.6),
              w = 3.0 * sin(t * .8 + k * .8 + s) + 2.2 * sin(t * 1.5 + k * 1.3);
          final f = Path()
            ..moveTo(x0 - 4.4, 520)
            ..lineTo(x0 + 4.4, 520)
            ..cubicTo(
              x0 + 4 + s * 3,
              600,
              x0 + 5 + w,
              680,
              x0 + 5 + w * 1.6 + s * 4,
              776,
            )
            ..lineTo(x0 - 5 + w * 1.6 + s * 4, 776)
            ..cubicTo(x0 - 5 + w, 680, x0 - 4 + s * 3, 600, x0 - 4.4, 520)
            ..close();
          path(
            f,
            grad(x0 - 5, 0, x0 + 5, 0, [
              blend(0x8f8fc4, 0xf2c8b4, dawn * .6),
              blend(0xd9d6f0, 0xffeedd, dawn * .7),
              blend(0x7d7db4, 0xd9a8a8, dawn * .6),
            ]),
            0,
            .94,
          );
        }
      }
      rect(
        _wx - 100,
        512,
        200,
        7,
        grad(0, 512, 0, 519, const [0xe9c48a, 0x7a5048]),
      );
      dot(_wx - 100, 515.5, 6, 0xe9c48a);
      dot(_wx + 100, 515.5, 6, 0xe9c48a);
      layer('room');
      oval(
        _lx,
        806,
        210,
        46,
        radial(_lx, 806, 210, const [0xffd894, 0xffb060], [.40 * v, 0]),
      );
      dot(
        _lx,
        _ly,
        118,
        radial(_lx, _ly, 118, const [0xffe6ae, 0xffb860], [.62 * v, 0]),
      );
      place(_lx, _ly, 1, 0, () => layer('lamp'));
      dot(
        _lx,
        _ly,
        44,
        radial(_lx, _ly, 44, const [0xfffbe6, 0xffdf9c], [.36 * v, 0]),
      );
    });
  }
}
