import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'day_scene.dart';

final _flat = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

extension DayLife on DayPanorama {
  double get cam => (wide ? 26 : 16) * sin(t * .46);

  void at(double near, void Function() f) => group(() {
    c.translate(cam * (near - .4) + drift * (near - .4), 0);
    f();
  });

  void bend(
    String id,
    Offset Function(double y) Function(double x) column, {
    double step = 20,
    bool pinned = true,
  }) => _drape(id, step, (cloth) {
    for (int i = 0; i <= cloth.nx; i++) {
      final x = cloth.xs[i], move = column(x), hold = pinned ? _hold(cloth, x) : 1.0;
      for (int j = 0, k = i * 2; j <= cloth.ny; j++, k += (cloth.nx + 1) * 2) {
        final y = cloth.ys[j], o = move(y);
        cloth.corners[k] = x + o.dx * hold;
        cloth.corners[k + 1] = y + o.dy;
      }
    }
  });

  void tide(
    String id,
    (double reach, double swing) Function(double y) row,
    (double side, double lift) Function(double x) column, {
    double step = 20,
  }) => _drape(id, step, (cloth) {
    final rows = [for (final y in cloth.ys) row(y)], corners = cloth.corners, wide = (cloth.nx + 1) * 2;
    for (int i = 0; i <= cloth.nx; i++) {
      final x = cloth.xs[i], hold = _hold(cloth, x);
      final (side, lift) = column(x);
      for (int j = 0, k = i * 2; j <= cloth.ny; j++, k += wide) {
        final (reach, swing) = rows[j];
        corners[k] = x + reach * (side + swing) * hold;
        corners[k + 1] = cloth.ys[j] + reach * lift;
      }
    }
  });

  double _hold(Cloth cloth, double x) => clamp((x - cloth.box.left) / 60) * clamp((cloth.box.right - x) / 60);

  void _drape(String id, double step, void Function(Cloth cloth) move) {
    final cloth = cloths[id] ??= Cloth(layers[id]!, bounds[id]!, step, filled[id]);
    if (cloth.triangles.isEmpty) return;
    move(cloth);
    final v = Vertices.raw(
      VertexMode.triangles,
      cloth.corners,
      textureCoordinates: cloth.texture,
      indices: cloth.triangles,
    );
    c.drawVertices(v, BlendMode.srcOver, cloth.ink);
    v.dispose();
  }

  double wind(double x) {
    final blow = max(0.0, sin(t * .37 - x * .0018)), gust = .75 + .55 * blow * blow * blow;
    return gust * (sin(t * 1.55 - x * .017) + .45 * sin(t * 2.9 - x * .041 + 1.3)) / 1.3 + .25 * (gust - .75);
  }

  void sway(String id, {double root = 438, double tall = 70, double amount = 5, double step = 16}) => _drape(id, step, (cloth) {
    final nx = cloth.nx, ny = cloth.ny, corners = cloth.corners, wide = (nx + 1) * 2;
    final rows = Float64List((ny + 1) * 3);
    for (int j = 0, r = 0; j <= ny; j++, r += 3) {
      final y = cloth.ys[j], high = min(1.5, max(0.0, (root - y) / tall));
      rows[r] = y;
      rows[r + 1] = high;
      rows[r + 2] = amount * pw(high, 1.35);
    }
    for (int i = 0; i <= nx; i++) {
      final x = cloth.xs[i], w = wind(x), hold = _hold(cloth, x);
      for (int j = 0, k = i * 2, r = 0; j <= ny; j++, k += wide, r += 3) {
        final d = rows[r + 2] * w;
        corners[k] = x + d * hold;
        corners[k + 1] = rows[r] + d.abs() * .12 * rows[r + 1];
      }
    }
  });

