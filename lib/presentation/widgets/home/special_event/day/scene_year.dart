import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/cards/card_world.dart';
import 'package:huda/presentation/widgets/share/video/cards/m9/m9.dart';
import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'day_life.dart';
import 'day_scene.dart';

/// Hajj's days, the white days, the evening before a fast, a new sacred
/// month and Ashura.
DayPanorama yearDay(DayKind kind) => switch (kind) {
  DayKind.arafah || DayKind.adha || DayKind.firstTen || DayKind.tashreeq => HajjDay(kind),
  DayKind.whiteDays => WhiteDay(),
  DayKind.fast => FastEve(),
  DayKind.ashura => AshuraDay(),
  _ => MonthDay(),
};

class HajjDay extends M9Stage with DayPanorama {
  HajjDay(this.kind) : super(daySpec(CardWorld.hajj, '10'));
  final DayKind kind;

  bool get hill => kind == DayKind.arafah;
  bool get dawn => kind == DayKind.firstTen;
  bool get dusk => kind == DayKind.tashreeq;
  double get dx => wide ? W * .72 - 288 : W - 398;
  double get sunX => hill ? dx + (wide ? 130 : 232) : wide ? W * .66 : W * .66;
  double get sunY => (hill ? (wide ? 188 : 158) : dawn ? 236 : 196) + 60 * (1 - s(rise));

  @override
  Offset get source => Offset(sunX, 244);

