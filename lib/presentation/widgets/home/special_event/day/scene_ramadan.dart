import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/cards/card_world.dart';
import 'package:huda/presentation/widgets/share/video/cards/m7/m7.dart';
import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'day_life.dart';
import 'day_scene.dart';

DayPanorama ramadanDay(DayKind kind) => switch (kind) {
  DayKind.ramadan => RamadanDay(),
  DayKind.lastTen => LastTenDay(),
  _ => FitrDay(),
};

class RamadanDay extends M7Stage with DayPanorama {
  RamadanDay() : super(daySpec(CardWorld.ramadan, '05'));

  final windows = <Offset>[];
  double get fx => wide ? W * .70 : W * .70;
  double get moonX => wide ? W * .555 : W * .60;
  double get _moonRest => wide ? 164 : 138;
  double get moonY => _moonRest + 30 * (1 - s(rise));

  @override
  Offset get source => Offset(fx, 300);

  List<(double, double, double)> get swags {
    final from = pastWords(wide ? W * .34 : W * .40, roof + 140), span = wide ? 330.0 : W * .66;
    final n = max(1, ((W + 40 - from) / span).ceil());
    return [for (int i = 0; i < n; i++) (from + i * span, from + (i + 1) * span, (wide ? 88.0 : 92.0) - (i.isOdd ? 16 : 0))];
  }

  double cord(double x, (double, double, double) g) {
    final q = (x - g.$1) / (g.$2 - g.$1);
    return roof - 4 + 4 * q * (1 - q) * (g.$3 + 5 * sin(t * .75 + g.$1));
  }

