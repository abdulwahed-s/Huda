import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A quiet room of a mosque: the sun comes through a coloured window that we
/// don't see, and its light wanders over the floor while the ayah is recited.
class RoomPage extends CardPage {
  RoomPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8743a,
          gleam: 0xffecc0,
          ink: 0x3a2417,
          accent: 0x9a3f1e,
          sheet: [0xfbf1dd, 0xf0dcb8, 0xc99f6c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x3b2316,
    lit: 0xb0341a,
    glow: 0xffffff,
    glowAlpha: .8,
    second: 0x5b3f2c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x3b2316, second: 0x62452f, accent: 0x9c3a1b);
  @override
  (double, double) get coverRoom => (60, 470);
  @override
  (double, double) get ayahRoom => (52, 634);
  @override
  (double, double) get letterRoom => (40, 644);
  @override
  double get coverSize => 108;

  @override
  FilmNature get nature => around(NatureSound.leaves);

  double get _down => mix(mix(0, 104, rise), 118, back);

  // The floor, seen from a little above: 600 wide and 420 deep.
  static const _wall = 654.0;
  void _onFloor(void Function() f) => onQuad(
    600,
    420,
    p(-60, _wall),
    p(600, _wall),
    p(890, 1130),
    p(-350, 1130),
    f, //
  );

