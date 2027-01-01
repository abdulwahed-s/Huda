import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'day_scene.dart';

/// What keeps a day alive while Home rests: wind, water, light and depth.
/// The painted layers are baked once; here they only bend and drift.
extension DayLife on DayPanorama {
  /// A slow breath of the camera. The middle of the view stays, the near
  /// moves one way and the far the other.
  double get cam => (wide ? 26 : 16) * sin(t * .46);

  /// [near] is 0 at the horizon, 1 at the foot.
  void at(double near, void Function() f) => group(() {
    c.translate(cam * (near - .4) + drift * (near - .4), 0);
    f();
  });

  /// Draws a baked layer bent by [move], as one smooth cloth.
  void bend(
    String id,
    Offset Function(double x, double y) move, {
    double step = 20,
    bool pinned = true,
  }) {
    final b = bounds[id]!;
    final cloth = cloths[id] ??= Cloth(layers[id]!, b, step);
    final pos = cloth.corners;
    int k = 0;
    for (int j = 0; j <= cloth.ny; j++) {
      final y = b.top + b.height * j / cloth.ny;
      for (int i = 0; i <= cloth.nx; i++) {
        final x = b.left + b.width * i / cloth.nx, o = move(x, y);
        // The two outer edges never leave the frame.
        final hold = pinned
            ? clamp((x - b.left) / 60) * clamp((b.right - x) / 60)
            : 1.0;
        pos[k++] = x + o.dx * hold;
        pos[k++] = y + o.dy;
      }
    }
    final v = Vertices.raw(
      VertexMode.triangles,
      pos,
      textureCoordinates: cloth.texture,
      indices: cloth.triangles,
    );
    c.drawVertices(v, BlendMode.srcOver, cloth.ink);
    v.dispose();
  }

  /// The wind as it crosses the view, with a gust now and then.
  double wind(double x) {
    final gust = .75 + .55 * pw(max(0.0, sin(t * .37 - x * .0018)), 3);
    return gust * (sin(t * 1.55 - x * .017) + .45 * sin(t * 2.9 - x * .041 + 1.3)) / 1.3 + .25 * (gust - .75);
  }

  /// Plants: still at the root ([root]), free at the top.
  void sway(String id, {double root = 438, double tall = 70, double amount = 5, double step = 16}) => bend(id, (x, y) {
    final h = min(1.5, max(0.0, (root - y) / tall));
    final d = amount * pw(h, 1.35) * wind(x);
    return Offset(d, d.abs() * .12 * h);
  }, step: step);

  /// Water below [top]: still at the shore, rolling towards us.
  void swell(String id, double top, {double amount = 1}) => bend(id, (x, y) {
    final h = clamp((y - top) / (foot - top));
    if (h <= 0) return Offset.zero;
    return Offset(
      amount * 7 * h * sin(y * .11 - t * 1.05 + x * .006),
      amount * 3.2 * h * sin(x * .034 + t * 1.25 + y * .07),
    );
  }, step: 14);

  /// Light on moving water: short lines that slide and flash.
  void glitter(double top, int ink, {int n = 60, double a = .5, double from = -20}) {
    for (int i = 0; i < n * W / 480; i++) {
      final h = (i * .6180) % 1, y = top + 3 + (foot - top) * pw(h, 1.35);
      final speed = (5 + 15 * h) * (i.isEven ? 1 : -.7);
      final span = W + 60 - from, x = from + ((i * .3819 * span * 1.7 + t * speed) % span + span) % span;
      final f = sin(t * (.9 + .3 * (i % 5)) + i * 2.4);
      if (f <= 0) continue;
      final w = (2.5 + 13 * h) * (.5 + .5 * f);
      line(x - w, y + 1.4 * h * sin(t * 1.25 + x * .034), x + w, y + 1.4 * h * sin(t * 1.25 + x * .034), ink, .7 + 1.1 * h, a * f * rise);
    }
  }

