import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';

/// The Quran verse widget's design, "gilt strapwork" (owner pick,
/// 2026-12-10): the surah's pattern carved as gilt-edged strapwork fills the
/// widget, and the ayah sits in a scalloped 12-lobed medallion opened in it,
/// with the surah's name in a cartouche on the medallion's crown.
///
/// Colours are derived here from the app's Lantern tokens and sent to the
/// native widgets as `quranWidgetColors` (see [toJson]); the Swift and Kotlin
/// widgets and the Settings preview draw the same geometry
/// ([QuranWidgetGeometry]), so keep the three in step.
@immutable
class QuranWidgetColors {
  const QuranWidgetColors({
    required this.field,
    required this.fieldEnd,
    required this.strapEdge,
    required this.strapFill,
    required this.medallion,
    required this.medallionEnd,
    required this.rim,
    required this.cartouche,
    required this.name,
    required this.ayah,
    required this.translation,
    required this.rosette,
  });

  /// The widget's ground, a diagonal gradient.
  final Color field;
  final Color fieldEnd;

  /// The strapwork: a gilt edge around a band of [strapFill].
  final Color strapEdge;
  final Color strapFill;

  /// The medallion's inside (a radial light from [medallion] at the centre to
  /// [medallionEnd]) and its gilt rim.
  final Color medallion;
  final Color medallionEnd;
  final Color rim;

  /// The name's cartouche on the crown.
  final Color cartouche;
  final Color name;

  final Color ayah;
  final Color translation;

  /// The 12-lobed rosette that ends the ayah, with its number.
  final Color rosette;

  /// Dark: the palette's deep chrome plate with luminous gilt. Light: a page
  /// tinted with the palette, the ayah in its deep ink, engraved gilt.
  factory QuranWidgetColors.of(
    AppColorTheme palette,
    Brightness brightness, [
    HudaDetails? details,
  ]) {
    if (brightness == Brightness.dark) {
      final t = WidgetLanternTokens.of(palette, Brightness.dark, details);
      return QuranWidgetColors(
        field: t.chrome,
        fieldEnd: t.chromeEnd,
        strapEdge: t.gilt.withValues(alpha: 0.62),
        strapFill: t.chrome,
        medallion: Color.lerp(t.chromeEnd, t.gilt, 0.10)!,
        medallionEnd: t.chrome,
        rim: t.gilt,
        cartouche: t.chrome,
        name: t.gilt,
        ayah: t.onChrome,
        translation: t.onChrome.withValues(alpha: 0.72),
        rosette: t.gilt,
      );
    }
    final t = WidgetLanternTokens.of(palette, Brightness.light, details);
    final page = Color.lerp(t.surface, t.chromeEnd, 0.04)!;
    return QuranWidgetColors(
      field: Color.lerp(t.surface, t.chromeEnd, 0.18)!,
      fieldEnd: Color.lerp(t.surface, t.chromeEnd, 0.26)!,
      strapEdge: t.ornament.withValues(alpha: 0.55),
      strapFill: Color.lerp(t.surface, t.chromeEnd, 0.12)!,
      medallion: page,
      medallionEnd: page,
      rim: t.ornament,
      cartouche: page,
      name: t.ornament,
      ayah: t.chrome,
      translation: t.onSurface.withValues(alpha: 0.70),
      rosette: t.ornament,
    );
  }

  Map<String, String> toJson() => {
    'field': WidgetLanternTokens.hex(field),
    'fieldEnd': WidgetLanternTokens.hex(fieldEnd),
    'strapEdge': WidgetLanternTokens.hex(strapEdge),
    'strapFill': WidgetLanternTokens.hex(strapFill),
    'medallion': WidgetLanternTokens.hex(medallion),
    'medallionEnd': WidgetLanternTokens.hex(medallionEnd),
    'rim': WidgetLanternTokens.hex(rim),
    'cartouche': WidgetLanternTokens.hex(cartouche),
    'name': WidgetLanternTokens.hex(name),
    'ayah': WidgetLanternTokens.hex(ayah),
    'translation': WidgetLanternTokens.hex(translation),
    'rosette': WidgetLanternTokens.hex(rosette),
  };

  /// The `quranWidgetColors` payload: both appearances, so the widget can
  /// follow the system's light/dark switch without waiting for the app.
  static String payload(
    AppColorTheme palette, [
    HudaDetails? details,
  ]) => jsonEncode({
    'version': 1,
    'palette': palette.name,
    'light': QuranWidgetColors.of(palette, Brightness.light, details).toJson(),
    'dark': QuranWidgetColors.of(palette, Brightness.dark, details).toJson(),
  });
}

