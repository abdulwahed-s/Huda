import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:huda/core/theme/huda_tokens.dart';

import 'day_metrics.dart';
import 'day_moment.dart';

/// Where the band's curved foot is now.
@immutable
class DayFoot {
  factory DayFoot(
    DayMoment moment,
    DayMetrics m, {
    required bool flat,
    double? shown,
    double floor = 0,
  }) {
    final f = moment.foot;
    if (shown == null) {
      return DayFoot._(
        m.band + m.extra * f + (flat ? 0 : 4),
        flat ? 21.0 * f : 20.4,
      );
    }
    // Collapsing under the toolbar, the foot goes flat again.
    final keep = ((shown - floor) / DayMetrics.curve).clamp(0.0, 1.0);
    return DayFoot._(
      math.max(shown - DayMetrics.curve * f * keep, 0.0),
      21.0 * f * keep,
    );
  }
  const DayFoot._(this.y, this.sag);

  /// The foot's height at its two ends, and how much lower its middle is.
  final double y, sag;

  /// All that lies above the foot, from [top].
  Path path(Size size, [double top = -900]) => Path()
    ..moveTo(0, top)
    ..lineTo(0, y)
    ..quadraticBezierTo(size.width / 2, y + sag * 2, size.width, y)
    ..lineTo(size.width, top)
    ..close();

  @override
  bool operator ==(Object other) =>
      other is DayFoot && other.y == y && other.sag == sag;
  @override
  int get hashCode => Object.hash(y, sag);
}

/// The envelope button comes out of the band's gilt rule. Light runs along
/// the rule and leaves a thicker line; the card, lying edge-on in that line,
/// stands up out of it. Nothing fades in.
class DayFromRule extends StatelessWidget {
  const DayFromRule({
    super.key,
    required this.moment,
    required this.opening,
    required this.metrics,
    required this.rtl,
    required this.sag,
    required this.drop,
    required this.from,
    required this.child,
  });
  final DayMoment moment;
  final DayOpening opening;
  final DayMetrics metrics;
  final bool rtl;
  final double sag, drop;

  /// Where the light starts, from the start edge.
  final double from;

  /// The card, with how far its envelope has opened.
  final Widget Function(double t) child;

  @override
  Widget build(BuildContext context) {
    final up = moment.stand(opening), note = moment.note(opening);
    final still = up >= 1 && moment.foot >= 1;
    // The card keeps its place in the tree, so a press or the keyboard's
    // focus is not lost when it settles.
    return Transform.translate(
      offset: Offset(0, -metrics.extra * (1 - moment.foot)),
      child: CustomPaint(
        painter: still
            ? null
            : _RulePainter(this, moment, context.tokens.gilt),
        child: _Standing(
          up: up,
          rule: this,
          gilt: context.tokens.gilt,
          child: IgnorePointer(
            ignoring: up < .9,
            child: ExcludeSemantics(
              excluding: up < .9,
              child: child(note >= 1 ? 1 : .2 + .8 * note),
            ),
          ),
        ),
      ),
    );
  }

  /// The rule's height at [x] from the band's start, in the card's own box
  /// of [size].
  double at(double x, Size size) {
    final u = x / metrics.width;
    return metrics.band +
        metrics.extra +
        drop +
        4 * sag * u * (1 - u) -
        (metrics.height - 6 - size.height);
  }

  double slope(double x) =>
      4 * sag * (1 - 2 * x / metrics.width) / metrics.width;
}

class _RulePainter extends CustomPainter {
  const _RulePainter(this.rule, this.moment, this.gilt);
  final DayFromRule rule;
  final DayMoment moment;
  final Color gilt;