  /// A soft shape as a small mesh, so it fades with no edge and no blur. [at]
  /// gives a point and its strength, across (-1 to 1) and along (0 to 1).
  void soft(int across, int along, int ink, (double, double, double) Function(double q, double d) at) {
    final n = (across + 1) * (along + 1), row = across + 1;
    final pos = Float32List(n * 2), col = Int32List(n), tri = Uint16List(across * along * 6);
    int v = 0, k = 0;
    for (int j = 0; j <= along; j++) {
      for (int i = 0; i <= across; i++, v++) {
        final (x, y, a) = at(2 * i / across - 1, j / along);
        pos[v * 2] = x;
        pos[v * 2 + 1] = y;
        col[v] = ((255 * clamp(a)).round() << 24 | ink).toSigned(32);
        if (i == 0 || j == 0) continue;
        for (final m in [v, v - 1, v - row, v - 1, v - row - 1, v - row]) {
          tri[k++] = m;
        }
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, pos, colors: col, indices: tri);
    c.drawVertices(mesh, BlendMode.dst, Paint());
    mesh.dispose();
  }

  /// Soft beams about the sun, each with its own breath. None reach the words.
  void rays(double x, double y, double r, int ink, double a, {int n = 11, double from = 0, double to = 2 * pi}) {
    final round = to - from > 6;
    for (int i = 0; i < n; i++) {
      final o = from + (to - from) * ((i + .5) / n) + (round ? t * .02 : .05 * sin(t * .4 + i * 1.7));
      final live = .2 + .8 * pw(.5 + .5 * sin(t * (.6 + .13 * (i % 4)) + i * 2.2), 1.4);
      final side = clamp((x + r * .8 * cos(o) - day.textEnd) / 130);
      if (side <= 0) continue;
      final w = (to - from) / n * (.34 + .14 * (i % 3)), reach = r * (.8 + .2 * live) - 20;
      soft(8, 5, ink, (q, d) {
        final far = 20 + reach * d, g = o + q * w;
        return (x + far * cos(g), y + far * sin(g), a * live * side * rise * s01(1 - q.abs()) * (1 - s01(d)));
      });
    }
  }

  /// Long veils of sand that the wind draws over open land.
  void veils(double y0, double y1, int ink, {int n = 5, double a = .4, double speed = 38}) {
    for (int i = 0; i < n * (wide ? 2 : 1); i++) {
      final h = (i * .618 + .15) % 1, y = mix(y0, y1, h), long = mix(130, 270, h), span = W + long + 40;
      final x = (i * .3819 * span + t * speed * (.7 + .8 * h)) % span - long, thick = mix(4, 13, h);
      soft(6, 18, ink, (q, d) => (
        x + long * d,
        y + 7 * sin(d * 5.2 + t * 1.1 + i * 2) - 12 * d * (1 - d) + q * thick * (.5 + .5 * sin(pi * d)),
        a * rise * s01(1 - q.abs()) * sin(pi * d) * (.6 + .4 * sin(d * 9 - t * 2.2 + i)),
      ));
    }
  }

  /// The shade of passing clouds on open land.
  void shades(double y0, double y1, {double a = .2, int k = 0x2a1530, double speed = 17}) {
    final span = W + 520;
    for (int i = 0; i < (wide ? 5 : 3); i++) {
      final x = (i * span / (wide ? 5 : 3) + t * speed * (wide ? 2.4 : 1.4)) % span - 260, y = mix(y0, y1, .25 + .5 * ((i * .618) % 1));
      place(x, y, 185, -.05, () => dot(0, 0, 1, radial(0, 0, 1, [k, k, k], [a, a * .7, 0])), (y1 - y0) * .46);
    }
  }

  /// Clouds that cross the sky beside the greeting, and thin out at its edge.
  void sail(int n, double y0, double y1, double z, void Function(double x, double y, double z) draw, {double speed = 5}) {
    final lo = max(day.textEnd + 30, W * .3), span = W + 120 - lo;
    for (int i = 0; i < n; i++) {
      final k = z * (.62 + .5 * ((i * .43) % 1)), y = mix(y0, y1, (i * .57 + .12) % 1);
      final q = ((i / n + .13 + t * speed * (wide ? 2.3 : 1.5) * (.7 + .5 * ((i * .618) % 1)) / span) % 1), x = lo + 86 * k * .4 + span * q;
      final show = s01(clamp(q / .16)) * (1 - s01(clamp((q - .9) / .1)));
      if (show <= 0) continue;
      if (show >= .995) {
        draw(x, y, k);
      } else {
        c.saveLayer(Rect.fromLTRB(x - 100 * k, y - 40 * k, x + 100 * k, y + 24 * k), Paint()..color = Color.fromRGBO(0, 0, 0, show));
        draw(x, y, k);
        c.restore();
      }
    }
  }

  /// A few far birds: three strokes of ink, never more.
  void flock(double y, int ink, {double every = 23, int n = 6, double z = 1}) {
    final q = (t % every) / every, lo = max(day.textEnd, W * .3);
    if (q > .8) return;
    final x0 = W + 30 - (W + 90 - lo) * q / .8, show = clamp((x0 - lo) / 60) * rise;
    for (int i = 0; i < n; i++) {
      final row = (i + 1) ~/ 2, x = x0 + row * 11 * z + 3 * sin(t * .7 + i), y0 = y + (i.isEven ? 1 : -1) * row * 4.6 * z + 3 * sin(t * .5 + i * .8);
      final f = 3.0 * sin(t * 7.5 + i * 1.3) * z, w = 5.2 * z;
      path(Path()..moveTo(x - w, y0 - f)..quadraticBezierTo(x - w * .4, y0 - f * .5 - 1.4 * z, x, y0)..quadraticBezierTo(x + w * .4, y0 - f * .5 - 1.4 * z, x + w, y0 - f), ink, 1.1 * z, .75 * show);
    }
  }

  /// A star falls, once in a while.
  void falling({double every = 8.5, double y0 = 40, double y1 = 170}) {
    final n = (t / every).floor(), q = (t - n * every) / 1.15;
    if (q > 1) return;
    final lo = max(day.textEnd + 20, W * .42), x = lo + (W - lo) * (.35 + .6 * ((n * .618) % 1)), y = mix(max(roof + 14, y0), y1, .05 + .4 * ((n * .381) % 1));
    final run = 150 * s(q), a = sin(pi * q) * rise;
    final from = p(x - run, y + run * .42), tail = p(x - max(0, run - 70), y + max(0, run - 70) * .42);
    path(Path()..moveTo(from.dx, from.dy)..lineTo(tail.dx, tail.dy), linear2(from, tail, 0xfffbe2, a), 1.5);
    dot(from.dx, from.dy, 1.7, 0xffffff, a);
  }

  Shader linear2(Offset a, Offset b, int k, double alpha) => grad(a.dx, a.dy, b.dx, b.dy, [k, k], null, [alpha, 0]);

  /// 0 over the logo and the words, 1 away from them.
  double _clearOf(double x, double y) {
    if (day.textEnd <= 0) return 1;
    final dx = (x - day.textEnd - 12) / 46, dy = ((y - day.textMid).abs() - day.textTall * .5 - 26) / 34;
    return s01(clamp(max(dx, dy)));
  }

  /// Motes of light, dust or petals carried by the wind across the view.
  void motes(int n, double y0, double y1, int ink, {double r = 1.6, double speed = 13, double up = 10, double a = .8, bool glow = true}) {
    final lo = W * .28, span = W * 1.1 - lo;
    for (int i = 0; i < n; i++) {
      final q = (t * speed * (.6 + .7 * ((i * .43) % 1)) / span + i * .618) % 1;
      final x = lo + span * q, y = mix(y0, y1, (i * .381) % 1) - up * 3 * q + up * sin(q * 9 + i * 2);
      final f = a * sin(pi * q) * (.55 + .45 * sin(t * 1.7 + i * 2.1)) * _clearOf(x, y) * rise, z = r * (.6 + .8 * ((i * .27) % 1));
      if (glow) glowAt(x, y, z * 5, [ink, ink], [.4 * f, 0]);
      dot(x, y, z, ink, f);
    }
  }

  /// Petals and leaves on the wind.
  void blown(int n, List<int> inks, {double y0 = 60, double y1 = 420, double speed = 34, double z = 1}) {
    final span = W * .95;
    for (int i = 0; i < n; i++) {
      final v = .55 + .7 * ((i * .43) % 1), q = (t * speed * v / span + .05 * sin(t * .37 + i * .1) + i * .618) % 1;
      final x = W * 1.06 - span * q, y = mix(y0, y1, (i * .381) % 1) + 70 * q * v + 13 * sin(q * 11 + i * 2.2);
      final a = s01(clamp(q / .1)) * (1 - s01(clamp((q - .8) / .2))) * _clearOf(x, y) * rise;
      if (a <= 0) continue;
      place(x, y, (1.1 + .7 * ((i * .27) % 1)) * z * a, t * (1.2 + .5 * v) + i * 2, () {
        path('M -5 0 Q 0 -4 5 0 Q 0 4.6 -5 0', inks[i % inks.length], 0, .96);
        path('M -4 0 Q 0 1 4 -1', light, .5, .8);
      }, (1.1 + .7 * ((i * .27) % 1)) * z * a * (.3 + .7 * sin(t * 2.3 + i * 1.7).abs()));
    }
  }
}
