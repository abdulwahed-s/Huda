import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/water.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m6/m6.dart';
import '../m7/m7.dart';

/// The last ten nights: a lit prayer hall under a sky full of stars, its pool
/// holding both. Dawn comes with the last word of the surah.
class LastNightsPage extends CardPage {
  LastNightsPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xaaa584,
          gleam: 0xffebbf,
          ink: 0xf2f3f7,
          accent: 0xedda9e,
          sheet: [0x132e56, 0x091b40, 0x050e29],
          night: true,
        ),
      );

  static const _shade = 0x040b24;

  @override
  WordInk get words => const WordInk(
    ink: 0xf8f4ea,
    lit: 0xffd68a,
    glow: 0xffbf6a,
    glowAlpha: .26,
    second: 0xdfe5ee,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfaf5e8,
    second: 0xd8e0ec,
    accent: 0xf2d596,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (40, 372);
  @override
  (double, double) get ayahRoom => (44, 584);
  @override
  (double, double) get letterRoom => (54, _long ? 545 : 440);
  @override
  double get largest => 58;
  @override
  double get coverSize => 116;

  @override
  FilmNature get nature => around(NatureSound.night);

  /// The dome of the condolence card, and the towers and arches of the
  /// approved last nights.
  late final _dome = borrow(
    M6Stage(const CardFilmSpec.pieces(CardWorld.condolence, '21')),
  );
  late final _arches = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.qadr, '06')),
  );

  /// Where the hall stands.
  static const _ground = 742.0;

  /// A long message keeps the sky it was given.
  late final bool _long =
      text.message.length > 95 ||
      (!arabic && text.message.length + text.meaning.length > 160);
  double get _down => mix(mix(0, 212, rise), _long ? 170 : 66, back);

  /// "Peace it is until the emergence of dawn."
  double get _dawn => recited
      ? e(verse.starts.last + .8, verse.end + 4.5)
      : .3 * e(3, duration);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'sky',
        box(-10, -220, 560, 1000),
        [
          (0, 0x030720),
          (.34, 0x07123a),
          (.62, 0x102859),
          (.82, 0x23457d),
          (.94, 0x4a6796),
          (1, 0x7c86a4),
        ],
        seed: 21,
        stroke: 0xc9d8ff,
        strokeAlpha: .035,
      ),
      galaxy(
        'stars',
        box(-190, -340, 920, 1040),
        seed: 29,
        centre: const Offset(330, 210),
        lean: 2.02,
        glow: .46,
        fade: .9,
        small: 5200,
        large: 80,
      ),
      bake('hall', box(-10, 320, 560, 430), _hall, 2.2),
      bakePixels(this, 'floor', box(0, _ground - 2, 540, 240), 1, 9, _floorInk),
      bake('paving', box(0, _ground - 2, 540, 240), _paving),
      layWater(
        'pool',
        300,
        [(0, 0x3a5b8c), (.12, 0x1f3f70), (.5, 0x0e2550), (1, 0x061434)],
        light: 0xbcd4ff,
        dark: 0x030b26,
        seed: 61,
        calm: .55,
      ),
    ]);
  }

  static final _stone = Ramp(const [
    (0, 0x2f4d80), (.2, 0x203b6c), (.6, 0x122852), (1, 0x0a1838), //
  ]);
  static (Rgb, double) _floorInk(Noise n, double x, double y) {
    final f = (y - _ground) / 218;
    final v = n.fbm(x * .02 / (.4 + f), y * .06 / (.4 + f), 3) - .5;
    return (_stone.read(f) * (1 + v * .16), 1);
  }

  /// The great arch with its panel of tile, lit from inside.
  void _iwan(double x, double w, double h) {
    rect(
      x - w / 2,
      _ground - h,
      w,
      h,
      grad(x, _ground - h, x + w * .3, _ground, [0x2f5a9b, 0x14305f, 0x061738]),
    );
    rule(x - w / 2 + 2, _ground - h + 2, w - 4, h - 2, 0xc9a45c, 1.4);
    rect(x - w / 2 - 4, _ground - h - 7, w + 8, 8, 0x152843);
    line(
      x - w / 2 - 4,
      _ground - h - 7,
      x + w / 2 + 4,
      _ground - h - 7,
      0xe9ba62,
      1.5,
    );
    final n = (w / 12).floor();
    for (int i = 0; i < n; i++) {
      place(x - w / 2 + w * (i + .5) / n, _ground - h - 7, w / n / 7, 0, () {
        outline('M -3 0 L -3 -3 L 0 -7 L 3 -3 L 3 0', 0x335896, 0xe9ba62, .6);
      });
    }
    // Stars in the tile round the arch.
    const band = 13.0;
    for (int side = -1; side <= 1; side += 2) {
      for (double y = _ground - h + band; y < _ground - 6; y += band * 1.5) {
        place(x + side * (w / 2 - band * .95), y, 1, 0, () {
          path(star(band * .52, 8), 0xabccd2, 0, .75);
          dot(0, 0, band * .16, 0x1d3f74);
        });
      }
    }
    for (
      double q = x - w / 2 + band * 2.3;
      q < x + w / 2 - band * 2;
      q += band * 1.5
    ) {
      place(
        q,
        _ground - h + band,
        1,
        0,
        () => path(star(band * .46, 8), 0xabccd2, 0, .75),
      );
    }
    _arches
      ..pointed(x, _ground, w * .74, h * .86, 0x112344, rim: 0xffedaf)
      ..pointed(
        x,
        _ground,
        w * .66,
        h * .80,
        grad(x, _ground - h * .8, x, _ground, [0x9a3f18, 0xffae3e, 0xfff2bd]),
        rim: 0xe9ba62,
      );
    // The honeycomb vault, then the doors behind it.
    mask(_arch(x, _ground, w * .66, h * .80), () {
      for (int r = 0; r < 5; r++) {
        for (int i = -5; i <= 5; i++) {
          final vx = x + (i + (r.isOdd ? .5 : 0)) * w * .085,
              vy = _ground - h * .74 + r * h * .062;
          path(
            Path()
              ..moveTo(vx - w * .042, vy + h * .055)
              ..quadraticBezierTo(vx - w * .042, vy + h * .018, vx, vy)
              ..quadraticBezierTo(
                vx + w * .042,
                vy + h * .018,
                vx + w * .042,
                vy + h * .055,
              )
              ..close(),
            blend(0x7a3418, 0xffc868, r / 5 + .1),
          );
          path(
            Path()
              ..moveTo(vx - w * .042, vy + h * .055)
              ..quadraticBezierTo(vx - w * .042, vy + h * .018, vx, vy)
              ..quadraticBezierTo(
                vx + w * .042,
                vy + h * .018,
                vx + w * .042,
                vy + h * .055,
              ),
            0xffe2a0,
            .6,
            .7,
          );
        }
      }
      for (int i = -1; i <= 1; i++) {
        _arches.pointed(
          x + i * w * .205,
          _ground,
          w * .165,
          h * .44,
          grad(0, _ground - h * .44, 0, _ground, [
            0xffa52b,
            0xffe07a,
            0xfffbe4,
          ]),
          rim: 0x8c4a1f,
        );
      }
    });
  }

  Path _arch(double x, double y, double w, double h) => Path()
    ..moveTo(x - w / 2, y)
    ..lineTo(x - w / 2, y - h * .576)
    ..quadraticBezierTo(x - w / 2, y - h * .848, x, y - h)
    ..quadraticBezierTo(x + w / 2, y - h * .848, x + w / 2, y - h * .576)
    ..lineTo(x + w / 2, y)
    ..close();

  void _hall() {
    // The dome stands behind the great arch.
    _dome.begin(c, 0);
    rect(
      204,
      _ground - 262,
      132,
      90,
      grad(204, 0, 336, 0, [0x6d6066, 0x3b3f5c, 0x1b2141]),
    );
    _dome.dome(270, _ground - 260, 66, tile: true);
    for (int i = -4; i <= 4; i++) {
      _dome.lancet(
        270 + i * 13.8,
        _ground - 232,
        8,
        17,
        0x0d1a33,
        lit: i.isEven,
      );
    }
    _arches
      ..begin(c, 0)
      ..tower(74, _ground - 6, 1.5, true)
      ..tower(466, _ground - 6, 1.5, true);
    // The arcades.
    rect(
      -10,
      _ground - 104,
      560,
      104,
      grad(0, _ground - 104, 0, _ground, [0x1a3763, 0x173558, 0x071a35]),
    );
    line(-10, _ground - 104, 550, _ground - 104, 0xe9ba62, 1.6);
    line(-10, _ground - 98, 550, _ground - 98, 0xe9ba62, .7, .7);
    for (int i = 0; i < 12; i++) {
      final x = 22 + i * 45.1;
      if ((x - 270).abs() < 96) continue;
      _arches
        ..pointed(x, _ground, 33, 80, 0x0b1a38, rim: 0xffedaf)
        ..pointed(
          x,
          _ground,
          27,
          73,
          grad(x, _ground - 73, x, _ground, [0xd8702a, 0xffc856, 0xfff7cf]),
          rim: 0xe9ba62,
        );
      line(x, _ground - 60, x, _ground, 0x9a5326, .8, .55);
    }
    for (int i = 0; i < 40; i++) {
      place(
        -6 + i * 14.0,
        _ground - 104,
        1.25,
        0,
        () => outline(
          'M -3 0 L -3 -3 L 0 -7 L 3 -3 L 3 0',
          0x27487e,
          0xe9ba62,
          .5,
        ),
      );
    }
    _iwan(270, 178, 196);
    rect(
      -10,
      _ground - 3,
      560,
      9,
      grad(0, _ground - 3, 0, _ground + 6, [0xd9b26a, 0x5f5a78]),
    );
  }

  // The court, seen from its far end: a long pool between two rows of lamps.
  static const _far = 46.0, _near = 150.0, _poolTop = 22.0;

  void _paving() {
    for (int i = 0; i < 13; i++) {
      final y = _ground + 4 + pow(i / 12, 1.9) * 214;
      line(0, y, 540, y, 0x0b1c3a, .8, .7);
      line(0, y + 1.2, 540, y + 1.2, 0xbcd0f4, .5, .35);
    }
    for (int j = -14; j <= 14; j++) {
      line(270 + j * 26, _ground + 2, 270 + j * 92, 960, 0x0b1c3a, .8, .6);
    }
    final lip = Path()
      ..moveTo(270 - _far - 7, _ground + _poolTop - 4)
      ..lineTo(270 + _far + 7, _ground + _poolTop - 4)
      ..lineTo(270 + _near + 22, 962)
      ..lineTo(270 - _near - 22, 962)
      ..close();
    path(lip, grad(0, _ground + 20, 0, 960, [0xd8bd86, 0x8a86a0, 0x475a86]));
    path(lip, 0xffe7b0, 1, .7);
  }

  @override
  void paintWorld() {
    final down = _down, g = _ground + down, d = _dawn;
    group(() {
      c.translate(0, down * .45);
      layer('sky');
    });
    // The whole sky turns, very slowly.
    group(() {
      c.translate(270, 620 + down * .45);
      c.rotate(-.03 + t * .0016);
      c.translate(-270, -620);
      stars('stars', 1 - .7 * d);
    });
    twinkle(box(6, 10, 528, 420), 9, 20, 1 - .6 * d);
    if (d > 0) {
      rect(
        0,
        g - 470,
        540,
        474,
        grad(
          0,
          g - 470,
          0,
          g,
          [0x6f7fc0, 0xb889ae, 0xf3a184, 0xffd39a],
          [0, .42, .76, 1],
          [0, .30 * d, .62 * d, .92 * d],
        ),
      );
    }
    // The hall's own light in the air.
    dot(
      270,
      g - 60,
      330,
      radial(270, g - 60, 330, [0xffb45a, 0xff9a4a, 0x8a6a9a], [.30, .10, 0]),
    );
    group(() {
      c.translate(0, down);
      layer('hall');
      layer('floor');
      layer('paving');
    });
    // The pool: sky above, hall below, both upside down.
    final pool = Path()
      ..moveTo(270 - _far, g + _poolTop)
      ..lineTo(270 + _far, g + _poolTop)
      ..lineTo(270 + _near, 962 + down)
      ..lineTo(270 - _near, 962 + down)
      ..close();
    mask(pool, () {
      water('pool', g + _poolTop);
      mirrored(
        'hall',
        foot: _ground,
        y: g + _poolTop - 4,
        a: .92,
        rows: 100,
        squash: .70,
        shake: .7,
        band: 4,
      );
      lightPath(
        270,
        g + _poolTop,
        270,
        0xffdf9a,
        a: .8,
        narrow: 22,
        wide: 90,
        count: 120,
      );
    });
    path(pool, 0x061434, 1.4, .8);
    // Light from every arch on the floor.
    for (int i = -5; i <= 5; i++) {
      if (i.abs() < 2) continue;
      final x = 270 + i * 45.1;
      path(
        Path()
          ..moveTo(x - 13, g + 5)
          ..lineTo(x + 13, g + 5)
          ..lineTo(x + 20 + (x - 270) * .42, g + 128)
          ..lineTo(x - 20 + (x - 270) * .42, g + 128)
          ..close(),
        grad(
          0,
          g + 5,
          0,
          g + 128,
          [0xffdf9a, 0xf6a24d, 0x668adf],
          null,
          [.42 + .05 * sin(t * .7 + i), .16, 0],
        ),
      );
    }
    // Small lamps along the water, nearer and larger.
    for (int i = 0; i < 7; i++) {
      final f = pow((i + .35) / 6.6, 1.7).toDouble(),
          y = g + _poolTop + 2 + f * 214,
          z = .34 + f * 1.35;
      for (final side in [-1, 1]) {
        _lamp(
          270 + side * (mix(_far, _near, f) + 9 + 11 * f),
          y,
          z,
          i * 1.3 + side,
        );
      }
    }
  }

  /// A clay lamp and its flame.
  void _lamp(double x, double y, double z, double phase) {
    final v = .86 + .09 * sin(t * 3.4 + phase) + .05 * sin(t * 7.7 + phase * 3);
    place(x, y, z, 0, () {
      dot(
        0,
        -12,
        40,
        radial(
          0,
          -12,
          40,
          [0xffc665, 0xff8f36, 0xff7a2a],
          [.62 * v, .18 * v, 0],
        ),
      );
      oval(0, 1, 13, 3.4, 0x06122c, 0, .5);
      path(
        'M -10 -5 Q -9 2 0 2 Q 9 2 11 -5 Z',
        grad(-10, 0, 11, 0, [0x7d3c1e, 0xe0954a, 0x6a2d1c]),
      );
      oval(.5, -5, 10.5, 2.4, 0xffc873);
      place(0, -5, 1, .07 * sin(t * 3 + phase), () {
        path(
          'M 0 0 C -5 -4 -1 -10 0 -16 C 2 -10 5 -4 0 0',
          grad(0, -16, 0, 0, [0xffe7a0, 0xffffff, 0xffcf62]),
        );
      }, v);
    });
  }
}
