part of 'art.dart';

extension CroppedCrown on Scene {
  void crown(Canvas c) {
    // Keep the polygon tip 31 units above the title. The radius is
    // independent of depth, so short crops never flatten the construction.
    final depth = head - 31;
    final radius = long
        ? 129.0
        : head == 170
        ? 174.0
        : head == 85
        ? 134.0
        : 152.0;
    haze(
      c,
      const Offset(180, 0),
      264,
      depth * 1.5,
      m.dark ? m.glaze : m.blush,
      .38,
    );
    c.save();
    c.translate(180, depth - radius);
    c.scale(radius / 185);
    _crownRosette(c, 185 / radius);
    c.restore();
    haze(
      c,
      const Offset(180, -3),
      radius * .69,
      depth * .91,
      m.dark ? m.blush : m.light,
      .49,
    );
    glow(c, const Offset(180, -4), depth * .80, m.light, .98);
  }

  void _crownRosette(Canvas c, double unit) {
    // {16/5}. A side through P_i has normal at i*2δ ± 5δ.
    // The two intersections on the bisector have polar angles 4δ
    // and 6δ relative to the corresponding chord normals.
    const delta = pi / 16;
    final b = cos(5 * delta) / cos(6 * delta);
    final t = 2 * b * cos(delta) - 1;
    final R = 185 / t;

    final gold = m.dark ? m.gold : mix(m.gold, m.deep, .37);
    final base = m.dark ? m.deep : m.edge;
    const o = Offset.zero;
    Offset p(int i) => polar(o, R, i * 2 * delta);
    Offset q(int i) => polar(o, R * ratio(16, 5), (2 * i + 1) * delta);
    Offset joint(int i) => polar(o, R * b, (2 * i + 1) * delta);
    Offset tip(int i) => polar(o, 185, i * 2 * delta);
    final rim = poly([for (var i = 0; i < 16; i++) tip(i)]);
    c.drawPath(
      rim,
      Paint()
        ..shader = RadialGradient(
          colors: m.dark
              ? [m.light, m.blush, m.glaze, base, m.base]
              : [m.light, m.light, m.blush, m.edge, m.base],
          stops: const [0, .21, .58, .86, 1],
        ).createShader(const Rect.fromLTRB(-185, -185, 185, 185)),
    );
    for (int i = 0; i < 16; i++) {
      c.drawPath(poly([q(i), p(i), joint(i), p(i + 1)]), fill(m.light.at(.13)));
      c.drawPath(
        poly([p(i), joint(i), tip(i), joint(i - 1)]),
        fill(m.glaze.at(.18)),
      );
      c.drawPath(poly([p(i), joint(i), tip(i)]), fill(m.light.at(.14)));
    }
    final lines = Path();
    for (int i = 0; i < 16; i++) {
      // A continuous segment runs from the notch through each tip to a joint.
      lines
        ..moveTo(joint(i - 1).dx, joint(i - 1).dy)
        ..lineTo(q(i).dx, q(i).dy)
        ..lineTo(joint(i + 1).dx, joint(i + 1).dy)
        ..moveTo(tip(i).dx, tip(i).dy)
        ..lineTo(joint(i).dx, joint(i).dy)
        ..lineTo(tip(i + 1).dx, tip(i + 1).dy);
    }
    c.drawPath(lines, stroke(gold, 1.05 * unit));
    c.drawPath(rim, stroke(gold, 1.48 * unit));
    c.drawPath(
      poly([for (int i = 0; i < 16; i++) tip(i) * 1.026]),
      stroke(gold.at(.76), .61 * unit),
    );
    glow(c, o, 96, m.light, .76);
    glow(c, o, 49, m.light, .99);
  }
}
