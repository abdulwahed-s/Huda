import 'dart:async';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:huda/presentation/widgets/design/huda_beat.dart' show letFramesPass;

import 'picture_area.dart';

const tau = pi * 2;
const honey = 0xe9ba62, light = 0xffedaf, bronze = 0x92602b;

const leafWidth = 540.0, leafHeight = 960.0;

double clamp(double x) => x < 0 ? 0 : x > 1 ? 1 : x;
double mix(double a, double b, double f) => a + (b - a) * f;
double s(double x) => x * x * (3 - 2 * x);
double out(double x) => 1 - pow(1 - clamp(x), 3).toDouble();
Offset p(double x, double y) => Offset(x, y);
Rect box(double x, double y, double w, double h) => Rect.fromLTWH(x, y, w, h);
Color color(int k, [double a = 1]) => Color((clamp(a) * 255).round() << 24 | k);
int blend(int a, int b, double f) =>
    Color.lerp(color(a), color(b), f)!.toARGB32() & 0xffffff;
double rand(Random r, double a, double b) => mix(a, b, r.nextDouble());

Path star(double radius, int n, [double cut = .68]) {
  var shape = Path();
  for (int j = 0; j < n * 2; j++) {
    final a = pi * j / n, r = j.isEven ? radius : radius * cut;
    if (j == 0) {
      shape.moveTo(0, -r);
    } else {
      shape.lineTo(sin(a) * r, -cos(a) * r);
    }
  }
  return shape..close();
}

class FilmPalette {
  const FilmPalette({
    required this.gold,
    required this.gleam,
    required this.ink,
    required this.accent,
    this.enamel = 0,
    required this.sheet,
    required this.night,
  });
  final int gold, gleam, ink, accent, enamel;
  final List<int> sheet;

  final bool night;
}

final _paths = <String, Path>{};

Path d(String data) => _paths.putIfAbsent(data, () {
  var pat = Path(), v = data.split(' ');
  int i = 0;
  double n() => double.parse(v[i++]);
  while (i < v.length) {
    switch (v[i++]) {
      case 'M':
        pat.moveTo(n(), n());
      case 'L':
        pat.lineTo(n(), n());
      case 'C':
        pat.cubicTo(n(), n(), n(), n(), n(), n());
      case 'Q':
        pat.quadraticBezierTo(n(), n(), n(), n());
      case 'Z':
        pat.close();
      default:
        throw ArgumentError(data);
    }
  }
  return pat;
});

typedef Standing = ({List<Rect> places, double from, double to});

class Sketch {
  Sketch(FilmPalette palette, {Sketch? sharing})
    : _shades = sharing?._shades ?? _Shades(),
      _shares = sharing != null,
      gold = palette.gold,
      gleam = palette.gleam,
      ink = palette.ink,
      accent = palette.accent,
      enamel = palette.enamel,
      sheet = palette.sheet,
      night = palette.night;

  late Canvas c;
  double t = 0;
  final int gold, gleam, ink, accent, enamel;
  final List<int> sheet;
  final bool night;

  double bakeQuality = 1;

  final _memo = <Object, Object?>{};

  T memo<T>(Object key, T Function() make) =>
      _memo.containsKey(key) ? _memo[key] as T : _memo[key] = make();

  double u(double a, double b, [double? time]) =>
      clamp(((time ?? t) - a) / (b - a));
  double e(double a, double b, [double? time]) => s(u(a, b, time));

  Paint brush(Object k, [double w = 0, double a = 1]) {
    final b = Paint();
    if (k is int) {
      b.color = color(k, a);
    } else {
      b.shader = k as Shader;
      b.color = color(0xffffff, a);
    }
    if (w > 0) {
      b
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
    }
    return b;
  }

  Shader grad(
    double x,
    double y,
    double X,
    double Y,
    List<int> colors, [
    List<double>? stops,
    List<double>? opacity,
  ]) => ui.Gradient.linear(p(x, y), p(X, Y), [
    for (int i = 0; i < colors.length; i++) color(colors[i], opacity?[i] ?? 1),
  ], stops ?? List.generate(colors.length, (i) => i / (colors.length - 1)));

  Shader radial(
    double x,
    double y,
    double r,
    List<int> colors, [
    List<double>? opacity,
  ]) => ui.Gradient.radial(p(x, y), r, [
    for (int i = 0; i < colors.length; i++) color(colors[i], opacity?[i] ?? 1),
  ], List.generate(colors.length, (i) => i / (colors.length - 1)));

  Shader gilt(double x, double y, double X, double Y) => grad(
    x,
    y,
    X,
    Y,
    night
        ? const [0x79603d, 0xd9c69d, 0xa69065, 0xf1dfb5, 0x82714f]
        : const [0x9b5926, 0xffde87, 0xc78b36, 0xffefac, 0xa26624],
  );