  @override
  Future<void> layDay() async {
    windows.clear();
    await sheetLayer('sky', () {
      daySky(const [0x5d3a78, 0xb4577c, 0xf07f73, 0xffc47c], horizon: 318, from: .30);
      stars(250, 1.1);
      grain(170, 310, 0xffdf9e, .5, .1);
      dayShade();
    });
    await sheetLayer('hills', () {
      dayRidge(272, 26, [0xa14d6e, 0xf28a72], 4, rim: 0xffcf92);
      dayRidge(292, 15, [0x7a3a62, 0xc4626c], 9, rim: 0xffb07a);
      final r = Random(519);
      for (int i = 0; i < W / 8; i++) {
        final x = -10 + i * 8.2, h = rand(r, 4, 20), y = 306.0;
        const k = 0x61334e;
        rect(x, y - h, 17, 54, k);
        if (i % 8 == 0) dot(x + 6, y - h, 6, k);
        if (i % 13 == 0) {
          rect(x + 6, y - h - 23, 3, 25, k);
          rect(x + 5, y - h - 19, 5, 4, k);
          line(x + 7.5, y - h - 27, x + 7.5, y - h - 17, k, .85);
        }
        line(x, y - h, x + 12, y - h, 0xffc98c, .75, .5);
        if (i % 2 == 0) rect(x + 3, y - h + 4, 1.5, 2, light, .7);
      }
    }, top: 236, dusk: .6);
    await sheetLayer('roofs', () {
      final m = fx + (wide ? 60 : 40);
      place(m, 332, wide ? 1.06 : .9, 0, () {
        rect(-62, -44, 124, 60, grad(-62, 0, 62, 0, [0x4c2348, 0x93405f, 0xe07a63, 0x7a3353]));
        for (int i = 0; i < 9; i++) {
          pointed(-52 + i * 13.0, -14, 8, 21, i % 3 == 1 ? 0xffbd63 : 0x2a1531, rim: 0xd98a5a);
        }
        rect(-65, -48, 130, 5, 0xf0a868);
        for (int i = 0; i < 17; i++) {
          rect(-63 + i * 7.8, -53, 4.4, 6, 0xb4566a);
        }
        rect(-34, -62, 68, 12, 0x7a3353);
        for (int i = 0; i < 9; i++) {
          pointed(-30 + i * 7.5, -51, 4, 9, i.isEven ? 0xffc46d : 0x2a1531);
        }
        const dome = 'M -38 -62 C -46 -86 -24 -106 0 -124 C 24 -106 46 -86 38 -62 Z';
        outline(dome, grad(-40, 0, 40, 0, [0x3c1c46, 0x82395f, 0xe67d6a, 0xffb476, 0x9a4460]), 0xffc88a, 1);
        for (int i = -4; i <= 4; i++) {
          final x = i * 8.6;
          path(Path()..moveTo(0, -122)..cubicTo(x * .7, -106, x * 1.24, -86, x, -62), 0xffd79b, .7, .6);
        }
        rect(-40, -64, 80, 3, honey);
        line(0, -122, 0, -142, honey, 1.4);
        dot(0, -129, 2.8, light);
        dot(0, -136, 1.7, light);
      });
      tower(m - (wide ? 104 : 78), 336, wide ? .84 : .72, false);
      tower(m + (wide ? 106 : 74), 330, wide ? .74 : .6, false);
      if (wide) tower(W * .47, 326, .46, false);
      final r = Random(125);
      final cols = (W / 62).ceil() + 2;
      for (int row = 0; row < 3; row++) {
        for (int j = 0; j < cols; j++) {
          final x = -30 + 62.0 * j - row * 14 + rand(r, -4, 4);
          final y = rand(r, 314, 338) + row * 32;
          final k = [0x8a3750, 0x552246, 0x2a1838][row];
          rect(x, y, 66, 124, grad(x, y, x, y + 88, [blend(k, 0xff9471, .22), k, 0x211836]));
          rect(x, y, 13, 119, blend(k, 0x150c28, .35));
          final v = r.nextInt(6);
          if (v == 0) {
            rect(x + 24, y - 24, 29, 24, k);
            rect(x + 21, y - 25, 35, 3, 0xf08a67);
            for (int i = 0; i < 4; i++) {
              rect(x + 27 + 6.6 * i, y - 20, 3.6, 16, 0x211531);
            }
          } else if (v < 3) {
            final dome = Path()..moveTo(x + 14, y)..cubicTo(x + 12, y - 18, x + 26, y - 24, x + 32, y - 30)..cubicTo(x + 38, y - 24, x + 52, y - 18, x + 50, y);
            path(dome, grad(x + 12, 0, x + 52, 0, [blend(k, 0x150c28, .3), blend(k, 0xff9471, .42)]));
            path(dome, 0xffbf73, .8, .7);
            line(x + 32, y - 30, x + 32, y - 38, honey, 1);
          }
          rect(x - 3, y - 5, 70, 5, blend(k, 0xff9471, .1));
          line(x - 3, y - 5, x + 67, y - 5, 0xffbf73, 1.3);
          final n = 3 + r.nextInt(3), gap = 46 / n;
          for (int i = 0; i < n; i++) {
            final on = r.nextDouble() < .52;
            final wx = x + 19 + i * gap, wy = y + 20;
            if (on) windows.add(p(wx, wy - 5));
            pointed(wx, wy, 5.6, 13, on ? 0xffb964 : 0x21152c, rim: on ? 0xffe3a4 : null);
          }
          for (int i = 0; i < 6; i++) {
            rect(x + 5 + 9.4 * i, y - 3.4, 4, 1.1, 0xffbc6b, .8);
          }
        }
      }
    }, top: 172, dusk: .55);
    await sheetLayer('near', () {
      palm(W - (wide ? 58 : 22), 446, wide ? 1.12 : .92, 0x251636, -.10);
      if (wide) {
        palm(W - 118, 452, .84, 0x251636, .12);
        palm(W * .455, 448, .8, 0x251636, .08);
      }
      calmLand(320, .5, k: 0x211836);
    }, top: 242);
  }

