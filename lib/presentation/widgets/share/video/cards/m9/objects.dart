part of 'm9.dart';

extension M9Objects on M9Stage {
  void roofs() {
    final r = Random(842);
    for (int j = 0; j < 3; j++) {
      final k = blue
          ? [0x35416a, 0x25264a, 0x171733][j]
          : [0x993657, 0x612347, 0x3d1835][j];
      for (double x = 32; x < 501;) {
        double w = rand(r, 15, 45), y = rand(r, 246, 275) + j * 16;
        if (r.nextInt(4) == 0) {
          oval(x + w / 2, y, w * .46, 17, k);
          line(x + w / 2, y - 24, x + w / 2, y - 12, k, 1.4);
          dot(x + w / 2, y - 23, 1.7, honey);
        }
        rect(x, y, w, 97, k);
        rect(x - 1, y - 2, w + 2, 2, honey, .56);
        rect(x, y, w * .23, 95, 0x21132a, .44);
        for (double i = x + w * .27; i < x + w - 3; i += 6) {
          for (int b = 0; b < 3; b++) {
            rect(
              i,
              y + 7 + b * 12,
              2.7,
              5,
              r.nextBool() ? 0x170f24 : 0xffc26c,
              rand(r, .6, 1),
            );
          }
        }
        x += w;
      }
    }
    for (double x in [175.0, 376.0]) {
      rect(x - 6, 213, 12, 70, 0x371835);
      rect(x - 6, 213, 3, 70, 0xb44a47);
      rect(x - 9, 223, 18, 4, honey);
      rect(x - 10, 221, 20, 3, 0x371835);
      rect(x - 5, 204, 10, 13, 0xffdb83);
      for (int j = -6; j < 7; j += 4) {
        rect(x + j, 204, 2, 14, 0x421937);
      }
      oval(x, 204, 7, 7, 0x421937);
      line(x, 197, x, 189, 0x421937, 1.3);
      dot(x, 191, 1.7, honey);
    }
    rect(0, 302, 540, 62, 0x331532);
    rect(0, 300, 540, 3, honey);
    for (double x = 42; x < 490; x += 18) {
      place(x, 315, 1, 0, () {
        outline(star(10, 8), 0x964044, 0xcc9057, .6);
        dot(0, 0, 4, 0x4a243a);
      });
    }
  }

  void fabric(double y, int k, int wash) {
    rect(
      0,
      y,
      540,
      150,
      grad(0, y, 0, y + 92, [wash, k, blend(k, 0x18051e, .66)]),
    );
    for (int j = 0; j < 6; j++) {
      for (double x = 52; x < 490; x += 22) {
        place(x + j % 2 * 11, y + 10 + j * 18, 1, 0, () {
          path(star(10, 6), honey, .66, .42);
          path(star(5, 6), light, 0, .49);
        }, .64);
      }
    }
    for (double x in [124.0, 394.0]) {
      place(x, y, 1, 0, () {
        c.skew((x - 270) / 450, 0);
        rect(0, 0, 24, 140, 0x0d3e4c);
        for (int i = 0; i < 5; i++) {
          line(6.0 * i, 0, 6.0 * i, 120, honey, i == 0 || i == 4 ? 2 : .5);
        }
        for (int i = 0; i < 7; i++) {
          place(12, 8 + i * 16.0, 1, 0, () {
            outline(star(8, 4), 0xb13732, honey, 1);
            dot(0, 0, 2, light);
          });
        }
      });
    }
  }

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

