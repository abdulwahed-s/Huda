import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../share_pagination.dart';
import '../craft.dart' show argb;
import '../kept_art.dart';
import '../palette.dart';

export 'dart:math';
export 'package:material_ui/material_ui.dart';

export '../../share_pagination.dart' show ShareFormat;
export '../craft.dart' show argb, hex;
export '../kit.dart' show fill, polar, stroke;
export '../palette.dart' show Palette;

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0, 1))!;

extension Tone on Color {
  Color at(double a) => withValues(alpha: a.clamp(0, 1));
  Color up(double t) => Color.lerp(this, const Color(0xffffffff), t)!;
  Color down(double t) => Color.lerp(this, const Color(0xff000000), t)!;
}

class Frame {
  const Frame(this.s, this.f, this.rtl, this.load, {this.cards = true, this.index = 0});
  final Size s;
  final ShareFormat f;
  final bool rtl, cards;
  final int load, index;
  double get w => s.width;
  double get h => s.height;
  bool get story => f == ShareFormat.story;
  bool get square => f == ShareFormat.square;
}

class Room {
  const Room({required this.title, required this.text, required this.foot, this.sit = 0, this.footSpread = false});
  final Rect title, text, foot;

  final double sit;
  final bool footSpread;
}

abstract class Art {
  const Art();
  Room room(Frame f);

  Iterable<void> paint(Canvas c, Frame f, Palette m);

  void mark(Canvas c, Size s, Palette m);
  void divider(Canvas c, Size s, Palette m);
  bool get start => false;

  Color field(Palette m) => m.dark ? m[0].down(.3) : m[0].up(.4);
  double calm(Palette m) => .3;
  bool get footOnField => false;

  bool get hushesItself => false;

  double get reach => 1;
  Color titleInk(Palette m) => m.brass;
  Color footInk(Palette m) => m.brass;
  Color footQuiet(Palette m) => m.quiet;
}

class CraftGround extends KeptPainter {
  const CraftGround(this.art, this.f, this.m);
  final Art art;
  final Frame f;
  final Palette m;
  @override
  Object key(Size s) => (art, m, f.s, f.f, f.rtl, f.load, f.cards, f.index);

  @override
  Iterable<void> draw(Canvas c, Size s) sync* {
    c.save();
    c.clipRect(Offset.zero & f.s);
    yield* art.paint(c, f, m);
    if (!art.hushesItself) yield* hush(c, art, f, m);
    c.restore();
  }

  @override
  bool shouldRepaint(CraftGround o) => o.art != art || o.m != m || o.f.s != f.s || o.f.load != f.load || o.f.rtl != f.rtl;
}

Iterable<void> hush(Canvas c, Art art, Frame f, Palette m) sync* {
  final a = art.calm(m);
  if (a == 0) return;
  final r = art.room(f), k = art.field(m);
  for (final q in [Rect.fromLTRB(r.text.left, r.title.top, r.text.right, r.text.bottom), if (art.footOnField) r.foot]) {
    const soft = 28.0;
    final o = q.inflate(soft);
    yield* sheet(c, o, (o.width / 6).round(), (o.height / 6).round(), (x, y) {
      final dx = max(0.0, max(q.left - x, x - q.right)), dy = max(0.0, max(q.top - y, y - q.bottom));
      final t = (1 - sqrt(dx * dx + dy * dy) / soft).clamp(0.0, 1.0);
      return argb(k, a * t * t * (3 - 2 * t));
    });
  }
}


double rnd(Random r, double a, double b) => a + (b - a) * r.nextDouble();

Paint line(Rect r, List<Color> colors, {List<double>? stops, Alignment from = Alignment.topCenter, Alignment to = Alignment.bottomCenter}) =>
    Paint()..shader = LinearGradient(colors: colors, stops: stops, begin: from, end: to).createShader(r);

