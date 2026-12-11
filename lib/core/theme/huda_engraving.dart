import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/painting.dart';

/// The corner engraving's pattern. Each is an authentic Andalusian
/// lattice, and each weekday has its own (owner, 2026-12-07); Jumuʿah keeps
/// the hexafoil, the app's first engraving.
enum HudaPattern {
  /// Six petals around an eye (never the Athkar 8-fold rosette).
  hexafoil,

  /// Pajarita nazarí, the Alhambra's "bird": a triangle lattice whose sides
  /// are S-curves.
  bird,

  /// Hueso nazarí, the "bone": squares whose sides carry a trapezoid,
  /// alternating so bones lie across and along.
  bone,

  /// The Nasrid "avión": a square lattice turned 45° whose sides carry a
  /// tooth on each half.
  tooth,

  /// A Mudéjar ceiling lattice: octagons and squares, drawn as a doubled
  /// strap.
  ceiling,

  /// Interlaced circles (Madinat al-Zahra, Alhambra plasterwork).
  circles,

  /// Sebka (Almohad, the Giralda): a tall lozenge net of S-curves.
  sebka;

  /// The pattern for [date]'s weekday.
  static HudaPattern forDay(DateTime date) => switch (date.weekday) {
    DateTime.saturday => bone,
    DateTime.sunday => bird,
    DateTime.monday => tooth,
    DateTime.tuesday => ceiling,
    DateTime.wednesday => circles,
    DateTime.thursday => sebka,
    _ => hexafoil,
  };

  /// Today's pattern. Borders resolve it when they paint, so it changes at
  /// midnight without rebuilding the theme.
  static HudaPattern today() => debugToday ?? forDay(DateTime.now());

  /// Pins [today], for tests and previews.
  @visibleForTesting
  static HudaPattern? debugToday;
}

/// Paints the engraving: the day's pattern seen through a round window,
/// fading from the centre, framed by two contour rings. Shapes call it from
/// their `paint`, already clipped to their outline.
abstract final class HudaEngraving {
  static final _cache = <(HudaPattern, double, double), Path>{};

  /// Paints one engraving centred on [center]. [reach] is the outer ring's
  /// radius; [cell] the lattice's cell (a fraction of [reach] by default).
  /// Without [rings] (a lit button inside an engraved dialog or sheet, so
  /// the rings show once per view) the window opens to the full [reach].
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
    // Two contour rings, the outer one fainter.
    for (final (r, alpha) in [(reach * 0.78, 0.8), (reach, 0.5)]) {
      line.color = color.withValues(alpha: color.a * alpha);
      canvas.drawCircle(center, r, line);
    }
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

  /// The lattice over the square [-span, span]², around the origin.
  static Path _lattice(HudaPattern pattern, double u, double span) {
    final path = Path();
    // The tooth lattice is turned 45°.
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

    // An S-shaped edge, one half bowing out and the other in: the Nasrid
    // way of turning a polygon tiling into figures.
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

/// A raised surface's shape (dialogs, sheets, menus): a rounded rectangle
/// whose top-trailing corner (or bottom-trailing, for menus) carries the
/// day's engraving. Painted faint, like the lit button's, so the content
/// always wins. Without [engraving] it is a plain [RoundedRectangleBorder].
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

  /// The engraving's color (keep it faint); null draws none.
  final Color? engraving;

  /// The outer ring's radius.
  final double reach;

  /// Engraves the bottom-trailing corner instead of the top-trailing one.
  final bool atBottom;

  /// The pattern; null follows the day ([HudaPattern.today]).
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
    canvas
      ..save()
      ..clipPath(getOuterPath(rect, textDirection: textDirection));
    HudaEngraving.paint(
      canvas,
      pattern: pattern ?? HudaPattern.today(),
      center: Offset(x, y),
      reach: reach,
      color: color,
    );
    canvas.restore();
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
