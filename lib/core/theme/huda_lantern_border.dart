import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:huda/core/theme/huda_engraving.dart';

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

  final Color? innerColor;
  final double innerInset;

  final Color? engraving;

  final bool rings;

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
    final center = dir == TextDirection.rtl
        ? Offset(rect.left + h * 0.04, rect.bottom + h * 0.02)
        : Offset(rect.right - h * 0.04, rect.bottom + h * 0.02);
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