Paint span(Offset a, Offset b, List<Color> colors, [List<double>? stops]) => Paint()..shader = ui.Gradient.linear(a, b, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

Paint ball(Offset o, double r, List<Color> colors, [List<double>? stops]) => Paint()..shader = ui.Gradient.radial(o, r, colors, stops ?? [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

void put(Canvas c, Offset o, double turn, double scale, void Function() draw, {double sx = 1, double sy = 1}) {
  c.save();
  c.translate(o.dx, o.dy);
  if (turn != 0) c.rotate(turn);
  c.scale(scale * sx, scale * sy);
  draw();
  c.restore();
}

void soft(Canvas c, Offset o, double rx, double ry, Color color, [double a = 1, double core = 0]) {
  c.save();
  c.translate(o.dx, o.dy);
  c.scale(1, ry / rx);
  c.drawCircle(
    Offset.zero,
    rx,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        rx,
        [color.at(a), color.at(a * .72), color.at(a * .28), color.at(0)],
        [core, core + (1 - core) * .3, core + (1 - core) * .65, 1],
      ),
  );
  c.restore();
}

Path blob(List<Offset> p, {double pull = 1}) {
  final n = p.length, out = Path()..moveTo(p[0].dx, p[0].dy);
  for (var i = 0; i < n; i++) {
    final a = p[(i - 1 + n) % n], b = p[i], d = p[(i + 1) % n], e = p[(i + 2) % n];
    final u = b + (d - a) / 6 * pull, v = d - (e - b) / 6 * pull;
    out.cubicTo(u.dx, u.dy, v.dx, v.dy, d.dx, d.dy);
  }
  return out..close();
}

void run(Path out, List<Offset> p, {bool move = true}) {
  if (move) out.moveTo(p[0].dx, p[0].dy);
  for (var i = 0; i < p.length - 1; i++) {
    final a = p[max(0, i - 1)], b = p[i], d = p[i + 1], e = p[min(p.length - 1, i + 2)];
    final u = b + (d - a) / 6, v = d - (e - b) / 6;
    out.cubicTo(u.dx, u.dy, v.dx, v.dy, d.dx, d.dy);
  }
}

class Noise {
  Noise(int seed) : _v = Float32List(4096) {
    final r = Random(seed);
    for (var i = 0; i < 4096; i++) {
      _v[i] = r.nextDouble();
    }
  }
  final Float32List _v;
  double one(double x) {
    final i = x.floor(), f = x - i, u = f * f * (3 - 2 * f);
    return _v[i & 4095] * (1 - u) + _v[(i + 1) & 4095] * u;
  }

  double call(double x, double y) {
    final i = x.floor(), j = y.floor();
    final fx = x - i, fy = y - j;
    final u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
    double at(int a, int b) => _v[(a * 57 + b * 131 + (a * b & 7) * 911) & 4095];
    final p = at(i, j) * (1 - u) + at(i + 1, j) * u;
    final q = at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u;
    return p * (1 - v) + q * v;
  }

  double fbm(double x, double y, [int n = 3]) {
    var s = 0.0, a = .5, t = 0.0;
    for (var i = 0; i < n; i++) {
      s += a * this(x, y);
      t += a;
      x = x * 2.03 + 17;
      y = y * 2.03 + 9;
      a *= .5;
    }
    return s / t;
  }
}

Iterable<void> sheet(Canvas c, Rect r, int nx, int ny, int Function(double x, double y) argb, {BlendMode? blend, Offset Function(double x, double y)? bend}) sync* {
  final n = (nx + 1) * (ny + 1);
  assert(n < 65536);
  final pos = Float32List(n * 2), col = Int32List(n), idx = Uint16List(nx * ny * 6);
  var k = 0;
  for (var j = 0; j <= ny; j++) {
    for (var i = 0; i <= nx; i++, k++) {
      final x = r.left + r.width * i / nx, y = r.top + r.height * j / ny;
      final o = bend?.call(x, y);
      pos[k * 2] = o?.dx ?? x;
      pos[k * 2 + 1] = o?.dy ?? y;
      col[k] = argb(x, y);
    }
    if (j % 8 == 7) yield null;
  }
  k = 0;
  for (var j = 0; j < ny; j++) {
    for (var i = 0; i < nx; i++) {
      final a = j * (nx + 1) + i, b = a + nx + 1;
      idx[k++] = a;
      idx[k++] = a + 1;
      idx[k++] = b;
      idx[k++] = a + 1;
      idx[k++] = b + 1;
      idx[k++] = b;
    }
  }
  final v = ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: col, indices: idx);
  c.drawVertices(v, BlendMode.dst, Paint()..blendMode = blend ?? BlendMode.srcOver);
  v.dispose();
}

class Quads {
  Quads(int n) : _p = Float32List(n * 12), _c = Int32List(n * 6);
  final Float32List _p;
  final Int32List _c;
  int _n = 0;
  int get length => _n;
  void add(Offset a, Offset b, Offset d, Offset e, int ab, int de) {
    if (_n * 6 >= _c.length) return;
    final i = _n * 12, j = _n * 6;
    void at(int k, Offset o, int col) {
      _p[i + k * 2] = o.dx;
      _p[i + k * 2 + 1] = o.dy;
      _c[j + k] = col;
    }

    at(0, a, ab);
    at(1, b, ab);
    at(2, d, de);
    at(3, a, ab);
    at(4, d, de);
    at(5, e, de);
    _n++;
  }

  void bar(Offset a, Offset b, double w0, double w1, int c0, [int? c1]) {
    final d = b - a, l = d.distance;
    if (l == 0) return;
    final n = Offset(-d.dy, d.dx) / l / 2;
    add(a + n * w0, a - n * w0, b - n * w1, b + n * w1, c0, c1 ?? c0);
  }

  void draw(Canvas c) {
    if (_n == 0) return;
    final v = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_p, 0, _n * 12), colors: Int32List.sublistView(_c, 0, _n * 6));
    c.drawVertices(v, BlendMode.dst, Paint());
    v.dispose();
  }
}


