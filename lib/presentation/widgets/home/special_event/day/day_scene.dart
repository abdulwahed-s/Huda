import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/cards/card_stage.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_world.dart';
import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

import 'day_strokes.dart';
import 'scene_friday.dart';
import 'scene_ramadan.dart';
import 'scene_year.dart';

int debugDayViews = 0;

enum DayKind {
  friday, fridayEve, fridayAsr, ramadan, lastTen, fitr, adha, firstTen,
  arafah, tashreeq, whiteDays, fast, month, ashura;

  static DayKind of(String event, {bool eve = false, bool asr = false}) =>
      switch (event) {
        'friday' => eve ? fridayEve : asr ? fridayAsr : friday,
        'ramadan' => ramadan,
        'last_ten_ramadan' => lastTen,
        'eid_al_fitr' => fitr,
        'eid_al_adha' => adha,
        'day_of_arafah' => arafah,
        'first_ten_dhul_hijjah' => firstTen,
        'days_of_tashreeq' => tashreeq,
        'white_days_fasting' || 'white_days_monday_thursday_fasting' => whiteDays,
        'monday_thursday_fasting' => fast,
        'ashura' => ashura,
        _ => month,
      };
}

extension HomeOccasionView on HomeOccasion {
  DayKind get view =>
      DayKind.of(window.event, eve: night, asr: afterAsr);

  int get daysIn =>
      view == DayKind.firstTen ? (window.day ?? 1).clamp(1, 10) : 1;

  String get arrival => '${window.event}|${window.key}';
}

class DaySetting {
  const DaySetting({
    required this.width,
    required this.height,
    required this.px,
    required this.top,
    required this.chrome,
    required this.dark,
    this.calm = 0,
    this.count = 1,
    this.textMid = 0,
    this.textEnd = 0,
    this.textTall = 0,
  });

  final double width, height, px;

  final int top, chrome;
  final bool dark;

  final double calm;

  final double textMid, textEnd, textTall;

  final int count;

  @override
  bool operator ==(Object other) =>
      other is DaySetting &&
      other.width == width && other.height == height && other.px == px &&
      other.top == top && other.chrome == chrome && other.dark == dark && other.calm == calm && other.count == count &&
      other.textMid == textMid && other.textEnd == textEnd && other.textTall == textTall;
  @override
  int get hashCode => Object.hash(width, height, px, top, chrome, dark, calm, count, textMid, textEnd, textTall);
}

CardFilmSpec daySpec(CardWorld w, String card) => CardFilmSpec(
  world: w, cardId: card, title: '', wording: '', source: '');