  @override
  void paintDay() {
    at(0, laySky);
    glowAt(fx, 316, wide ? 420 : 250, [0xffbf7a, 0xf2816e, 0xf2816e], [(.52 + .07 * sin(t * .6)) * rise, .16 * rise, 0]);
    twinkle(wide ? 40 : 22, W * .34, roof + 12, W, 220, seed: 21);
    final mx = moonX - cam * .35, live = 1 + .16 * sin(t * .8);
    final a = Path()..addOval(box(mx - 25, moonY - 25, 50, 50));
    final b = Path()..addOval(box(mx - 20, moonY - 33, 48, 49));
    glowAt(mx, moonY, 84 * live, [0xffe6b0, 0xffb98a, 0xffb98a], [.42 * rise * live, .12 * rise, 0]);
    hush();
    falling(every: 11, y1: 160);
    path(Path.combine(PathOperation.difference, a, b), grad(mx - 9, moonY - 25, mx - 5, moonY + 30, [0xffcb7c, 0xfffbe4]));
    sail(wide ? 6 : 3, 186, 246, .8, (x, y, z) => cloud(x, y, z, 0xf79a7c), speed: 8);
    at(.15, () => layer('hills'));
    at(.42, () {
      layer('roofs');
      for (int i = 0; i < windows.length; i++) {
        final w = windows[i];
        final on = e(.25, .7, rise * 1.1 - .35 * ((i * .618) % 1));
        if (on <= 0) continue;
        final q = on * clamp(.55 + .65 * sin(t * (.5 + .22 * (i % 4)) + i * 1.7));
        glowAt(w.dx, w.dy, 15, [0xffd27a, 0xff5c1d], [.8 * q, 0]);
        if (i % 3 == 0) rect(w.dx - 2.8, w.dy - 7, 5.6, 12, 0x21152c, .7 * on * s01(clamp(-1.2 * sin(t * .34 + i * 2.6) - .2)));
      }
    });
    motes(wide ? 26 : 14, 210, 420, 0xffd890, r: 1.7, speed: 11, up: 16);
    at(1.15, () => sway('near', root: 446, tall: 90, amount: 8));
    int lamp = 0;
    for (final g in swags) {
      final shape = Path()..moveTo(g.$1, cord(g.$1, g));
      for (double x = g.$1; x <= g.$2; x += 6) {
        shape.lineTo(x, cord(x, g));
      }
      path(shape, 0x2a1233, 2.1);
      path(shape, honey, .7);
      final n = wide ? 6 : 5;
      for (int i = 0; i < n; i++) {
        final x = mix(g.$1, g.$2, (i + .5) / n);
        if (x > W + 16) continue;
        lamp++;
        final low = _moonRest - cord(x, g);
        if ((x - moonX).abs() < 44 && low > -20 && low < 76) continue;
        hung(x, cord(x, g), (i.isEven ? 1.0 : .7) * (wide ? .92 : .84), lamp - 1);
      }
    }
  }

  void hung(double x, double y, double z, int i) {
    final on = clamp((rise - .30 - .07 * (i % 8)) / .22);
    place(x, y, z, (.17 + .10 * (1 - s(rise))) * sin(1.25 * t - x * .02 + .3 * sin(t * .5 + i)), () {
      line(0, 0, 0, 14, 0x3c1833, 1.55);
      dot(0, 8, 2.3, honey);
      if (on > 0) {
        final f = on * (.84 + .11 * sin(t * 2.7 + i * 2) + .05 * sin(t * 6.1 + i));
        glowAt(0, 29, 46, [0xffcf69, 0xfa7a38, 0xff853d], [.8 * f, .24 * f, 0]);
      }
      outline('M 0 12 L -12 19 L -9 39 L 0 45 L 9 39 L 12 19 Z',
        grad(-11, 0, 11, 0, on > 0
          ? [blend(0x5a2a3e, 0xe56825, on), blend(0x7c4048, 0xffcb43, on), blend(0x96584c, 0xfff4b1, on), blend(0x7c4048, 0xff993d, on), blend(0x4a2038, 0xc03a19, on)]
          : [0x5a2a3e, 0x7c4048, 0x96584c, 0x7c4048, 0x4a2038]),
        0x502035, 1.5);
      path('M -11 20 L 11 20 L 0 12 Z M -9 39 L 9 39 L 0 46 Z', 0x49213a);
      path('M -11 20 L 11 20 M -9 39 L 9 39 M -5 20 L -4 39 M 5 20 L 4 39', 0x752c26, 1.3);
      line(0, 43, 0, 52, honey, 1);
      dot(0, 52, 2, light);
    });
  }
}

class LastTenDay extends M7Stage with DayPanorama {
  LastTenDay() : super(daySpec(CardWorld.qadr, '06'));

  double get fx => wide ? W * .70 : W * .72;

  @override
  Offset get source => Offset(fx, 300);

