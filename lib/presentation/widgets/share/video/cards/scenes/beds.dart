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
import 'small_plants.dart';

/// Increase and blessing: rain fills a channel, the water comes down between
/// the beds of a garden, and every bed it reaches begins to grow.
class BedsPage extends CardPage {
  BedsPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa67a38,
          gleam: 0xfff2c8,
          ink: 0x1d3a2c,
          accent: 0xa8441c,
          sheet: [0xf8f7e8, 0xdfead2, 0x93b98a],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x17362a,
    lit: 0xb0390f,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x35523f,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x18382b, second: 0x2c4836, accent: 0xa63f14);
  @override
  (double, double) get coverRoom => (50, 430);
  @override
  (double, double) get ayahRoom => (44, 590);
  @override
  (double, double) get letterRoom => (44, 590);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.rain);

  double get _down => mix(mix(0, 130, rise), 122, back);
  static const _horizon = 548.0, _k = 1090.0, _f = 420.0;
  Offset _g(double x, double z, [double h = 0]) =>
      p(286 + _f * x / z, _horizon + (_k - _f * h) / z);

  /// How far the water has come: 13 far away, 2 in front of us.
  double get _head => mix(12.6, 2.2, u(.2, duration * .74));
  double get _sun => e(duration * .30, duration * .86);

  static const _rows = [
    (10.9, 9.0),
    (8.2, 6.7),
    (6.05, 5.0),
    (4.45, 3.7),
    (3.28, 2.7),
  ];
  static const _sides = [(-5.6, -3.2), (-2.9, -.62), (.62, 2.9), (3.2, 5.6)];
  static const _kinds = [
    [11, 6, 5, 10],
    [4, 7, 11, 6],
    [10, 5, 4, 7],
    [6, 11, 7, 5],
    [7, 4, 6, 11], //
  ];

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -140, 560, 860), const [
        (0, 0x7fb8cf),
        (.28, 0xaed5da),
        (.52, 0xd9ebdc),
        (.70, 0xf7f0cf),
        (.84, 0xffe2ab),
        (1, 0xffcb95), //
      ], seed: 111),
      cloudBank(
        'rain',
        box(-60, -140, 1120, 720),
        seed: 14,
        light: 0xdfe8e8,
        mid: 0xb9cace,
        shade: 0x8aa2ac,
        cover: .40,
        size: .0052,
        stretch: 2.4,
        soft: .10,
        sun: (.4, .9),
        alpha: .94,
        where: _high,
      ),
      mountains(
        'hills',
        box(-10, 470, 560, 180),
        seed: 12,
        top: 566,
        peaks: const [
          Peak(120, 48, 120),
          Peak(420, 62, 130),
          Peak(280, 24, 70),
        ],
        light: 0xdfe0a2,
        mid: 0x9dbd8c,
        shade: 0x6f9f92,
        haze: 0xfbeec8,
        rough: 8,
        size: .013,
        sun: 1,
        hazeFrom: 20,
        hazeTo: 90,
      ),
      bake('land', box(-10, 520, 560, 560), _land, 2.2),
      bake('plants', SmallPlants.plantsArea, plantSheet, 1.6),
    ]);
  }

  static double _high(double x, double y) =>
      (1 - smooth(300, 560, y)) * (1 - smooth(820, 1050, x));

  void _quad(
    double x0,
    double x1,
    double z0,
    double z1,
    Object k, [
    double w = 0,
    double a = 1,
  ]) {
    final f = Path();
    for (final (i, q) in [
      _g(x0, z0),
      _g(x1, z0),
      _g(x1, z1),
      _g(x0, z1),
    ].indexed) {
      i == 0 ? f.moveTo(q.dx, q.dy) : f.lineTo(q.dx, q.dy);
    }
    path(f..close(), k, w, a);
  }

  void _land() {
    meadow(
      (x) => 566 - 8 * sin(x * .011 + 1),
      const [0xd6dc94, 0xa3c274, 0x7dac62],
      5,
      deep: 90,
      strokes: 500,
    );
    final r = Random(3);
    for (int i = 0; i < 26; i++) {
      final x = i * 22.0 - 8 + r.nextDouble() * 10;
      roundTree(
        x,
        584 + r.nextDouble() * 6,
        24 + r.nextDouble() * 22,
        dark: 0x4d8558,
        mid: 0x86b160,
        hi: 0xf1e694,
        seed: i,
        wide: 1.2,
        fruit: i % 3 == 0 ? 0xf08a2c : null,
        side: 1,
      );
    }
    for (final (x, h) in const [
      (58.0, 92.0),
      (74.0, 110.0),
      (90.0, 84.0),
      (468.0, 104.0),
      (486.0, 88.0),
    ]) {
      cypress(
        x,
        588,
        h,
        dark: 0x2d6a52,
        mid: 0x5f9a60,
        hi: 0xe4dd8c,
        seed: x.round(),
        side: 1,
      );
    }
    // A white house with a flat roof at the end of the garden.
    rect(214, 548, 62, 42, grad(214, 0, 276, 0, const [0xd9cdb4, 0xfff6e0]));
    rect(210, 543, 70, 6, 0xfffaf0);
    path('M 236 590 L 236 570 Q 245 558 254 570 L 254 590 Z', 0x2f7f86);
    rect(262, 560, 7, 10, 0x2f7f86);
    // Earth paths, then the beds.
    path(
      Path()
        ..moveTo(-10, 592)
        ..lineTo(550, 592)
        ..lineTo(550, 1080)
        ..lineTo(-10, 1080)
        ..close(),
      grad(0, 592, 0, 960, const [0xe9d3a2, 0xdcbb84, 0xc39a64]),
    );
    for (int i = 0; i < 700; i++) {
      final z = 2.3 + 10 * pow(r.nextDouble(), 1.4),
          x = (r.nextDouble() - .5) * 1.5 * z,
          q = _g(x, z);
      line(
        q.dx,
        q.dy,
        q.dx + (4 + r.nextDouble() * 12) * 3 / z,
        q.dy,
        i.isEven ? 0xfff0cc : 0x9c7443,
        .8 + 2 / z,
        .30,
      );
    }
    for (final (z0, z1) in _rows) {
      for (final (x0, x1) in _sides) {
        _quad(x0 - .06, x1 + .06, z0 + .10, z1 - .10, 0xb48a58);
        _quad(
          x0,
          x1,
          z0,
          z1,
          grad(0, _g(0, z0).dy, 0, _g(0, z1).dy, const [0x8f6a48, 0x74503a]),
        );
        for (int j = 1; j < 6; j++) {
          final z = mix(z0, z1, j / 6),
              a = _g(x0 + .05, z),
              b = _g(x1 - .05, z);
          line(a.dx, a.dy, b.dx, b.dy, 0x54382a, 5 / z, .7);
          line(a.dx, a.dy - 3 / z, b.dx, b.dy - 3 / z, 0xb68c62, 3 / z, .6);
        }
      }
    }
    // The empty channels, edged with stone.
    void ditch(double x0, double x1, double z0, double z1) {
      _quad(x0 - .07, x1 + .07, z0 + .07, z1 - .07, 0xf2e4c2);
      _quad(x0, x1, z0, z1, 0x9a7a54);
    }

    ditch(-.30, .30, 12.6, 1.8);
    for (final z in _across) {
      ditch(-6, -.28, z + .14, z - .14);
      ditch(.28, 6, z + .14, z - .14);
    }
    _quad(-.30, .30, 12.6, 1.8, 0x9a7a54);
  }

  static const _across = [11.6, 8.6, 6.36, 4.72, 3.49];

  /// Everything that grows, the farthest first.
  late final _green = memo(#green, () {
    final r = Random(4),
        out = <(double, double, int, double, double, double)>[];
    for (final (i, (z0, z1)) in _rows.indexed) {
      for (final (j, (x0, x1)) in _sides.indexed) {
        final kind = _kinds[i][j],
            big = kind == 7 || kind == 10,
            nz = big ? 2 : 4,
            nx = big ? 4 : 8;
        for (int a = 0; a < nz; a++) {
          for (int b = 0; b < nx; b++) {
            final x = mix(
                  x0 + .12,
                  x1 - .12,
                  (b + .5 + (r.nextDouble() - .5) * .5) / nx,
                ),
                z = mix(z0 - .06, z1 + .06, (a + .5) / nz);
            out.add((
              x,
              z,
              kind,
              .8 + r.nextDouble() * .35,
              x.abs() / 5.6 * 1.7 + r.nextDouble() * .8,
              r.nextDouble() * tau,
            ));
          }
        }
      }
    }
    return out..sort((a, b) => b.$2.compareTo(a.$2));
  });

  /// The time when the water passes the channel above a bed at [z].
  double _when(double z) {
    final at = _across.lastWhere((a) => a > z, orElse: () => _across.first);
    return .2 + (duration * .74 - .2) * (12.6 - at) / 10.4;
  }

  @override
  void paintWorld() {
    final down = _down, sun = _sun, head = _head;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    // It rises from behind the hill as the rain goes.
    final sunY = mix(556, 474, sun) + down * .8;
    dot(
      404,
      sunY,
      330,
      radial(
        404,
        sunY,
        330,
        const [0xfff6d6, 0xffe2a8, 0xffe2a8],
        [.25 + .6 * sun, .08 + .2 * sun, 0],
      ),
    );
    beams(404, sunY, 700, 0xfffbe6, .17 * sun, seed: 8);
    dot(404, sunY, 27, 0xfffef4);
    group(() {
      c.translate(-t * 3 - 460 * sun, down * .5);
      layer('rain', 1 - .45 * sun);
    });
    group(() {
      c.translate(0, down * .9);
      layer('hills');
    });
    group(() {
      c.translate(0, down);
      layer('land');
      // The water: down the middle, and out to the sides as it passes.
      const water = [0xe3f4ee, 0x8ccbd0, 0x3f97ab];
      _quad(-.27, .27, 12.6, head, grad(0, _g(0, 12.6).dy, 0, 960, water));
      final tip = _g(0, head);
      oval(tip.dx, tip.dy, _f * .27 / head, 60 / head, 0x8ccbd0);
      oval(
        tip.dx,
        tip.dy + 14 / head,
        _f * .2 / head,
        26 / head,
        0xf4fdfb,
        0,
        .8,
      );
      final s = Strokes(), r = Random(6);
      for (final z in _across) {
        final far = clamp((z - head) / .85 * .9) * 5.7;
        if (far <= 0) continue;
        for (final side in const [-1.0, 1.0]) {
          _quad(
            side * .25,
            side * (.25 + far),
            z + .11,
            z - .11,
            grad(0, _g(0, z + .1).dy, 0, _g(0, z - .1).dy, const [
              0xcdeae6,
              0x5fb0bd,
            ]),
          );
          // Glints on it, none of them ahead of it.
          for (int i = 0; i < 12; i++) {
            final x = (r.nextDouble() + t * .12) % 1 * far,
                q = _g(side * (.25 + x), z + (r.nextDouble() - .5) * .16);
            s.line(
              q.dx,
              q.dy,
              q.dx + side * min(34, _f * (far - x)) / z,
              q.dy,
              0xffffff,
              6 / z,
              .55 * smooth(0, .1, far - x) * smooth(0, .06, x),
            );
          }
        }
      }
      for (int i = 0; i < 120; i++) {
        final v = (r.nextDouble() + t * .10) % 1, z = 12.6 / (1 + v * 5.2);
        if (z < head) continue;
        final q = _g((r.nextDouble() - .5) * .44, z),
            q2 = _g((r.nextDouble() - .5) * .44, z - .10 * z / 4);
        s.line(
          q.dx,
          q.dy,
          q.dx + (q2.dx - q.dx) * .15,
          q2.dy,
          i % 4 == 0 ? 0x2a7f96 : 0xffffff,
          5 / z + .4,
          .5,
        );
      }
      s.paint(this);
      // A sprout stands everywhere from the start. Once it has water, the
      // plant comes up in it, from nothing.
      final all = <(double, double, double, int, double)>[];
      for (final (x, z, kind, size, late, phase) in _green) {
        final from = _when(z) + late,
            g = _grown(u(from, from + 3.4)),
            q = _g(x, z);
        final high =
            plantMetres[kind] *
            size *
            _f /
            z *
            (kind == 10
                ? .72
                : kind == 7
                ? .78
                : .95);
        if (q.dx < -40 || q.dx > 580) continue;
        final wind = .05 * sin(t * 1.3 + x + z) + .02 * sin(t * 3 + phase),
            sprout =
                mix(.10, .24, smooth(0, .16, g)) * (1 - smooth(.35, .6, g));
        if (sprout > .002) {
          all.add((q.dx, q.dy, high * sprout, 1, wind * sprout));
        }
        if (g > .002) all.add((q.dx, q.dy, high * g, kind, wind * g));
      }
      plantsAt(all);
    });
    // Rain, less and less of it.
    final r = Random(40), s = Strokes();
    for (int i = 0; i < 150; i++) {
      final v = 1.0 + r.nextDouble() * .5,
          f = (r.nextDouble() + t * v) % 1,
          x = r.nextDouble() * 620 - 40,
          began = t - f / v;
      if (i / 150 >= 1 - e(duration * .22, duration * .60, began)) continue;
      s.line(
        x - f * 40,
        f * 1020 - 50,
        x - f * 40 - 2.4,
        f * 1020 - 16,
        0xf4fbfb,
        1.2,
        .34,
      );
    }
    s.paint(this);
  }

  static double _grown(double x) => 1 - pow(1 - x, 2.4).toDouble();
}
