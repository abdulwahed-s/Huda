import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

enum HudaPattern {
  hexafoil,

  bird,

  bone,

  tooth,

  ceiling,

  circles,

  sebka;

  static HudaPattern forDay(DateTime date) => switch (date.weekday) {
    DateTime.saturday => bone,
    DateTime.sunday => bird,
    DateTime.monday => tooth,
    DateTime.tuesday => ceiling,
    DateTime.wednesday => circles,
    DateTime.thursday => sebka,
    _ => hexafoil,
  };

  static HudaPattern today() => debugToday ?? forDay(DateTime.now());

  @visibleForTesting
  static HudaPattern? debugToday;
}

abstract final class HudaEngraving {
  static final _cache = <(HudaPattern, double, double), Path>{};

  static void paint(
    Canvas canvas, {
    required HudaPattern pattern,
    required Offset center,
    required double reach,
    required Color color,
    double? cell,
    bool rings = true,
  }) {
    if (reach <= 0 || color.a == 0) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (pattern == HudaPattern.hexafoil) {
      line.color = color;
      _hexafoil(canvas, center, reach, line);
    } else {
      final window = rings ? reach * 0.7 : reach;
      final unit = _quantize(cell ?? reach / 3.4);
      final span = _quantize(window + unit * 2);
      if (_cache.length > 48) _cache.clear();
      final path = _cache.putIfAbsent((
        pattern,
        unit,
        span,
      ), () => _lattice(pattern, unit, span));
      line.shader = ui.Gradient.radial(
        center,
        window,
        [
          color,
          color.withValues(alpha: color.a * 0.75),
          color.withValues(alpha: color.a * 0.1),
        ],
        const [0, 0.55, 1],
      );
      canvas
        ..save()
        ..clipPath(
          Path()..addOval(Rect.fromCircle(center: center, radius: window)),
        )
        ..drawPath(path.shift(center), line)
        ..restore();
      line.shader = null;
    }
    if (!rings) return;
    for (final (r, alpha) in [(reach * 0.78, 0.8), (reach, 0.5)]) {
      line.color = color.withValues(alpha: color.a * alpha);
      canvas.drawCircle(center, r, line);
    }
  }

