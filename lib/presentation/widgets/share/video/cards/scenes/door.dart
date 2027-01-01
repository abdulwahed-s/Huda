import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Welcome: the two wings of a carved door swing open from a cool hall onto a
/// garden in full light, and the light comes in over the floor.
class DoorPage extends CardPage {
  DoorPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8783a,
          gleam: 0xfff1c8,
          ink: 0x22333f,
          accent: 0xa8431e,
          sheet: [0xf8f5ea, 0xe3e2d6, 0xa9b4b4],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x20313d,
    lit: 0xb03a14,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x44545c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x22343f, second: 0x4c5c63, accent: 0xa8401a);
  @override
  (double, double) get coverRoom => (50, 420);
  @override
  (double, double) get ayahRoom => (44, 580);
  @override
  (double, double) get letterRoom => (50, 570);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.fountain);

  double get _down => mix(mix(0, 128, rise), 112, back);
  static const _l = 146.0,
      _r = 394.0,
      _top = 474.0,
      _foot = 868.0,
      _mid = 270.0;

  static (Rgb, double) _wall(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .007, y * .009, 5) - .5) * .09 +
            (n.fbm(x * .06, y * .06, 3) - .5) * .035,
        d = sqrt(pow((x - 270) / 420, 2) + pow((y - 700) / 620, 2));
    return (
      Rgb.hex(0xfbf7ea)
              .mix(Rgb.hex(0xe4e4da), smooth(.3, 1, d))
              .mix(Rgb.hex(0xb9c3c3), smooth(.95, 1.7, d)) *
          (1 + v),
      1,
    );
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(this, 'wall', box(-10, -150, 560, 1040), 1, 9, _wall),
      bake('garden', box(60, 420, 420, 470), _garden, 2.2),
      bake('portal', box(-10, 400, 560, 500), _portal, 2.4),
      bake('floor', box(-10, _foot - 2, 560, 240), _floor, 2.2),
      bake('wing', box(0, 0, 124, 394), _wing, 2.6),
    ]);
  }

  Path _arch(double grow) => Path()
    ..moveTo(_l - grow, _foot)
    ..lineTo(_l - grow, _top + 118)
    ..cubicTo(
      _l - grow,
      _top + 44 - grow * .4,
      _mid - 66,
      _top + 26 - grow,
      _mid,
      _top - grow * 1.25,
    )
    ..cubicTo(
      _mid + 66,
      _top + 26 - grow,
      _r + grow,
      _top + 44 - grow * .4,
      _r + grow,
      _top + 118,
    )
    ..lineTo(_r + grow, _foot)
    ..close();

  void _garden() {
    rect(
      60,
      420,
      420,
      300,
      grad(0, 440, 0, 720, const [0x9fd4e2, 0xd8eedd, 0xfff6d4, 0xffe9b4]),
    );
    final r = Random(5);
    dot(
      332,
      560,
      150,
      radial(
        332,
        560,
        150,
        const [0xffffff, 0xfff4cc, 0xfff4cc],
        const [1, .5, 0],
      ),
    );
    meadow(
      (x) => 676 - 14 * sin(x * .014),
      const [0xd8e29a, 0xa5cc78, 0x79b062],
      3,
      deep: 60,
      strokes: 300,
      left: 60,
      right: 480,
    );
    for (int i = 0; i < 9; i++) {
      final x = 90 + i * 46.0;
      roundTree(
        x,
        690,
        52 + r.nextDouble() * 34,
        dark: 0x4f8f58,
        mid: 0x8fbd62,
        hi: 0xfbf0a0,
        seed: i,
        wide: 1.15,
        fruit: i.isEven ? 0xf08a2c : null,
        side: 1,
      );
    }
    // An alley that leads to a fountain.
    for (int i = 0; i < 5; i++) {
      final z = 1.0 + i * .62, y = 676 + 150 / (2.9 - i * .55) - 40;
      for (final s in const [-1.0, 1.0]) {
        cypress(
          _mid + s * (46 + i * i * 7.0 + i * 8),
          y,
          92 * z * .92,
          dark: 0x2a6a4c,
          mid: 0x5fa05c,
          hi: 0xf0e48c,
          seed: i,
          side: 1,
        );
      }
    }
    path(
      'M ${_mid - 13} 690 L ${_mid + 13} 690 L ${_mid + 132} 890 L ${_mid - 132} 890 Z',
      grad(0, 690, 0, 880, const [0xfff6d8, 0xf6dfae, 0xe6c388]),
    );
    for (int i = 0; i < 90; i++) {
      final f = r.nextDouble(),
          y = 694 + f * f * 190,
          w = 12 + (y - 690) * .6,
          x = _mid + (r.nextDouble() - .5) * 2 * w;
      line(
        x,
        y,
        x + 5 + 14 * f,
        y,
        i.isEven ? 0xffffff : 0xc9a066,
        .7 + f,
        .45,
      );
    }
    for (final s in const [-1.0, 1.0]) {
      for (int i = 0; i < 64; i++) {
        final f = i / 64,
            y = 700 + f * f * 185,
            x =
                _mid +
                s * (22 + (y - 690) * .68 + r.nextDouble() * (16 + 50 * f)),
            z = .35 + f * .95;
        path(
          'M $x $y Q ${x + 2} ${y - 9 * z} ${x + 3 * s} ${y - 17 * z}',
          0x4f9a52,
          1.4 * z,
        );
        blossom(
          x + 3 * s,
          y - 18 * z,
          7.4 * z,
          i * 1.0,
          turn: .8,
          k: const [
            [0xd23c62, 0xf98ba4, 0xffd9df],
            [0xf0b23a, 0xffe58c, 0xfff9d8],
            [0xe8e4f4, 0xffffff, 0xffffff],
          ][i % 3],
        );
      }
    }
    // The basin.
    oval(_mid, 758, 58, 14, 0xd8c49a);
    oval(_mid, 754, 58, 14, 0xfff6de);
    oval(
      _mid,
      754,
      50,
      11,
      grad(220, 0, 320, 0, const [0x4fb0c0, 0xb9e8e6, 0x5fbccb]),
    );
    path(
      'M ${_mid - 5} 754 L ${_mid - 3} 724 L ${_mid + 3} 724 L ${_mid + 5} 754 Z',
      0xfff6de,
    );
    oval(_mid, 722, 21, 5, 0xe9d8b0);
    oval(_mid, 720.6, 21, 5, 0xfffaea);
  }

  void _portal() {
    final hole = _arch(0);
    // Carved plaster round the opening, then a band of tiles.
    path(
      Path.combine(PathOperation.difference, _arch(52), hole),
      grad(90, 0, 450, 0, const [0xd3cfc0, 0xf6f0de, 0xe2ddcc]),
    );
    path(_arch(52), 0xa7a493, 1.6, .8);
    path(
      Path.combine(PathOperation.difference, _arch(46), _arch(20)),
      0x1f5a66,
    );
    for (final m in _arch(33).computeMetrics()) {
      for (double l = 10; l < m.length; l += 24.6) {
        final q = m.getTangentForOffset(l)!.position;
        if (q.dy > _foot - 8) continue;
        place(q.dx, q.dy, 1, 0, () {
          path(star(12, 8, .72), 0xf6e6bc);
          path(star(9.4, 8, .72), 0x2f8a86);
          path(star(5.4, 8, .6), 0xe9a94c);
          dot(0, 0, 1.8, 0x7e2a1c);
        });
      }
    }
    path(_arch(46), 0xf6e6bc, 1.6);
    path(_arch(20), 0xf6e6bc, 1.8);
    path(_arch(10), 0xbdb8a6, 1, .9);
    path(hole, 0x4c3426, 8);
    path(hole, 0x8a6240, 4.5);
    // A dado on both sides.
    for (final (a, b) in const [(-10.0, 93.0), (447.0, 550.0)]) {
      rect(a, _foot - 124, b - a, 124, 0x1f5a66);
      group(() {
        c.clipRect(box(a, _foot - 116, b - a, 104));
        for (int j = 0; j < 4; j++) {
          for (int i = 0; i < 5; i++) {
            final x = a + 7 + i * 34.7, y = _foot - 104 + j * 34.7;
            place(x, y, 1, 0, () {
              path(star(17.5, 8, .765), 0xf6e6bc);
              path(star(14.6, 8, .765), (i + j).isEven ? 0x2f8a86 : 0xd6843c);
              path(star(8.6, 8, .6), 0xfff3d2);
              path(star(4, 8, .6), 0x1f5a66);
            });
          }
        }
      });
      rect(
        a,
        _foot - 130,
        b - a,
        9,
        grad(0, _foot - 130, 0, _foot - 121, const [0xfffaea, 0xc9c0a4]),
      );
    }
  }

  void _floor() {
    rect(
      -10,
      _foot,
      560,
      240,
      grad(0, _foot, 0, _foot + 160, const [0xb7bdb6, 0x9aa5a4, 0x74838a]),
    );
    final r = Random(4);
    for (int j = 0; j < 6; j++) {
      final y = _foot + j * j * 6.0 + j * 10,
          y1 = _foot + (j + 1) * (j + 1) * 6.0 + (j + 1) * 10;
      for (int i = -6; i < 7; i++) {
        double x(double k, double yy) => 270 + k * (74 + (yy - _foot) * .62);
        final o = j.isOdd ? .5 : 0.0;
        final f = Path()
          ..moveTo(x(i + o, y), y)
          ..lineTo(x(i + 1 + o, y), y)
          ..lineTo(x(i + 1 + o, y1), y1)
          ..lineTo(x(i + o, y1), y1)
          ..close();
        path(f, r.nextBool() ? 0xd8dcd2 : 0x7f8d90, 0, .22);
        path(f, 0x5c6b72, 1, .4);
      }
      line(-10, y + 1, 550, y + 1, 0xf6f6ea, .8, .5);
    }
    rect(
      -10,
      _foot,
      560,
      16,
      grad(
        0,
        _foot,
        0,
        _foot + 16,
        const [0x2c3a40, 0x2c3a40],
        null,
        const [.42, 0],
      ),
    );
  }

  /// One wing, 124 by 394; its hinge is on the left.
  void _wing() {
    rect(
      0,
      0,
      124,
      394,
      grad(0, 0, 124, 0, const [0x6d4526, 0xa06a3c, 0x8a5830]),
    );
    final r = Random(8);
    for (int i = 0; i < 210; i++) {
      final x = r.nextDouble() * 124, y = r.nextDouble() * 394;
      line(
        x,
        y,
        x + sin(i * 1.0),
        y + 16 + r.nextDouble() * 60,
        i.isEven ? 0xdba66c : 0x4a2c18,
        .8,
        .28,
      );
    }
    for (final (y, h) in const [(40.0, 104.0), (152.0, 62.0), (222.0, 152.0)]) {
      rect(14, y, 96, h, 0x5c3a20);
      group(() {
        c.clipRect(box(16, y + 2, 92, h - 4));
        rect(14, y, 96, h, 0x7a4e2c);
        for (int j = 0; j < 5; j++) {
          for (int i = 0; i < 3; i++) {
            place(31 + i * 31.0, y + 22 + j * 31.0, 1, 0, () {
              path(star(17, 8, .72), 0xd9a566, 1.7);
              path(star(11.4, 8, .6), 0xb98248);
              path(star(6, 8, .6), 0xf0c98a);
              line(0, 17, 0, 14, 0xd9a566, 1.7);
            });
          }
        }
      });
      rule(14, y, 96, h, 0xe0b074, 1.4, .8);
    }
    for (int i = 0; i < 13; i++) {
      dot(6.6, 20 + i * 29.6, 2, 0xe9c07a);
      dot(117.4, 20 + i * 29.6, 2, 0xe9c07a);
    }
    dot(108, 212, 6, 0xc08a3e);
    oval(108, 224, 8, 10, 0xe9c07a, 2.6);
  }

  @override
  void paintWorld() {
    final down = _down,
        open = mix(.16, 1, e(.5, 6.6)),
        a = open * 1.36,
        sun = mix(.55, 1, open);
    group(() {
      c.translate(0, down);
      layer('wall');
      mask(_arch(0), () {
        group(() {
          c.translate(-6 * open, 0);
          layer('garden');
          _fountain();
        });
        // Both wings turn away from us, into the garden.
        for (final s in const [-1.0, 1.0]) {
          final hinge = s < 0 ? _l : _r,
              w = 124 * cos(a),
              deep = 1 / (1 + 124 * sin(a) / 760);
          final x = hinge - s * w,
              cy = 640.0,
              t0 = cy + (_top - 6 - cy) * deep,
              b0 = cy + (_foot - cy) * deep,
              tx = 270 + (x - 270) * (1 - .05 * open);
          group(() {
            onQuad(
              124,
              394,
              p(hinge, _top - 6),
              p(tx, t0),
              p(tx, b0),
              p(hinge, _foot),
              () {
                layer('wing');
                rect(0, 0, 124, 394, 0x1c120c, .52 * sin(a));
                rect(118, 0, 6, 394, 0xffedc0, .6 * sin(a));
              },
            );
          });
        }
        // The brightness outside.
        rect(
          _l,
          _top,
          _r - _l,
          _foot - _top,
          radial(300, 610, 260, const [0xfffbe4, 0xfff0c0], [.30 * sun, 0]),
        );
      });
      layer('portal');
      layer('floor');
      // Light on the floor: as wide as the door is open.
      final w0 = 118 * sin(a), w1 = 250 * sin(a) + 14;
      for (int k = 0; k < 4; k++) {
        path(
          Path()
            ..moveTo(_mid - w0 - k * 4, _foot)
            ..lineTo(_mid + w0 + k * 4, _foot)
            ..lineTo(_mid + w1 + 6 + k * 16, 1090)
            ..lineTo(_mid - w1 - 30 - k * 16, 1090)
            ..close(),
          grad(
            0,
            _foot,
            0,
            1080,
            const [0xfff8d8, 0xffeab0],
            null,
            [.26 * sun, .10 * sun],
          ),
        );
      }
      // And in the air of the hall.
      dot(
        _mid,
        640,
        380,
        radial(_mid, 640, 380, const [0xfff4cc, 0xffe9b0], [.26 * open, 0]),
      );
      // Specks that float in it.
      final r = Random(12);
      for (int i = 0; i < 30; i++) {
        final f = (r.nextDouble() + t * (.012 + .012 * r.nextDouble())) % 1,
            x = _mid + (r.nextDouble() - .5) * 420 + 12 * sin(t * .4 + i),
            y = 940 - f * 330;
        dot(x, y, .8 + r.nextDouble() * .9, 0xfffbe4, .65 * open * sin(pi * f));
      }
    });
  }

  void _fountain() {
    final s = Strokes(), r = Random(3);
    for (int i = 0; i < 90; i++) {
      final f = (r.nextDouble() + t * .9) % 1,
          a = (r.nextDouble() - .5) * 2,
          x = _mid + a * 40 * f,
          y = 720 - 74 * f + 112 * f * f;
      s.line(x, y, x + a * 1.6, y + 3 + 4 * f, 0xffffff, 1.3, .8);
    }
    s.paint(this);
    for (int k = 0; k < 3; k++) {
      final f = (t * .5 + k / 3) % 1;
      oval(_mid, 754, 12 + 36 * f, 3 + 7.6 * f, 0xffffff, 1, .7 * (1 - f));
    }
  }
}