  List<int> get low => dawn
      ? const [0x3a4f86, 0x9a7ba6, 0xf4a98e, 0xffe0a6]
      : dusk
      ? const [0x24336e, 0x4a4a8c, 0x8a6a9a, 0xe0a08c]
      : hill
      ? const [0x567591, 0xe09a86, 0xffbf73, 0xffefbc]
      : const [0x4f9fb2, 0xa8d2c4, 0xffe0a0, 0xffc480];

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(low, horizon: 292, from: .3);
      if (dawn) stars(230, .9);
      if (dusk) stars(250, 1.6);
      grain(150, 280, 0xffeec0, .5, .12);
      dayShade();
    });
    await sheetLayer('range', () {
      final k = dawn
          ? [0x8f7297, 0x6a5684, 0x45406c]
          : dusk
          ? [0x5a5586, 0x40406f, 0x2a2c54]
          : hill
          ? [0xd58276, 0x995370, 0x643655]
          : [0xd9a07c, 0xb0736c, 0x7d5062];
      for (int j = 0; j < 3; j++) {
        dayRange(246 + 17.0 * j, k[j], k.last, 31 + j * 7, 42 - j * 9.0);
      }
    }, null, .62);
    await sheetLayer('plain', () {
      rect(-20, 280, W + 40, 166, grad(0, 280, 0, 419, dawn
          ? [0xe0a079, 0xf2c79a, 0xb77a62, 0x6b3f44]
          : dusk ? [0x8a6a76, 0xa07c78, 0x5c4560, 0x2c2442]
          : [0xeea45d, 0xffdd97, 0xd6894c, 0x853f31]));
      final r = Random(91);
      // The tents of Mina fill the plain, larger as they come nearer.
      final rows = hill ? 5 : dawn ? 0 : 8;
      for (int j = 0; j < rows; j++) {
        final y = 284 + j * (hill ? 7.0 : 7.5 + j * 1.9);
        for (double x = -16; x < W + 20; x += (8 + j * (hill ? 3 : 4.6))) {
          if (!hill && r.nextDouble() < .06) continue;
          tent(x + rand(r, -3, 3), y + 3 * sin(x * .042) + rand(r, -1, 1), .36 + (hill ? .15 : .2) * j, dusk);
        }
      }
      for (int i = 0; i < W * .12; i++) {
        final x = rand(r, 0, W);
        tree(x, 301 + sin(x * .04) * 7 + rand(r, -4, 8), rand(r, 7, 14), 0x573746, 0xb69545, wide: .6, seed: i);
      }
    }, null, .72);
    if (hill) {
      await bake('hill', const Rect.fromLTRB(70, 180, 540, 446), () {
        arafah();
      }, day.px);
    }
    if (kind == DayKind.adha) {
      // Whole pixels, so no flower takes in the edge of the next.
      await bake('flowers', const Rect.fromLTWH(0, 0, 15 * _cell, _cell), () {
        for (int i = 0; i < 15; i++) {
          place((i + .5) * _cell, _cell / 2, 1, 0, () => _flower(i, 1));
        }
      }, (day.px * _cell).ceil() / _cell);
    }
    await sheetLayer('near', () {
      final f = Path()..moveTo(-24, hill ? 356 : 408);
      final y0 = hill ? 340.0 : 408.0;
      for (double x = -24; x <= W + 24; x += 6) {
        f.lineTo(x, y0 + (hill ? 14 : 7) * sin(x * .012 + 1.4) + 3 * sin(x * .05));
      }
      f..lineTo(W + 24, 446)..lineTo(-24, 446)..close();
      path(f, grad(0, y0 - 14, 0, 440, dawn ? [0xb87a66, 0xd59a78, 0x7c4a4c] : dusk ? [0x5c4560, 0x7a5c6a, 0x2a2240] : [0xeb985e, 0xffda91, 0xda6c38]));
      stipple(f, 0x823236, (W * 1.6).round(), 55, lines: true);
      final r = Random(32);
      final n = (W * .16).round();
      for (int i = 0; i < n; i++) {
        final q = i / n, x = q * W;
        final edge = pw(max(0.0, (q - .55) / .45), 1.6).toDouble();
        boulder(x + rand(r, -9, 9), 438 - 26 * edge + rand(r, -4, 10), rand(r, .5, 1.1) + edge * 1.1, dusk ? 0x5c2a34 : 0x7e3630, i);
      }
      for (int i = 0; i < (wide ? 26 : 9); i++) {
        final x = wide ? W * (.52 + .48 * i / 26) : W - 150 + i * 17.0;
        final lift = 22 * pw(max(0.0, (x / W - .55) / .45), 1.4);
        for (int j = -3; j < 4; j++) {
          leaf(x, 430 - lift, rand(r, 13, 30), j * .39, green: 0x4a3025, tip: 0xaaa750, width: .53);
        }
        if (i % 2 == 0) bloom(x + 4, 412 - lift, 7 + 2.0 * (i % 3), i * .8, second: i % 4 == 0);
      }
      calmLand(250, .58);
    });
  }

  void dayRange(double floor, int k, int shadow, int seed, double amp) {
    final r = Random(seed);
    final ph = seed * .7;
    double ridge(double x) => floor - amp * (.55 * sin(x * .009 + ph) + .5 * sin(x * .021 + ph * 2)) + sin(x * .088 + ph) * 5 + sin(x * .31 + ph) * 1.4;
    final f = Path()..moveTo(-24, 450);
    for (double x = -24; x <= W + 24; x += 2) {
      f.lineTo(x, ridge(x) + rand(r, -1, 1));
    }
    f..lineTo(W + 24, 450)..close();
    path(f, grad(0, floor - 43, 0, floor + 40, [k, blend(k, light, .42)]));
    mask(f, () {
      for (int i = 0; i < W * .24; i++) {
        final x = rand(r, -10, W + 10), y = ridge(x);
        place(x, y, rand(r, .38, 1.4), rand(r, -.28, .28), () {
          path('M 0 -7 L 2 5 L 19 29 L 9 22 L 14 32 L 0 12 L -4 15 Z', shadow, 0, rand(r, .05, .26));
          line(1, 6, 10, 20, gleam, .7, .24);
        });
      }
    });
  }

  void tent(double x, double y, double z, bool lit) {
    place(x, y, z, 0, () {
      if (lit) {
        // Light through the cloth, and on the sand before the door.
        glowAt(0, 2, 26, [0xffb85c, 0xff9a4a, 0xff9a4a], [.5, .16, 0]);
        oval(-2, 9, 11, 3, 0xffc873, 0, .4);
        path('M -10 0 L 0 -8 L 10 0 L 9 7 L -9 7 Z', grad(0, -8, 0, 7, [0xe9a765, 0xffd98a, 0xfff2c0]));
        path('M 0 -8 L 10 0 L 9 7 L 3 7 L 4 1 Z', 0xb8653f, 0, .55);
        path('M -5 7 L -2 0 L 1 7 Z', 0xfffbe0);
        line(-10, 0, 10, 0, 0x8c4a3a, .6);
        return;
      }
      oval(2, 6, 11, 3, 0x822e36, 0, .4);
      path('M -10 0 L 0 -8 L 10 0 L 9 7 L -9 7 Z', 0xfffaea);
      path('M 0 -8 L 10 0 L 9 7 L 3 7 L 4 1 Z', 0xd3a792);
      line(-10, 0, 10, 0, 0xbd8c76, .53);
      line(0, -8, 0, -11, bronze, .8);
    });
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final k = dawn ? .7 : 1.0, sx = sunX - cam * .35;
    if (dusk || dawn) twinkle(wide ? 44 : 24, W * .32, roof + 12, W, dawn ? 150 : 236, seed: 31);
    if (dusk) {
      final my = (wide ? 112.0 : 132.0) + 40 * (1 - s(rise)), live = 1 + .14 * sin(t * .8);
      glowAt(sx, my, 130 * live, [0xfefbea, 0xb9c8ff, 0x8a8ae0], [.42 * live, .12, 0]);
      hush();
      falling(every: 10, y1: 170);
      moon(sx, my, 22, .82, false);
    } else {
      final live = 1 + .14 * sin(t * .85);
      rays(sx, sunY, wide ? 430 : 310, dawn ? 0xffe4c0 : 0xfff2b8, dawn ? .26 : .36, n: 13);
      glowAt(sx, sunY, (wide ? 300 : 200) * (.94 + .06 * live), [0xfff0b8, 0xffcb7e, 0xffba70], [.6 * k * live, .2 * k * live, 0]);
      glowAt(sx, sunY, 90 * live, [light, 0xffe282, 0xffba70], [.9, .3 * live, 0]);
      hush();
      dot(sx, sunY, 23, grad(sx, sunY - 23, sx, sunY + 23, [0xffffe7, 0xffed94]));
    }
    if (dawn) {
      // The new month's crescent above the first light.
      final mx = wide ? W * .845 : W * .84, my = wide ? 84.0 : 108.0;
      final moon = Path.combine(PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: p(mx, my), radius: 15)),
        Path()..addOval(Rect.fromCircle(center: p(mx + 5, my - 5), radius: 14.6)));
      glowAt(mx, my, 50, [0xfff0c8, 0xfff0c8], [.3 * rise, 0]);
      path(moon, 0xfff3d2);
    }
    sail(wide ? 7 : 4, 142, 212, 1.05, (x, y, z) => place(x, y, z, -.04, () {
      path('M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z',
        grad(0, -14, 0, 3, dawn ? [0xd7a3b4, 0xffd2ae] : dusk ? [0x6a5f96, 0xc79aa8] : [0xffd9a8, 0xfffbe0]), 0, .6);
      path('M -59 0 Q -41 4 32 0 M -21 6 L 57 2', light, .97, .5);
    }), speed: 9);
    at(.12, () => layer('range'));
    // The breeze goes through the tents and the trees of the plain.
    at(.3, () => bend('plain', (x, y) {
      final h = clamp((y - 280) / 90);
      return Offset((1.4 + 2.6 * h) * wind(x * 2.6 + y * .8), .8 * h * sin(t * 2.1 + x * .09));
    }, step: 15));
    if (!dusk && !dawn) flock(hill ? (wide ? 176 : 112) : (wide ? 150 : 120), 0x6a4048, every: 22);
    if (dusk) {
      // Families still awake: the tents' lamps rise and fall.
      at(.3, () {
        for (int i = 0; i < W * .13; i++) {
          final x = W * ((i * .6180) % 1), h = (i * .3819) % 1, y = 292 + 112 * h;
          if (x < day.textEnd && y < day.textMid + day.textTall) continue;
          final q = pw(.5 + .5 * sin(t * (.9 + .2 * (i % 4)) + i * 2.4), 2);
          glowAt(x, y, 15 + 17 * h, [0xffe3a0, 0xff9a4a, 0xff9a4a], [.75 * q * rise, .2 * q * rise, 0]);
        }
      });
    }
    if (hill) {
      at(.4, () {
        c.translate(dx, 0);
        c.clipPath(d('M 100 346 L 136 316 L 167 306 L 190 288 L 215 277 L 234 258 L 262 240 L 268 226 L 276 190 L 298 190 L 306 226 L 356 260 L 382 284 L 416 296 L 480 346 L 480 372 L 100 372 Z'));
        layer('hill');
      });
    }
    if (!dusk) shades(hill ? 256 : 284, 420, a: dawn ? .16 : .26, k: dawn ? 0x3a2350 : 0x6a2f3a, speed: hill ? 34 : 21);
    if (hill) at(.7, () => veils(322, 424, 0xfff0c8));
    at(.95, () => sway('near', root: 434, tall: 34, amount: 7, step: 11));
    if (kind == DayKind.adha) _pennants();
    if (dawn) at(.7, _tenLamps);
    // Sand lifts and runs in the wind.
    for (int i = 0; i < (wide ? 170 : 70); i++) {
      final v = .6 + .7 * ((i * .43) % 1), q = (t * v * 52 / (W * .8) + i * .618) % 1, h = (i * .3819) % 1;
      final x = W * (.24 + .8 * q), y = mix(hill ? 356 : 322, 432, h) + 5 * sin(q * 14 + i) - 9 * q;
      line(x, y, x + 8 + 26 * h, y - 1.4, dusk ? 0xd9b7a4 : 0xfff3cf, .6 + .8 * h, .62 * sin(pi * q) * rise);
    }
  }

  /// Ten lamps on the road to the horizon, one more lit each day.
  void _tenLamps() {
    double q(int i) => i / 9;
    Offset at(int i) {
      final k = q(i);
      final far = p(sunX + (wide ? 10 : -34), 293), near = p(W - (wide ? 170 : 36), 420);
      final bow = (wide ? 150 : 74) * sin(pi * k) * (1 - .35 * k);
      return p(mix(far.dx, near.dx, pw(k, 1.15)) - bow, mix(far.dy, near.dy, pw(k, 1.2)));
    }
    // The road.
    final left = <Offset>[], right = <Offset>[];
    for (int j = 0; j <= 90; j++) {
      final k = j / 90 * 1.12;
      final far = p(sunX + (wide ? 10 : -34), 293), near = p(W - (wide ? 170 : 36), 420);
      final x = mix(far.dx, near.dx, pw(k, 1.15)) - (wide ? 150 : 74) * sin(pi * min(1, k)) * (1 - .35 * k);
      final y = mix(far.dy, near.dy, pw(k, 1.2));
      final w = 1.2 + 30 * k * k;
      left.add(p(x - 14 * k - w * 1.7, y + 3));
      right.add(p(x - 14 * k, y + 3));
    }
    final way = Path()..addPolygon([...left, ...right.reversed], true);
    path(way, grad(0, 292, 0, 436, [0xffe9b8, 0xf0c08c, 0xc98a68]));
    path(way, light, .8, .55);
    for (int i = 0; i < 10; i++) {
      final o = at(i), z = .2 + .8 * pw(q(i), 1.2);
      final lit = i >= 10 - day.count;
      final order = 9 - i;
      // Light travels along the road, lamp after lamp, towards the dawn.
      final wave = pw(max(0.0, sin(t * 1.15 + i * .62)), 4);
      final on = lit ? clamp((rise - .3 - .05 * order) / .2) * (.74 + .26 * wave + .05 * sin(t * 5.3 + i * 2)) : 0.0;
      place(o.dx, o.dy, z, 0, () {
        if (on > 0) {
          glowAt(0, -52, 58 + 26 * wave, [0xffe7a8, 0xffae55, 0xffae55], [.9 * on, .28 * on, 0]);
          oval(-6, 3, 34, 7, 0xffcf80, 0, .35 * on);
        }
        oval(0, 1, 9, 2.4, 0x3a2434, 0, .5);
        rect(-1.8, -34, 3.6, 35, grad(-2, 0, 2, 0, [0x4a2a2c, 0xc98f4c, 0x5a3230]));
        rect(-6, -1, 12, 3, 0x5a3230);
        rect(-7, -37, 14, 3, honey);
        outline('M -9 -40 L -11 -58 L -6 -66 L 6 -66 L 11 -58 L 9 -40 Z',
          on > 0 ? grad(-11, 0, 11, 0, [0xe8842f, 0xffd262, 0xfff8cf, 0xffc04a, 0xd9682a]) : grad(-11, 0, 11, 0, [0x55486a, 0x8a7a94, 0xa796a4, 0x6e5e7e, 0x453a5a]),
          0x4a2a34, 1.6);
        path('M -4 -40 L -5 -58 L -3 -66 M 4 -40 L 5 -58 L 3 -66 M -11 -58 L 11 -58', 0x6a3a34, 1.3);
        outline('M -8 -66 Q -6 -75 0 -80 Q 6 -75 8 -66 Z', 0x5a3230, honey, .9);
        line(0, -80, 0, -86, honey, 1.3);
      });
    }
  }

  void _pennants() {
    final from = pastWords(wide ? W * .36 : W * .46, roof + 84), span = wide ? 300.0 : W * .58;
    for (double a = from; a < W; a += span) {
      double y(double x) { final q = (x - a) / span; return roof - 3 + 4 * q * (1 - q) * ((wide ? 62 : 66) + 6 * sin(t * .85 + a)); }
      final cord = Path()..moveTo(a, y(a));
      for (double x = a; x <= a + span; x += 6) {
        cord.lineTo(x, y(x));
      }
      path(cord, 0x8a5a2c, 1.1);
      final n = wide ? 15 : 12;
      for (int i = 0; i < n; i++) {
        final x = a + span * (i + .5) / n;
        final open = clamp((rise - .15 - .03 * i) / .3);
        place(x, y(x) + 4, 1, .36 * wind(x * 2.2) + .1 * sin(t * 2.4 + i), () {
          if (open < 1) return _flower(i, open);
          final im = layers['flowers']!, cell = im.height.toDouble();
          c.drawImageRect(im, box(i * cell, 0, cell, cell), box(-_cell / 2, -_cell / 2, _cell, _cell),
            Paint()..filterQuality = FilterQuality.low);
        });
      }
    }
  }

  static const _cell = 52.0;

  /// A flower of the garland. Once it is open it is only swung, so the open
  /// ones are painted once, side by side.
  void _flower(int i, double open) {
    line(0, -4, 0, 5, 0x8a5a2c, .8);
    leaf(0, 3, 13 * open, 2.4, pale: true);
    leaf(0, 3, 13 * open, -2.4);
    bloom(0, 5, i.isEven ? 9 : 6.5, i * .7, open: open, second: i % 3 == 1);
  }
}