/// The widget family a size falls in. Android's resizable widget maps its
/// cell size here (see `QuranWidgetSize.fromDimensions` in Kotlin).
enum QuranWidgetFamily { small, medium, large }

/// The widget's geometry, shared (as numbers) with `HudaWidget.swift` and
/// `QuranWidgetRenderer.kt`.
abstract final class QuranWidgetGeometry {
  /// The medallion's lobes (Quran's count) and their depth.
  static const lobes = 12;
  static const lobeDepth = 0.05;

  /// The outer hairline sits a little outside the rim; the strapwork stops
  /// there.
  static const outerScale = 1.035;

  static QuranWidgetFrame frame(Size size, QuranWidgetFamily family) {
    final w = size.width, h = size.height;
    final small = family == QuranWidgetFamily.small;
    final large = family == QuranWidgetFamily.large;
    final cx = w / 2, cy = h / 2 + (small ? 5 : 6);
    final rx = w * (small || large ? 0.47 : 0.465);
    final ry =
        (h / 2) *
        (large
            ? 0.86
            : small
            ? 0.82
            : 0.80);
    final unit = small ? 15.0 : 19.0;
    final inset = math.max(16.0, w / 2 - rx * (small ? 0.80 : 0.76));
    return QuranWidgetFrame(
      center: Offset(cx, cy),
      radiusX: rx,
      radiusY: ry,
      unit: unit,
      strap: unit * 0.26,
      text: Rect.fromLTRB(
        inset,
        cy - ry * 0.76 + 9,
        w - inset,
        cy + ry * (large ? 0.62 : 0.70),
      ),
    );
  }

  /// A point on the scalloped medallion at angle [a] (radians), scaled by
  /// [k]. The cusps fall between the lobes.
  static Offset lobed(QuranWidgetFrame f, double a, [double k = 1]) {
    final r = k * (1 + lobeDepth * ((math.cos(lobes / 2 * a)).abs() - 1));
    return Offset(
      f.center.dx + f.radiusX * r * math.cos(a),
      f.center.dy + f.radiusY * r * math.sin(a),
    );
  }

  /// The medallion outline as points (closed).
  static List<Offset> medallion(QuranWidgetFrame f, [double k = 1]) => [
    for (var i = 0; i < 240; i++) lobed(f, i / 240 * 2 * math.pi, k),
  ];

  /// The order patterns come in as the ayat rotate: all thirteen, the
  /// owner's four favourites (rosettes, six-pointed stars, hexagrams, close
  /// twelve-pointed stars) twice, and never the same one twice running.
  static const cycle = [4, 5, 0, 6, 2, 7, 3, 8, 1, 9, 4, 10, 0, 11, 2, 12, 3];

  /// The pattern for the ayah at [position] of the [count] the widget
  /// rotates through. Fixed per ayah; the next ayah always differs, including
  /// across the wrap from the last ayah back to the first.
  static QuranWidgetPattern patternAt(int position, int count) {
    var k = math.max(position, 0) % cycle.length;
    if (count > 1 && position == count - 1 && cycle[k] == cycle[0]) {
      k = (k + 1) % cycle.length;
    }
    return QuranWidgetPattern.values[cycle[k]];
  }
}

@immutable
class QuranWidgetFrame {
  const QuranWidgetFrame({
    required this.center,
    required this.radiusX,
    required this.radiusY,
    required this.unit,
    required this.strap,
    required this.text,
  });

  final Offset center;
  final double radiusX;
  final double radiusY;

  /// The pattern's cell and the strap's width.
  final double unit;
  final double strap;

  /// Where the ayah and translation are set, inside the medallion.
  final Rect text;

  /// The cartouche's centre: the medallion's crown.
  Offset get crown => Offset(center.dx, center.dy - radiusY);
}

