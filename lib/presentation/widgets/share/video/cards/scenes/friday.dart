import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lettering.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/water.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m6/m6.dart';

/// Friday morning from the water: the mosque on the quay, its towers in the
/// ripples, and flowers on the near bank. The camera rises to give the ayah
/// the sky.
class FridayPage extends CardPage {
  FridayPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb47731,
          gleam: 0xffecab,
          ink: _ink,
          accent: 0x96412b,
          sheet: [0xfff5dc, 0xfcecc9, 0xeac582],
          night: false,
        ),
      );

  static const _ink = 0x123538, _second = 0x24494b;

  @override
  WordInk get words => const WordInk(
    ink: _ink,
    lit: 0xa23f18,
    glow: 0xfffbe6,
    glowAlpha: .85,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: _ink, second: _second, accent: 0x7a4a1c);
  @override
  (double, double) get coverRoom => (54, 404);
  @override
  (double, double) get ayahRoom => (66, 630);
  @override
  (double, double) get letterRoom => (66, 640);
  @override
  double get largest => 64;
  @override
  double get coverSize => 116;

  @override
  FilmNature get nature => around(NatureSound.harbour);

  /// The mosque, hills, bank and boats of the approved Friday card, in that
  /// card's own units.
  late final _harbour = borrow(
    M6Stage(const CardFilmSpec.pieces(CardWorld.jumuah, '01')),
  );

  /// How much larger the harbour is here, what sits at the left edge, and
  /// where its shore and the foot of the quay are.
  static const _zoom = 1.5, _left = 112.0, _shore = 321.0, _quay = 344.0;

  /// Height of the water's far edge: low enough, under the ayah, that no
  /// line of text ever touches the minaret.
  double get _water => mix(mix(676, 926, rise), 900, back);

  @override
  Future<void> prepareWorld() async {
    final h = _harbour;
    await h.bake('distance', box(42, 205, 460, 125), h.distance, 3);
    await h.bake('buildings', box(42, 130, 460, 232), h.mosque, 3);
    await h.bake('bank', box(0, 316, 540, 126), h.bank, 3.2);
    for (int k = 0; k < 2; k++) {
      await bake('ripples$k', box(-30, 0, 600, 330), () => _ripples(k));
    }
    await Future.wait([
      bakePixels(this, 'water', box(0, 0, 540, 330), 1, 23, _waterInk),
      bakePixels(this, 'haze', box(0, 0, 540, 300), .5, 23, _hazeInk),
    ]);
  }

  static final _depth = Ramp(const [
    (0, 0xffcb82),
    (.05, 0xf0c48b),
    (.13, 0x9cb9a4),
    (.28, 0x4a9a9c),
    (.52, 0x23808b),
    (.8, 0x12606f),
    (1, 0x0c4b5a),
  ]);
  static (Rgb, double) _waterInk(Noise n, double x, double y) {
    final f = y / 330;
    final v = n.fbm(x * .010 / (.35 + f), y * .055 / (.3 + f), 4) - .5;
    return (_depth.read(f) * (1 + v * .26), 1);
  }

  static (Rgb, double) _hazeInk(Noise n, double x, double y) {
    final on =
        smooth(.44, .78, n.fbm(x * .006 + 3, y * .020, 4)) *
        smooth(0, 90, y) *
        (1 - smooth(190, 300, y));
    return (Rgb.hex(0xfff7e2), .62 * on);
  }

  /// Brush strokes on the water, in two sheets that slide past each other.
  void _ripples(int sheet) {
    final r = Random(35 + sheet);
    for (int i = 0; i < 620; i++) {
      final f = pow(r.nextDouble(), 1.35).toDouble();
      final y = 1 + f * 326, x = -30 + r.nextDouble() * 600;
      final long = (2 + r.nextDouble() * 17) * mix(.55, 2.7, f);
      final lit = i % 5 < (sheet == 0 ? 3 : 2);
      line(
        x,
        y,
        x + long,
        y - .7,
        !lit
            ? 0x0a4458
            : f < .3
            ? 0xffeeb4
            : 0xbfe6d6,
        mix(.35, 1.5, f) * mix(.6, 1.2, r.nextDouble()),
        .07 + r.nextDouble() * (lit ? .26 : .22),
      );
    }
  }

  @override
  void paintWorld() {
    final water = _water;
    _sky(water);
    _clouds(water);
    _inHarbour(water, () => _harbour.layer('distance'));
    group(() {
      c.translate(0, water);
      layer('water');
      for (int k = 0; k < 2; k++) {
        group(() {
          c.translate(
            (k == 0 ? 7 : -9) * sin(t * (.55 + k * .2) + k * 2),
            .9 * sin(t * (1.25 + k * .3) + k),
          );
          layer('ripples$k');
        });
      }
    });
    _mirror(water);
    lightPath(_x(372), water, 300, 0xfff3b4);
    _birds(water);
    _inHarbour(water, () {
      _harbour
        ..layer('buildings')
        ..mast(352 - t * .30, 340 + sin(t * 1.55) * .8, .40)
        ..mast(447 - t * .72, 366 + sin(t * 1.35 + 1) * 1.1, .78);
    });
    _bank(300 * rise);
  }

  static double _x(double harbour) => (harbour - _left) * _zoom;

  void _inHarbour(double water, void Function() f) => group(() {
    c.translate(-_left * _zoom, water - _shore * _zoom);
    c.scale(_zoom);
    _harbour.begin(c, t);
    f();
  });

  /// A clear morning, pale enough for dark letters all the way up, and the
  /// sun that lifts off the hills.
  void _sky(double water) {
    int warm(int early, int late) => blend(early, late, life);
    rect(
      0,
      0,
      leafWidth,
      water + 4,
      grad(
        0,
        water - 860,
        0,
        water,
        [
          warm(0x7fbfc6, 0x8ccbd0),
          warm(0xa4d2cf, 0xb4dcd6),
          warm(0xd6e4cb, 0xe0ebd2),
          warm(0xfbe2ac, 0xfce8b8),
          warm(0xfcc484, 0xfcd092),
          warm(0xf29c64, 0xf8b47c),
        ],
        const [0, .28, .55, .78, .92, 1],
      ),
    );
    final x = _x(372), y = water - mix(58, 232, out(life));
    dot(
      x,
      y,
      300,
      radial(
        x,
        y,
        300,
        const [0xfffbdc, 0xffe9a6, 0xffd98f, 0xffd98f],
        const [.85, .38, .12, 0],
      ),
    );
    dot(x, y, 30, 0xfffbe2);
    group(() {
      c.translate(-t * 1.1, water - 420);
      layer('haze');
      place(1080, 0, -1, 0, () => layer('haze'), 1);
    });
  }

  void _clouds(double water) {
    // They step back while words lie over the sky.
    final clear = mix(1, .5, e(1.8, 3.4));
    const clouds = [
      (70.0, 330.0, 1.15),
      (455.0, 392.0, .95),
      (300.0, 236.0, .62),
      (520.0, 566.0, 1.2),
      (110.0, 640.0, .9),
    ];
    for (final (i, (x, high, size)) in clouds.indexed) {
      group(() {
        c.translate(
          x + (i.isEven ? 1 : -1) * t * (1.1 + i * .16),
          water - high,
        );
        c.scale(1.25);
        _harbour.begin(c, t);
        veil(
          box(-170, -70, 340, 110),
          (i > 2 ? .45 : .9) * clear,
          () => _harbour.mist(0, 0, size),
        );
      });
    }
  }

  /// The mosque in the water, broken by the ripples.
  void _mirror(double water) {
    final image = _harbour.layers['buildings']!;
    final area = _harbour.bounds['buildings']!;
    final k = image.width / area.width;
    final foot = water + (_quay - _shore) * _zoom;
    const rows = 62, row = 3.0, flat = .62;
    for (int i = 0; i < rows; i++) {
      final up = i * row, from = _quay - up - row;
      if (from < area.top) break;
      final sway =
          sin(i * .9 + t * 1.9) * (.6 + i * .085) +
          sin(i * .31 - t * 1.1) * (.4 + i * .05);
      c.drawImageRect(
        image,
        box(0, (from - area.top) * k, image.width.toDouble(), row * k),
        box(
          _x(area.left) + sway,
          foot + up * .92 * _zoom * flat,
          area.width * _zoom,
          row * _zoom * flat,
        ),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = color(0xffffff, .40 * (1 - i / rows)),
      );
    }
  }

  /// Tiny and far away, over the hills.
  void _birds(double water) {
    for (int j = 0; j < 3; j++) {
      final x = 470 - t * 7 + j * 19.0;
      final y = water - 196 + j * 8.0 + 7 * sin(t * .5 + j);
      final flap = -3.4 - 2.8 * sin(t * 3.4 + j * 1.7);
      path(
        Path()
          ..moveTo(x - 7, y + flap)
          ..quadraticBezierTo(x - 2.6, y + flap - .6, x, y)
          ..quadraticBezierTo(x + 3, y + flap, x + 6.4, y + flap - .6)
          ..quadraticBezierTo(x + 3, y + flap + .8, x, y + 1.3)
          ..quadraticBezierTo(x - 2.6, y + flap + .8, x - 7, y + flap),
        0x5b5450,
        0,
        .8,
      );
    }
  }

  /// Flowers on the near bank, closer to us than anything else.
  void _bank(double drop) {
    if (drop > 240) return;
    group(() {
      c.translate(270, 966 + drop);
      c.scale(1.72);
      c.translate(-270, -438);
      _harbour
        ..begin(c, t)
        ..layer('bank');
    });
  }
}