  void line(
    double x,
    double y,
    double X,
    double Y,
    Object k, [
    double w = 1,
    double a = 1,
  ]) => c.drawLine(p(x, y), p(X, Y), brush(k, w, a));

  void rect(double x, double y, double w, double h, Object k, [double a = 1]) =>
      c.drawRect(box(x, y, w, h), brush(k, 0, a));

  void rule(
    double x,
    double y,
    double w,
    double h,
    Object k, [
    double thick = 1,
    double a = 1,
  ]) => c.drawRect(box(x, y, w, h), brush(k, thick, a));

  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Object k, [
    double w = 0,
    double a = 1,
  ]) => c.drawOval(
    Rect.fromCenter(center: p(x, y), width: rx * 2, height: ry * 2),
    brush(k, w, a),
  );

  void dot(double x, double y, double r, Object k, [double a = 1]) =>
      c.drawCircle(p(x, y), r, brush(k, 0, a));

  void group(void Function() f) {
    c.save();
    f();
    c.restore();
  }

  void place(
    double x,
    double y,
    double z,
    double angle,
    void Function() f, [
    double? zy,
  ]) {
    if (z.abs() < .0001 || (zy ?? 1).abs() < .0001) return;
    group(() {
      c.translate(x, y);
      c.rotate(angle);
      c.scale(z, zy ?? z);
      f();
    });
  }

  void path(Object shape, Object k, [double w = 0, double a = 1]) =>
      c.drawPath(shape is String ? d(shape) : shape as Path, brush(k, w, a));

  void mask(Path pat, void Function() f) {
    group(() {
      c.clipPath(pat);
      f();
    });
  }

  void mirror(void Function() draw, [double centre = 270]) {
    draw();
    place(2 * centre, 0, -1, 0, draw, 1);
  }

  void outline(
    Object shape,
    Object fill, [
    Object border = 0x562634,
    double width = .6,
  ]) {
    path(shape, fill);
    path(shape, border, width);
  }

  final layers = <String, ui.Image>{};
  final bounds = <String, Rect>{};

  Future<void> bake(
    String id,
    Rect area,
    void Function() f, [
    double scale = 2,
  ]) async {
    final before = _baking, done = Completer<void>();
    _baking = done.future;
    await before;
    await letFramesPass();
    try {
      await _bake(id, area, f, scale);
    } finally {
      done.complete();
    }
  }

  Future<void> _baking = Future.value();

  Future<void> _bake(
    String id,
    Rect area,
    void Function() f,
    double scale,
  ) async {
    final k = scale * bakeQuality;
    final width = max(1, (area.width * k).round());
    final height = max(1, (area.height * k).round());
    ui.Image? under;
    late PictureRecorder r;
    late Canvas sheet;
    late int level;
    void open() {
      r = PictureRecorder();
      sheet = Canvas(r);
      if (under case final under?) {
        sheet.drawImage(under, Offset.zero, Paint()..blendMode = BlendMode.src);
      }
      sheet
        ..scale(k)
        ..translate(-area.left, -area.top);
      level = sheet.getSaveCount();
    }

    open();
    Iterator<void>? steps;
    double piece = 1000;
    bool rests() => sheet.getSaveCount() == level && _given[sheet] == null;
    bool draw() {
      final previous = _hasCanvas ? c : null, time = t, spent = Stopwatch()
        ..start();
      c = sheet;
      _hasCanvas = true;
      try {
        if (steps == null) {
          final Object? whole = (f as Object? Function())();
          if (whole is! Iterable<void>) return true;
          steps = whole.iterator;
        }
        while (steps!.moveNext()) {
          if (spent.elapsedMicroseconds < piece) continue;
          if (rests() || spent.elapsedMilliseconds >= 4) return false;
        }
        return true;
      } finally {
        if (previous != null) c = previous;
        t = time;
      }
    }

    while (!draw()) {
      if (rests()) {
        final watch = Stopwatch()..start(), before = under;
        final pic = r.endRecording();
        try {
          under = await pic.toImage(width, height);
        } finally {
          pic.dispose();
          before?.dispose();
        }
        piece = nextPiece(piece, watch.elapsedMicroseconds / 1000);
        open();
      }
      await letFramesPass();
    }
    final pic = r.endRecording();
    try {
      keep(
        id,
        area,
        under == null || _given[sheet] != null
            ? await _inStrips(pic, width, height)
            : await pic.toImage(width, height),
      );
    } finally {
      pic.dispose();
      under?.dispose();
    }
  }

  @visibleForTesting
  static double nextPiece(double piece, double took) =>
      (piece * (5 / max(1, took)).clamp(.4, 1.5)).clamp(150, 4000);

  static const _atOnce = 16000;

  @visibleForTesting
  static int nextStrip(int rows, double took, {required int least}) =>
      max(least, (rows * (11 / max(1, took)).clamp(.4, 1.5)).round());

  static Future<ui.Image> _inStrips(Picture pic, int width, int height) async {
    final across = width > height, long = across ? width : height;
    final n = min((pic.approximateBytesUsed / _atOnce).ceil(), min(160, long ~/ 8));
    if (n < 2) return pic.toImage(width, height);
    const more = 4;
    Rect part(int from, int to) => across
        ? Rect.fromLTRB(from.toDouble(), 0, to.toDouble(), height.toDouble())
        : Rect.fromLTRB(0, from.toDouble(), width.toDouble(), to.toDouble());
    final strips = <(ui.Image, Rect, Offset)>[], least = max(8, long ~/ 160);
    int from = 0, rows = max(least, long ~/ n);
    try {
      while (from < long) {
        final to = min(long, from + rows);
        final watch = Stopwatch()..start();
        final drawn = part(max(0, from - more), min(long, to + more));
        strips.add((
          await pictureArea(pic, drawn),
          part(from, to),
          drawn.topLeft,
        ));
        rows = nextStrip(rows, watch.elapsedMicroseconds / 1000, least: least);
        from = to;
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
      final r = PictureRecorder(), sheet = Canvas(r);
      for (final (strip, area, at) in strips) {
        sheet.drawImageRect(
          strip,
          area.shift(-at),
          area,
          Paint()..blendMode = BlendMode.src,
        );
      }
      final whole = r.endRecording();
      try {
        return await whole.toImage(width, height);
      } finally {
        whole.dispose();
      }
    } finally {
      for (final (strip, _, _) in strips) {
        strip.dispose();
      }
    }
  }

  void keep(String id, Rect area, ui.Image image) {
    layers.remove(id)?.dispose();
    layers[id] = image;
    bounds[id] = area;
  }

  bool _hasCanvas = false;

  static final _given = Expando<bool>();

  void begin(Canvas canvas, double time) {
    c = canvas;
    _given[canvas] = true;
    _hasCanvas = true;
    _leaf = canvas.getTransform();
    if (!_shares) _shades.grid = max(.1, sqrt(_leaf[0] * _leaf[0] + _leaf[1] * _leaf[1]));
    t = time;
  }

  late Float64List _leaf;

  Offset Function(double x, double y) get onLeaf {
    final m = c.getTransform(), l = _leaf;
    final whole = l[0] * l[5] - l[1] * l[4];
    return (x, y) {
      final dx = m[0] * x + m[4] * y + m[12] - l[12];
      final dy = m[1] * x + m[5] * y + m[13] - l[13];
      return p(
        (l[5] * dx - l[4] * dy) / whole,
        (l[0] * dy - l[1] * dx) / whole,
      );
    };
  }

  Iterable<Standing> get standing => const [];

  List<Rect>? told;

  void layer(String id, [double a = 1]) {
    var im = layers[id]!;
    c.drawImageRect(
      im,
      box(0, 0, im.width.toDouble(), im.height.toDouble()),
      bounds[id]!,
      brush(0xffffff, 0, a)..filterQuality = FilterQuality.low,
    );
  }

  final _Shades _shades;
  final bool _shares;

  void wordShade(
    Object id,
    Offset at,
    (void Function(Canvas c), Rect area) Function() set,
  ) {
    final grid = _shades.grid;
    final kept = _shades.kept.remove((id, grid)) ?? () {
      final (draw, area) = set();
      final wide = max(1, (area.width * grid).ceil());
      final high = max(1, (area.height * grid).ceil());
      final r = PictureRecorder();
      draw(
        Canvas(r)
          ..scale(grid)
          ..translate(-area.left, -area.top),
      );
      final picture = r.endRecording();
      try {
        return (
          picture.toImageSync(wide, high),
          area.topLeft & Size(wide / grid, high / grid),
        );
      } finally {
        picture.dispose();
      }
    }();
    _shades.keep((id, grid), kept);
    final (image, area) = kept;
    c.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      area.shift(at),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  void dropLayer(String id) {
    layers.remove(id)?.dispose();
    bounds.remove(id);
  }

  void disposeLayers() {
    for (final im in layers.values) {
      im.dispose();
    }
    layers.clear();
    bounds.clear();
    _shades.clear();
  }
}

class _Shades {
  static const _most = 32;

  double grid = 1;
  final kept = <Object, (ui.Image, Rect)>{};

  void keep(Object id, (ui.Image, Rect) shade) {
    if (kept.length >= _most) kept.remove(kept.keys.first)!.$1.dispose();
    kept[id] = shade;
  }

  void clear() {
    for (final (image, _) in kept.values) {
      image.dispose();
    }
    kept.clear();
  }
}