  static void paintIn(
    Canvas canvas,
    RRect surface, {
    required HudaPattern pattern,
    required Offset center,
    required double reach,
    required Color color,
    double? cell,
    bool rings = true,
  }) {
    if (reach <= 0 || color.a == 0) return;
    void draw(Canvas canvas, Offset by) {
      canvas
        ..save()
        ..clipRRect(surface.shift(by));
      paint(canvas, pattern: pattern, center: center + by, reach: reach, color: color, cell: cell, rings: rings);
      canvas.restore();
    }

    final edge = surface.outerRect;
    final reached = Rect.fromCircle(center: center, radius: reach + 1).intersect(edge);
    if (reached.isEmpty) return;
    final views = SchedulerBinding.instance.platformDispatcher.views;
    final ratio = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
    double low(double v) => (v * ratio + .001).floorToDouble() / ratio;
    double high(double v) => (v * ratio - .001).ceilToDouble() / ratio;
    final area = Rect.fromLTRB(low(reached.left), low(reached.top), high(reached.right), high(reached.bottom));
    final round = [
      surface.tlRadiusX, surface.trRadiusX, surface.blRadiusX, surface.brRadiusX,
      surface.tlRadiusY, surface.trRadiusY, surface.blRadiusY, surface.brRadiusY,
    ].reduce(math.max);
    int near(double by) => by > round ? 1 << 20 : (by * 64).round();
    int at(double v) => (v * 64).round();
    final key = Object.hashAll([
      pattern, color, rings, ratio, at(reach), at(cell ?? -1),
      at(area.width), at(area.height), at(center.dx - area.left), at(center.dy - area.top),
      near(area.left - edge.left), near(edge.right - area.right),
      near(area.top - edge.top), near(edge.bottom - area.bottom),
      surface.tlRadius, surface.trRadius, surface.blRadius, surface.brRadius,
    ]);
    final image = _plate(key, area.size, ratio, (canvas) => draw(canvas, -area.topLeft));
    if (image == null) return draw(canvas, Offset.zero);
    canvas.drawImageRect(
      image,
      Offset.zero & (area.size * ratio),
      area,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  static const _mostPixels = 1500000;
  static final _plates = <int, ui.Image>{};
  static Duration? _made;

  static ui.Image? _plate(int key, Size size, double ratio, void Function(Canvas canvas) draw) {
    final kept = _live ? null : _plates.remove(key);
    if (kept != null) return _plates[key] = kept;
    final width = (size.width * ratio).round(), height = (size.height * ratio).round();
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp, made = _made;
    _made = now;
    final grows = made != null && now != made && now - made < const Duration(milliseconds: 60);
    if (kIsWeb || _live || grows || width * height > _mostPixels / 3) return null;
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..scale(ratio));
    final picture = recorder.endRecording();
    final image = _plates[key] = picture.toImageSync(width, height);
    picture.dispose();
    var pixels = _plates.values.fold(0, (sum, i) => sum + i.width * i.height);
    while (pixels > _mostPixels) {
      final old = _plates.remove(_plates.keys.first)!;
      pixels -= old.width * old.height;
      old.dispose();
    }
    return image;
  }

  @visibleForTesting
  static int get plates => _plates.length;

  static bool _live = false;

  @visibleForTesting
  static void live(VoidCallback paint) {
    _live = true;
    paint();
    _live = false;
  }

  @visibleForTesting
  static void forget() {
    for (final image in _plates.values) {
      image.dispose();
    }
    _plates.clear();
    _made = null;
  }

  static double _quantize(double v) => (v * 2).roundToDouble() / 2;

  static void _hexafoil(Canvas canvas, Offset c, double reach, Paint line) {
    final petal = reach * 0.6;
    final petals = Path();
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + math.pi / 6;
      final dir = Offset(math.cos(a), math.sin(a));
      final tip = c + dir * petal;
      final side = Offset(-math.sin(a), math.cos(a)) * petal * 0.3;
      final mid = c + dir * petal * 0.52;
      petals
        ..moveTo(c.dx, c.dy)
        ..quadraticBezierTo(mid.dx + side.dx, mid.dy + side.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(mid.dx - side.dx, mid.dy - side.dy, c.dx, c.dy);
    }
    canvas
      ..drawPath(petals, line)
      ..drawCircle(c, petal * 0.2, line);
  }

  static Path _lattice(HudaPattern pattern, double u, double span) {
    final path = Path();
    final turn = pattern == HudaPattern.tooth ? math.pi / 4 : 0.0;
    final cosT = math.cos(turn), sinT = math.sin(turn);
    Offset rot(Offset o) =>
        Offset(o.dx * cosT - o.dy * sinT, o.dx * sinT + o.dy * cosT);
    void poly(List<Offset> raw) {
      final pts = turn == 0 ? raw : raw.map(rot).toList();
      path.moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
    }

    void sEdge(Offset p, Offset q, double h) {
      final d = q - p;
      final n = Offset(-d.dy, d.dx) / d.distance * h * d.distance;
      final m = (p + q) / 2;
      final c1 = p + d * 0.25 + n;
      final c2 = p + d * 0.75 - n;
      path
        ..moveTo(p.dx, p.dy)
        ..quadraticBezierTo(c1.dx, c1.dy, m.dx, m.dy)
        ..quadraticBezierTo(c2.dx, c2.dy, q.dx, q.dy);
    }

    switch (pattern) {
      case HudaPattern.hexafoil:
        break;
      case HudaPattern.bird:
        final rowH = u * math.sqrt(3) / 2;
        Offset node(int i, int j) => Offset(i * u + j * u / 2, j * rowH);
        final rows = (span / rowH).ceil() + 1;
        final cols = (span / u).ceil();
        for (var j = -rows; j <= rows; j++) {
          for (var i = -rows - cols - 2; i <= cols + rows; i++) {
            final p = node(i, j);
            if (p.dx.abs() > span + u * 2) continue;
            sEdge(p, node(i + 1, j), 0.2);
            sEdge(p, node(i, j + 1), 0.2);
            sEdge(node(i + 1, j), node(i, j + 1), 0.2);
          }
        }
      case HudaPattern.bone:
        const t = [0.0, 0.24, 0.37, 0.63, 0.76, 1.0];
        const d = [0.0, 0.0, 0.21, 0.21, 0.0, 0.0];
        final n = (span / u).ceil() + 1;
        for (var i = -n; i <= n; i++) {
          for (var j = -n; j <= n; j++) {
            final a = (i + j).isOdd ? 1 : -1;
            poly([
              for (var k = 0; k < t.length; k++)
                Offset((i + t[k]) * u, (j + d[k] * a) * u),
            ]);
            poly([
              for (var k = 0; k < t.length; k++)
                Offset((i - d[k] * a) * u, (j + t[k]) * u),
            ]);
          }
        }
      case HudaPattern.tooth:
        const t = [0.0, 0.28, 0.5, 0.72, 1.0];
        const d = [0.0, 0.17, 0.0, -0.17, 0.0];
        final n = (span * 1.5 / u).ceil() + 1;
        for (var i = -n; i <= n; i++) {
          for (var j = -n; j <= n; j++) {
            poly([
              for (var k = 0; k < t.length; k++)
                Offset((i + t[k]) * u, (j + d[k]) * u),
            ]);
            poly([
              for (var k = 0; k < t.length; k++)
                Offset((i - d[k]) * u, (j + t[k]) * u),
            ]);
          }
        }
      case HudaPattern.ceiling:
        void octagon(double cx, double cy, double size) {
          final s = size / (1 + math.sqrt2) / 2;
          final h = size / 2;
          poly([
            Offset(cx + s, cy - h),
            Offset(cx + h, cy - s),
            Offset(cx + h, cy + s),
            Offset(cx + s, cy + h),
            Offset(cx - s, cy + h),
            Offset(cx - h, cy + s),
            Offset(cx - h, cy - s),
            Offset(cx - s, cy - h),
          ]);
          path.close();
        }
        final n = (span / u).ceil() + 1;
        final strap = math.max(2.4, u * 0.14);
        for (var i = -n; i <= n; i++) {
          for (var j = -n; j <= n; j++) {
            octagon(i * u, j * u, u);
            octagon(i * u, j * u, u - strap);
          }
        }
      case HudaPattern.circles:
        final n = (span / u).ceil() + 1;
        final r = u / math.sqrt2;
        for (var i = -n; i <= n; i++) {
          for (var j = -n; j <= n; j++) {
            path.addOval(
              Rect.fromCircle(center: Offset(i * u, j * u), radius: r),
            );
          }
        }
      case HudaPattern.sebka:
        final n = (span / (u * 0.4)).ceil() + 2;
        Offset node(int i, int j) =>
            Offset((i - j) * u / 2, (i + j) * u * 0.8 - n * u * 0.8);
        for (var i = -2; i <= n * 2; i++) {
          for (var j = -2; j <= n * 2; j++) {
            final p = node(i, j);
            if (p.dx.abs() > span + u || p.dy < -span - u || p.dy > span + u) {
              continue;
            }
            sEdge(p, node(i + 1, j), 0.16);
            sEdge(p, node(i, j + 1), -0.16);
          }
        }
    }
    return path;
  }
}

class HudaSurfaceBorder extends OutlinedBorder {
  const HudaSurfaceBorder({
    super.side,
    this.borderRadius = BorderRadius.zero,
    this.engraving,
    this.reach = 76,
    this.atBottom = false,
    this.pattern,
  });