class WhiteDay extends M9Stage with DayPanorama {
  WhiteDay() : super(daySpec(CardWorld.fasts, '17'));
  double get mx => wide ? W * .66 : W * .635;
  double get my => (wide ? 128 : 150) + 70 * (1 - s(rise));

  @override
  Offset get source => Offset(mx, 190);

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x173573, 0x2f6d98, 0x6fa3b0, 0xd9b9ae], horizon: 306, from: .34);
      stars(280, 1.3);
      dayShade(.9);
    });
    await sheetLayer('land', () {
      dayRidge(272, 26, [0x4a6d98, 0x86a4b8], 5, rim: 0xcfe0e0);
      dayRidge(286, 14, [0x264e7c, 0x4b7c98], 9, rim: 0x9fc3cf);
      final r = Random(12);
      for (double x = -14; x < W + 16; x += 6) {
        spire(x, 297, 9 + (1 + sin(x * .04)) * 9 + 26 * pw(max(0.0, (x - mx).abs() / W - .1), 1).toDouble() + rand(r, 0, 6), 0x0f2848, 0x327281);
      }
      rect(-20, 295, W + 40, 150, grad(0, 295, 0, 420, [0x5a9ba4, 0x1a627c, 0x102e57]));
      for (int i = 0; i < W * 1.2; i++) {
        final x = rand(r, -20, W), y = rand(r, 297, 440);
        line(x, y, x + rand(r, 2, 26), y - .3, i % 3 == 0 ? 0x9ed6d4 : 0x053048, rand(r, .3, 1.3), rand(r, .08, .3));
      }
      calmLand(262, .55);
    }, null, .5);
    await bake('tree', const Rect.fromLTRB(300, 120, 520, 440), () {
      c.save();
      c.clipRect(const Rect.fromLTRB(300, 120, 520, 440));
      almond();
      c.restore();
    }, day.px * 1.2);
    await sheetLayer('near', () {
      final r = Random(4);
      for (int i = 0; i < W * .2; i++) {
        final x = W * .30 + rand(r, 0, W * .72);
        final up = 26 * pw(max(0.0, (x / W - .5) / .5), 1.5);
        leaf(x, 442 - up, rand(r, 14, 42), rand(r, -.7, .7), width: .38, pale: i % 5 == 0);
        if (i % 7 == 0) boulder(x, 442 - up, rand(r, .8, 1.5), 0x173452, i);
        if (i % 9 == 2) bloom(x, 424 - up, rand(r, 4, 8), i * 1.0);
      }
    });
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final sx = mx - cam * .35, live = 1 + .1 * sin(t * .8);
    twinkle(wide ? 50 : 26, W * .3, roof + 12, W, 240, seed: 14);
    glowAt(sx, my, (wide ? 260 : 180) * live, [0xfefbea, 0x83ddff, 0x687edd], [.5 * live, .16, 0]);
    glowAt(sx, my, 66 * live, [0xfffbe4, 0xcfeaf0, 0xcfeaf0], [.9, .3, 0]);
    hush();
    falling(every: 9, y1: 170);
    moon(sx, my, wide ? 34 : 31, 1, false);
    sail(wide ? 5 : 3, 196, 244, .9, (x, y, z) => place(x, y, z, 0, () => path('M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z', grad(0, -14, 0, 3, [0xdfeef4, 0x7fa6c4]), 0, .42)), speed: 9);
    swell('land', 297, amount: 1.1);
    glitter(297, 0xd9f4ee, n: 70, a: .5);
    // The moon's road on the water.
    group(() {
      c.translate(sx - 270, 0);
      oval(270, 330, 58, 70, radial(270, 326, 68, [0xfff9b3, 0x50decc, 0x28368f], [.6 * rise, .3 * rise, 0]));
      ripples();
    });
    at(1.0, () {
      sway('near', tall: 60, amount: 8);
      place(W - (wide ? 420.0 : 392.0) * (wide ? 1.12 : .86) - (wide ? 20 : 26), wide ? -52 : 62, wide ? 1.12 : .86, 0, () {
        // The bough moves from the trunk out.
        bend('tree', (x, y) {
          final h = clamp((430 - y) / 300), o = 11 * pw(h, 1.6);
          return Offset(o * wind(x + 200), o * .4 * wind(x * 1.7 + 90));
        }, step: 14, pinned: false);
      });
    });
    blown(wide ? 26 : 15, const [0xffd8d2, 0xffe9e4, 0xf6b9bd], y0: 170, y1: 350, speed: 30, z: .95);
  }
}

