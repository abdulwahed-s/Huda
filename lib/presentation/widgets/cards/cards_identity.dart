import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import '../design/feature_identity.dart';
import '../design/ornament/ornaments.dart';

/// Cards: Maktub, "it is written". A sealed envelope whose seal is a
/// five-petal jasmine (owner pick B, round 1). The signature motion is the
/// card rising out of its envelope as the card maker opens.
final cardsIdentity = FeatureIdentity(
  id: 'cards',
  motif: 'A sealed envelope; its seal is a five-petal jasmine',
  count: 5,
  rhythm: IdentityRhythm.single,
  material: IdentityMaterial.paper,
  headerArt: (style) => Envelope(style),
);

/// A five-petal jasmine: each petal is two curves from the heart to its tip.
Path jasmine(Offset center, double radius, [double turn = 0]) {
  final path = Path();
  for (var i = 0; i < 5; i++) {
    final a = -math.pi / 2 + turn + i * 2 * math.pi / 5;
    final d = Offset(math.cos(a), math.sin(a));
    final n = Offset(-d.dy, d.dx);
    final tip = center + d * radius;
    final c1 = center + d * (radius * .62) + n * (radius * .52);
    final c2 = center + d * (radius * .62) - n * (radius * .52);
    path
      ..moveTo(center.dx, center.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(c2.dx, c2.dy, center.dx, center.dy);
  }
  return path;
}

/// The cards mark, drawn in a 56-unit box centred in the canvas: a closed
/// envelope sealed with a jasmine. It is drawn solid: each part first
/// clears the lines behind it, so nothing shows through on any ground.
///
/// [open] runs the draw-in: 0 has the flap up, by .6 it has folded shut,
/// then the seal presses on; 1 is the resting mark. A landing passes its
/// draw-in as [draw] instead.
class Envelope extends CustomPainter {
  Envelope(this.style, {this.open = 1, this.draw}) : super(repaint: draw);

  /// The mark as a plain ink line, for buttons and placeholders.
  Envelope.ink(Color color, {double stroke = 1.6, this.open = 1})
    : draw = null,
      style = OrnamentStyle(
        color: color,
        render: OrnamentRender.line,
        stroke: stroke,
      );

  final OrnamentStyle style;
  final double open;
  final Animation<double>? draw;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (side <= 0) return;
    // The stroke stays its token width at any size.
    final st = style.copyWith(stroke: style.stroke * 56 / side * 1.15);
    final t = draw?.value ?? open;
    final fold = Curves.easeInOutCubic.transform((t / .6).clamp(0, 1));
    final press = Curves.easeOutBack.transform(((t - .6) / .4).clamp(0, 1));
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 56);
    // One layer, so clearing only removes the mark's own lines.
    canvas.saveLayer(const Rect.fromLTRB(-4, -4, 60, 60), Paint());
    void solid(Path path, double tint) {
      canvas.drawPath(path, Paint()..blendMode = BlendMode.clear);
      canvas.drawPath(path, st.fill(tint));
    }

    const top = 14.0, bottom = 44.0, left = 5.0, right = 51.0;
    // The flap's tip swings from above the envelope (open) to its middle.
    final tipY = top - 12 + 31 * fold;
    final flap = Path()
      ..moveTo(left, top)
      ..lineTo(28, tipY)
      ..lineTo(right, top)
      ..close();
    final body = Path()
      ..addRRect(
        RRect.fromLTRBR(left, top, right, bottom, const Radius.circular(2)),
      );
    final behind = tipY < top;
    if (behind) {
      solid(flap, .06);
      st.draw(canvas, flap);
    }
    solid(body, .10);
    st.draw(canvas, body);
    // The back folds meet under the flap.
    st.draw(
      canvas,
      Path()
        ..moveTo(left + 1, bottom - 1)
        ..lineTo(22, 30)
        ..moveTo(right - 1, bottom - 1)
        ..lineTo(34, 30),
      closed: false,
    );
    if (!behind) {
      solid(flap, .16);
      st.draw(canvas, flap);
    }
    if (press > 0) {
      // The seal at the flap's tip, carrying the jasmine. Small marks keep
      // only the disc and its heart, so the petals don't blur into a blot.
      const seal = Offset(28, 31.5);
      final r = 7.4 * press;
      final disc = Path()..addOval(Rect.fromCircle(center: seal, radius: r));
      solid(disc, .28);
      st.draw(canvas, disc);
      if (side >= 48) st.draw(canvas, jasmine(seal, 5.1 * press));
      canvas.drawCircle(seal, 1.1 * press, st.fill());
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(Envelope old) =>
      old.open != open || old.draw != draw || old.style != style;
}