mixin DayPanorama on Sketch {
  double get foot => 440.0;
  double pw(num a, num b) => pow(a, b).toDouble();
  late DaySetting day;
  double get W => day.width;
  double get H => day.height;
  double get roof => foot - H;
  bool get wide => W > 640;

  double rise = 1;

  double drift = 0;

  Offset get source;
  Future<void> layDay();
  void paintDay();

  Future<void> setDay(DaySetting s) async {
    day = s;
    bakeQuality = 1;
    if (!_held) debugDayViews++;
    _held = true;
    await layDay();
  }

  Future<void> sheetLayer(String name, void Function() f, {double? top, double dusk = 0, double reach = 1}) {
    final less = top == null ? 0 : max(0, ((top - roof) * day.px).floor()) / day.px;
    return bake(name, Rect.fromLTRB(-20, roof + less, W + 20, foot + 4), () {
      f();
      if (dusk > 0) hush(dusk, reach, BlendMode.srcATop);
    }, day.px);
  }

  static const _slice = 400 * 1024;

  @override
  Future<void> bake(String id, Rect area, void Function() f, [double scale = 2]) async {
    if (!_held) return;
    final k = scale * bakeQuality;
    final w = max(1, (area.width * k).round()), h = max(1, (area.height * k).round());
    Picture record(void Function(Canvas) paint) {
      final r = PictureRecorder();
      paint(Canvas(r));
      return r.endRecording();
    }

    Future<Image> develop(Picture p, int width) async {
      try {
        return await p.toImage(width, h);
      } finally {
        p.dispose();
      }
    }

    final whole = record((canvas) {
      begin(canvas..scale(k)..translate(-area.left, -area.top), t);
      f();
    });
    final n = (whole.approximateBytesUsed / _slice).ceil().clamp(1, 16);
    Image image;
    if (n == 1) {
      image = await develop(whole, w);
    } else {
      final cut = (w / n).ceil(), parts = <Image>[];
      try {
        for (int x = 0; x < w && _held; x += cut) {
          final wide = min(cut, w - x);
          parts.add(await develop(record((canvas) => canvas
            ..clipRect(box(0, 0, wide.toDouble(), h.toDouble()))
            ..translate(-x.toDouble(), 0)
            ..drawPicture(whole)), wide));
        }
        image = await develop(record((canvas) {
          for (int i = 0; i < parts.length; i++) {
            canvas.drawImage(parts[i], Offset(i * cut.toDouble(), 0), Paint()..blendMode = BlendMode.src);
          }
        }), w);
      } finally {
        whole.dispose();
        for (final part in parts) {
          part.dispose();
        }
      }
    }
    final filled = _held ? await DayFilled.of(image) : null;
    if (!_held) return image.dispose();
    layers.remove(id)?.dispose();
    layers[id] = image;
    bounds[id] = area;
    this.filled[id] = filled;
  }

  final filled = <String, DayFilled?>{};

  @override
  void layer(String id, [double a = 1]) {
    final image = layers[id]!, area = bounds[id]!, whole = box(0, 0, image.width.toDouble(), image.height.toDouble());
    final part = filled[id]?.all.intersect(whole) ?? whole;
    if (part.isEmpty) return;
    final x = area.width / image.width, y = area.height / image.height;
    c.drawImageRect(
      image,
      part,
      Rect.fromLTRB(area.left + part.left * x, area.top + part.top * y, area.left + part.right * x, area.top + part.bottom * y),
      brush(0xffffff, 0, a)..filterQuality = FilterQuality.low,
    );
  }

  bool _held = false;

  final _strokes = DayStrokes();
  bool _live = false;
  double _pixels = 1;

  @override
  Canvas get c {
    if (_strokes.waiting) _strokes.draw(super.c);
    return super.c;
  }

  @override
  set c(Canvas canvas) => super.c = canvas;

  static double _size(Float64List m) => sqrt((m[0] * m[5] - m[1] * m[4]).abs());

  DayStrokes _few() {
    if (_strokes.full) c;
    if (!_strokes.waiting) _strokes.pixels = _pixels * _size(super.c.getTransform());
    return _strokes;
  }

  @override
  void line(double x, double y, double X, double Y, Object k, [double w = 1, double a = 1]) {
    if (!_live || k is! int || w <= 0) return super.line(x, y, X, Y, k, w, a);
    _few().line(x, y, X, Y, w, k, clamp(a));
  }

  void trail(Float64List points, int k, double w, double a) {
    if (_live) return _few().trail(points, w, k, clamp(a));
    final run = Path()..moveTo(points[0], points[1]);
    for (int i = 2; i < points.length; i += 2) {
      run.lineTo(points[i], points[i + 1]);
    }
    path(run, k, w, a);
  }

  @override
  void dot(double x, double y, double r, Object k, [double a = 1]) {
    if (_live && k is int) {
      final few = _few();
      if (few.small(r)) return few.dot(x, y, r, k, clamp(a));
    }
    super.dot(x, y, r, k, a);
  }

  @override
  void rect(double x, double y, double w, double h, Object k, [double a = 1]) {
    if (_live && k is int) {
      final few = _few();
      if (few.small(min(w, h))) return few.rect(x, y, w, h, k, clamp(a));
    }
    super.rect(x, y, w, h, k, a);
  }

  void stamp(String id, Rect area, double x, double y, void Function() f) {
    final image = layers[id] ?? _stamped(id, area, f);
    c.drawImageRect(
      image,
      box(0, 0, image.width.toDouble(), image.height.toDouble()),
      area.shift(p(x, y)),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  Image _stamped(String id, Rect area, void Function() f) {
    final canvas = c, r = PictureRecorder(), live = _live;
    _live = false;
    c = Canvas(r)
      ..scale(day.px)
      ..translate(-area.left, -area.top);
    try {
      f();
    } finally {
      c = canvas;
      _live = live;
    }
    final picture = r.endRecording();
    final image = picture.toImageSync((area.width * day.px).ceil(), (area.height * day.px).ceil());
    picture.dispose();
    keep(id, box(area.left, area.top, image.width / day.px, image.height / day.px), image);
    return image;
  }

  bool get alive => layers.isNotEmpty;

  final cloths = <String, Cloth>{};

  void release() {
    if (_held) debugDayViews--;
    _held = false;
    cloths.clear();
    filled.clear();
    disposeLayers();
  }

  void show(Canvas canvas, double time, double up, double slide) {
    if (!alive) return;
    begin(canvas, time);
    rise = up;
    drift = slide;
    _pixels = day.px / _size(canvas.getTransform());
    _live = true;
    try {
      paintDay();
      veil();
    } finally {
      _live = false;
      c;
    }
  }

  void laySky([double? end]) {
    final image = layers['sky']!, all = bounds['sky']!;
    final rows = end == null || end >= all.bottom ? image.height : min(image.height, ((end - all.top) * image.height / all.height).ceil());
    c.drawImageRect(
      image,
      box(0, 0, image.width.toDouble(), rows.toDouble()),
      box(all.left, all.top, all.width, all.height * rows / image.height),
      Paint()
        ..blendMode = BlendMode.src
        ..filterQuality = FilterQuality.low,
    );
  }

  void daySky(List<int> low, {double horizon = 326, double from = .34}) {
    final cols = [day.top, day.chrome, ...low];
    final n = low.length;
    final stops = [0.0, from * .62, for (int i = 0; i < n; i++) from + (1 - from) * (i + (i == 0 ? .28 : 0)) / max(1, n - 1)];
    rect(-20, roof, W + 40, foot - roof + 4, grad(0, roof, 0, horizon, cols, stops));
  }

  void dayShade([double strength = 1]) {
    if (day.calm <= 0) return;
    final x = day.calm;
    rect(-20, roof, x + 22, foot - roof + 4,
      grad(0, 0, x, 0, [day.chrome, day.chrome, day.chrome, day.chrome], [0, .46, .78, 1],
        [.94 * strength, .84 * strength, .4 * strength, 0]));
  }

  void calmLand(double y, double a, {int? k}) {
    if (day.calm <= 0) return;
    final x = day.calm, col = k ?? day.chrome;
    const steps = 24;
    for (int i = 0; i < steps; i++) {
      final q = s01((i + 1) / steps) * a;
      rect(-20, y - 70 + i * 3.0, x + 22, 3.0, grad(0, 0, x, 0, [col, col, col], [0, .5, 1], [q, q * .6, 0]));
    }
    rect(-20, y + 2, x + 22, foot - y + 2, grad(0, 0, x, 0, [col, col, col], [0, .5, 1], [a, a * .6, 0]));
  }

  void hush([double a = .94, double reach = 1, BlendMode mode = BlendMode.srcOver]) {
    if (day.textEnd <= 0) return;
    final rx = day.textEnd * (wide ? 1.75 : 1.62) * reach, ry = max(day.textTall * 1.9, 190.0);
    group(() {
      c.translate(-10, day.textMid);
      c.scale(rx, ry);
      c.drawVertices(_hushed(Color(0xff000000 | day.chrome), a, wide ? .52 : .62), BlendMode.dst, Paint()..blendMode = mode);
    });
  }

  static final _hushes = <Object, Vertices>{};

  Vertices _hushed(Color color, double a, double hold) {
    final key = (color, a, hold);
    if (_hushes[key] case final mesh?) return mesh;
    const n = 12, sides = 72;
    final rings = [
      for (int i = 0; i <= n; i++)
        if (i == n || (i + 1) / n > hold) (i / n, a * (1 - s01(clamp((i / n - hold) / (1 - hold))))),
    ];
    final at = <Offset>[Offset.zero], ink = <Color>[color.withValues(alpha: a)], corners = <int>[];
    for (final (j, (r, q)) in rings.indexed) {
      for (int k = 0; k < sides; k++) {
        final w = 2 * pi * k / sides, o = 1 + j * sides + k, next = 1 + j * sides + (k + 1) % sides;
        at.add(Offset(cos(w), sin(w)) * r);
        ink.add(color.withValues(alpha: q));
        corners.addAll(j == 0 ? [0, o, next] : [o - sides, o, next, o - sides, next, next - sides]);
      }
    }
    final mesh = Vertices(VertexMode.triangles, at, colors: ink, indices: corners);
    if (_hushes.length > 3) _hushes.remove(_hushes.keys.first)!.dispose();
    return _hushes[key] = mesh;
  }

  double pastWords(double x, double low) =>
      day.textEnd > 0 && low > day.textMid - day.textTall / 2 ? max(x, day.textEnd + 24) : x;

  void twinkle(int n, double x0, double y0, double x1, double y1, {int seed = 5, double z = 1}) {
    final r = Random(seed);
    for (int i = 0; i < n; i++) {
      final x = rand(r, x0, x1), y = rand(r, y0, y1);
      final q = (.12 + .88 * pw(sin(t * (.45 + .22 * (i % 4)) + i * 2.1).abs(), 3)) * rise;
      dot(x, y, 1.35 * z, 0xfff3cf, q);
      if (i % 3 == 0) {
        line(x - 6 * z * q, y, x + 6 * z * q, y, 0xfff3cf, .8, .75 * q);
        line(x, y - 7 * z * q, x, y + 7 * z * q, 0xfff3cf, .8, .75 * q);
      }
    }
  }

  double clear(double x, double y, double half) {
    final up = y - day.textMid, reach = day.textTall * .62;
    if (day.textEnd <= 0 || up > reach + 16 || up < -reach - 78) return x;
    final lo = day.textEnd + half + 12, hi = max(W * 1.04, lo + 50);
    return lo + (x - W * .4) / (W * .64) * (hi - lo);
  }

  double s01(double x) => x * x * (3 - 2 * x);

  void grain(double y0, double y1, int k, double density, double a) {
    final r = Random(44);
    for (int i = 0; i < W * density; i++) {
      final x = rand(r, -20, W), y = rand(r, max(roof, y0), y1);
      line(x, y, x + rand(r, 7, 48), y - .6, k, rand(r, .25, 1.1), a);
    }
  }

  void stars(double y1, double density, {int seed = 45, double band = 0}) {
    final r = Random(seed);
    for (int i = 0; i < W * density; i++) {
      final x = rand(r, 0, W), y = rand(r, roof, y1);
      double a = rand(r, .2, .95) * (1 - e(y1 - 110, y1, y));
      if (band > 0) {
        final f = exp(-pow((x - W * band - (y - 120) * 1.5) / 70, 2));
        a *= .25 + .75 * f;
      }
      dot(x, y, rand(r, .2, i % 37 == 0 ? 1.35 : .7), i.isEven ? 0xffedaf : 0xcfebff, a);
    }
  }

  void veil() {
    if (day.dark) {
      rect(-20, roof, W + 40, H + 4, day.chrome, .16);
      rect(-20, roof, W + 40, H + 4, 0x000000, .10);
    }
  }

  void glowAt(double x, double y, double r, List<int> k, List<double> a) {
    if (_live) return _few().glow(x, y, r, k, a);
    dot(x, y, r, radial(x, y, r, k, a));
  }

  void dayRidge(double y, double amp, List<int> k, int seed, {double base = 440, int? rim, double roughness = 1}) {
    final r = Random(seed);
    final f = Path()..moveTo(-24, base);
    for (double x = -24; x <= W + 24; x += 3) {
      final v = y - amp * (.55 * sin(x * .0112 + seed) + .3 * sin(x * .027 + seed * 2.1) + .15 * sin(x * .071 + seed));
      f.lineTo(x, v + rand(r, -roughness, roughness));
    }
    f..lineTo(W + 24, base)..close();
    path(f, grad(0, y - amp, 0, y + amp + 34, k));
    if (rim != null) path(f, rim, .8, .5);
  }
}

class DayFilled {
  DayFilled._(this._across, this._down, this._cells) {
    var left = _across, top = _down, right = 0, bottom = 0;
    for (var y = 0, k = 0; y < _down; y++) {
      for (var x = 0; x < _across; x++, k++) {
        if (!_cells[k]) continue;
        left = min(left, x);
        top = min(top, y);
        right = max(right, x + 1);
        bottom = y + 1;
      }
    }
    all = right == 0
        ? Rect.zero
        : Rect.fromLTRB(left * _cell - 2, top * _cell - 2, right * _cell + 2, bottom * _cell + 2);
  }

  static const _halvings = 3, _cell = 1.0 * (1 << _halvings);
  final int _across, _down;
  final List<bool> _cells;

  late final Rect all;

  static final _keep = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = BlendMode.src
    ..colorFilter = const ColorFilter.matrix([1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 4, 0]);

  static Future<DayFilled?> of(Image image) async {
    var small = image;
    try {
      for (var i = 0; i < _halvings; i++) {
        final recorder = PictureRecorder();
        Canvas(recorder)
          ..scale(.5)
          ..drawImage(small, Offset.zero, _keep);
        final picture = recorder.endRecording();
        try {
          final next = await picture.toImage((small.width / 2).ceil(), (small.height / 2).ceil());
          if (small != image) small.dispose();
          small = next;
        } finally {
          picture.dispose();
        }
      }
      final bytes = (await small.toByteData())?.buffer.asUint8List();
      if (bytes == null) return null;
      return DayFilled._(small.width, small.height, [for (var i = 3; i < bytes.length; i += 4) bytes[i] > 0]);
    } on Object {
      return null;
    } finally {
      if (small != image) small.dispose();
    }
  }

  bool within(double left, double top, double right, double bottom) {
    final fromX = max(0, (left - 2) ~/ _cell), toX = min(_across - 1, (right + 2) ~/ _cell);
    final toY = min(_down - 1, (bottom + 2) ~/ _cell);
    for (var y = max(0, (top - 2) ~/ _cell); y <= toY; y++) {
      for (var x = fromX; x <= toX; x++) {
        if (_cells[y * _across + x]) return true;
      }
    }
    return false;
  }
}

class Cloth {
  Cloth(Image image, this.box, double step, [DayFilled? filled])
    : nx = max(1, (box.width / step).ceil()),
      ny = max(1, (box.height / (step * .8)).ceil()),
      ink = Paint()
        ..filterQuality = FilterQuality.low
        ..shader = ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
        ) {
    corners = Float32List((nx + 1) * (ny + 1) * 2);
    texture = Float32List(corners.length);
    int k = 0;
    for (int j = 0; j <= ny; j++) {
      for (int i = 0; i <= nx; i++) {
        texture[k++] = image.width * i / nx;
        texture[k++] = image.height * j / ny;
      }
    }
    xs = [for (int i = 0; i <= nx; i++) box.left + box.width * i / nx];
    ys = [for (int j = 0; j <= ny; j++) box.top + box.height * j / ny];
    final all = Uint16List(nx * ny * 6);
    final w = image.width / nx, h = image.height / ny;
    k = 0;
    for (int j = 0; j < ny; j++) {
      for (int i = 0; i < nx; i++) {
        if (filled != null && !filled.within(i * w, j * h, (i + 1) * w, (j + 1) * h)) continue;
        final a = j * (nx + 1) + i, d = a + nx + 1;
        for (final v in [a, a + 1, d, a + 1, d + 1, d]) {
          all[k++] = v;
        }
      }
    }
    triangles = Uint16List.sublistView(all, 0, k);
  }
  final Rect box;
  final int nx, ny;
  final Paint ink;
  late final List<double> xs, ys;
  late final Float32List corners, texture;
  late final Uint16List triangles;
}

DayPanorama dayWorld(DayKind kind) => switch (kind) {
  DayKind.friday || DayKind.fridayEve || DayKind.fridayAsr => FridayDay(kind),
  DayKind.ramadan || DayKind.lastTen || DayKind.fitr => ramadanDay(kind),
  _ => yearDay(kind),
};