class FastEve extends M9Stage with DayPanorama {
  FastEve() : super(daySpec(CardWorld.iftar, '23'));
  double get fx => wide ? W * .72 : W - 146;

  @override
  Offset get source => Offset(fx - 60, 290);

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x2a4384, 0x4d7bb0, 0x92bccb, 0xffcfa0], horizon: 292, from: .32);
      stars(240, 1.2);
      dayShade();
    });
    await sheetLayer('town', () {
      dayRidge(262, 20, [0x696294, 0xa08fae], 3, rim: 0xffd9b0);
      dayRidge(276, 12, [0x433e71, 0x6f6590], 8, rim: 0xc7b4c0);
      final r = Random(842);
      for (int j = 0; j < 3; j++) {
        final k = [0x35416a, 0x25264a, 0x171733][j];
        for (double x = -20; x < W + 20;) {
          final w = rand(r, 15, 45), y = rand(r, 262, 288) + j * 17;
          if (r.nextInt(4) == 0) {
            oval(x + w / 2, y, w * .46, 17, k);
            line(x + w / 2, y - 24, x + w / 2, y - 12, k, 1.4);
            dot(x + w / 2, y - 23, 1.7, honey);
          }
          rect(x, y, w, 120, k);
          rect(x - 1, y - 2, w + 2, 2, honey, .5);
          rect(x, y, w * .23, 118, 0x21132a, .44);
          for (double i = x + w * .27; i < x + w - 3; i += 6) {
            for (int b = 0; b < 3; b++) {
              rect(i, y + 7 + b * 12, 2.7, 5, r.nextInt(3) == 0 ? 0xffc26c : 0x170f24, rand(r, .6, 1));
            }
          }
          x += w;
        }
      }
      for (final x in [if (wide) W * .46, if (wide) W * .885,
        // Beside the greeting, never behind it.
        max(fx - 118, day.textEnd + 16)]) {
        rect(x - 6, 222, 12, 74, 0x242648);
        rect(x - 6, 222, 3, 74, 0x5a6796);
        rect(x - 9, 232, 18, 4, honey);
        rect(x - 5, 211, 10, 13, 0xffdb83);
        oval(x, 212, 7, 8, 0x242648);
        line(x, 204, x, 195, 0x242648, 1.3);
        dot(x, 198, 1.7, honey);
      }
      calmLand(262, .58);
    }, null, .6);
    await sheetLayer('table', () {
      // The sill where suhoor waits, along the whole window.
      rect(-20, 366, W + 40, 80, grad(0, 366, 0, 440, [0x7d2b3a, 0x5b1c33, 0x2a1030]));
      rect(-20, 363, W + 40, 4, gilt(0, 362, 0, 368));
      for (double x = -14; x < W + 20; x += 24) {
        place(x, 382, 1, 0, () {
          outline(star(9, 8), 0xb14a44, 0xd99c60, .7);
          dot(0, 0, 3.4, 0x4a243a);
        });
      }
      rect(-20, 397, W + 40, 1.4, honey, .8);
      calmLand(366, .6);
    });
    await bake('supper', const Rect.fromLTRB(90, 230, 420, 446), () {
      glass(340, 372, .86);
      brass(155, 380, .74);
      rect(153, 329, 4, 11, 0x431e23);
      final r = Random(61);
      oval(258, 404, 78, 9, 0x350f29, 0, .84);
      path('M 178 376 Q 191 414 284 406 Q 334 404 340 376 Z', gilt(173, 370, 338, 403));
      oval(259, 376, 82, 24, 0x0b5363);
      oval(259, 376, 81, 23, light, 2.3);
      oval(259, 376, 73, 20, 0x5fa598, 2.6);
      for (int i = 0; i < 15; i++) {
        final y = 352 + (i ~/ 5) * 13.0, x = 209 + i % 5 * 25.0 + rand(r, -3, 3);
        place(x, y + rand(r, -4, 5), rand(r, .7, 1.05), rand(r, -1, 1), () {
          oval(1, 3, 16, 10, 0x210f22);
          oval(0, 0, 16, 9, radial(-7, -5, 21, [0xffba54, 0xbd4c1d, 0x4e1320, 0x2c1225]));
          for (int j = -3; j < 4; j++) {
            final a = j * 2.0;
            path(Path()..moveTo(-13, a)..quadraticBezierTo(-6, a - 4, 2, a)..quadraticBezierTo(7, a + 2, 12, a), j.isOdd ? 0x4b1013 : 0xffc158, .64, .65);
          }
          line(-9, -5, -4, -6, light, 1.2);
        });
      }
    }, day.px * 1.1);
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final mx = max(wide ? W * .60 : W * .56, day.textEnd + 46) - cam * .35, my = (wide ? 92 : 122) + 20 * (1 - s(rise));
    glowAt(mx, my, 62 + 6 * sin(t * .8), [0xfefbea, 0x83ddff, 0x687edd], [.5, .16, 0]);
    twinkle(wide ? 44 : 22, W * .42, roof + 14, W, 206, seed: 12);
    hush();
    falling(every: 9, y1: 160);
    moon(mx, my, 15, .22, true);
    sail(wide ? 5 : 3, 186, 232, .85, (x, y, z) => place(x, y, z, 0, () => path('M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z', grad(0, -14, 0, 3, [0xffe0c4, 0x9fb2cf]), 0, .5)), speed: 8);
    at(.12, () {
      layer('town');
      // The quarter wakes for suhoor, a window at a time.
      for (int i = 0; i < W * .085; i++) {
        final x = W * ((i * .6180) % 1), y = 294 + 58 * ((i * .3819) % 1);
        if (x < day.textEnd * .8) continue;
        final q = s01(clamp(.5 + 1.3 * sin(t * (.42 + .09 * (i % 4)) + i * 2.6))) * rise;
        rect(x, y, 3.2, 5.6, 0xffcf7a, q);
        glowAt(x + 1.6, y + 3, 13, [0xffc061, 0xffa040], [.55 * q, 0]);
      }
    });
    layer('table');
    at(.75, () {
      c.translate(fx - 262, 0);
      layer('supper');
      // The flame leans in the draught, and its light moves with it.
      final lean = 1.0 * sin(t * 1.7) + .6 * sin(t * 3.9 + 1) + .3 * sin(t * 7.3), lit = s(clamp(rise * 1.5 - .3));
      final live = .72 + .16 * sin(t * 2.3) + .12 * sin(t * 5.1);
      glowAt(168 + 9 * lean, 345, 190, [0xffc46a, 0xff8a35, 0xff8a35], [.5 * live * lit, .17 * live * lit, 0]);
      for (int i = 0; i < 9; i++) {
        final x = 190 + i * 17.0 + 3 * lean, y = 358 + 12 * sin(i * 2.4);
        line(x - 6, y, x + 6, y - 1, 0xfff0c0, 1.5, .8 * lit * clamp(.4 + .6 * sin(t * 2.4 + i * 1.7)));
      }
      // A thread of smoke.
      // It is gone before it reaches the words.
      final up = 155 + fx - 262 < day.textEnd + 30 ? clamp((296 - day.textMid - day.textTall * .5 - 16) / 108) : 1.0;
      final wisp = Path()..moveTo(155 + lean, 296);
      for (int i = 1; i <= 26; i++) {
        final h = i / 26;
        wisp.lineTo(155 + lean + 30 * pw(h, 1.3) * sin(h * 6.5 - t * 1.25) + 12 * h * sin(t * .6), 296 - 108 * up * h);
      }
      for (final w in const [7.0, 5.0, 3.0]) {
        c.drawPath(wisp, brush(grad(0, 296, 0, 296 - 108 * up, [0xffe9c8, 0xd9d4e6, 0xd9d4e6], null, [.0, .15 * lit, 0]), w));
      }
      c.drawPath(wisp, brush(grad(0, 296, 0, 296 - 108 * up, [0xfff3dc, 0xffffff, 0xffffff], null, [.1, .5 * lit, 0]), 1.2));
      group(() {
        c.translate(155, 331);
        c.transform((Float64List(16)..[0] = 1..[5] = 1..[10] = 1..[15] = 1..[4] = -.16 * lean));
        c.translate(-155, -331);
        flame(155, 331, .75 * (1 + .09 * sin(t * 6.1) + .05 * sin(t * 9.7)), lit);
      });
    });
  }
}