  static PixelField _plaster(double sunX, double sunY) => (n, x, y) {
    final d = sqrt(pow((x - sunX) / 620, 2) + pow((y - sunY) / 760, 2));
    final k = Rgb.hex(0xfdf5e4)
        .mix(Rgb.hex(0xf3dfbd), smooth(.1, .75, d))
        .mix(Rgb.hex(0xd9b485), smooth(.7, 1.35, d));
    final v =
        (n.fbm(x * .006, y * .008, 5) - .5) * .10 +
        (n.fbm(x * .05, y * .05, 3) - .5) * .035;
    return (k * (1 + v), 1);
  };

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(
        this,
        'plaster',
        box(-10, -190, 560, 860),
        1,
        12,
        _plaster(90, 60),
      ),
      bake('dado', box(-10, _wall - 106, 560, 110), _dado, 2.4),
      bake('floor', box(-10, _wall - 2, 560, 320), _floor, 2.2),
      bake('glass', box(0, 0, 260, 420), _glass, 2.2),
      bake('branch', box(-40, -40, 340, 300), _branch, 1.6),
    ]);
  }

  /// Star-and-cross tiles along the foot of the wall.
  void _dado() {
    const top = _wall - 100;
    rect(-10, top, 560, 104, 0x1d5c66);
    mask(Path()..addRect(box(-10, top + 9, 560, 82)), () {
      for (int j = -1; j < 4; j++) {
        for (int i = -1; i < 16; i++) {
          final x = i * 41.0 - 2, y = top + 9 + j * 41.0;
          place(x, y, 1, 0, () {
            path(star(21, 8, .765), 0xf3e3c0);
            path(star(18, 8, .765), (i + j).isEven ? 0x2b8086 : 0xc4703a);
            path(star(11.5, 8, .6), 0xf6d98c);
            path(star(6, 8, .6), 0x7e2a1c);
          });
          place(x + 20.5, y + 20.5, 1, 0, () {
            path(
              'M 0 -15 L 5 -5 L 15 0 L 5 5 L 0 15 L -5 5 L -15 0 L -5 -5 Z',
              0xf3e3c0,
            );
            path(
              'M 0 -11 L 3.6 -3.6 L 11 0 L 3.6 3.6 L 0 11 L -3.6 3.6 L -11 0 L -3.6 -3.6 Z',
              0x174a56,
            );
          });
        }
      }
    });
    rect(
      -10,
      top - 5,
      560,
      9,
      grad(0, top - 5, 0, top + 4, [0xfff6de, 0xd8b079]),
    );
    line(-10, top + 4.6, 550, top + 4.6, 0x3a2417, 1, .5);
    for (double x = -4; x < 550; x += 13) {
      path(
        'M $x ${top + 8} L ${x + 6.5} ${top + 13} L ${x + 13} ${top + 8}',
        0xf3e3c0,
        1.2,
        .9,
      );
    }
    rect(
      -10,
      _wall - 9,
      560,
      11,
      grad(0, _wall - 9, 0, _wall + 2, [0xf6e2bb, 0xb98a58]),
    );
    rect(
      -10,
      top,
      560,
      100,
      grad(0, 0, 540, 0, [0xfff3d0, 0x2a1410], null, [.16, .26]),
    );
  }

  void _floor() {
    _onFloor(() {
      rect(
        -100,
        0,
        800,
        430,
        grad(0, 0, 0, 420, [0xd9bd95, 0xe6cda6, 0xcfa87c]),
      );
      final r = Random(4);
      for (int j = 0; j < 8; j++) {
        for (int i = -1; i < 9; i++) {
          final x = i * 78.0 + (j.isOdd ? 39 : 0), y = j * 54.0;
          rect(
            x,
            y,
            78,
            54,
            [0xf4e0bc, 0xb98f64, 0xe4c79c, 0xcba679][r.nextInt(4)],
            .30,
          );
          for (int k = 0; k < 9; k++) {
            final a = x + r.nextDouble() * 60, b = y + r.nextDouble() * 50;
            line(
              a,
              b,
              a + 6 + r.nextDouble() * 18,
              b + r.nextDouble() * 3,
              r.nextBool() ? 0xfff4d8 : 0x8a623f,
              .8,
              .22,
            );
          }
          rule(x, y, 78, 54, 0x8a623f, 1.1, .5);
          line(x, y + 1.2, x + 78, y + 1.2, 0xfff4d8, .7, .5);
        }
      }
    });
    // The wall's shadow where it meets the floor.
    rect(
      -10,
      _wall,
      560,
      26,
      grad(0, _wall, 0, _wall + 26, [0x4a2a1a, 0x4a2a1a], null, [.42, 0]),
    );
    _rug();
  }

  /// A prayer rug, lying a little askew.
  void _rug() => _onFloor(() {
    place(352, 172, 1, -.13, () {
      c.drawRect(
        box(-74, -112, 158, 240),
        brush(0x3a1c10, 0, .42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      for (int i = 0; i < 40; i++) {
        final x = -76 + i * 3.9;
        line(x, -120, x + sin(i * 3.0), -110, 0xf2dcb0, 1.3);
        line(x, 110, x + sin(i * 2.0), 121, 0xf2dcb0, 1.3);
      }
      rect(-78, -112, 156, 224, 0x7e2430);
      rule(-74, -108, 148, 216, 0xe8bd77, 1.6);
      rect(-66, -100, 132, 200, 0x1d4a5a);
      for (final s in const [-1.0, 1.0]) {
        for (int i = 0; i < 9; i++) {
          place(s * 57, -86 + i * 21.5, 1, 0, () {
            path(star(8, 8, .6), 0xe8bd77);
            path(star(4.6, 8, .6), 0x7e2430);
          });
        }
      }
      for (int i = 0; i < 5; i++) {
        for (final y in const [-91.0, 91.0]) {
          place(-38 + i * 19.0, y, 1, 0, () {
            path(star(7, 8, .6), 0xe8bd77);
            path(star(4, 8, .6), 0x7e2430);
          });
        }
      }
      rect(-48, -80, 96, 160, 0x9c3036);
      path(
        'M -40 80 L -40 -22 C -40 -52 -14 -56 0 -74 C 14 -56 40 -52 40 -22 L 40 80 Z',
        0x6b1d2a,
      );
      path(
        'M -40 80 L -40 -22 C -40 -52 -14 -56 0 -74 C 14 -56 40 -52 40 -22 L 40 80',
        0xf0cd8c,
        1.8,
      );
      line(0, -72, 0, -42, 0xf0cd8c, 1);
      place(
        0,
        -34,
        1,
        0,
        () => path('M -7 -8 L 7 -8 L 9 4 Q 0 14 -9 4 Z', 0xf0cd8c),
      );
      for (final (x, y) in const [
        (-26.0, 60.0),
        (26.0, 60.0),
        (0.0, 50.0),
        (-20.0, 22.0),
        (20.0, 22.0),
      ]) {
        place(x, y, 1, 0, () {
          path('M 0 14 Q -2 4 0 -6', 0xd9a45c, 1.2);
          path(star(7, 6, .5), 0xe8bd77);
          dot(0, 0, 2, 0x7e2430);
        });
      }
      final r = Random(7);
      for (int i = 0; i < 260; i++) {
        final x = r.nextDouble() * 156 - 78, y = r.nextDouble() * 224 - 112;
        line(x, y, x + 5, y, i.isEven ? 0xffffff : 0x000000, .8, .08);
      }
    });
  });

  static const _panes = [
    0xe0394e,
    0xffb02e,
    0x17a7a5,
    0x3a63d8,
    0x55b04f,
    0xf26a35,
    0xb8479b,
  ];

  /// The light of two arched windows with coloured glass, as it lies on the
  /// floor: soft at its edges, dark where the frames are.
  void _glass() {
    for (final x0 in const [6.0, 136.0]) {
      final arch = Path()
        ..moveTo(x0, 414)
        ..lineTo(x0, 92)
        ..cubicTo(x0, 40, x0 + 40, 26, x0 + 59, 4)
        ..cubicTo(x0 + 78, 26, x0 + 118, 40, x0 + 118, 92)
        ..lineTo(x0 + 118, 414)
        ..close();
      Paint soft(Object k, double a, double b) =>
          brush(k, 0, a)..maskFilter = MaskFilter.blur(BlurStyle.normal, b);
      c.drawPath(arch, soft(0xffe9b8, .55, 9));
      c.drawPath(arch, soft(0xfff8e0, .80, 2.4));
      mask(arch, () {
        for (int j = 0; j < 11; j++) {
          // Further from the window the light is softer.
          final blur = 1.0 + j * .18;
          for (int i = 0; i < 3; i++) {
            final x = x0 + 20 + i * 39.3, y = 22 + j * 39.3;
            final k = _panes[(i * 2 + j * 3) % 7],
                o = _panes[(i * 3 + j * 2 + 3) % 7];
            group(() {
              c.translate(x, y);
              c.drawPath(
                star(18.6, 8, .765),
                soft(
                  radial(0, 0, 20, [
                    blend(k, 0xffffff, .42),
                    k,
                    blend(k, 0x401020, .10),
                  ]),
                  .94,
                  blur,
                ),
              );
              c.drawPath(star(8.2, 8, .62), soft(0xfffbe6, .96, blur));
              c.translate(19.65, 19.65);
              c.drawPath(
                d(
                  'M 0 -14 L 4.6 -4.6 L 14 0 L 4.6 4.6 L 0 14 L -4.6 4.6 L -14 0 L -4.6 -4.6 Z',
                ),
                soft(radial(0, 0, 14, [blend(o, 0xffffff, .45), o]), .94, blur),
              );
            });
          }
        }
      });
    }
  }

  /// The shadow of a branch outside.
  void _branch() {
    Paint soft(double w) =>
        brush(0x3a1a10, w, 1)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    c.drawPath(
      d(
        'M -30 190 C 40 170 90 120 150 112 C 210 104 240 70 290 40 M 150 112 C 170 150 210 160 250 170 M 90 135 C 80 90 100 60 130 30',
      ),
      soft(4.5),
    );
    final r = Random(9);
    for (int i = 0; i < 46; i++) {
      final f = r.nextDouble();
      final (x, y) = switch (i % 3) {
        0 => (mix(20, 290, f), 170 - 130 * f),
        1 => (mix(150, 250, f), 116 + 56 * f),
        _ => (mix(86, 132, f), 130 - 100 * f),
      };
      group(() {
        c.translate(x + r.nextDouble() * 24 - 12, y + r.nextDouble() * 34 - 17);
        c.rotate(r.nextDouble() * tau);
        c.drawPath(d('M 0 0 C -9 -8 -8 -22 0 -32 C 8 -22 9 -8 0 0 Z'), soft(0));
      });
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    // A cloud passes now and then; the light never goes out.
    final sun = .86 + .10 * sin(t * .43 + 1.2) + .04 * sin(t * 1.1);
    group(() {
      c.translate(0, down);
      layer('plaster');
    });
    // The beam through the air, from the window high on the left.
    for (int k = 0; k < 7; k++) {
      final w = 1 - k * .12;
      path(
        Path()
          ..moveTo(-60, -60 + 90 * (1 - w))
          ..lineTo(-60, 300 - 90 * (1 - w))
          ..lineTo(330 + 150 * w, 980 + down)
          ..lineTo(330 - 230 * w, 980 + down)
          ..close(),
        grad(0, 0, 330, 960, [0xffffff, 0xfff2cc], null, [.055 * sun, .02]),
      );
    }
    group(() {
      c.translate(0, down);
      layer('dado');
      layer('floor');
      // The light on the floor wanders to the right as the sun goes round.
      final go = mix(0, 74, life);
      void light(double a) => _onFloor(() {
        group(() {
          c.translate(118 + go, 26);
          c.skew(-.30 + .16 * life, 0);
          c.scale(1.12, .86);
          c.saveLayer(box(-20, -10, 300, 440), brush(0xffffff, 0, a));
          layer('glass');
          c.save();
          c.clipRect(box(0, 0, 260, 420));
          final sway = .05 * sin(t * .9) + .03 * sin(t * 1.7 + 1);
          for (final (x, y, z) in const [
            (10.0, 60.0, 1.0),
            (40.0, 250.0, .9),
          ]) {
            c.save();
            c.translate(x + 9 * sin(t * .8 + y), y + 5 * sin(t * 1.1 + x));
            c.rotate(sway);
            c.scale(z);
            c.drawImageRect(
              layers['branch']!,
              box(
                0,
                0,
                layers['branch']!.width.toDouble(),
                layers['branch']!.height.toDouble(),
              ),
              bounds['branch']!,
              brush(0xffffff, 0, .62)..blendMode = BlendMode.dstOut,
            );
            c.restore();
          }
          c.restore();
          c.restore();
        });
      });
      light(.88 * sun);
      // Its glow on the tiles behind.
      rect(
        -10,
        _wall - 100,
        560,
        100,
        radial(190 + go * .8, _wall, 190, [0xffd9a0, 0xffb070], [.26 * sun, 0]),
      );
    });
  }
}
