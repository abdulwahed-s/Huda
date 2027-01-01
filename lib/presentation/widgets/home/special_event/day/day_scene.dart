import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, TextStyle, window;

import 'package:huda/presentation/widgets/share/video/cards/card_stage.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_world.dart';
import 'package:huda/presentation/widgets/share/video/engine/sketch.dart';

import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';

import 'scene_friday.dart';
import 'scene_ramadan.dart';
import 'scene_year.dart';

/// Painted views now in memory, for tests.
int debugDayViews = 0;

/// Which view a day has.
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

  /// How far into its days the occasion is, for a view that counts them.
  int get daysIn =>
      view == DayKind.firstTen ? (window.day ?? 1).clamp(1, 10) : 1;

  /// One full opening each. Ramadan's last ten nights share Ramadan's cards,
  /// not its arrival.
  String get arrival => '${window.event}|${window.key}';
}

/// Everything a view is painted for. A new setting is a new painting.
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

  /// The window in units, and output pixels per unit.
  final double width, height, px;

  /// Home's chrome where the scene starts, and at the band's foot.
  final int top, chrome;
  final bool dark;

  /// Units from the start kept calm for the greeting.
  final double calm;

  /// Where the greeting stands: its middle, its far end and its height.
  final double textMid, textEnd, textTall;

  /// The day's number inside its occasion (the first ten days).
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

/// A day's view, as wide as the window. It is composed in units: 440 is the
/// foot of the band and the sky is cropped to fit. [layDay] paints the heavy
/// layers once; [paintDay] only moves them.
///
/// The drawing vocabulary and many of the buildings, lamps and flowers come
/// from the card films (`share/video/cards`), so Home and a day's card look
/// painted by one hand. A change there shows here too.
mixin DayPanorama on Sketch {
  double get foot => 440.0;
  double pw(num a, num b) => pow(a, b).toDouble();
  late DaySetting day;
  double get W => day.width;
  double get H => day.height;
  double get roof => foot - H;
  bool get wide => W > 640;

  /// 0 → 1 while the light comes up behind the lattice.
  double rise = 1;

  /// Scroll drift, in units.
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

  /// [dusk] settles only what is painted in this layer, never the sun or the
  /// moon behind it. It is baked, so it costs nothing while Home is open.
  Future<void> sheetLayer(String name, void Function() f, [Rect? area, double dusk = 0, double reach = 1]) =>
      bake(name, area ?? Rect.fromLTRB(-20, roof, W + 20, foot + 4), () {
        f();
        if (dusk > 0) hush(dusk, reach, BlendMode.srcATop);
      }, day.px);

  /// How much of a layer is painted in one go. A valley with its trees is a
  /// thousand shapes; in one go it would hold back Home's own frames.
  static const _slice = 400 * 1024;

  /// Paints a layer in slices, so Home's frames get their turn in between.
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
    if (!_held) return image.dispose();
    layers.remove(id)?.dispose();
    layers[id] = image;
    bounds[id] = area;
  }

  bool _held = false;

  /// False once its layers are released.
  bool get alive => layers.isNotEmpty;

  final cloths = <String, Cloth>{};

  void release() {
    if (_held) debugDayViews--;
    _held = false;
    cloths.clear();
    disposeLayers();
  }

  void show(Canvas canvas, double time, double up, double slide) {
    if (!alive) return;
    begin(canvas, time);
    rise = up;
    drift = slide;
    paintDay();
    veil();
  }

  /// The sky starts as Home's own chrome and warms towards the horizon.
  void daySky(List<int> low, {double horizon = 326, double from = .34}) {
    final cols = [day.top, day.chrome, ...low];
    final n = low.length;
    final stops = [0.0, from * .62, for (int i = 0; i < n; i++) from + (1 - from) * (i + (i == 0 ? .28 : 0)) / max(1, n - 1)];
    rect(-20, roof, W + 40, foot - roof + 4, grad(0, roof, 0, horizon, cols, stops));
  }

  /// The side of the greeting stays Home's chrome.
  void dayShade([double strength = 1]) {
    if (day.calm <= 0) return;
    final x = day.calm;
    rect(-20, roof, x + 22, foot - roof + 4,
      grad(0, 0, x, 0, [day.chrome, day.chrome, day.chrome, day.chrome], [0, .46, .78, 1],
        [.94 * strength, .84 * strength, .4 * strength, 0]));
  }

  /// Settles the land under the greeting into Home's chrome, with no edge.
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

  /// The sky is deeper on the greeting's side. It is painted behind the hills
  /// and the buildings, very wide and with no edge, so it reads as sky.
  void hush([double a = .94, double reach = 1, BlendMode mode = BlendMode.srcOver]) {
    if (day.textEnd <= 0) return;
    final rx = day.textEnd * (wide ? 1.75 : 1.62) * reach, ry = max(day.textTall * 1.9, 190.0);
    group(() {
      c.translate(-10, day.textMid);
      c.scale(rx, ry);
      const n = 12;
      // Full strength reaches the last letter; phones have less room for it.
      final hold = wide ? .52 : .62;
      c.drawCircle(Offset.zero, 1, brush(radial(0, 0, 1,
        [for (int i = 0; i <= n; i++) day.chrome],
        [for (int i = 0; i <= n; i++) a * (1 - s01(clamp((i / n - hold) / (1 - hold))))]))..blendMode = mode);
    });
  }

  /// Where something hung from the top may start: at [x], or past the words
  /// when it hangs as [low] as they are.
  double pastWords(double x, double low) =>
      day.textEnd > 0 && low > day.textMid - day.textTall / 2 ? max(x, day.textEnd + 24) : x;

  /// A few stars that breathe, each at its own pace.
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

  /// Clouds at the greeting's height drift beside it, never behind the words.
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

  /// Night, dark themes: the scene settles into the page's evening.
  void veil() {
    if (day.dark) {
      rect(-20, roof, W + 40, H + 4, day.chrome, .16);
      rect(-20, roof, W + 40, H + 4, 0x000000, .10);
    }
  }

  void glowAt(double x, double y, double r, List<int> k, List<double> a) =>
      dot(x, y, r, radial(x, y, r, k, a));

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

/// A baked layer's mesh. Its picture, texture and triangles never change, so
/// only the corners are written again for each frame.
class Cloth {
  Cloth(Image image, this.box, double step)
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
    triangles = Uint16List(nx * ny * 6);
    k = 0;
    for (int j = 0; j < ny; j++) {
      for (int i = 0; i < nx; i++) {
        final a = j * (nx + 1) + i, d = a + nx + 1;
        for (final v in [a, a + 1, d, a + 1, d + 1, d]) {
          triangles[k++] = v;
        }
      }
    }
  }
  final Rect box;
  final int nx, ny;
  final Paint ink;
  late final Float32List corners, texture;
  late final Uint16List triangles;
}

/// The view for [kind], not yet painted: see [DayPanorama.setDay].
DayPanorama dayWorld(DayKind kind) => switch (kind) {
  DayKind.friday || DayKind.fridayEve || DayKind.fridayAsr => FridayDay(kind),
  DayKind.ramadan || DayKind.lastTen || DayKind.fitr => ramadanDay(kind),
  _ => yearDay(kind),
};
