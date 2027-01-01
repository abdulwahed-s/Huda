part of 'classic.dart';

extension IznikArt on ClassicScene {
  void tulip(Canvas c, Offset o, double scale, double angle, bool carnation) {
    motif(c, o, angle, scale, () {
      final outline = m.dark ? m.light : m.deep;
      void enamel(Path path, Color col) {
        c.drawPath(
          path,
          grad(path.getBounds(), [
            mix(col, m.light, .29),
            col,
            mix(col, m.ink, .12),
          ]),
        );
        c.drawPath(path, stroke(outline, .86));
      }

      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-2, -13, 5, -27, 0, -41),
        stroke(m.deep, 1.55),
      );
      for (final sign in [-1, 1]) {
        final w = sign * 14.0;
        enamel(
          Path()
            ..moveTo(1, -6)
            ..quadraticBezierTo(w, -15, w, -33)
            ..quadraticBezierTo(w * .48, -28, 1, -6),
          m.glaze,
        );
        c.drawLine(
          const Offset(1, -7),
          Offset(w * .8, -24),
          stroke(m.light, .5),
        );
      }
      if (carnation) {
        for (var i = -3; i <= 3; i++) {
          motif(c, const Offset(0, -37), i * .34, 1, () {
            enamel(
              Path()
                ..moveTo(0, 0)
                ..quadraticBezierTo(-7, -11, -4, -17)
                ..lineTo(-2, -15)
                ..lineTo(0, -19)
                ..lineTo(2, -15)
                ..lineTo(4, -17)
                ..quadraticBezierTo(7, -9, 0, 0),
              m.blush,
            );
            c.drawLine(Offset.zero, const Offset(0, -12), stroke(m.light, .75));
          });
        }
        enamel(
          Path()
            ..moveTo(-6, -44)
            ..quadraticBezierTo(0, -25, 6, -44)
            ..lineTo(0, -41)
            ..close(),
          m.glaze,
        );
      } else {
        enamel(
          Path()
            ..moveTo(0, -36)
            ..quadraticBezierTo(-10, -45, 0, -73)
            ..quadraticBezierTo(8, -45, 0, -36),
          m.blush,
        );
        for (final i in [-1, 1]) {
          c.save();
          c.scale(i.toDouble(), 1);
          enamel(
            Path()
              ..moveTo(0, -36)
              ..cubicTo(17, -40, 8, -56, 13, -68)
              ..quadraticBezierTo(1, -56, 0, -36),
            m.blush,
          );
          c.drawPath(
            Path()
              ..moveTo(2, -39)
              ..quadraticBezierTo(7, -48, 10, -59),
            stroke(m.light, 1.07),
          );
          c.restore();
        }
        for (var i = 0; i < 4; i++) {
          c.drawCircle(Offset(0, -45 - i * 5), 1, fill(m.light));
        }
      }
    });
  }

  void tileFlowers(Canvas c, Size s) {
    final h = s.height;
    c.drawRect((Offset.zero & s).deflate(7), stroke(m.deep, 3));
    c.drawRect((Offset.zero & s).deflate(11), stroke(m.glaze, 1.25));
    c.drawRect((Offset.zero & s).deflate(14), stroke(m.gold, .65));
    for (var i = 0; i < 4; i++) {
      c.save();
      c.translate([0.0, 360.0, 0.0, 360.0][i], [h, h, 0.0, 0.0][i]);
      c.scale(i.isEven ? 1 : -1, i < 2 ? 1 : -1);
      c.translate(17, -17);
      final k = long
          ? 0.40
          : h == 640
          ? 1.16
          : h == 360
          ? 0.74
          : .87;
      c.scale(k);
      tulip(c, const Offset(9, -2), 1.42, .08, false);
      tulip(c, const Offset(12, -1), 1.31, .63, true);
      tulip(c, const Offset(10, -1), 1.25, 1.35, false);
      for (final pos in [
        const Offset(18, -15),
        const Offset(72, -45),
        const Offset(37, -81),
      ]) {
        for (var j = 0; j < 5; j++) {
          final p = polar(pos, 5, j * 2 * pi / 5);
          c.drawCircle(p, 3.9, fill(m.deep));
          c.drawCircle(p, 2, fill(m.glaze));
        }
        c.drawCircle(pos, 3.1, fill(m.light));
        c.drawCircle(pos, 1.8, fill(m.blush));
      }
      c.restore();
    }
  }
}
