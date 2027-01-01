import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/cards/card_world.dart';
import 'package:huda/presentation/widgets/share/video/cards/m6/m6.dart';
import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'day_life.dart';
import 'day_scene.dart';

/// Jumu'ah: the harbour mosque in the morning, in the last hour after Asr
/// and, on Friday's eve, under the moon.
class FridayDay extends M6Stage with DayPanorama {
  FridayDay(this.kind)
    : super(daySpec(kind == DayKind.fridayEve ? CardWorld.condolence : CardWorld.jumuah, '01'));
  final DayKind kind;
  bool get asr => kind == DayKind.fridayAsr;

  static const line0 = 328.0;
  // The mosque is drawn around x = 180 in its own world.
  double get shift => wide ? W * .70 - 180 : W - 322;
  double get sunX => wide ? shift + 372 : shift + (night ? 78 : 122);
  double get sunY => (night ? 118 : asr ? 268 : wide ? 246 : 214) + (night ? 26 : 64) * (1 - s(rise));

  @override
  Offset get source => Offset(sunX, night ? 130 : 262);

  List<int> get low => night
      ? const [0x16375c, 0x2c5677, 0x6d8c98]
      : asr
      ? const [0x5b6f86, 0xd98a68, 0xffb765, 0xf07f45]
      : const [0x5aa3ab, 0xa9d0bf, 0xffdc98, 0xffb26d];

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(low, from: night ? .4 : .3);
      if (night) stars(300, 1.5);
      grain(150, 318, night ? 0x9fc3d6 : 0xfff5c4, .5, night ? .05 : .12);
      dayShade();
    });
    await sheetLayer('far', () {
      final a = night
          ? [0x3b566c, 0x5d7682]
          : asr ? [0x9c5a63, 0xf09a62] : [0xb98a84, 0xffcf92];
      final b = night
          ? [0x27415a, 0x46626f]
          : asr ? [0x74465c, 0xd17a5c] : [0x8d7480, 0xedb083];
      final d = night ? [0x1a324b, 0x334e62] : asr ? [0x4f3a54, 0xa35f58] : [0x55687a, 0xc49a86];
      dayRidge(284, 26, a, 3, base: 334, rim: gleam);
      dayRidge(300, 18, b, 8, base: 334, rim: gleam);
      dayRidge(316, 9, d, 5, base: 334, rim: gleam);
      final r = Random(7);
      for (int i = 0; i < W * .17; i++) {
        final x = rand(r, -10, W + 10);
        final h = 4 + 9 * r.nextDouble() * (.5 + .5 * sin(x * .013));
        final w = rand(r, 4, 11);
        rect(x, line0 - h, w, h + 2, night ? 0x20384f : asr ? 0x5a3c50 : 0x8d6c72);
        line(x, line0 - h, x + w, line0 - h, night ? 0x708692 : 0xffd59a, .7);
        if (i % 3 == 0) rect(x + 2, line0 - h + 3, 1.2, 2, night ? 0xffcf7d : 0xffe9ae);
        if (i % 17 == 0) {
          oval(x + w / 2, line0 - h, w * .5, w * .45, night ? 0x2a4a60 : 0x6f7f80);
          line(x + w / 2, line0 - h - 9, x + w / 2, line0 - h, night ? 0x708692 : 0xffd59a, .7);
        }
      }
    }, null, .6);
    await sheetLayer('water', () {
      rect(-20, line0, W + 40, foot - line0 + 4, grad(0, line0, 0, 436, night
          ? [0x5b7784, 0x254a68, 0x123550, 0x0b2438]
          : asr
          ? [0xf2a468, 0x7d7f8a, 0x2c6278, 0x12435a]
          : [0xffd79c, 0x86bfb2, 0x2b8b93, 0x10616f]));
      final r = Random(35);
      for (int i = 0; i < W * 2.1; i++) {
        final x = rand(r, -20, W), y = line0 + 1 + pw(r.nextDouble(), 1.4) * 106;
        line(x, y, x + rand(r, 1, 20), y - .5, i.isEven ? gleam : night ? 0x051526 : 0x0d4f71,
            rand(r, .3, 1.2), rand(r, .07, .34));
      }
      calmLand(line0 + 20, .45);
    });
    await bake('mosque', const Rect.fromLTRB(30, 96, 330, 366), () {
      mosque();
    }, day.px);
    await sheetLayer('near', () {
      // A planted quay in the end corner, leaves and blossoms.
      final n = wide ? 58 : 30;
      place(W + 10, 0, -1, 0, () {
        final reach = wide ? 330.0 : 190.0;
        final f = Path()..moveTo(-30, 372);
        for (double x = -30; x <= reach; x += 4) {
          final q = clamp(x / reach);
          f.lineTo(x, 378 + 66 * q * q + 5 * sin(x * .09));
        }
        f..lineTo(reach, 446)..lineTo(-30, 446)..close();
        path(f, night ? 0x071e2a : 0x0b4a48);
        for (int i = 0; i < n; i++) {
          final x = i * reach / n * .96, q = x / reach;
          final y = 386 + 60 * q * q + 7 * sin(i * 2.6);
          leaf(x, y, 25 + 14 * cos(i * 7.0), 1.1 * sin(i * 8.3), pale: i % 4 == 2, slim: i % 3 == 1);
          if (i % 4 == 1) bloom(x, y - 11, 7 + i % 5, i * .85, kind: night ? 1 : i % 8 == 1 ? 3 : i % 8 == 5 ? 2 : 0);
        }
      }, 1);
    });
  }

  /// A boat under sail crosses the harbour and rocks on the swell.
  void _boat(double x0, double y, double z, double speed) {
    final span = W + 150, x = (x0 + 75 + t * speed) % span - 75;
    group(() {
      c.translate(x, y + 2.2 * z * sin(t * 1.35 + x0));
      c.rotate(.075 * sin(t * 1.1 + x0) + .03);
      mast(0, 0, z);
    });
  }

  @override
  void paintDay() {
    at(0, () => layer('sky'));
    final sx = sunX - cam * .35;
    if (night) {
      twinkle(wide ? 46 : 24, W * .3, roof + 12, W, 250, seed: 9);
      glowAt(sx, sunY, 110 + 8 * sin(t * .8), [0xffedbd, 0xcfe0e0, 0xffedbd], [.36 + .07 * sin(t * .8), .11, 0]);
      hush();
      falling(y1: 150);
      final orb = Path.combine(PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: p(sx, sunY), radius: 19)),
        Path()..addOval(Rect.fromCircle(center: p(sx + 8, sunY - 7), radius: 18.6)));
      path(orb, grad(sx - 20, sunY - 20, sx + 14, sunY + 16, [0xffefd0, 0xf5dfa3]));
    } else {
      final k = .35 + .65 * rise, live = 1 + .1 * sin(t * .9);
      rays(sx, sunY, wide ? 420 : 300, 0xfff2b8, asr ? .34 : .30);
      glowAt(sx, sunY, 230, [0xffe9a8, 0xffcf7a, 0xf9b965], [.62 * k * live, .2 * k, 0]);
      glowAt(sx, sunY, 92 * live, [0xffffd2, 0xffd66a, 0xf9b965], [.95 * k, .34 * k, 0]);
      hush();
      dot(sx, sunY, 22, 0xfff6c8);
      oval(sx, sunY, 25, 25, 0xffef9e, .68, .84);
    }
    sail(wide ? 7 : 4, 128, 226, .95, mist, speed: 9);
    if (!night) flock(wide ? 150 : 132, asr ? 0x5a2f45 : 0x2f5560);
    at(.18, () => layer('far'));
    swell('water', line0, amount: 1.15);
    glitter(line0, night ? 0xcfe3dd : 0xfff6cf, n: 74, a: night ? .5 : .62);
    group(() {
      c.translate(sx - sunX, 0);
      reflection(sunX);
    });
    _boat(W * .13 - 6 * 104, 349, wide ? .56 : .4, 6);
    if (wide) _boat(W * .5 - 9 * 104, 360, .74, 9);
    at(.5, () {
      c.translate(shift, 4 + 10 * (1 - s(rise)));
      layer('mosque', 1);
    });
    _boat(W * (wide ? .36 : .30) - 11 * 104, wide ? 396 : 366, wide ? 1.05 : .62, 11);
    at(1.1, () {
      c.translate(0, 14 * (1 - s(rise)));
      sway('near', tall: 60, amount: 9);
    });
    if (!night) blown(wide ? 12 : 6, const [0xffb59a, 0xfff0d0, 0xf0866a], y0: 210, y1: 330, speed: 26, z: .8);
  }
}