/// Five patterns built with Hankin's polygons-in-contact method on
/// Archimedean tilings (the construction behind classical girih): rays leave
/// every edge's midpoint at the contact angle and meet their neighbours'.
/// None is the 8-fold khatam (the system's) or a weekday engraving.
enum QuranWidgetPattern {
  hexagonal('6.6.6', 60, 1.0),
  twelveStars('4.6.12', 52, 2.2),
  hexagrams('3.6.3.6', 60, 1.3),
  closeTwelve('3.12.12', 66, 1.9),
  rosettes('3.4.6.4', 58, 1.5),
  octagons('4.4.4.4', 67.5, 1.3),
  rings('3.3.3.3.3.3', 70, 1.6),
  seljukOpen('3.3.4.3.4', 50, 2.2),
  seljukRings('3.3.4.3.4', 72, 2.2),
  twelveRosettes('4.6.12', 70, 2.2),
  twelveRings('3.12.12', 75, 1.9),
  twelveCrosses('4.6.12', 45, 2.2),
  sixStarField('3.4.6.4', 50, 2.2);

  const QuranWidgetPattern(this.tiling, this.contact, this.scale);

  final String tiling;

  /// The contact angle, in degrees.
  final double contact;

  /// The lattice spacing, in pattern units.
  final double scale;

  /// The pattern's segments covering [size], centred on [origin], as
  /// x1, y1, x2, y2 quadruples.
  List<double> segments(double unit, Size size, Offset origin) {
    final out = <double>[];
    final l = unit * scale;
    final halfW = math.max(origin.dx, size.width - origin.dx) + 4;
    final halfH = math.max(origin.dy, size.height - origin.dy) + 4;
    final th = contact * math.pi / 180;
    void emit(List<Offset> polygon) {
      for (final s in _hankin(polygon, th)) {
        final a = s.$1 + origin, b = s.$2 + origin;
        if ((a.dx < -4 && b.dx < -4) ||
            (a.dy < -4 && b.dy < -4) ||
            (a.dx > size.width + 4 && b.dx > size.width + 4) ||
            (a.dy > size.height + 4 && b.dy > size.height + 4)) {
          continue;
        }
        out.addAll([a.dx, a.dy, b.dx, b.dy]);
      }
    }

    _tile(tiling, l, halfW, halfH, emit);
    return out;
  }
}

const _s3 = 1.7320508075688772;
const _deg = math.pi / 180;

List<Offset> _regular(Offset c, double r, int n, double a0) => [
  for (var k = 0; k < n; k++)
    Offset(
      c.dx + r * math.cos(a0 + k * 2 * math.pi / n),
      c.dy + r * math.sin(a0 + k * 2 * math.pi / n),
    ),
];

List<Offset> _towards(Offset c, double r, List<Offset> points) {
  final out = [for (final p in points) c + (p - c) / (p - c).distance * r];
  double angle(Offset p) => math.atan2(p.dy - c.dy, p.dx - c.dx);
  out.sort((p, q) => angle(p).compareTo(angle(q)));
  return out;
}

Offset _mid(Offset a, Offset b) => (a + b) / 2;

