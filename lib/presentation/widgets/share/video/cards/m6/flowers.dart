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

  void bud(double x, double y, double r, double a) {
    place(x, y, r / 14, a, () {
      const b = 'M 0 0 C -6 -1 -12 -15 0 -25 C 9 -21 11 -4 0 0 Z';
      path(
        b,
        grad(
          -3,
          -24,
          4,
          0,
          night ? [0xffefd0, 0x639591] : [0xffcc79, 0xc0303d],
        ),
      );
      path(b, gleam, .9);
      path(
        'M 0 0 Q -10 -3 -9 -15 Q -2 -11 0 -4 Q 3 -11 11 -15 Q 7 -3 0 0',
        0x205958,
      );
      path('M -9 -15 Q -2 -11 0 -4 Q 3 -11 11 -15', honey, .8);
    });
  }

  void tendril(String shape, double q, int count, double size, int flip) {
    final stem = d(shape);
    trace(stem, q, night ? 0x314a4b : 0x33584a, 2.45);
    trace(stem, q, gilt(20, 70, 180, 420), 1.28);
    if (q <= 0) return;
    final m = stem.computeMetrics().first;
    for (int i = 0; i < count; i++) {
      final f = (i + .4) / count, side = i % 2 == 0 ? 1 : -1;
      double grow = e(f - .01, f + .09, q * 1.12);
      if (grow <= 0) continue;
      final tan = m.getTangentForOffset(m.length * f)!;
      final pt = tan.position;
      final a = tan.vector.direction + pi / 2;
      double sc = size * grow * (.8 + .2 * sin(1 + i * 4.1));
      leaf(
        pt.dx,
        pt.dy,
        sc,
        a + side * (.71 + .28 * (1 - grow)),
        pale: (i + flip) % 3 == 0,
      );
      if (i % 4 == 1) bud(pt.dx, pt.dy, sc * .31, a - side * .8);
    }
  }

  void garland(double q) {
    if (q <= 0) return;
    for (int j = 0; j < 2; j++) {
      place(j * 540.0, 0, j == 0 ? 1 : -1, 0, () {
        tendril(
          'M 138 434 C 62 445 28 402 48 358 C 77 303 17 289 53 239 C 87 188 62 140 141 138 C 205 135 202 63 270 65',
          q,
          night ? 23 : 34,
          night ? 23 : 28,
          j,
        );
        tendril(
          'M 50 366 C 20 352 28 310 52 316 C 73 320 55 348 47 333',
          e(.17, .39, q),
          5,
          16,
          j,
        );
        tendril(
          'M 48 247 C 36 206 38 150 86 156 C 121 162 96 201 80 186 C 72 177 83 171 88 177',
          e(.42, .69, q),
          7,
          18,
          j,
        );
        tendril(
          'M 151 137 C 191 121 165 72 130 91 C 109 104 126 129 143 115 Q 148 108 140 105',
          e(.68, .88, q),
          7,
          20,
          j,
        );
        tendril('M 196 105 Q 238 109 241 68', e(.78, .96, q), 4, 15, j);
        for (final f in <List<double>>[
          [58, 396, 21, .08],
          [48, 277, 18, .35],
          [86, 179, 19, .53],
          [139, 109, 21, .71],
          [210, 92, 15, .8],
        ]) {
          double o = e(f[3], f[3] + .16, q);
          bloom(
            f[0],
            f[1],
            f[2] * (night ? 0.77 : 1),
            j * .62 + f[1] * .1,
            kind: night
                ? 1
                : f[1] == 277 || f[1] == 109
                ? 2
                : j == 0
                ? 0
                : 3,
            open: o,
          );
        }
      }, 1);
    }
    bloom(
      270,
      64,
      night ? 23 : 29,
      -.08,
      kind: night ? 1 : 0,
      open: e(.78, 1, q),
    );
  }
}