  void supper() {
    fabric(328, 0x9f1f30, 0xe68748);
    glass(340, 343, .84);
    brass(155, 352, .73);
    rect(153, 301, 4, 11, 0x431e23);
    oval(265, 384, 87, 10, 0x350f29, 0, .84);
    path(
      'M 176 353 Q 191 395 291 386 Q 347 384 353 353 Z',
      gilt(173, 350, 348, 383),
    );
    oval(265, 353, 90, 26, 0x0b5363);
    oval(265, 353, 89, 25, light, 2.5);
    oval(265, 353, 80, 22, 0x5fa598, 3);
    for (int i = 0; i < 34; i++) {
      double a = tau * i / 34;
      oval(265 + 84 * cos(a), 353 + 23.5 * sin(a), 1.6, .7, honey);
    }
    final r = Random(61);
    for (int i = 0; i < 15; i++) {
      final y = 328 + (i ~/ 5) * 14.0, x = 209 + i % 5 * 27.0 + rand(r, -3, 3);
      place(x, y + rand(r, -4, 5), rand(r, .73, 1.16), rand(r, -1, 1), () {
        oval(1, 3, 16, 10, 0x210f22);
        oval(
          0,
          0,
          16,
          9,
          radial(-7, -5, 21, [0xffba54, 0xbd4c1d, 0x4e1320, 0x2c1225]),
        );
        for (int j = -3; j < 4; j++) {
          final a = j * 2.0;
          path(
            Path()
              ..moveTo(-13, a)
              ..quadraticBezierTo(-6, a - 4, 2, a)
              ..quadraticBezierTo(7, a + 2, 12, a),
            j.isOdd ? 0x4b1013 : 0xffc158,
            .64,
            .65,
          );
        }
        oval(-14, 0, 2.8, 4, 0xe29846);
        line(-9, -5, -4, -6, light, 1.2);
      });
    }
    for (int i = 0; i < 7; i++) {
      leaf(371, 368, 35 + 5 * cos(i * 8), -.2 + i * .41);
    }
  }

  void tea() {
    flame(155, 303, .75, 1);
    line(319, 282, 328 + 4 * sin(t * 2), 283, light, 1.5, .94);
  }

