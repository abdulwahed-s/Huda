part of 'illustration.dart';

// Pigments shared by the painted miniatures. The enamel and shadows
// always come from the user's palette.
const _gold = Color(0xffffd695);
const _brass = Color(0xffc99952);
const _ochre = Color(0xff925025);
const _cream = Color(0xfffff1c7);
const _paper = Color(0xfffffae8);
const _vermilion = Color(0xffb44130);
const _coral = Color(0xffe5784b);
const _lapis = Color(0xff245e93);
const _sage = Color(0xffa4ba83);
const _jade = Color(0xff428471);
const _indigo = Color(0xff0b2642);
const _tau = math.pi * 2;

Color _tint(Color color, double opacity) =>
    color.withValues(alpha: opacity.clamp(0.0, 1.0));
Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
double _phase(double t, double start, double end) =>
    ((t - start) / (end - start)).clamp(0.0, 1.0);
double _open(double t) => Curves.easeOutCubic.transform(t);

Path _start(double x, double y) => Path()..moveTo(x, y);

class _Studio {
  _Studio(
    this.canvas,
    this.dark,
    this.base,
    this.time,
    this.answer,
    this.travel,
    this.art,
    this.previous,
    this.rtl, {
    this.phase,
  });

  final Canvas canvas;
  final Color dark, base;
  final double time, answer, travel;
  final OnboardingArt art, previous;
  final bool rtl;
  final double? phase;

  // Whole waves close at the loop boundary. With reduced motion the
  // composition stays at its resting position, including the foreground.
  double sway(int waves, [double offset = 0]) =>
      phase == null ? 0 : math.sin(_tau * (waves * phase! + offset));

  double cycle(int waves, [double offset = 0]) =>
      ((phase ?? 0) * waves + offset) % 1;

  double get rise => _open(time);
  double get pulse => math.sin(math.pi * answer);
  double get light => math.max(pulse, math.sin(math.pi * time));
  late final Color ink = _mix(dark, _indigo, .4);
  late final Color enamel = _mix(base, _lapis, .24);

  void at(
    double x,
    double y,
    VoidCallback paint, {
    double scale = 1,
    double angle = 0,
    double sx = 1,
    double sy = 1,
  }) {
    canvas.save();
    canvas.translate(x, y);
    if (angle != 0) canvas.rotate(angle * math.pi / 180);
    canvas.scale(scale * sx, scale * sy);
    paint();
    canvas.restore();
  }

  void radial(int count, VoidCallback paint) {
    canvas.save();
    for (var i = 0; i < count; i++) {
      paint();
      canvas.rotate(_tau / count);
    }
    canvas.restore();
  }

  Paint stroke(Color color, double weight) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = weight;

  void line(
    double x,
    double y,
    double x2,
    double y2,
    Color color, [
    double w = 1,
  ]) => canvas.drawLine(Offset(x, y), Offset(x2, y2), stroke(color, w));

  void draw(Path path, Color color, [double weight = 0]) => canvas.drawPath(
    path,
    weight == 0 ? (Paint()..color = color) : stroke(color, weight),
  );

  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Color color, [
    double weight = 0,
  ]) => canvas.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
    weight == 0 ? (Paint()..color = color) : stroke(color, weight),
  );

  void dot(
    double x,
    double y,
    double radius,
    Color color, [
    double weight = 0,
  ]) => canvas.drawCircle(
    Offset(x, y),
    radius,
    weight == 0 ? (Paint()..color = color) : stroke(color, weight),
  );

  void box(
    double x,
    double y,
    double w,
    double h,
    Color fill, [
    double radius = 0,
  ]) => canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)),
    Paint()..color = fill,
  );

  void wash(Rect rect, List<Color> colors, [List<double>? stops]) =>
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
            stops: stops,
          ).createShader(rect),
      );

  void glow(
    double x,
    double y,
    double rx,
    double ry,
    Color color,
    double strength,
  ) {
    if (strength <= .001) return;
    // RadialGradient uses the shortest side, so draw in a scaled circle.
    at(x, y, () {
      final circle = Rect.fromCircle(center: Offset.zero, radius: rx);
      canvas.drawOval(
        circle,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _tint(color, strength),
              _tint(color, strength * .37),
              _tint(color, 0),
            ],
            stops: const [0, .48, 1],
          ).createShader(circle),
      );
    }, sy: ry / rx);
  }

  void gild(
    Path path, {
    Color? edge = _gold,
    double weight = 1,
    List<Color>? colors,
    bool horizontal = false,
  }) {
    final rect = path.getBounds();
    if (rect.isEmpty) return;
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: horizontal ? Alignment.centerLeft : Alignment.topLeft,
          end: horizontal ? Alignment.centerRight : Alignment.bottomRight,
          colors: colors ?? const [_ochre, _gold, _cream, _brass, _ochre],
        ).createShader(rect),
    );
    if (edge != null) draw(path, edge, weight);
  }

  void glass(Path path, [double w = 1]) => gild(
    path,
    weight: w,
    colors: [
      enamel,
      dark,
      _mix(base, const Color(0xffafa2cb), .64),
      base,
      _brass,
    ],
  );

  void jewel(double x, double y, double w, double h, Color color) {
    draw(
      _start(x, y - h)
        ..lineTo(x + w, y)
        ..lineTo(x, y + h)
        ..lineTo(x - w, y)
        ..close(),
      color,
    );
  }

  void glint(double x, double y, double power) {
    if (power < .01) return;
    glow(x, y, 19, 15, _gold, power * .78);
    at(x, y, () {
      draw(
        _start(0, -11)
          ..quadraticBezierTo(.65, -1.5, 8, 0)
          ..quadraticBezierTo(.6, 1.2, 0, 11)
          ..quadraticBezierTo(-.6, 1.2, -8, 0)
          ..quadraticBezierTo(-.65, -1.5, 0, -11),
        _paper,
      );
    }, scale: power);
  }

  void dust({int seed = 42, double spread = 365, int count = 56}) {
    final random = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final x = (random.nextDouble() - .5) * spread;
      final y = random.nextDouble() * 182 - 94;
      final t = _open(_phase(time, random.nextDouble() * .34, .96));
      dot(
        x,
        y + (1 - t) * 18,
        i % 6 == 0 ? 1.35 : .72,
        _tint(_gold, (.18 + .72 * random.nextDouble()) * t),
      );
    }
  }

  void orbit(
    double x,
    double y,
    double rx,
    double ry, {
    int count = 96,
    double opacity = .54,
  }) {
    for (var i = 0; i < count; i++) {
      final a = i * _tau / count + (rtl ? -1 : 1) * (1 - rise) * .27;
      dot(
        x + math.cos(a) * rx,
        y + math.sin(a) * ry,
        i % 8 == 0 ? 1.48 : .73,
        _tint(_gold, opacity),
      );
    }
  }

  void sides(VoidCallback paint) {
    for (final side in [-1.0, 1.0]) {
      at(0, 0, paint, sx: side);
    }
  }
}
