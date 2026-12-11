import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:huda/core/theme/huda_engraving.dart';

/// The Lantern control shape: a rounded rectangle that can carry an
/// engraving in the trailing-bottom corner, cut by the edge: the day's
/// pattern ([HudaPattern]) with faint rings around it like contour lines
/// (owner round 4; a pattern per weekday, 2026-12-07). Lit buttons wear
/// it; quiet controls don't. An [OutlinedBorder], so buttons
/// can use it as their shape. [innerColor] draws an optional inner line.
///
/// The engraving is painted over the button, so it stays faint and small
/// (within 60% of the height of the corner, at most a third of the width)
/// and the label always wins.
///
/// Inside an engraved dialog or sheet the surface already shows the rings,
/// so its lit button drops them ([rings] false) and shows the pattern
/// alone, through a wider window (see `HudaTheme.insideSurface`).
class HudaLanternBorder extends OutlinedBorder {
  const HudaLanternBorder({
    super.side,
    this.radius = 12,
    this.innerColor,
    this.innerInset = 3,
    this.engraving,
    this.rings = true,
    this.pattern,
  });

  final double radius;

  /// The inner line's color; null draws none.
  final Color? innerColor;
  final double innerInset;

  /// The engraving's color (keep it faint); null draws none.
  final Color? engraving;

  /// Draws the contour rings; false shows the pattern alone, wider.
  final bool rings;

  /// The pattern; null follows the day ([HudaPattern.today]).
  final HudaPattern? pattern;

  RRect _outer(Rect rect) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.strokeInset);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_outer(rect).deflate(side.strokeInset));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_outer(rect));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRRect(
        _outer(rect).deflate(side.strokeInset - side.strokeOffset / 2),
        side.toPaint(),
      );
    }
    final engraving = this.engraving;
    if (engraving != null) {
      _engrave(canvas, rect, engraving, textDirection ?? TextDirection.ltr);
    }
    final inner = innerColor;
    if (inner == null || rect.shortestSide < innerInset * 4) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(innerInset + 0.5),
        Radius.circular((radius - innerInset).clamp(0, radius)),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = inner,
    );
  }

  void _engrave(Canvas canvas, Rect rect, Color color, TextDirection dir) {
    if (rect.height < 32 || rect.width < 48) return;
    final h = rect.height;
    // Just outside the trailing-bottom corner, so about a third of the
    // engraving shows.
    final center = dir == TextDirection.rtl
        ? Offset(rect.left + h * 0.04, rect.bottom + h * 0.02)
        : Offset(rect.right - h * 0.04, rect.bottom + h * 0.02);
    // With rings it stays in the corner, clear of the label: never past
    // 60% of the height or a third of the width. Alone, the pattern opens
    // wider so it still reads.
    final reach = rings
        ? math.min(rect.width / 3, h * 0.6)
        : math.min(rect.width / 2, h * 1.15);
    canvas
      ..save()
      ..clipRRect(_outer(rect));
    HudaEngraving.paint(
      canvas,
      pattern: pattern ?? HudaPattern.today(),
      center: center,
      reach: reach,
      color: color,
      cell: rings ? reach / 2.6 : h * 0.42,
      rings: rings,
    );
    canvas.restore();
  }

  @override
  HudaLanternBorder copyWith({BorderSide? side}) => HudaLanternBorder(
    side: side ?? this.side,
    radius: radius,
    innerColor: innerColor,
    innerInset: innerInset,
    engraving: engraving,
    rings: rings,
    pattern: pattern,
  );

  @override
  ShapeBorder scale(double t) => HudaLanternBorder(
    side: side.scale(t),
    radius: radius * t,
    innerColor: innerColor,
    innerInset: innerInset * t,
    engraving: engraving,
    rings: rings,
    pattern: pattern,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is HudaLanternBorder) {
      return HudaLanternBorder(
        side: BorderSide.lerp(a.side, side, t),
        radius: radius,
        innerColor: Color.lerp(a.innerColor, innerColor, t),
        innerInset: innerInset,
        engraving: Color.lerp(a.engraving, engraving, t),
        rings: rings,
        pattern: pattern,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  bool operator ==(Object other) =>
      other is HudaLanternBorder &&
      other.side == side &&
      other.radius == radius &&
      other.innerColor == innerColor &&
      other.innerInset == innerInset &&
      other.engraving == engraving &&
      other.rings == rings &&
      other.pattern == pattern;

  @override
  int get hashCode => Object.hash(
    side,
    radius,
    innerColor,
    innerInset,
    engraving,
    rings,
    pattern,
  );
}
