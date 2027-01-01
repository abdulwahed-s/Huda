part of 'm9.dart';

extension M9Objects on M9Stage {
  void flame(double x, double y, double z, double power) {
    if (power == 0) return;
    place(x, y, z * power, .06 * sin(t * 4) + .04 * sin(t * 7), () {
      dot(
        0,
        -14,
        68,
        radial(0, -14, 68, [0xffe96a, 0xff7c1e, 0xf36e17], [.87, .38, 0]),
      );
      path(
        'M -1 1 C -16 -4 1 -24 -4 -39 Q 10 -25 10 -12 Q 10 1 -1 1',
        grad(0, 0, 0, -35, [0xff8425, 0xffea59, 0xffffbc]),
      );
      path('M 0 -1 Q -9 -7 -1 -26 Q 9 -4 0 -1', 0xffffed);
    });
  }

  void brass(double x, double y, double z) {
    place(x, y, z, 0, () {
      oval(0, 0, 43, 9, 0x2a1024, 0, .68);
      final metal = grad(-26, 0, 29, 0, [
        0x6b2d18,
        0xe99430,
        light,
        0xbd631d,
        0x743218,
        honey,
      ]);
      const foot =
          'M -34 -3 Q -34 -9 -19 -13 Q -9 -17 -11 -26 L -15 -33 L 16 -33 Q 5 -18 18 -14 Q 32 -12 34 -3 Q 2 6 -34 -3';
      outline(foot, metal);
      for (double y in [-11.0, -29.0, -24.0, -30.0]) {
        oval(0, y, y == -11 ? 25 : 15, 3, metal, .0);
      }
      const cup = 'M -44 -57 Q -42 -27 0 -29 Q 41 -27 44 -57 Z';
      outline(cup, metal);
      for (int j = -5; j <= 5; j++) {
        double x = 7.3 * j;
        oval(x, -44 - .15 * x.abs(), 3.4, 6, 0x7c2d1d, 1.22);
      }
      oval(0, -57, 44, 6, 0x4c1b25);
      oval(0, -57, 44, 6, light, 1.43);
    });
  }

  void glass(double x, double y, double z) {
    place(x, y, z, 0, () {
      oval(3, 0, 34, 7, 0x291633, 0, .77);
      const rim = 'M -29 -88 Q -32 -84 -23 -8 Q -17 6 21 -5 Q 27 -8 30 -88 Z';
      final water = grad(-26, 0, 30, 0, [
        0x195569,
        0x92e2da,
        0x387e9b,
        0x155275,
        0x74c7da,
      ]);
      outline(
        rim,
        grad(-30, 0, 31, 0, [0xa2eae8, 0x537c9b, 0x23446b, 0xffd680]),
        0xffe4bc,
        1.4,
      );
      mask(d(rim), () {
        rect(-31, -71, 64, 62, water);
        oval(0, -71, 30, 5, 0xaeebe2);
        oval(0, -71, 29, 4, 0xfff7c5, 1);
        for (int j = 0; j < 12; j++) {
          double x = j * 4.8 - 26;
          line(x, -65, x * .81, -11, light, .84, .41);
        }
        for (double y in [-77.0, -21.0, -17.0]) {
          oval(0, y, 34, 5, honey, 1.5);
        }
        line(-21, -82, -17, -25, 0xffffed, 4, .62);
        line(21, -61, 16, -36, 0xfff9c4, 1.9, .6);
      });
      oval(0, -88, 29, 5, 0x45284b);
      oval(0, -88, 29, 5, light, 1.45);
    });
  }

  void pom(double x, double y, double z, bool cut) {
    place(x, y, z, 0, () {
      const fruit =
          'M -4 -32 C -31 -38 -43 -5 -29 19 C -18 39 20 36 29 16 Q 44 -30 7 -32 Q 6 -35 10 -44 L 4 -40 L 1 -46 L -3 -39 L -11 -43 Z';
      outline(
        fruit,
        radial(-14, -13, 51, [0xff9954, 0xde2723, 0x961329, 0x550e26]),
        0x6d2430,
        1.2,
      );
      stipple(d(fruit), 0x6f2020, 229, 22);
      if (!cut) {
        path('M -24 -12 Q -19 -24 -12 -24', 0xffeda4, 3.4, .77);
        return;
      }
      oval(0, 0, 31, 30, 0xffdf94);
      for (int i = 0; i < 6; i++) {
        place(0, 0, .94, i * tau / 6, () {
          path('M 0 -2 L -13 -24 Q 0 -33 13 -24 Z', 0xe79651);
          for (int j = 0; j < 10; j++) {
            int row = j < 1
                ? 0
                : j < 3
                ? 1
                : j < 6
                ? 2
                : 3;
            double x = (j - row * (row + 1) / 2 - row / 2) * 6.15,
                y = -7 - row * 6.0;
            oval(
              x,
              y,
              3.24,
              3.85,
              radial(x - 1, y - 2, 6, [0xff9571, 0xc5132a, 0x610b25]),
            );
            dot(x - 1, y - 1.6, .93, 0xffefc7);
          }
        });
      }
    });
  }

  void fig(double x, double y, double a, bool sliced) {
    place(x, y, 1, a, () {
      const shape =
          'M 2 -32 C 4 -13 22 -11 17 8 C 11 24 -20 20 -17 -1 Q -17 -10 -4 -23 L -3 -33 Z';
      outline(
        shape,
        grad(-17, 0, 16, 0, [0x290b37, 0x8c4c7c, 0x412045, 0x221233]),
      );
      if (sliced) {
        path('M 0 -22 Q 31 10 1 15 Q -25 11 0 -22', 0xffdc82);
        path('M 0 -16 Q 23 10 1 12 Q -20 9 0 -16', 0xb42c34);
        for (int i = 0; i < 40; i++) {
          dot(
            cos(i * 2.4) * sqrt(i) * 1.15,
            sin(i * 2.4) * sqrt(i) * 1.52,
            .8,
            light,
          );
        }
      } else {
        path(
          'M -2 -23 Q -18 -3 -9 11 M 0 -21 Q -5 -3 -1 14 M 1 -22 Q 14 -2 9 10',
          0xc5929b,
          1.14,
          .76,
        );
      }
    });
  }
}