void _tile(
  String tiling,
  double l,
  double halfW,
  double halfH,
  void Function(List<Offset>) f,
) {
  // The square-lattice tilings first.
  if (tiling == '4.4.4.4') {
    _square(
      l,
      halfW,
      halfH,
      (p) => f(_regular(p, l / math.sqrt2, 4, 45 * _deg)),
    );
    return;
  }
  if (tiling == '3.3.4.3.4') {
    // Snub square: squares turned ±15° alternately, triangles between.
    final s = l / ((math.sqrt(6) + math.sqrt2) / 2);
    final squares = <List<Offset>>[];
    _square(l, halfW, halfH, (p) {
      squares
        ..add(_regular(p, s / math.sqrt2, 4, 60 * _deg))
        ..add(_regular(p + Offset(l / 2, l / 2), s / math.sqrt2, 4, 30 * _deg));
    });
    _withTriangles(squares, s, f);
    return;
  }
  final a1 = Offset(l, 0), a2 = Offset(l / 2, l * _s3 / 2);
  final jn = (halfH / (l * _s3 / 2)).ceil() + 2;
  final iN = (halfW / l).ceil() + jn + 2;
  for (var j = -jn; j <= jn; j++) {
    for (var i = -iN; i <= iN; i++) {
      final p = a1 * i.toDouble() + a2 * j.toDouble();
      if (p.dx.abs() > halfW + 2 * l || p.dy.abs() > halfH + 2 * l) continue;
      final triangles = [
        [p, p + a1, p + a2],
        [p, p + a2, p + a2 - a1],
      ];
      Offset centroid(List<Offset> t) => (t[0] + t[1] + t[2]) / 3;
      switch (tiling) {
        case '3.3.3.3.3.3':
          for (final t in triangles) {
            f(t);
          }
        case '6.6.6':
          f(_regular(p, l / _s3, 6, 30 * _deg));
        case '3.6.3.6':
          f(_regular(p, l / 2, 6, 0));
          for (final t in triangles) {
            f(
              _towards(centroid(t), l / (2 * _s3), [
                _mid(t[0], t[1]),
                _mid(t[1], t[2]),
                _mid(t[2], t[0]),
              ]),
            );
          }
        case '3.12.12':
          f(_regular(p, (l / 2) / math.cos(15 * _deg), 12, 15 * _deg));
          final s = l / (2 + _s3);
          for (final t in triangles) {
            f(
              _towards(centroid(t), s / _s3, [
                _mid(t[0], t[1]),
                _mid(t[1], t[2]),
                _mid(t[2], t[0]),
              ]),
            );
          }
        case '4.6.12':
          final s = l / (3 + _s3);
          f(_regular(p, s / (2 * math.sin(15 * _deg)), 12, 15 * _deg));
          for (final q in [a1, a2, a2 - a1]) {
            f(
              _regular(
                _mid(p, p + q),
                s / math.sqrt2,
                4,
                math.atan2(q.dy, q.dx) + 45 * _deg,
              ),
            );
          }
          for (final t in triangles) {
            f(_regular(centroid(t), s, 6, 0));
          }
        case '3.4.6.4':
          final s = l / (1 + _s3);
          f(_regular(p, s, 6, 30 * _deg));
          for (final q in [a1, a2, a2 - a1]) {
            f(
              _regular(
                _mid(p, p + q),
                s / math.sqrt2,
                4,
                math.atan2(q.dy, q.dx) + 45 * _deg,
              ),
            );
          }
          for (final t in triangles) {
            f(_towards(centroid(t), s / _s3, t));
          }
      }
    }
  }
}

void _square(double l, double halfW, double halfH, void Function(Offset) f) {
  final n = (math.max(halfW, halfH) / l).ceil() + 3;
  for (var j = -n; j <= n; j++) {
    for (var i = -n; i <= n; i++) {
      final p = Offset(i * l, j * l);
      if (p.dx.abs() > halfW + 3 * l || p.dy.abs() > halfH + 3 * l) continue;
      f(p);
    }
  }
}

/// Emits [squares] and the equilateral triangles between them: on each
/// square edge, the outward triangle whose apex is another square's corner.
/// Every polygon is wound the same way, so the rays all turn inward.
void _withTriangles(
  List<List<Offset>> squares,
  double s,
  void Function(List<Offset>) f,
) {
  String key(Offset p) => '${(p.dx * 20).round()},${(p.dy * 20).round()}';
  final corners = {for (final q in squares) ...q.map(key)};
  final seen = <String>{};
  for (final q in squares) {
    f(q);
    final c = (q[0] + q[1] + q[2] + q[3]) / 4;
    for (var i = 0; i < 4; i++) {
      final a = q[i], b = q[(i + 1) % 4], m = _mid(a, b);
      final apex = m + _unit(m - c) * (s * _s3 / 2);
      if (!corners.contains(key(apex))) continue;
      if (!seen.add(key((a + b + apex) / 3))) continue;
      f([b, a, apex]);
    }
  }
}

Offset _rotate(Offset v, double a) => Offset(
  v.dx * math.cos(a) - v.dy * math.sin(a),
  v.dx * math.sin(a) + v.dy * math.cos(a),
);

Offset _unit(Offset v) => v / v.distance;

List<(Offset, Offset)> _hankin(List<Offset> poly, double th) {
  final n = poly.length;
  final out = <(Offset, Offset)>[];
  Offset edge(int i) => poly[(i + 1) % n] - poly[i];
  Offset mid(int i) => _mid(poly[i], poly[(i + 1) % n]);
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    final m1 = mid(i), d1 = _rotate(_unit(edge(i)), th);
    final m2 = mid(j), d2 = _rotate(-_unit(edge(j)), -th);
    final den = d1.dx * d2.dy - d1.dy * d2.dx;
    if (den.abs() < 1e-9) continue;
    final w = m2 - m1;
    final t = (w.dx * d2.dy - w.dy * d2.dx) / den;
    final p = m1 + d1 * t;
    out
      ..add((m1, p))
      ..add((p, m2));
  }
  return out;
}