  void swell(String id, double top, {double amount = 1}) => _drape(id, 14, (cloth) {
    final nx = cloth.nx, ny = cloth.ny, corners = cloth.corners, wide = (nx + 1) * 2;
    final rows = Float64List((ny + 1) * 7);
    for (int j = 0, r = 0; j <= ny; j++, r += 7) {
      final y = cloth.ys[j], h = clamp((y - top) / (foot - top));
      rows[r] = amount * 7 * h;
      rows[r + 1] = sin(y * .11 - t * 1.05);
      rows[r + 2] = cos(y * .11 - t * 1.05);
      rows[r + 3] = y;
      rows[r + 4] = amount * 3.2 * h;
      rows[r + 5] = sin(t * 1.25 + y * .07);
      rows[r + 6] = cos(t * 1.25 + y * .07);
    }
    for (int i = 0; i <= nx; i++) {
      final x = cloth.xs[i], hold = _hold(cloth, x);
      final s1 = sin(x * .006), c1 = cos(x * .006), s2 = sin(x * .034), c2 = cos(x * .034);
      for (int j = 0, k = i * 2, r = 0; j <= ny; j++, k += wide, r += 7) {
        corners[k] = x + rows[r] * (rows[r + 1] * c1 + rows[r + 2] * s1) * hold;
        corners[k + 1] = rows[r + 3] + rows[r + 4] * (s2 * rows[r + 6] + c2 * rows[r + 5]);
      }
    }
  });

  void glitter(double top, int ink, {int n = 60, double a = .5, double from = -20}) {
    for (int i = 0; i < n * W / 480; i++) {
      final h = (i * .6180) % 1, y = top + 3 + (foot - top) * pw(h, 1.35);
      final speed = (5 + 15 * h) * (i.isEven ? 1 : -.7);
      final span = W + 60 - from, x = from + ((i * .3819 * span * 1.7 + t * speed) % span + span) % span;
      final f = sin(t * (.9 + .3 * (i % 5)) + i * 2.4);
      if (f <= 0) continue;
      final w = (2.5 + 13 * h) * (.5 + .5 * f), level = y + 1.4 * h * sin(t * 1.25 + x * .034);
      line(x - w, level, x + w, level, ink, .7 + 1.1 * h, a * f * rise);
    }
  }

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

  static const _across = 8, _along = 5, _points = (_across + 1) * (_along + 1);

  static final _side = Float64List.fromList([for (int i = 0; i <= _across; i++) _smooth(1 - (2 * i / _across - 1).abs())]);
  static final _far = Float64List.fromList([for (int j = 0; j <= _along; j++) 1 - _smooth(j / _along)]);
  static double _smooth(double x) => x * x * (3 - 2 * x);