  @override
  void paint(Canvas canvas, Size size) {
    final g = moment.run(rule.opening), up = moment.stand(rule.opening);
    if (g <= 0 || moment.leaving > 0) return;
    // Everything from the start side; mirrored for right to left.
    if (rule.rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final left = rule.metrics.inset - 2;
    final near = left + 7, end = left + size.width - 7;
    final from = math.max(rule.from, end + 50);
    final head = from + (near - from) * g;
    Path along(double a, double b) {
      final o = Path();
      for (int i = 0; i <= 28; i++) {
        final x = a + (b - a) * i / 28, y = rule.at(x, size);
        i == 0 ? o.moveTo(x - left, y) : o.lineTo(x - left, y);
      }
      return o;
    }

    final pale = Color.lerp(gilt, Colors.white, .5)!;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // The line it leaves, where the card will stand.
    final keep = 1 - Curves.easeIn.transform((up / .22).clamp(0.0, 1.0));
    if (head < end && keep > 0 && !moment.again) {
      final laid = ((end - head) / (end - near)).clamp(0.0, 1.0);
      canvas.drawPath(
        along(math.max(head, near), end),
        line
          ..strokeWidth = 1.6 + 2.2 * Curves.easeOut.transform(laid)
          ..color = Color.lerp(gilt, pale, .35)!.withValues(alpha: keep),
      );
    }
    if (g < 1) {
      final a = math
          .sin(math.pi * math.pow(g, .8))
          .clamp(0.0, 1.0)
          .toDouble();
      final tail = math.min(from, head + 110 * a + 1);
      line.shader = LinearGradient(
        colors: [pale.withValues(alpha: a), pale.withValues(alpha: 0)],
      ).createShader(Rect.fromLTRB(head - left, 0, tail - left + .1, 1));
      canvas.drawPath(
        along(head, tail),
        line
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        along(head, tail),
        line
          ..strokeWidth = 2.4
          ..maskFilter = null,
      );
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) =>
      old.moment != moment || old.gilt != gilt || old.rule.rtl != rule.rtl;
}

/// Turns the card up about the rule it lies in.
class _Standing extends SingleChildRenderObjectWidget {
  const _Standing({
    required this.up,
    required this.rule,
    required this.gilt,
    required super.child,
  });
  final double up;
  final DayFromRule rule;
  final Color gilt;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStanding(up, rule, gilt);
  @override
  void updateRenderObject(BuildContext context, _RenderStanding object) =>
      object.set(up, rule, gilt);
}

class _RenderStanding extends RenderProxyBox {
  _RenderStanding(this.up, this.rule, this.gilt);
  double up;
  DayFromRule rule;
  Color gilt;
  void set(double u, DayFromRule r, Color g) {
    rule = r;
    if (u == up && g == gilt) return;
    up = u;
    gilt = g;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (up <= 0) {
      layer = null;
      return;
    }
    if (up >= 1) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final x = rule.metrics.inset - 2 + size.width / 2;
    final hinge = Offset(size.width / 2, rule.at(x, size));
    final lean =
        math.atan(rule.slope(x)) * (rule.rtl ? -1 : 1) * (1 - up) * (1 - up);
    final turn = Matrix4.translationValues(hinge.dx, hinge.dy, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, .0022))
      ..rotateZ(lean)
      ..rotateX(-(1 - up) * math.pi / 2 * .97)
      // Edge-on it is a little shorter, so its straight edge stays inside
      // the curve.
      ..scaleByDouble(1 - .2 * math.pow(1 - up, 3), 1, 1, 1)
      ..translateByDouble(-hinge.dx, -hinge.dy, 0, 1);
    layer = context.pushTransform(true, offset, turn, (context, offset) {
      super.paint(context, offset);
      // Edge-on it is the gilt line; it takes the light as it stands.
      final dim = math.pow(1 - up, 1.6).toDouble();
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(offset & size, const Radius.circular(15)),
        Paint()..color = gilt.withValues(alpha: (.95 * dim).clamp(0.0, 1.0)),
      );
    }, oldLayer: layer as TransformLayer?);
  }
}

/// What lies under a day's curved foot.
class UnderDayFoot extends CustomClipper<Path> {
  const UnderDayFoot();
  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(size.width / 2, 42, size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();
  @override
  bool shouldReclip(UnderDayFoot old) => false;
}