class MonthDay extends M9Stage with DayPanorama {
  MonthDay() : super(daySpec(CardWorld.beginnings, '15'));
  double get fx => wide ? W * .70 : W * .70;

  static const stream = 'M 267 236 C 357 245 160 263 271 270 C 382 275 368 295 289 306 Q 118 326 238 368 Q 300 396 250 424 L 380 424 Q 372 380 302 359 C 147 330 315 320 354 303 C 428 261 229 275 253 259 Q 335 236 267 236';

  /// Where the water is, row by row.
  static final water = () {
    final f = d(stream), out = <(double, double, double)>[];
    for (double y = 242; y < 420; y += 2) {
      double? from;
      for (double x = 170; x < 400; x += 2) {
        final on = f.contains(p(x, y));
        if (on) from ??= x;
        if (!on && from != null) { if (x - from > 5) out.add((y, from, x)); from = null; }
      }
    }
    return out;
  }();

  @override
  Offset get source => Offset(fx, 250);

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x35608c, 0x7f8fb0, 0xf0b39a, 0xffe2a4], horizon: 270, from: .3);
      stars(210, .7);
      dayShade();
    });
    await sheetLayer('hills', () {
      dayRidge(236, 30, [0x8a7ba0, 0xe5b0a0], 4, rim: light);
      dayRidge(252, 22, [0x6f7a94, 0xcfa894], 11, rim: light);
    }, null, .6);
    await sheetLayer('valley', () {
      final r = Random(694);
      for (int j = 0; j < 5; j++) {
        final y = 264 + j * 27.0;
        final f = Path()..moveTo(-24, 446);
        for (double x = -24; x <= W + 24; x += 3) {
          f.lineTo(x, y + 20 * sin(x * .0105 + j * 2.0) + 7 * sin(x * .027 + j) + rand(r, -1, 1));
        }
        f..lineTo(W + 24, 446)..close();
        final k = [0xc7a154, 0x8b9c50, 0x5a8f4a, 0x2f7550, 0x184f42][j];
        path(f, grad(0, y - 17, 0, y + 37, [blend(k, light, .34), k]));
        stipple(f, 0x203643, (W * 1.7).round(), j, lines: true);
        for (int i = 0; i < W * .035; i++) {
          final x = rand(r, 0, W);
          if ((x - fx).abs() < 60 + j * 12) continue;
          final ty = y + 20 * sin(x * .0105 + j * 2.0) + 7 * sin(x * .027 + j) + 5;
          if (r.nextInt(3) == 0) {
            spire(x, ty + 2, 20 + j * 11.0, 0x1d4440, 0x7fae60);
          } else {
            tree(x, ty, 14 + j * 9.0, 0x235344, 0xabbf4a, wide: .55, seed: i + j * 40);
          }
        }
      }
      group(() {
        c.translate(fx - 270, 26);
        path(stream, grad(0, 247, 0, 410, [light, 0xfffbb2, 0x9fd3bd, 0x4e9a94]));
        path(stream, light, .9, .7);
      });
      calmLand(262, .58);
    }, null, .8);
    await sheetLayer('near', () {
      final r = Random(845);
      for (int i = 0; i < W * .55; i++) {
        final x = W * .36 + rand(r, 0, W * .66);
        final up = 30 * pw(max(0.0, (x / W - .55) / .45), 1.4);
        leaf(x, 444 - up + rand(r, -4, 6), rand(r, 12, 34), rand(r, -1, 1), width: .31, pale: i.isEven);
        if (i % 7 == 0) bloom(x, 424 - up, rand(r, 4, 9), i * 2.0, second: i % 4 == 0);
      }
    });
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final glow = 1 + .1 * sin(t * .7);
    rays(fx, 250, wide ? 420 : 300, 0xfff0c4, .34, n: 9, from: -pi * .97, to: -pi * .03);
    glowAt(fx, 258, (wide ? 330 : 210) * glow, [0xfff0b8, 0xffcf8c, 0xffcf8c], [.6 * rise * glow, .2 * rise, 0]);
    // The new crescent is the news of the month.
    final mx = (wide ? W * .665 : W * .67) - cam * .35, my = (wide ? 104 : 128) + 74 * (1 - s(rise));
    twinkle(wide ? 26 : 13, W * .4, roof + 12, W, 170, seed: 8);
    glowAt(mx, my, 90 * glow, [0xfff4d2, 0xffe0b0, 0xffe0b0], [.5 * glow, .15, 0]);
    hush();
    final moon = Path.combine(PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: p(mx, my), radius: 27)),
      Path()..addOval(Rect.fromCircle(center: p(mx + 7, my - 8), radius: 26.4)));
    path(moon, grad(mx - 20, my - 20, mx + 10, my + 24, [0xffe8b4, 0xfffdf0]));
    sail(wide ? 6 : 4, 172, 222, 1, (x, y, z) => place(x, y, z, -.04, () => path('M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z', grad(0, -14, 0, 3, [0xf2a99c, 0xffe3b0]), 0, .62)), speed: 9);
    flock(wide ? 190 : 196, 0x4a4468, every: 24);
    at(.12, () => layer('hills'));
    at(.42, () => bend('valley', (x, y) {
      final h = clamp((y - 270) / 170);
      return Offset((3 + 5 * h) * h * wind(x * 2 + y), 1.1 * h * sin(t * 1.9 + x * .07));
    }, step: 15));
    shades(262, 420, a: .26, k: 0x0f2f35, speed: 20);
    at(.42, () {
      c.translate(fx - 270, 26);
      // The stream runs down the valley.
      for (int j = 0; j < 90; j++) {
        final q = (t * (.16 + .03 * (j % 4)) + j * .618) % 1;
        final (y0, a, z) = water[((j * .381966 + (t * (.16 + .03 * (j % 4)) + j * .618).floor() * .27) % 1 * water.length).floor()];
        final y = y0 + 15 * q, near = (y - 236) / 188, w = (3 + 9 * near) * (.6 + .4 * sin(j * 2.0));
        final x = mix(a + w, max(a + w, z - w), (.5 + .5 * sin(j * 4.7)));
        if (y > 420) continue;
        line(x - w, y, x + w, y, 0xffffff, 1 + 1.3 * near, .95 * sin(pi * q) * rise);
      }
    });
    at(1.05, () => sway('near', tall: 44, amount: 9, step: 11));
    blown(wide ? 14 : 8, const [0xffe08a, 0xfff3c8, 0xf6a95a], y0: 230, y1: 340, speed: 28, z: .7);
  }
}