  void rays(double x, double y, double r, int ink, double a, {int n = 11, double from = 0, double to = 2 * pi}) {
    final round = to - from > 6;
    final pos = Float32List(n * _points * 2), col = Int32List(n * _points), tri = Uint16List(n * _across * _along * 6);
    int v = 0, k = 0;
    for (int i = 0; i < n; i++) {
      final o = from + (to - from) * ((i + .5) / n) + (round ? t * .02 : .05 * sin(t * .4 + i * 1.7));
      final live = .2 + .8 * pw(.5 + .5 * sin(t * (.6 + .13 * (i % 4)) + i * 2.2), 1.4);
      final side = clamp((x + r * .8 * cos(o) - day.textEnd) / 130);
      if (side <= 0) continue;
      final w = (to - from) / n * (.34 + .14 * (i % 3)), reach = r * (.8 + .2 * live) - 20;
      final strength = a * live * side * rise;
      for (int i = 0; i <= _across; i++) {
        final g = o + (2 * i / _across - 1) * w, dx = cos(g), dy = sin(g), light = strength * _side[i];
        for (int j = 0, m = v + i; j <= _along; j++, m += _across + 1) {
          final far = 20 + reach * (j / _along);
          pos[m * 2] = x + far * dx;
          pos[m * 2 + 1] = y + far * dy;
          col[m] = ((255 * clamp(light * _far[j])).round() << 24 | ink).toSigned(32);
        }
      }
      for (int j = 0; j < _along; j++) {
        for (int i = 0; i < _across; i++, k += 6) {
          final m = v + j * (_across + 1) + i, under = m + _across + 1;
          tri[k] = under + 1;
          tri[k + 1] = under;
          tri[k + 2] = m + 1;
          tri[k + 3] = under;
          tri[k + 4] = m;
          tri[k + 5] = m + 1;
        }
      }
      v += _points;
    }
    if (v == 0) return;
    final all = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(pos, 0, v * 2),
      colors: Int32List.sublistView(col, 0, v),
      indices: Uint16List.sublistView(tri, 0, k),
    );
    c.drawVertices(all, BlendMode.dst, Paint());
    all.dispose();
  }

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

  void shades(double y0, double y1, {double a = .2, int k = 0x2a1530, double speed = 17}) {
    final span = W + 520;
    for (int i = 0; i < (wide ? 5 : 3); i++) {
      final x = (i * span / (wide ? 5 : 3) + t * speed * (wide ? 2.4 : 1.4)) % span - 260, y = mix(y0, y1, .25 + .5 * ((i * .618) % 1));
      place(x, y, 185, -.05, () => dot(0, 0, 1, radial(0, 0, 1, [k, k, k], [a, a * .7, 0])), (y1 - y0) * .46);
    }
  }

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

  double _clearOf(double x, double y) {
    if (day.textEnd <= 0) return 1;
    final dx = (x - day.textEnd - 12) / 46, dy = ((y - day.textMid).abs() - day.textTall * .5 - 26) / 34;
    return s01(clamp(max(dx, dy)));
  }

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

  static const _petal = Rect.fromLTRB(-7, -4, 7, 4);

  void blown(int n, List<int> inks, {double y0 = 60, double y1 = 420, double speed = 34, double z = 1}) {
    final span = W * .95, sharp = day.px * 1.8 * z;
    final image = layers['petals'] ?? _petals(inks, sharp);
    final wide = _petal.width * sharp, high = _petal.height * sharp;
    final pos = Float32List(n * 8), tex = Float32List(n * 8), tri = Uint16List(n * 6);
    int v = 0, k = 0;
    for (int i = 0; i < n; i++) {
      final far = .55 + .7 * ((i * .43) % 1), q = (t * speed * far / span + .05 * sin(t * .37 + i * .1) + i * .618) % 1;
      final x = W * 1.06 - span * q, y = mix(y0, y1, (i * .381) % 1) + 70 * q * far + 13 * sin(q * 11 + i * 2.2);
      final a = s01(clamp(q / .1)) * (1 - s01(clamp((q - .8) / .2))) * _clearOf(x, y) * rise;
      if (a <= 0) continue;
      final size = (1.1 + .7 * ((i * .27) % 1)) * z * a, flat = size * (.3 + .7 * sin(t * 2.3 + i * 1.7).abs());
      final turn = t * (1.2 + .5 * far) + i * 2, cs = cos(turn), sn = sin(turn), row = (i % inks.length) * high;
      for (final (dx, dy) in const [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]) {
        final px = (_petal.left + _petal.width * dx) * size, py = (_petal.top + _petal.height * dy) * flat;
        pos[v * 2] = x + px * cs - py * sn;
        pos[v * 2 + 1] = y + px * sn + py * cs;
        tex[v * 2] = dx * wide;
        tex[v * 2 + 1] = row + dy * high;
        v++;
      }
      for (final j in const [4, 3, 2, 4, 2, 1]) {
        tri[k++] = v - j;
      }
    }
    if (v == 0) return;
    final all = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(pos, 0, v * 2),
      textureCoordinates: Float32List.sublistView(tex, 0, v * 2),
      indices: Uint16List.sublistView(tri, 0, k),
    );
    c.drawVertices(
      all,
      BlendMode.srcOver,
      Paint()
        ..filterQuality = FilterQuality.low
        ..shader = ImageShader(image, TileMode.clamp, TileMode.clamp, _flat),
    );
    all.dispose();
  }

  Image _petals(List<int> inks, double sharp) {
    final canvas = c, r = PictureRecorder();
    c = Canvas(r)..scale(sharp);
    for (int i = 0; i < inks.length; i++) {
      group(() {
        c.translate(-_petal.left, _petal.height * i - _petal.top);
        path('M -5 0 Q 0 -4 5 0 Q 0 4.6 -5 0', inks[i], 0, .96);
        path('M -4 0 Q 0 1 4 -1', light, .5, .8);
      });
    }
    c = canvas;
    final picture = r.endRecording();
    final image = picture.toImageSync((_petal.width * sharp).ceil(), (_petal.height * sharp * inks.length).ceil());
    picture.dispose();
    keep('petals', _petal, image);
    return image;
  }
}