  void orchard() {
    final r = Random(229);
    rect(
      0,
      251,
      540,
      161,
      grad(0, 250, 0, 345, [0xffd76a, 0xad7d32, 0x454923]),
    );
    for (int j = 0; j < 6; j++) {
      mirror(() {
        double x = 237 - j * 29.0, y = 254 + j * 15.0;
        tree(
          x,
          y,
          32 + j * 19.0,
          0x2e481d,
          0xa4b53c,
          wide: .53,
          seed: r.nextInt(147),
          fruit: true,
        );
        oval(x, y, 21 + j * 4.0, 3, 0x463328, 0, .57);
      });
    }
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

  void harvest() {
    for (double x in [124.0, 402.0]) {
      rect(
        x,
        102,
        15,
        238,
        grad(x, 0, x + 16, 0, [0x4c2820, honey, 0x87362a, 0x3b2021]),
      );
    }
    for (int j = 0; j < 3; j++) {
      final y = 119.0 + 24 * j;
      rect(61, y, 440, 14, 0x56242a);
      line(61, y + 4, 500, y + 4, 0xd48041, 2.5);
    }
    final r = Random(636);
    for (int j = 0; j < 93; j++) {
      double x = rand(r, 82, 455), y = rand(r, 97, 175);
      leaf(
        x,
        y,
        rand(r, 29, 54),
        rand(r, 1, 5),
        width: 1.4,
        green: 0x15391f,
        tip: j.isEven ? 0xb5c336 : 0x6f9b3a,
      );
    }
    rect(
      0,
      322,
      540,
      136,
      grad(0, 322, 0, 413, [0xffde94, 0x357c77, 0x113645]),
    );
    for (int i = 0; i < 15; i++) {
      for (int j = 0; j < 4; j++) {
        place(61 + 30.0 * i, 335 + 21.0 * j, 1, 0, () {
          rule(-15, -10.5, 30, 21, light, .54);
          outline(star(14, 8), 0x1b4956, honey, .85);
          path(star(7, 4), 0x81b893);
          dot(0, 0, 2, light);
        }, .71);
      }
    }
    oval(268, 374, 130, 18, 0x192123, 0, .71);
    oval(268, 348, 125, 32, gilt(143, 326, 383, 369));
    oval(268, 345, 116, 29, 0x791930);
    oval(268, 345, 112, 27, light, 1.4);
    for (int i = 0; i < 12; i++) {
      leaf(
        266,
        343,
        99 + 12 * cos(i),
        i * .32 - 1.9,
        width: .71,
        green: 0x324425,
        tip: 0x95b33b,
      );
    }
    pom(231, 307, 1.21, false);
    pom(308, 304, 1.13, false);
    pom(273, 328, 1.23, true);
    fig(342, 333, .43, false);
    fig(195, 338, -.26, false);
    fig(364, 343, .86, true);
    fig(220, 345, .25, true);
    for (int i = 0; i < 14; i++) {
      double x = 225 + rand(r, 0, 110), y = rand(r, 376, 393);
      oval(x, y, 4, 3.1, 0xb91c27);
      dot(x - 1, y - 1, 1.42, light);
    }
  }

  void grapes() {
    for (int j = 0; j < 4; j++) {
      double x = [145.0, 203.0, 343.0, 389.0][j];
      place(x, 161, j.isEven ? 1 : .72, .134 * sin(t * .8 + j), () {
        path(
          'M 0 -6 Q -8 9 0 27 M -3 6 C 17 -3 36 29 19 26 Q 9 22 19 15',
          bronze,
          2,
        );
        for (int i = 5; i >= 0; i--) {
          for (int k = 0; k <= 5 - i; k++) {
            double a = (k - (5 - i) / 2) * 8, b = 20 + i * 8.0;
            dot(
              a,
              b,
              6,
              radial(a - 2, b - 3, 9, [0xdc86aa, 0x68254c, 0x30142f]),
            );
            dot(a - 2, b - 2, 1.25, light, .76);
          }
        }
        leaf(0, 8, 32, 2.26, green: 0x35542a, tip: 0x94b637, width: 1.42);
      });
    }
  }

  void sill() {
    final r = Random(86);
    for (int i = 0; i < 20; i++) {
      double x = 97 + i * 19.0;
      spire(x, 350, rand(r, 25, 70), 0x291b42, 0x734a63);
    }
    mirror(() {
      rect(
        68,
        123,
        53,
        223,
        grad(77, 0, 121, 0, [0x23162e, 0x873e49, 0x371830, 0xeeac68]),
      );
      rect(85, 198, 31, 9, 0xba6440);
      rect(90, 318, 35, 15, 0x412037);
      for (int j = 0; j < 6; j++) {
        place(106, 218 + j * 17.0, 1, 0, () {
          path(star(10, 6), honey, .7);
          dot(0, 0, 3, 0xf5ad5a);
        });
      }
    });
    rect(
      50,
      328,
      440,
      101,
      grad(0, 328, 0, 399, [0x32152a, 0xc77449, 0x592737, 0x251736]),
    );
    for (int j = 0; j < 3; j++) {
      line(82, 332.0 + j * 25, 462, 332.0 + j * 25, honey, 1, .86);
    }
    for (int i = 0; i < 13; i++) {
      place(101 + i * 28.0, 394, 1, 0, () {
        outline(star(17, 8), 0x205761, honey, .9);
        path(star(11, 8), light, .7);
        dot(0, 0, 4, 0xdc7441);
      });
    }
  }

  void jasmine() {
    brass(228, 356, 1.32);
    path('M 282 282 C 328 239 334 320 272 311', 0x672b25, 9);
    path('M 282 282 C 328 239 334 320 272 311', honey, 4.3);
    rect(224, 265, 6, 15, 0x2b1730);
    const spray =
        'M 465 212 Q 364 228 404 320 Q 424 372 286 372 M 392 273 C 365 221 310 261 303 207 M 398 296 Q 343 275 349 346';
    path(spray, 0x472737, 4.6);
    path(spray, 0xc19454, 1.32);
    final r = Random(713);
    for (final m in d(spray).computeMetrics()) {
      for (double i = 10; i < m.length; i += 8) {
        final p = m.getTangentForOffset(i)!;
        leaf(
          p.position.dx,
          p.position.dy,
          rand(r, 22, 42),
          p.vector.direction + rand(r, .3, 2.7),
          pale: i % 16 < 8,
          width: 1.24,
        );
      }
    }
  }

  void fire() {
    double f = .075 + .925 * e(0, 3.46);
    flame(228, 266, 1.35, f);
    oval(
      228,
      368,
      89,
      15,
      radial(228, 368, 80, [0xffda6a, 0xff6633], [.87, 0]),
      0,
      f * (.88 + .12 * cos(t * 6)),
    );
    int i = 0;
    for (final pos in [
      p(388, 244),
      p(332, 244),
      p(414, 280),
      p(355, 302),
      p(375, 358),
      p(341, 365),
      p(296, 372),
      p(306, 221),
      p(401, 324),
    ]) {
      bloom(
        pos.dx,
        pos.dy,
        13 + 3 * cos(i * 33),
        i + .06 * sin(i + t),
        open: e(2 + i * .31, 5 + i * .39),
      );
      i++;
    }
  }
}