/// Ashura: the sea stands apart "like great mountains", in steps on both
/// sides, and the way of sand winds between them to the dawn.
class AshuraDay extends M9Stage with DayPanorama {
  AshuraDay() : super(daySpec(CardWorld.fasts, '13'));
  double get fx => wide ? W * .68 : W * .73;
  static const steps = [.13, .27, .45, .68, 1.0];

  @override
  Offset get source => Offset(fx, 262);

  /// The way: its middle, half its width and its height on the view.
  (double, double, double) way(double q) => (
    fx + (wide ? 58 : 30) * sin(q * 4.4) * (.25 + .75 * q),
    mix(5, wide ? 150 : 92, pw(q, 1.55)),
    mix(290, 447, pw(q, 1.3)),
  );

  double tall(int j, double k) {
    final h = mix(26, wide ? 236 : 246, pw(steps[j], 1.05));
    return k > 0 ? h : h * (wide ? .92 : mix(1, .62, steps[j]));
  }

  /// One mountain of water: the face over the way, then the long back of the
  /// swell. [out] steps further into the water, for the lines inside it.
  Path _ridge(int j, double k, {double out = 0, bool wall = false}) {
    final (cx, half, y) = way(steps[j]);
    final h = tall(j, k) - out * .9, x = cx + k * (half + out * .75), z = .35 + .65 * steps[j];
    final f = Path();
    if (wall) {
      // The wall runs on towards us along the way.
      for (int i = 0; i <= 12; i++) {
        final q = mix(1.06, steps[j], i / 12); final (mx, w, yy) = way(q);
        final o = p(mx + k * (w + out * (.75 + 1.1 * (q - steps[j]))), yy);
        i == 0 ? f.moveTo(o.dx, o.dy) : f.lineTo(o.dx, o.dy);
      }
    } else {
      f.moveTo(x, y);
    }
    f.cubicTo(x - k * h * .05, y - h * .42, x + k * h * .03, y - h * .84, x + k * h * .30, y - h);
    final px = x + k * h * .30, py = y - h;
    for (double a = 6; a < W + 120; a += 6) {
      final lap = 1 - exp(-a / (46 * z));
      f.lineTo(px + k * a, py + lap * (h * .16 + (k > 0 ? a * .05 : min(a * .12, h * .3))) + (5 + 9 * z) * lap * sin(a / (17 * z + 7) + j * 1.9 + (k > 0 ? 0 : 2)));
    }
    return f;
  }

