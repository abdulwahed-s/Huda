import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

/// The painting vocabulary shared by every film: easing, colour, the brush,
/// vector shorthand, masks, the moving ink edge and baked layers.
///
/// All films are drawn on a 540 × 960 leaf. A [Sketch] holds the canvas and
/// the clock of the frame being painted; worlds are written as extensions
/// on a [Sketch] subclass and call these helpers unqualified.

const tau = pi * 2;
const honey = 0xe9ba62, light = 0xffedaf, bronze = 0x92602b;

/// The leaf every film is composed on.
const leafWidth = 540.0, leafHeight = 960.0;

double clamp(double x) => x.clamp(0.0, 1.0);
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

/// One world's inks. [sheet] runs from the lit centre of the paper to its
/// shaded edge.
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

  /// Dark paper: gilt, curls and marks take their moonlit variants.
  final bool night;
}

final _paths = <String, Path>{};

/// Parses the mock's compact path language (`M`, `L`, `C`, `Q`, `Z`). The
/// strings are constants in the worlds, so their paths are shared.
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

/// Words that stand somewhere on the leaf for a while.
typedef Standing = ({List<Rect> places, double from, double to});

class Sketch {
  Sketch(FilmPalette palette)
    : gold = palette.gold,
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

  /// Baked layers are drawn at this multiple of their nominal scale. 1 is
  /// the reference (1080 × 1920); smaller outputs bake proportionally less.
  double bakeQuality = 1;

  final _memo = <Object, Object?>{};

  /// Lazily computed, per film. Replaces the mocks' top-level finals.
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

  void trace(Path path0, double progress, Object k, double w, [double a = 1]) {
    if (progress <= 0) return;
    if (progress >= 1) {
      path(path0, k, w, a);
      return;
    }
    for (var m in path0.computeMetrics()) {
      path(m.extractPath(0, m.length * progress), k, w, a);
    }
  }

  void shade(
    Path shape,
    double dx,
    double dy,
    double blur, [
    double opacity = .4,
    int col = 0x0c0d16,
  ]) {
    group(() {
      c.translate(dx, dy);
      c.drawPath(
        shape,
        brush(col, 0, opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    });
  }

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

  /// Reveals [f] behind a short, uneven ink edge that travels across
  /// [bounds] (from the left, or from the right for [right]-to-left
  /// writing, or downwards).
  void wash(
    Rect bounds,
    double progress,
    void Function() f, {
    bool right = false,
    bool down = false,
    bool narrow = false,
  }) {
    if (progress <= 0) return;
    if (progress >= 1) {
      f();
      return;
    }
    final b = bounds.inflate(1);
    final dist = down ? b.height : b.width;
    final span = min(
      dist * .3,
      down
          ? 42.0
          : narrow
          ? 4.0
          : 10.0,
    );
    final at = (dist + span * 1.6) * progress - span * .8;
    final edge = Path()..moveTo(-2, -2);
    final wide = down ? b.width : b.height;
    edge.lineTo(at, -2);
    for (double y = 0; y <= wide + 4; y += 1.5) {
      edge.lineTo(
        at +
            span *
                (.35 * sin(y * .047) +
                    .17 * cos(.16 * y) +
                    .07 * sin(1.92 * y)),
        y,
      );
    }
    edge
      ..lineTo(-2, wide + 5)
      ..close();
    group(() {
      c.translate(right ? b.right : b.left, b.top);
      if (right) c.scale(-1.0, 1.0);
      if (down) {
        c.rotate(pi / 2);
        c.scale(1.0, -1.0);
      }
      c.clipPath(edge);
      if (down) {
        c.scale(1.0, -1.0);
        c.rotate(-pi / 2);
      }
      if (right) c.scale(-1.0, 1.0);
      c.translate(-(right ? b.right : b.left), -b.top);
      f();
    });
  }

  final layers = <String, ui.Image>{};
  final bounds = <String, Rect>{};

  /// Records [f] once into an image of [area] at [scale] pixels per unit.
  Future<void> bake(
    String id,
    Rect area,
    void Function() f, [
    double scale = 2,
  ]) async {
    final previous = _hasCanvas ? c : null;
    final r = PictureRecorder();
    final k = scale * bakeQuality;
    c = Canvas(r)
      ..scale(k)
      ..translate(-area.left, -area.top);
    _hasCanvas = true;
    f();
    final pic = r.endRecording();
    if (previous != null) c = previous;
    final image = await pic.toImage(
      max(1, (area.width * k).round()),
      max(1, (area.height * k).round()),
    );
    pic.dispose();
    keep(id, area, image);
  }

  /// Makes [image] the layer [id], covering [area].
  void keep(String id, Rect area, ui.Image image) {
    layers.remove(id)?.dispose();
    layers[id] = image;
    bounds[id] = area;
  }

  bool _hasCanvas = false;

  /// Binds the canvas and clock of the frame being painted.
  void begin(Canvas canvas, double time) {
    c = canvas;
    _hasCanvas = true;
    _leaf = canvas.getTransform();
    t = time;
  }

  late Float64List _leaf;

  /// Takes a point of the present drawing to its place on the leaf.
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

  /// All words of the film at about this moment. The stars keep away from
  /// them: beside a letter, one would look like a dot of it.
  Iterable<Standing> get standing => const [];

  /// While this is a list, every text that is drawn adds where it stands.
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

  /// Releases one baked layer.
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
  }
}
