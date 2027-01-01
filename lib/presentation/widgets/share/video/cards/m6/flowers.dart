part of 'm6.dart';

extension M6Flowers on M6Stage {
  // Leaves have a folded, two-colour blade, a gilt midrib and engraved side veins.
  void leaf(
    double x,
    double y,
    double len,
    double angle, {
    bool pale = false,
    bool slim = false,
  }) {
    place(x, y, len / 40 * (slim ? 0.64 : 1), angle, () {
      const edge = 'M 0 0 C -4 -10 -17 -19 4 -40 C 2 -27 20 -14 0 0 Z';
      final dark = night ? 0x163745 : (pale ? 0x49714e : 0x094048);
      final mid = night
          ? (pale ? 0x779484 : 0x416964)
          : (pale ? 0xa2b568 : 0x2a8274);
      path(edge, grad(-6, -28, 7, -2, [mid, dark]));
      path(
        'M 0 0 C 9 -14 -1 -21 4 -40 C 2 -27 20 -14 0 0',
        grad(0, -37, 4, 0, [mid, blend(mid, 0xffffff, .25), dark]),
      );
      path(edge, gilt(-7, -28, 8, -1), .85);
      path('M 0 0 C 9 -14 -1 -21 4 -40', gleam, .75, .85);
      for (int j = 0; j < 4; j++) {
        double h = -7 - j * 5.0;
        path(
          Path()
            ..moveTo(2, h)
            ..quadraticBezierTo(-3, h - 2, -5, h - 7),
          gleam,
          .5,
          .55,
        );
      }
    }, len / 40);
  }

  // Open the outer corolla before the inner cup. Separate folds catch different light.
  void bloom(
    double x,
    double y,
    double r,
    double angle, {
    int kind = 0,
    double open = 1,
  }) {
    if (open < .004) return;
    final white = kind == 1, blue = kind == 2;
    final edge = white
        ? 'M 0 1 C -4 -8 -18 -17 -8 -30 Q -4 -36 4 -39 C 14 -30 14 -19 6 -10 Q 1 -4 0 1 Z'
        : 'M 0 1 C -3 -7 -21 -16 -18 -29 Q -17 -36 -12 -35 C -8 -40 -4 -34 2 -39 C 8 -42 9 -35 14 -35 Q 23 -31 16 -21 Q 13 -15 0 1 Z';
    final palette = white
        ? [0xfffbe2, 0xece4cb, 0x99b6af, 0x486767]
        : blue
        ? [0xb4e6e0, 0x4598ad, 0x235978, 0x163355]
        : kind == 3
        ? [0xffe2a4, 0xf49666, 0xd45642, 0x882636]
        : [0xffac71, 0xee6349, 0xbf293a, 0x651f36];
    final n = white
        ? 5
        : blue
        ? 6
        : 7;
    place(x, y, r / 40, angle, () {
      for (int k = 0; k < (white || blue ? 1 : 2); k++) {
        for (int j = 0; j < n - k * 2; j++) {
          final q = e(
            k * .18 + (j % 3) * .038,
            .81 + k * .16 + (j % 3) * .015,
            open,
          );
          if (q == 0) continue;
          final a = tau * j / (n - 2 * k) + k * .48 + .09 * sin(j * 14.0);
          double l = (1 - k * .34) * (.95 + .065 * cos(j * 7.3));
          place(0, 0, l * q * (.5 + .5 * q), a + .4 * (1 - q), () {
            path(edge, grad(-6, -38, 6, 0, palette));
            path(edge, white ? 0xd9c491 : 0xffd683, white ? 1.05 : .95);
            path('M 0 -2 Q -3 -16 3 -35 Q 4 -16 0 -2', palette.last, 0, .27);
            for (int v = -2; v <= 2; v++) {
              double b = v * (white ? 3.0 : 5.7);
              path(
                Path()
                  ..moveTo(0, -4)
                  ..quadraticBezierTo(
                    b * 1.24,
                    -19,
                    b + 1,
                    -32 + 3 * sin(v * 2 + j),
                  ),
                v % 2 == 0 ? 0xfff4c0 : palette.last,
                .8,
                .43,
              );
            }
            path(
              white
                  ? 'M -8 -17 Q -13 -29 3 -37'
                  : 'M -15 -22 Q -19 -33 -11 -33 Q -7 -37 -4 -35',
              0xffffdf,
              1.25,
              .74,
            );
          }, l * sqrt(q));
        }
      }
      place(0, 0, sqrt(open), 0, () {
        dot(0, 0, white ? 6 : 9, white ? 0xdcb86f : 0x452436);
        for (int j = 0; j < (white ? 8 : 19); j++) {
          double a = j * tau / (white ? 8 : 19),
              len = (white ? 8 : 13) + 2 * sin(j * 16.0);
          line(0, 0, len * cos(a), len * sin(a), honey, .75);
          dot(len * cos(a), len * sin(a), 1.25, j % 2 == 0 ? honey : light);
        }
        dot(0, 0, 5, gilt(-4, -5, 6, 5));
        dot(-1, -1, 2.9, white ? 0xc49341 : 0x525035);
        dot(-2, -2, 1.2, light);
      });
    });
  }
}
