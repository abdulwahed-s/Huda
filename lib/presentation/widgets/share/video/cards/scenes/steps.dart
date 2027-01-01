import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/ground.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'small_plants.dart';

/// The whole Quran: stone steps up a flowering hill. We climb them with the
/// voice, step by step, and when we reach the top the world opens behind it:
/// a sea of clouds, far summits and the morning sun.
class StepsPage extends CardPage {
  StepsPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa07a3a,
          gleam: 0xfff1c4,
          ink: 0x173a3c,
          accent: 0x9a4518,
          sheet: [0xf6f8ea, 0xd9e8d6, 0x8db8a4],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x113537,
    lit: 0xa83c10,
    glow: 0xffffff,
    glowAlpha: .88,
    second: 0x2d4d4c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x133739, second: 0x365553, accent: 0x9d4314);
  @override
  (double, double) get coverRoom => (50, 430);
  @override
  (double, double) get ayahRoom => (44, 590);
  @override
  (double, double) get letterRoom => (36, 596);
  @override
  double get coverSize => 104;

  @override
  FilmNature get nature => around(NatureSound.height);

  double get _down => mix(mix(0, 122, rise), 114, back);

  // ------------------------------------------------------------- the climb

  static const _focal = 330.0,
      _eye = 1.6,
      _level = 582.0,
      _riser = .155,
      _tread = .39;
  static const _slope = _riser / _tread, _top = 42 * _tread;

  /// How far we stand from the top, in metres.
  double get _s {
    final f = u(.4, (recited ? letter : duration * .8) + 2.6);
    return _top - mix(13.2, 2.15, f + .055 * sin(f * tau * .5) * (1 - f));
  }

  /// The way winds a little.
  static double _bend(double z) => 1.05 * sin(z * .46 + .5);

  /// The screen place of a point [x] to the side of the way, [h] above the
  /// slope and [z] along it.
  Offset? _at(double x, double z, [double h = 0]) {
    final s = _s, far = z - s;
    if (far < .35) return null;
    return p(
      270 + _focal * (x + _bend(z) - _bend(s)) / far,
      _level + _focal * (_eye - far * _slope - h) / far,
    );
  }

  static double _rim(double x) => _top - .030 * x * x - .30 * sin(x * .55 + 1);

  // ------------------------------------------------------------- the plants

  /// (z, x, kind, size, phase) for every step, the farthest first.
  late final _plants = memo(#plants, () {
    final r = Random(8), out = <(double, double, int, double, double)>[];
    void put(double x, double z, int k, double size) =>
        out.add((z, x, k, size, r.nextDouble() * tau));
    for (int i = 0; i < 1500; i++) {
      final side = i.isEven ? 1.0 : -1.0,
          x = side * (.98 + pow(r.nextDouble(), 1.9) * 8.4),
          z = .4 + r.nextDouble() * (_top + .1);
      if (z > _rim(x) - .02) continue;
      final near = x.abs() < 2.4, q = r.nextDouble();
      final k = q < (near ? .50 : .74)
          ? r.nextInt(4)
          : const [4, 5, 6, 11, 4, 5, 11, 6][r.nextInt(8)];
      put(x, z, k, .78 + r.nextDouble() * .5);
    }
    for (int i = 0; i < 46; i++) {
      final side = r.nextBool() ? 1.0 : -1.0,
          x = side * (1.9 + r.nextDouble() * 5),
          z = 1 + r.nextDouble() * (_top - 1.6);
      if (z > _rim(x) - .2) continue;
      put(
        x,
        z,
        const [7, 8, 7, 8, 10][r.nextInt(5)],
        .8 + r.nextDouble() * .35,
      );
    }
    for (int i = 0; i < 15; i++) {
      final side = i.isEven ? 1.0 : -1.0,
          x = side * (3.5 + r.nextDouble() * 4.2),
          z = 2.5 + i * 1.0;
      if (z > _rim(x) - .1) continue;
      put(x, z, 9, .8 + r.nextDouble() * .3);
    }
    out.sort((a, b) => b.$1.compareTo(a.$1));
    final beside = List.generate(
      43,
      (_) => <(double, double, int, double, double)>[],
    );
    for (final one in out) {
      beside[(one.$1 / _tread).floor().clamp(0, 42)].add(one);
    }
    return beside;
  });

  /// What grows beside step [i].
  void _grow(int i) {
    final s = _s, all = <(double, double, double, int, double)>[];
    for (final (z, x, kind, size, phase) in _plants[i]) {
      final far = z - s;
      final foot = _at(x, z);
      if (foot == null) continue;
      final high = plantMetres[kind] * size * _focal / far;
      if (foot.dx < -high || foot.dx > 540 + high || foot.dy - high > 970) {
        continue;
      }
      final wind = kind == 8
          ? 0.0
          : (.050 * sin(t * 1.3 + x * .8 + z * .5) +
                    .022 * sin(t * 2.9 + phase)) *
                (kind == 9 ? .3 : 1);
      all.add((foot.dx, foot.dy, high, kind, wind));
    }
    plantsAt(all);
  }

  // ------------------------------------------------------------- the world

  static double _streaks(double x, double y) =>
      smooth(60, 230, y) * (1 - smooth(470, 560, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -140, 560, 900), const [
        (0, 0x84bfd0),
        (.26, 0xaed8d8),
        (.48, 0xdcecd8),
        (.62, 0xfbf0cd),
        (.74, 0xffdfa6),
        (.83, 0xffc88c),
        (1, 0xf6a97c), //
      ], seed: 101),
      cloudBank(
        'streaks',
        box(-120, 40, 820, 540),
        seed: 21,
        light: 0xffffff,
        mid: 0xfff2dc,
        shade: 0xd6dcd8,
        cover: .59,
        size: .0078,
        stretch: 5.4,
        soft: .08,
        sun: (.2, .9),
        alpha: .7,
        where: _streaks,
      ),
      _clouds(0, box(-60, 530, 700, 120), 74, 480, 1.5),
      _clouds(1, box(-110, 540, 820, 330), 26, 88, 1.2),
      mountains(
        'summit',
        box(-10, 440, 560, 220),
        seed: 66,
        top: 700,
        peaks: const [
          Peak(112, 176, 66, 1.3),
          Peak(452, 214, 78, 1.3),
          Peak(196, 120, 40, 1.4),
        ],
        light: 0xffd8a8,
        mid: 0xb7a4a8,
        shade: 0x6f7d9c,
        haze: 0xffe2b4,
        rough: 26,
        size: .022,
        sun: 1,
        hazeFrom: 90,
        hazeTo: 180,
        snow: 62,
        snowLight: 0xfff6e2,
        snowShade: 0xb8c4dc,
      ),
      bake('plants', SmallPlants.plantsArea, plantSheet, 1.7),
      bake('lamp', box(-24, -96, 48, 100), _lamp, 3),
    ]);
  }

  Future<void> _clouds(
    int i,
    Rect area,
    double near,
    double far,
    double scale,
  ) => deck(
    'cloud$i',
    area,
    _heaps(near, far),
    eye: 13.4,
    horizon: _level + 4,
    focal: 560,
    near: near,
    far: far,
    scale: scale,
  );

  static Ground Function() _heaps(double near, double far) => () {
    final n = Noise(11), air = Rgb.hex(0xffe6c0);
    final light = Rgb.hex(0xfffef6),
        mid = Rgb.hex(0xf6e2d2),
        shade = Rgb.hex(0x93a9c6);
    double puffs(double x, double z) {
      double v = 0, a = 1, w = 0, px = x * .058 + 3, pz = z * .046 + 9;
      for (int o = 0; o < 6; o++) {
        final b = (2 * n.at(px, pz) - 1).abs();
        v += a * (o == 0 ? sqrt(b + .02) : b);
        w += a;
        a *= .5;
        final q = 1.62 * px + 1.22 * pz;
        pz = -1.22 * px + 1.62 * pz;
        px = q + 5.3;
      }
      return v / w;
    }

    return Ground(
      (x, z) =>
          11.5 * puffs(x, z) -
          9 * pow(smooth(mix(near, far, .62), far, z), 2) -
          2.2 * smooth(near * 1.14, near, z),
      (at) {
        final key = clamp(at.nz * .78 + at.ny * .44 - at.nx * .1),
            sky = clamp(at.ny * .75 + .25),
            deep = smooth(1.5, 7.5, at.h);
        final v = clamp(
          .12 + .38 * sky * deep + .70 * pow(key, 1.3) * (.35 + .65 * deep),
        );
        return shade
            .mix(mid, smooth(0, .46, v))
            .mix(light, smooth(.40, .86, v))
            .mix(air, .7 * (1 - exp(-at.z / 170)));
      },
    );
  };

  /// A small lamp of stone and brass beside the way.
  void _lamp() {
    path(
      'M -9 2 L -6 -48 L 6 -48 L 9 2 Z',
      grad(-9, 0, 9, 0, const [0x9a8d70, 0xe2d3ac, 0xfff2d0]),
    );
    rect(-9, -52, 18, 5, 0xf2e3bd);
    rect(
      -8,
      -76,
      16,
      24,
      radial(0, -62, 16, const [0xfffbe0, 0xffd98a, 0xeba54a]),
    );
    for (final x in const [-8.0, 0.0, 8.0]) {
      line(x, -76, x, -52, 0x5b4632, 1.6);
    }
    path(
      'M -11 -76 L 0 -90 L 11 -76 Z',
      grad(-11, 0, 11, 0, const [0x6d5238, 0xc99a56]),
    );
    dot(0, -91, 2.2, 0xe8bd74);
  }

  void _hill() {
    // From the rim down to us.
    final land = Path(), rim = <Offset>[];
    for (double x = -13; x <= 13.01; x += .5) {
      final z = _rim(x), q = _at(x, z);
      if (q != null) rim.add(q);
    }
    if (rim.isEmpty) return;
    land.moveTo(-20, 1000);
    land.lineTo(
      -20,
      rim.first.dx > -20
          ? rim.first.dy + (rim.first.dx + 20) * .3
          : rim.first.dy,
    );
    for (final q in rim) {
      land.lineTo(q.dx, q.dy);
    }
    land
      ..lineTo(
        560,
        rim.last.dx < 560
            ? rim.last.dy + (560 - rim.last.dx) * .3
            : rim.last.dy,
      )
      ..lineTo(560, 1000)
      ..close();
    final crest = _at(0, _rim(0))!.dy;
    path(
      land,
      grad(
        0,
        crest - 4,
        0,
        max(crest + 60, 960),
        const [0xf3eca4, 0xb9d078, 0x74ae5a, 0x3b8150],
        const [0, .16, .5, 1],
      ),
    );
    path(land, 0xfffbd6, 1.4, .8);
  }

  /// Step [i]; a nearer one is painted over it and over what grows beside it.
  void _stair(int i) {
    const half = .92;
    final s = _s;
    {
      final z0 = i * _tread, z1 = z0 + _tread;
      // Heights over the slope: the slope itself passes through the front
      // edges of the steps.
      final a = _at(-half, z0),
          b = _at(half, z0),
          a1 = _at(-half, z0, _riser),
          b1 = _at(half, z0, _riser);
      final a2 = _at(-half, z1), b2 = _at(half, z1);
      if (a == null ||
          b == null ||
          a1 == null ||
          b1 == null ||
          a2 == null ||
          b2 == null) {
        return;
      }
      final far = z0 - s, haze = clamp((far - 2) / 11) * .55;
      int k(int v) => blend(v, 0xffeec0, haze);
      final r = Random(i);
      // The tread, when we look down on it.
      if (a2.dy < a1.dy) {
        path(
          Path()
            ..moveTo(a1.dx, a1.dy)
            ..lineTo(b1.dx, b1.dy)
            ..lineTo(b2.dx, b2.dy)
            ..lineTo(a2.dx, a2.dy)
            ..close(),
          grad(0, a2.dy, 0, a1.dy + .1, [k(0xfff9df), k(0xf1e2b8)]),
        );
        for (int j = 0; j < 7; j++) {
          final v = .15 + .75 * r.nextDouble(),
              u0 = r.nextDouble() * .9,
              w = .04 + r.nextDouble() * .14,
              y = mix(a2.dy, a1.dy, v);
          final x0 = mix(a2.dx, a1.dx, v), x1 = mix(b2.dx, b1.dx, v);
          line(
            mix(x0, x1, u0),
            y,
            mix(x0, x1, min(1, u0 + w)),
            y,
            j.isEven ? 0xffffff : 0xb99f70,
            _focal / far * .006,
            .4 * (1 - haze),
          );
        }
      }
      final face = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(b1.dx, b1.dy)
        ..lineTo(a1.dx, a1.dy)
        ..close();
      path(face, grad(0, a1.dy, 0, a.dy + .1, [k(0xd6bf90), k(0xa38b66)]));
      for (int j = 0; j < 3; j++) {
        final x = mix(a.dx, b.dx, .15 + .7 * r.nextDouble());
        line(
          x,
          a1.dy,
          x,
          a.dy,
          k(0x7d6a4c),
          _focal / far * .006,
          .5 * (1 - haze),
        );
      }
      line(
        a1.dx,
        a1.dy,
        b1.dx,
        b1.dy,
        k(0xfffdf0),
        max(.8, _focal / far * .013),
        .95,
      );
      if (r.nextInt(4) == 0) {
        final q = _at(
          (r.nextDouble() * 1.6 - .8) * half,
          z0 + _tread * .5,
          _riser * .5,
        );
        if (q != null) {
          oval(
            q.dx,
            q.dy,
            _focal / far * .018,
            _focal / far * .009,
            i.isEven ? 0xf587a2 : 0xffd45c,
          );
        }
      }
    }
  }

  static const _veils = [3.2, 3.7, 4.3, 4.9, 5.6, 6.4, 7.3, 8.3, 9.5, 11.0];

  /// Warm air over the far part of the hill.
  void _air(double far, double a) {
    final s = _s,
        top = _at(0, _top)!.dy - 26,
        low = _level + _focal * (_eye / far - _slope);
    a *= smooth(.8, 1.4, (_top - s) / far);
    if (a <= 0 || low <= top) return;
    rect(
      -10,
      top,
      560,
      low - top,
      grad(
        0,
        top,
        0,
        low,
        const [0xfff0c0, 0xfff0c0, 0xffeab4, 0xffeab4],
        const [0, .28, .5, 1],
        [0, a, a * .7, 0],
      ),
    );
  }

  void _lamps(double from, double to) {
    final s = _s;
    for (final z in const [_top - .22, _top - 5.4, _top - 10.4]) {
      final far = z - s;
      if (far <= from || far > to) continue;
      for (final side in const [-1.0, 1.0]) {
        final q = _at(side * 1.18, z);
        if (q == null) continue;
        final m = _focal / far * .72 / 92,
            v = .92 + .08 * sin(t * 2.2 + side + z);
        place(q.dx, q.dy, m, 0, () => layer('lamp'));
        dot(
          q.dx,
          q.dy - 64 * m,
          70 * m,
          radial(
            q.dx,
            q.dy - 64 * m,
            70 * m,
            const [0xffe5a0, 0xffc870],
            [.55 * v, 0],
          ),
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down, near = u(.4, letter + 2.6);
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      group(() {
        c.translate(-t * 1.6, 0);
        layer('streaks');
      });
    });
    group(() {
      c.translate(0, down);
      // The view behind the hill was there all the time.
      final sunY = _level - 16 - 26 * near;
      beams(284, sunY, 760, 0xfff6cf, .16, seed: 3);
      sunOrb(284, sunY, 31, core: 0xfffeee, halo: 0xffe19a, glow: .95);
      rect(
        -10,
        _level + 6,
        560,
        420,
        grad(0, _level, 0, _level + 300, const [0xffe6c4, 0xdcd3d0, 0xa9b9d0]),
      );
      group(() {
        c.translate(-20 - t * .6, 0);
        layer('cloud0');
      });
      layer('summit');
      group(() {
        c.translate(-10 - t * 1.5, 0);
        layer('cloud1');
      });
      dot(
        284,
        _level + 20,
        300,
        radial(284, _level + 20, 300, const [0xfff0c4, 0xffdca0], [.42, 0]),
      );
      farBirds(
        390 - t * 3,
        470 + 26 * near,
        k: 0x4a5a5c,
        count: 5,
        z: .7,
        a: .7 * smooth(.45, .75, near),
      );
      _hill();
      final s = _s, first = ((s + .35) / _tread).floor().clamp(0, 42);
      for (int i = 42; i >= first; i--) {
        final far = i * _tread - s;
        if (i < 42) _stair(i);
        _lamps(far, far + _tread);
        _grow(i);
        // Thin veils of air, so that what comes nearer clears little by little.
        for (final at in _veils) {
          if (far >= at && far - _tread < at) _air(at, .11);
        }
      }
    });
  }
}