  List<int> _ink(int j) {
    final far = 1 - steps[j];
    return [for (final k in [0xd8f5e4, 0x74cdc4, 0x2b93a3, 0x125b78, 0x0a3553]) blend(k, 0xcfeadb, .46 * far)];
  }

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x2f6f93, 0x8fc0bf, 0xffdfa4, 0xffbf83], horizon: 292, from: .3);
      grain(150, 280, 0xfff5c4, .5, .12);
      dayShade();
    });
    await sheetLayer('sand', () {
      rect(-20, 286, W + 40, 164, grad(0, 286, 0, 440, [0x8cc4bb, 0x3f9aa0, 0x0a3550]));
      final a = Path(), b = <Offset>[];
      for (int i = 0; i <= 60; i++) {
        final (cx, half, y) = way(i / 60 * 1.04);
        i == 0 ? a.moveTo(cx - half - 6, y) : a.lineTo(cx - half - 6, y);
        b.add(p(cx + half + 6, y));
      }
      for (final o in b.reversed) {
        a.lineTo(o.dx, o.dy);
      }
      a.close();
      path(a, grad(0, 290, 0, 440, [0xfff6cf, 0xffdc9c, 0xe9b070, 0xb97b4c]));
      mask(a, () {
        // Ripples the sea left in the sand.
        for (int i = 0; i < 44; i++) {
          final q = pw((i + 1) / 44, .9); final (cx, half, y) = way(q);
          final f = Path()..moveTo(cx - half, y);
          for (double x = -half; x <= half; x += 5) {
            f.lineTo(cx + x, y + (1 + 3 * q) * sin(x * .06 / (.3 + q) + i * 1.3));
          }
          path(f, i.isEven ? 0xa8623c : 0xfff6d8, .5 + .9 * q, .22 + .2 * q);
        }
        // Wet, and bright, at the foot of the water.
        for (final k in [-1.0, 1.0]) {
          for (int i = 0; i < 70; i++) {
            final q = i / 70; final (cx, half, y) = way(q);
            oval(cx + k * half, y, 2 + 22 * q, 1 + 4 * q, 0x2b8b97, 0, .16);
          }
        }
      });
    });
    for (int j = 0; j < steps.length; j++) {
      await sheetLayer('sea$j', () {
        for (final k in [-1.0, 1.0]) {
          _mountain(j, k);
        }
      }, null, j < 2 ? .84 : .93, wide ? 1 : 1.05);
    }
  }

  void _mountain(int j, double k) {
    final (cx, half, y) = way(steps[j]);
    final z = steps[j], h = tall(j, k), x = cx + k * half;
    final line0 = _ridge(j, k);
    final f = _ridge(j, k, wall: true)..lineTo(cx + k * (W + 700), 470)..close();
    path(f, grad(0, y - h, 0, max(y, y - h + 150), _ink(j), const [0, .16, .42, .72, 1]));
    mask(f, () {
      // The dawn shines through the thin edge.
      path(f, grad(x - k * 4, 0, x + k * (30 + h * .62), 0, [0xfff2bf, 0xffe39c, 0xffe39c], null, [.62, .22, 0]));
      // The lines of the swell, one inside the other.
      final n = 5 + (z * 11).round();
      for (int i = 1; i <= n; i++) {
        final o = i * (3.4 + 6.4 * z), a = (1 - i / (n + 2));
        path(_ridge(j, k, out: o, wall: true), i % 3 == 0 ? 0x0c4766 : i % 3 == 1 ? 0xe9fff2 : 0x9fe0d2, (.6 + 1.5 * z) * (i % 3 == 1 ? 1 : .8), .62 * a);
      }
      final r = Random(40 + j + (k > 0 ? 0 : 9));
      for (int i = 0; i < 90 * (.3 + z); i++) {
        final a = rand(r, 0, W * .8), b0 = y - h + rand(r, .16, 1) * h;
        final w = rand(r, 4, 26) * (.4 + z);
        path(Path()..moveTo(x + k * (h * .2 + a), b0)..quadraticBezierTo(x + k * (h * .2 + a + w * .5), b0 - 3 * z, x + k * (h * .2 + a + w), b0 + 1), i.isEven ? 0xdffbee : 0x0a3f5e, rand(r, .4, 1.5), rand(r, .12, .4));
      }
    });
    // Foam along the crest: a bright edge and round white caps.
    final edge = max(-20.0, day.textEnd);
    path(line0, grad(edge - 40, 0, edge + 70, 0, [0xfffdf0, 0xfffdf0], null, [.1, .95]), 1 + 2.2 * z);
    final r = Random(70 + j + (k > 0 ? 0 : 5));
    for (final m in line0.computeMetrics()) {
      for (double at = h * .62; at < m.length; at += 3.4 + 5.5 * z) {
        final o = m.getTangentForOffset(at)?.position;
        if (o == null || o.dx < max(-30, day.textEnd + 16) || o.dx > W + 30) continue;
        final rr = (.7 + 2.6 * pw(r.nextDouble(), 2.4)) * (.5 + 1.8 * z) * clamp((at - h * .6) / (h * .5));
        final white = blend(0xfffef4, 0xffe6bd, .5 * (1 - z));
        dot(o.dx + rand(r, -2, 2) * z, o.dy + rr * .5, rr, white, .96);
        // The foam trails down the back of the water.
        for (int n = 1; n < 4; n++) {
          dot(o.dx + k * n * rand(r, 1, 6) * z, o.dy + n * rand(r, 2, 6) * z, rr * (.7 - .16 * n), white, .8 - .2 * n);
        }
        if (r.nextInt(3) == 0) dot(o.dx + rand(r, -7, 7) * z, o.dy - rand(r, 3, 12) * z, rr * .38, 0xfffdf0, .85);
      }
    }
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final sy = 254 + 46 * (1 - s(rise)), sx = way(0).$1 - cam * .3, live = 1 + .12 * sin(t * .8);
    rays(sx, sy, wide ? 430 : 330, 0xfff3c4, .42, n: 11, from: -pi * 1.02, to: pi * .02);
    glowAt(sx, sy, (wide ? 330 : 220) * live, [0xfff2bc, 0xffcf84, 0xffcf84], [.7 * live, .22, 0]);
    hush();
    dot(sx, sy, 25, grad(sx, sy - 24, sx, sy + 24, [0xffffe7, 0xffe994]));
    sail(wide ? 5 : 3, 150, 196, .9, (x, y, z) => cloudOf(x, y, z), speed: 8);
    at(.4, () {
      layer('sand');
      // Its light lies along the wet sand.
      for (int i = 0; i < 46; i++) {
        final q = pw((i + .5) / 46, .8); final (cx, half, y) = way(q); final f = sin(t * (1.1 + .2 * (i % 4)) + i * 2.1);
        final w = half * (.16 + .2 * f.abs());
        line(cx - w + half * .3 * sin(i * 3.3 + t * .3), y, cx + w + half * .3 * sin(i * 3.3 + t * .3), y, 0xfffbe0, .8 + 1.5 * q, .62 * f.abs() * rise);
      }
    });
    for (int j = 0; j < steps.length; j++) {
      final z = steps[j]; final (cx, half, y) = way(z);
      at(.2 + .75 * z, () {
        // Each mountain heaves on its own breath; its foot stays on the sand.
        bend('sea$j', (x, yy) {
          final h = clamp((y - yy) / (tall(j, 1) * .8)), k = x < cx ? -1 : 1;
          final a = (3 + 10 * z) * h;
          return Offset(k * a * .55 * sin(t * .95 + j * 1.3) + a * .5 * sin(t * 1.3 + yy * .035 + j), a * .75 * sin(t * 1.15 - k * x * .022 + j * 1.7));
        }, step: 18);
        _alive(j, cx, half, y);
      });
    }
  }

  /// Light running in the water, spray off the crest, foam at the foot.
  void _alive(int j, double cx, double half, double y) {
    final z = steps[j];
    for (final k in [-1.0, 1.0]) {
      final h = tall(j, k), x = cx + k * half;
      for (int i = 0; i < 5 + 13 * z; i++) {
        final o = (4 + h * .5 * ((i * .618) % 1)), v = (t * (.13 + .05 * (i % 3)) + i * .382) % 1;
        Offset on(double u) => p(x + k * (o * .75 + h * (-.1 * u * (1 - u) + .30 * pw(u, 3.2))), y - (h - o) * u);
        final run = Path(), u0 = 1 - v;
        for (int n = 0; n <= 6; n++) {
          final q = on(max(0, u0 - n * .028));
          n == 0 ? run.moveTo(q.dx, q.dy) : run.lineTo(q.dx, q.dy);
        }
        path(run, 0xffffff, .7 + 1.9 * z, .72 * sin(pi * v) * rise);
      }
      for (int i = 0; i < 4 + 12 * z; i++) {
        final v = (t * (.32 + .07 * (i % 4)) + i * .382) % 1, a = h * (.18 + .9 * ((i * .618) % 1));
        if (x + k * (h * .16 + a) < day.textEnd + 24) continue;
        dot(x + k * (h * .16 + a) - k * 20 * z * v, y - h + a * .12 - 34 * z * sin(pi * v), (.7 + 1.9 * z) * (1 - .55 * v), 0xfffdf0, .95 * sin(pi * v) * rise);
      }
    }
    // The sea breathes at its foot.
    final from = j == 0 ? 0.0 : steps[j - 1];
    for (final k in [-1.0, 1.0]) {
      final f = Path();
      for (int i = 0; i <= 10; i++) {
        final q = mix(from, z, i / 10); final (mx, w, yy) = way(q); final o = p(mx + k * (w - (2 + 9 * q) * (.6 + .5 * sin(t * 1.3 + q * 16 + k))), yy);
        i == 0 ? f.moveTo(o.dx, o.dy) : f.lineTo(o.dx, o.dy);
      }
      path(f, 0xfffdf2, .9 + 2.6 * z, .8 * rise);
    }
  }

  void cloudOf(double x, double y, double z) => place(x, y, z, -.03, () => path('M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z', grad(0, -14, 0, 3, [0xffd9a8, 0xfffbe0]), 0, .6));
}