  final BorderRadiusGeometry borderRadius;

  final Color? engraving;

  final double reach;

  final bool atBottom;

  final HudaPattern? pattern;

  RoundedRectangleBorder get _base =>
      RoundedRectangleBorder(side: side, borderRadius: borderRadius);

  @override
  EdgeInsetsGeometry get dimensions => _base.dimensions;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _base.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _base.getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    _base.paint(canvas, rect, textDirection: textDirection);
    final color = engraving;
    if (color == null || rect.width < reach || rect.height < reach) return;
    final rtl = textDirection == TextDirection.rtl;
    final x = rtl ? rect.left + 4 : rect.right - 4;
    final y = atBottom ? rect.bottom - 4 : rect.top + 4;
    HudaEngraving.paintIn(
      canvas,
      borderRadius.resolve(textDirection).toRRect(rect),
      pattern: pattern ?? HudaPattern.today(),
      center: Offset(x, y),
      reach: reach,
      color: color,
    );
  }

  HudaSurfaceBorder _with({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    double? reach,
  }) => HudaSurfaceBorder(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
    engraving: engraving,
    reach: reach ?? this.reach,
    atBottom: atBottom,
    pattern: pattern,
  );

  @override
  HudaSurfaceBorder copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    Color? engraving,
    double? reach,
  }) => HudaSurfaceBorder(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
    engraving: engraving ?? this.engraving,
    reach: reach ?? this.reach,
    atBottom: atBottom,
    pattern: pattern,
  );

  @override
  ShapeBorder scale(double t) => _with(
    side: side.scale(t),
    borderRadius: borderRadius * t,
    reach: reach * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is HudaSurfaceBorder) {
      return (t < 0.5 ? a : this)._with(
        side: BorderSide.lerp(a.side, side, t),
        borderRadius: BorderRadiusGeometry.lerp(
          a.borderRadius,
          borderRadius,
          t,
        ),
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is HudaSurfaceBorder) {
      return (t < 0.5 ? this : b)._with(
        side: BorderSide.lerp(side, b.side, t),
        borderRadius: BorderRadiusGeometry.lerp(
          borderRadius,
          b.borderRadius,
          t,
        ),
      );
    }
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is HudaSurfaceBorder &&
      other.side == side &&
      other.borderRadius == borderRadius &&
      other.engraving == engraving &&
      other.reach == reach &&
      other.atBottom == atBottom &&
      other.pattern == pattern;

  @override
  int get hashCode =>
      Object.hash(side, borderRadius, engraving, reach, atBottom, pattern);
}