  List<double> get gates => wide
      ? [for (double x = fx - 230.0 * 3; x < W + 80; x += 230) x]
      : [fx - 4];

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x10306c, 0x2b4d97, 0x7d7cab], horizon: 326, from: .36);
      stars(306, 5.2, band: wide ? .60 : .70);
      stars(290, .9, seed: 9);
      dayShade();
    });
    await sheetLayer('hall', () {
      dayRidge(302, 10, [0x1a2f5c, 0x3c4c80], 2, rim: 0x8fa3cf);
      tower(wide ? fx + 115 : fx + 58, 327, wide ? 1.12 : .94, true);
      if (wide) tower(fx - 345, 327, .92, true);
      rect(-20, 268, W + 40, 65, grad(0, 269, 0, 334, [0x122548, 0x183758, 0x071a35]));
      for (double x = -14; x < W + 16; x += 10) {
        place(x, 268, 1, 0, () => outline('M -3.4 0 L -3.4 -3 L 0 -8 L 3.4 -3 L 3.4 0', 0x2d4f8d, honey, .6));
      }
      line(-20, 268, W + 20, 268, honey, 1);
      line(-20, 273, W + 20, 273, 0x6f86b8, .7);
      for (double x = -12; x < W + 20; x += 23) {
        if (gates.any((g) => (x - g).abs() < 53)) continue;
        pointed(x, 325, 20, 45, grad(x, 282, x, 325, [0xe07b2b, 0xffc856, 0xfff7cf]), rim: honey);
        line(x - 11.5, 281, x - 11.5, 326, 0xbfcbe6, 1.2);
        rect(x - 13, 322, 4, 6, 0x0c1629);
        line(x, 293, x, 301, 0x5b2f22, .8);
        dot(x, 303, 2.2, 0xffffef);
      }
      for (final x in gates) {
        rect(x - 43, 232, 86, 97, grad(x, 234, x + 30, 336, [0x295394, 0x011537]));
        rule(x - 42, 234, 84, 92, honey, 1);
        rect(x - 46, 228, 92, 6, 0x152843);
        line(x - 46, 228, x + 46, 228, honey, 1);
        pointed(x, 327, 66, 84, 0x112344, rim: light);
        pointed(x, 325, 54, 76, grad(x, 251, x, 324, [0xac4a1b, 0xffb947, 0xfff2bd]), rim: honey);
        for (int i = -1; i <= 1; i++) {
          pointed(x + i * 15, 326, 12, 46, grad(0, 284, 0, 329, [0xd4742a, 0xffd873, 0xfffbdf]), rim: 0x8c4322);
        }
        line(x, 252, x, 270, 0x6a321e, 1);
        place(x, 270, 1, 0, () => outline('M -6 0 L 6 0 L 4 7 Q 0 10 -4 7 Z', 0xffffe0, 0x8a4a20, .8));
        for (int i = 0; i < 8; i++) {
          for (final k in [-1, 1]) {
            place(x + k * 37.0, 242 + i * 10.5, 1, 0, () => path(star(4.5, 8), 0xabccd2, .7));
          }
        }
        for (int i = 0; i < 12; i++) {
          place(x - 39 + 7.0 * i, 228, 1, 0, () => outline('M -3 0 L -3 -3 L 0 -7 L 3 -3 L 3 0', 0x335896, honey, .68));
        }
      }
    }, top: 112, dusk: .84);
    await sheetLayer('court', () {
      rect(-20, 328, W + 40, 116, grad(0, 328, 0, 432, [0x37548a, 0x1d467d, 0x0b2047]));
      line(-20, 328, W + 20, 328, honey, 1.7);
      for (double x = -12; x < W + 20; x += 23) {
        final gate = gates.any((g) => (x - g).abs() < 30);
        if (!gate && gates.any((g) => (x - g).abs() < 53)) continue;
        final lean = (x - fx) * .16;
        final shape = Path()..moveTo(x - 10, 329)..lineTo(x + 10, 329)..lineTo(x + 17 + lean, 441)..lineTo(x - 17 + lean, 441)..close();
        path(shape, grad(0, 329, 0, gate ? 440 : 412, [light, 0xf6a24d, 0x668adf], null, [gate ? .72 : .5, gate ? .34 : .2, 0]));
      }
      for (int i = 0; i < 12; i++) {
        final y = 331 + i * i * .86;
        line(-20, y, W + 20, y, 0x0b203a, .65, .6);
        line(-20, y + 1, W + 20, y + 1, 0xffeab5, .4, .4);
      }
      for (double x = fx % 24 - 24 * 30; x < W + 24 * 30; x += 24) {
        line(x, 329, fx + (x - fx) * 3.1, 446, 0x0a2541, .6, .6);
      }

    }, top: 319);
  }

  void _veils() {
    const sheets = 7, sides = 2 * sheets - 1, rows = 6;
    final n = wide ? 9 : 6, high = 330 - roof;
    final pos = Float32List(n * sides * 2 * (rows + 1) * 2), col = Int32List(pos.length ~/ 2);
    final tri = Uint16List(n * sides * rows * 6);
    int v = 0, k = 0;
    for (int i = 0; i < n; i++) {
      final x = mix(max(day.textEnd, W * .34), W * 1.04, (i + .5) / n) + (wide ? 52 : 34) * sin(t * .34 + i * 1.9);
      final w = 18 + 24 * ((i * .618) % 1) + 7 * sin(t * .5 + i), a = .34 * pw(.5 + .5 * sin(t * (.6 + .1 * (i % 3)) + i * 2.3), 1.4) * rise;
      final inks = [
        for (int r = 0; r <= rows; r++)
          if (r / rows case final d)
            (
              Color.lerp(const Color(0xffdfe9ff), const Color(0xfffff0c8), min(1, d * 2))!.toARGB32() & 0xffffff,
              d < .5 ? mix(a / 7, a / 9, d * 2) : mix(a / 9, 0, d * 2 - 1),
            ),
      ];
      for (int j = 0; j < sides; j++) {
        final many = sheets - (j - sheets + 1).abs();
        final from = j < sheets ? j - sheets : j - sheets + 1, to = j < sheets - 1 ? from + 1 : j - sheets + 2;
        for (int r = 0; r <= rows; r++) {
          final d = r / rows, half = w * mix(.5, 1.6, d) / sheets, middle = x - 22 * d, y = roof + high * d;
          final ink = ((255 * (1 - pow(1 - inks[r].$2, many))).round() << 24 | inks[r].$1).toSigned(32);
          for (final side in [from, to]) {
            pos[v * 2] = middle + half * side;
            pos[v * 2 + 1] = y;
            col[v++] = ink;
          }
          if (r == 0) continue;
          for (final m in const [4, 3, 2, 3, 1, 2]) {
            tri[k++] = v - m;
          }
        }
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, pos, colors: col, indices: tri);
    c.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  @override
  void paintDay() {
    at(0, () => laySky(274));
    group(() {
      c.translate(-cam * .4, 0);
      twinkle(wide ? 90 : 46, W * .3, roof + 10, W + 10, 262);
    });
    _veils();
    falling(every: 6.5, y1: 190);
    glowAt(fx, 316, wide ? 460 : 240, [0xffb46a, 0xb98cc0, 0xb98cc0], [(.42 + .09 * sin(t * .7)) * rise, .12 * rise, 0]);
    hush();
    at(.35, () {
    layer('hall');
    layer('court');
    for (final x in gates) {
      final q = (.82 + .18 * sin(t * .9 + x)) * rise;
      glowAt(x, 304, 78, [0xffc061, 0xef922c, 0xef922c], [.5 * q, .16 * q, 0]);
      for (int i = 0; i < 11; i++) {
        final y = 336 + i * 8.6, w = (9 + 1.5 * i) * (.7 + .3 * sin(t * .8 + i * 1.9));
        line(x - w + 6 * sin(t * .9 + i), y, x + w + 6 * sin(t * .9 + i), y, 0xfff0c4, 1.5, .7 * (.55 + .45 * sin(t * 1.1 + i * 2.4)) * rise);
      }
    }
    int bay = 0;
    for (double x = -12; x < W + 20; x += 23, bay++) {
      if (x < day.textEnd * .9 || gates.any((g) => (x - g).abs() < 53)) continue;
      glowAt(x, 303, 19, [0xfff3c0, 0xffb648, 0xffb648], [(.55 + .4 * sin(t * (1.5 + .23 * (bay % 5)) + bay * 2.3)) * rise, .16, 0]);
    }
    });
    motes(wide ? 22 : 12, 220, 420, 0xffeab0, r: 1.5, speed: 7, up: 22);
  }
}

class FitrDay extends M7Stage with DayPanorama {
  FitrDay() : super(daySpec(CardWorld.eid, '11'));

  double get dx => (wide ? W * .70 : W - 142) - 252;
  double get sunX => wide ? dx + 418 : W - 62;

  @override
  Offset get source => Offset(dx + 252, 272);

  @override
  Future<void> layDay() async {
    await sheetLayer('sky', () {
      daySky(const [0x2f938f, 0x9ed2c0, 0xffdf92, 0xffb469], horizon: 306, from: .27);
      grain(120, 296, 0xfff5c4, .55, .12);
      dayShade();
    });
    await sheetLayer('hills', () {
      dayRidge(236, 24, [0xf0a65c, 0xffd685], 6, rim: light);
      dayRidge(262, 16, [0xe08a4c, 0xffc472], 2, rim: light);
    }, top: 200, dusk: .84);
    await sheetLayer('town', () {
      final rng = Random(79);
      for (double x = -30; x < W + 20; x += 39) {
        final y = rand(rng, 226, 264);
        rect(x, y, 47, 102, grad(x, y, x + 42, y, [0xe89649, 0xffce72]));
        rect(x, y, 8, 99, 0xa5512f);
        for (int j = 0; j < 4; j++) {
          rect(x + 11 * j, y - 5, 6, 6, 0xf8c36b);
          pointed(x + 15 + 8.0 * j, y + 23, 4, 10, j == rng.nextInt(4) ? 0x117a74 : 0x7a2b31);
        }
        rect(x, y + 3, 48, 2, 0xa54523);
        if (rng.nextInt(5) == 0) {
          outline('M 0 0', 0xffffff);
          final dome = Path()..moveTo(x + 6, y)..cubicTo(x + 4, y - 16, x + 18, y - 22, x + 23, y - 28)..cubicTo(x + 28, y - 22, x + 42, y - 16, x + 40, y);
          path(dome, grad(x + 4, 0, x + 42, 0, [0x0f6f6c, 0x3aa892, 0xc9d69a]));
          path(dome, light, .9);
          line(x + 23, y - 28, x + 23, y - 38, bronze, 1.2);
          dot(x + 23, y - 34, 1.8, honey);
        }
      }
      if (wide) {
        for (final (x, y, z, l) in [(W * .40, 300.0, .7, .1), (W * .47, 304.0, .62, -.1), (W * .90, 300.0, .74, .1), (W * .985, 304.0, .9, -.14)]) {
          palm(x, y, z, 0x34665a, l);
        }
      }
    }, top: 169, dusk: .92);
    await sheetLayer('ground', () {
      rect(-20, 297, W + 40, 150, grad(0, 297, 0, 400, [0xffc862, 0xd98a3c, 0xa04a2a]));
      final r = Random(4);
      for (int i = 0; i < W * .9; i++) {
        final x = rand(r, -20, W), y = rand(r, 302, 440);
        line(x, y, x + rand(r, 1, 9), y - .52, i.isEven ? 0xaa5026 : 0xffedd2, .73, .34);
      }
    }, top: 289);
    await bake('gate', const Rect.fromLTRB(30, 170, 500, 444), () {
      eidTown();
    }, day.px);
    await sheetLayer('near', () {
      final gx = dx + 252;
      for (int i = 0; i < (wide ? 34 : 13); i++) {
        final x = wide ? W * .36 + i * W * .0195 : 176 + i * 25.0;
        if ((x - gx - 6).abs() < 66) continue;
        bush(x, 316 + 8 * sin(i * 2.4), 24 + 6 * sin(i * 1.7), 0x2c7a55, flowers: i.isOdd);
      }
      palm(W - (wide ? 90 : 18), 400, wide ? 1.12 : .98, 0x105648, -.16);
      for (int i = 0; i < 5; i++) {
        bush(W - 20 - i * (wide ? 44.0 : 24), 424 - i * 1.0, 42 - i * 3.0, 0x1c5841, flowers: true);
      }
      calmLand(250, .62);
    }, top: 172);
  }

  @override
  void paintDay() {
    at(0, () => laySky(303));
    final sy = (wide ? 128.0 : 118.0) + 84 * (1 - s(rise)), sx = sunX - cam * .35, live = 1 + .12 * sin(t * .9);
    rays(sx, sy, wide ? 460 : 330, 0xfff6c8, .36, n: 13);
    glowAt(sx, sy, 210 * live, [0xfff0b4, 0xffd27c, 0xffd27c], [.6 * rise * live, .2 * rise, 0]);
    hush();
    sun(sx, sy, 23);
    sail(wide ? 7 : 4, 146, 216, .95, (x, y, z) => cloud(x, y, z, 0xffb87c), speed: 9);
    flock(wide ? 176 : 92, 0x7a3f2a, every: 21);
    at(.1, () => layer('hills'));
    at(.3, () => layer('town'));
    at(.42, () => layer('ground'));
    at(.42, () {
      c.translate(dx, 0);
      c.save();
      final gate = Path()..addRect(const Rect.fromLTRB(186, 170, 322, 299));
      final way = Path()..moveTo(242, 297);
      for (int i = -100; i <= 100; i++) {
        final f = 1 - i.abs() / 100;
        way.lineTo(road(f) + i.sign * (12 + f * 66) + (i > 0 ? 42 * f : 0), 297 + 150 * f * f);
      }
      gate.addPath(way..close(), Offset.zero);
      c.clipPath(gate);
      layer('gate');
      c.restore();
      morning(flower: _flower);
    });
    at(.42, () { c.translate(dx, 0); _flags(); });
    at(1.05, () => sway('near', root: 440, tall: 80, amount: 7));
    _garlands();
    _petals();
  }

  final _opened = <double, int>{};

  void _flower(double x, double y, double radius, double rot, {double open = 1, bool second = false}) {
    if (open <= 0) return;
    const steps = 40;
    final step = (open * steps).round(), id = 'bloom $radius';
    if (_opened[radius] != step) dropLayer(id);
    _opened[radius] = step;
    place(x, y, 1, rot, () => stamp(id, Rect.fromCircle(center: Offset.zero, radius: radius * 1.35 + 1), 0, 0,
      () => bloom(0, 0, radius, 0, open: step / steps, second: second)));
  }

  void _flags() {
    for (int j = wide ? 0 : 1; j < 2; j++) {
      final x = 160.0 + 184 * j;
      line(x, 341, x, 236, 0x70301a, 2.1);
      line(x + .63, 340, x + .63, 238, light, .63);
      dot(x, 234, 3.3, honey);
      place(x, 238, 1, 0, () {
        final cloth = Path()..moveTo(0, 0);
        double fly(double x) => 5.2 * (x / 49) * sin(x * .13 - t * 4.6 + j) - 1.5 * (x / 49) * wind(x + j * 90);
        for (double x = 4; x <= 49; x += 3) {
          cloth.lineTo(x, fly(x) + 2 * sin(x * .06));
        }
        cloth.lineTo(40, 13 + fly(40));
        for (double x = 48; x >= 0; x -= 3) {
          cloth.lineTo(x, 22 + fly(x) + 2 * sin(x * .06));
        }
        cloth.close();
        outline(cloth, grad(0, 0, 48, 0, [0x0b5f5e, 0x23a08e, 0x0c625f, 0x3bb39a]), light, .8);
        place(12, 11 + fly(12), 1, 0, () => path(star(6, 8), light));
      });
    }
  }

  void _garlands() {
    final from = pastWords(wide ? W * .36 : W * .46, roof + 84), span = wide ? 300.0 : W * .58;
    for (double a = from; a < W; a += span) {
      final b = a + span;
      double y(double x) { final q = (x - a) / span; return roof - 3 + 4 * q * (1 - q) * ((wide ? 66 : 70) + 6 * sin(t * .85 + a)); }
      final cordPath = Path()..moveTo(a, y(a));
      for (double x = a; x <= b; x += 6) {
        cordPath.lineTo(x, y(x));
      }
      path(cordPath, 0x74371f, 1.2);
      final n = wide ? 13 : 11;
      for (int i = 0; i < n; i++) {
        final x = mix(a, b, (i + .5) / n);
        final drop = clamp((rise - .12 - .035 * i) / .25);
        place(x, y(x), (wide ? 1 : .92) * out(drop), .34 * wind(x * 2.2) + .1 * sin(t * 2.6 + i * .9), () {
          final k = [0xd8432a, 0xffb629, 0x118a80, 0xf5793a, 0xfff0c0][i % 5];
          outline('M -8 0 L 8 0 L 6 15 L 0 10 L -6 15 Z', grad(-8, 0, 8, 0, [blend(k, 0x5a1a20, .22), k, blend(k, light, .35)]), blend(k, 0x4a1a20, .5), .7);
          place(0, 5, 1, 0, () => path(star(2.6, 8), k == 0xfff0c0 ? 0xd8432a : 0xfff5cf));
        });
      }
    }
  }

  void _petals() => blown(wide ? 54 : 26, petalInk, y0: 40, y1: 380, speed: 40);
}
