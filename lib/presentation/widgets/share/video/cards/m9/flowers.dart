part of 'm9.dart';

extension M9Flowers on M9Stage {
  List<int> get petals => const [
    [0x872439, 0xec5c43, 0xffd19a],
    [0x973522, 0xf6942f, 0xffed9b],
    [0x9d4461, 0xffc2bf, 0xffffee],
    [0x212e67, 0x4886c5, 0xd3f7ff],
    [0x78142f, 0xd53731, 0xff9a62],
    [0x93454a, 0xffdda8, 0xfffff3],
    [0x9c3912, 0xf9ad0d, 0xfff682],
  ][id];

  void leaf(
    double x,
    double y,
    double length,
    double a, {
    bool pale = false,
    int? green,
    int? tip,
    double width = 1,
  }) {
    if (length < .08) return;
    final dark = green ?? (night ? 0x184344 : 0x103f3f);
    final clear =
        tip ??
        (pale ? (night ? 0xc7d890 : 0x9fba56) : (night ? 0x58b19a : 0x429579));
    place(x, y, length / 30, a, () {
      c.scale(width, 1);
      const blade = 'M 0 0 C -9 -9 -5 -19 5 -30 C 3 -20 14 -10 0 0 Z';
      outline(
        blade,
        grad(-3, 0, 6, -27, [dark, clear]),
        night ? gold : dark,
        .52,
      );
      path('M 0 0 Q -1 -11 5 -30 C 2 -19 14 -9 0 0', dark, 0, .27);
      path(
        'M 0 0 Q -1 -11 5 -30 M 0 -6 Q -3 -9 -4 -13 M 1 -11 Q 4 -13 6 -18 M 2 -17 Q 0 -18 0 -22',
        gleam,
        .62,
        .7,
      );
    });
  }

  void bloom(
    double x,
    double y,
    double r,
    double a, {
    double open = 1,
    bool second = false,
    int? kind,
  }) {
    if (open <= .01) return;
    final j = kind ?? id;
    final col = second ? [0x953b2c, 0xffc16d, 0xffffdc] : petals;
    place(x, y, r / 20 * (.12 + .88 * open), a, () {
      final count = [8, 9, 5, 6, 7, 6, 15][j];
      final rows = [3, 2, 1, 2, 3, 1, 2][j];
      for (int k = 0; k < rows; k++) {
        for (int i = 0; i < count; i++) {
          final angle = tau * (i + .45 * k) / count;
          place(0, 0, (1 - .24 * k) * (1 + .05 * sin(7.1 * i)), angle, () {
            c.scale(
              (.45 + .55 * open) * [.93, .72, 1.56, 1.1, 1.15, .99, .54][j],
              1,
            );
            final b = [
              'M 0 1 C -3 -6 -13 -14 -4 -19 Q -2 -21 1 -19 Q 5 -22 7 -17 Q 10 -11 0 1',
              'M 0 0 Q -12 -16 0 -21 Q 11 -16 0 0',
              'M 0 1 C -2 -2 -13 -20 -2 -20 L 0 -18 C 9 -24 12 -11 0 1',
              'M 0 1 Q -9 -9 -6 -19 L -2 -17 L 0 -22 L 3 -17 L 6 -19 Q 9 -8 0 1',
              'M 0 0 Q -9 -7 -6 -17 Q -4 -15 -3 -20 Q 0 -17 5 -20 C 10 -11 4 -7 0 0',
              'M 0 0 C -8 -13 -3 -20 6 -22 C 3 -16 11 -10 0 0',
              'M 0 0 C -11 -7 -6 -15 1 -23 C 7 -16 9 -8 0 0',
            ][j];
            outline(
              b,
              grad(-1, -1, 3, -20, col),
              blend(col[0], gleam, .24),
              .56,
            );
            path(
              'M -1 -4 Q -4 -9 -3 -14 M 0 -5 Q 2 -11 1 -17 M 2 -4 Q 4 -9 4 -12',
              col[0],
              .5,
              .45,
            );
            path('M -4 -16 Q -4 -13 -2 -10', 0xfffeed, 1, .76);
          });
        }
      }
      dot(0, 0, j == 6 ? 8 : 4.2, 0x68282b);
      for (int i = 0; i < (j == 6 ? 38 : 12); i++) {
        final a = i * 2.4, dist = 1.18 * sqrt(i + 1);
        dot(cos(a) * dist, sin(a) * dist, .86, i.isEven ? honey : light);
      }
    });
  }

  void vines(double q) {
    mirror(() {
      final branch = Path();
      final m = d(half).computeMetrics().first;
      final maxLen = m.length - (id == 2 ? 65 : 94);
      Offset pt(double v) {
        final pos = m.getTangentForOffset(maxLen * (1 - v))!.position;
        return p(
          270 + (pos.dx - 270) * (id == 2 ? 1.203 : 1.134),
          253 + (pos.dy - 253) * (pos.dy > 253 ? 1.122 : 1.199),
        );
      }

      for (int i = 0; i <= 300; i++) {
        final pos = pt(i / 300);
        i == 0 ? branch.moveTo(pos.dx, pos.dy) : branch.lineTo(pos.dx, pos.dy);
      }
      trace(branch, q, night ? 0x352633 : 0x63432d, 2.1);
      trace(branch, q, gilt(42, 87, 95, 414), 1.54);
      final arc = branch.computeMetrics().first;
      for (int i = 0; i < 26; i++) {
        double v = i / 26;
        final f = e(v * .89, v * .89 + .11, q);
        if (f == 0) continue;
        final tan = arc.getTangentForOffset(arc.length * v)!;
        final pos = tan.position;
        final a = tan.vector.direction + pi / 2;
        place(pos.dx, pos.dy, f, a, () {
          if (i % 5 == 0) {
            path(
              'M 0 4 C -30 2 -16 -27 -7 -19 Q -2 -12 -9 -12 Q -14 -13 -11 -16',
              gold,
              1.14,
            );
            dot(-11, -16, 1.4, gleam);
            leaf(0, 2, 21, .89, pale: true);
            bloom(0, 0, i % 10 == 0 ? 17 : 12, v * 9, second: i % 10 != 0);
          } else {
            leaf(
              0,
              0,
              18 + 3 * cos(i * 2),
              i.isEven ? -.94 : .46,
              pale: i % 3 == 1,
            );
            if (i % 5 == 3) {
              path('M 0 0 Q -1 -11 -11 -13', gold, 1.2);
              dot(-11, -13, 3.5, petals[1]);
              dot(-12, -14, 1.37, gleam);
            }
          }
        });
      }
    });
    bloom(270, 63, 22, .23, open: e(.77, 1, q));
    if (id == 2) {
      for (int i = -3; i <= 3; i++) {
        if (i == 0) continue;
        double a = i * .221;
        place(270 + 193 * sin(a), 253 - 172 * cos(a), e(.54, .96, q), 0, () {
          dot(0, 0, 7, 0x143341);
          oval(0, 0, 7, 7, gleam, .84);
          moon(0, 0, 6.2, 1 - i.abs() * .263, i < 0);
        });
      }
    }
  }
}