class Tex {
  static final _made = <String, ui.Image>{};
  static ui.Image _tile(String id, int w, int h, void Function(Canvas) draw) => _made.putIfAbsent(id, () {
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    final p = rec.endRecording();
    final i = p.toImageSync(w, h);
    p.dispose();
    return i;
  });

  static void _lay(Canvas c, Path? clip, Rect r, ui.Image i, double a, double scale, double turn, BlendMode blend) {
    final m = Matrix4.identity()
      ..rotateZ(turn)
      ..scaleByDouble(scale, scale, 1, 1);
    final p = Paint()
      ..shader = ui.ImageShader(i, TileMode.repeated, TileMode.repeated, m.storage, filterQuality: FilterQuality.low)
      ..color = Colors.black.at(a)
      ..blendMode = blend;
    if (clip == null) {
      c.drawRect(r, p);
    } else {
      c.drawPath(clip, p);
    }
  }

  static void grain(Canvas c, Rect r, double a, {Path? clip, double scale = 1 / 3}) => _lay(
    c,
    clip,
    r,
    _tile('grain', 160, 160, (c) {
      final rng = Random(5), at = List.generate(6, (_) => Float32List(160 * 160 * 2)), n = Int32List(6);
      for (var y = 0; y < 160; y++) {
        for (var x = 0; x < 160; x++) {
          final k = rng.nextInt(6), i = n[k], to = at[k];
          to[i] = x + .5;
          to[i + 1] = y + .5;
          n[k] = i + 2;
        }
      }
      for (final (i, k) in const [.16, .09, .03, .03, .09, .16].indexed) {
        c.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(at[i], 0, n[i]),
          Paint()
            ..strokeWidth = 1
            ..isAntiAlias = false
            ..color = (i < 3 ? Colors.black : Colors.white).at(k),
        );
      }
    }),
    a,
    scale,
    0,
    BlendMode.srcOver,
  );

  static void cloth(Canvas c, Rect r, double a, {Path? clip, double scale = .34, double turn = 0}) => _lay(
    c,
    clip,
    r,
    _tile('cloth', 96, 96, (c) {
      final rng = Random(8);
      for (var y = 0; y < 24; y++) {
        for (var x = 0; x < 24; x++) {
          final over = (x + y).isEven, t = rng.nextDouble();
          final q = Rect.fromLTWH(x * 4.0, y * 4.0, 4, 4);
          c.drawRect(q, Paint()..color = (over ? Colors.white : Colors.black).at(.16 + .3 * t));
          c.drawRect(
            over ? Rect.fromLTWH(q.left, q.top + 3, 4, 1) : Rect.fromLTWH(q.left + 3, q.top, 1, 4),
            Paint()..color = Colors.black.at(.5),
          );
          c.drawRect(over ? Rect.fromLTWH(q.left, q.top, 4, 1) : Rect.fromLTWH(q.left, q.top, 1, 4), Paint()..color = Colors.white.at(.35));
        }
      }
    }),
    a,
    scale,
    turn,
    BlendMode.srcOver,
  );
}

void shade(Canvas c, Size s, Color dark, double a, {Offset? light, double reach = .75}) {
  final o = light ?? Offset(s.width * .4, s.height * .35);
  c.drawRect(
    Offset.zero & s,
    Paint()..shader = ui.Gradient.radial(o, s.longestSide * reach, [dark.at(0), dark.at(a * .25), dark.at(a)], const [.35, .7, 1]),
  );
}

List<(Offset, double)> along(Path p, double step, {double from = 0}) => [
  for (final m in p.computeMetrics())
    for (var d = from; d < m.length; d += step)
      if (m.getTangentForOffset(d) case final t?) (t.position, -t.angle),
];
