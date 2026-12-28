part of 'm7.dart';

extension M7Nature on M7Stage {
  // The two almond sprays frame a single rose. Keep a strip of dawn
  // between the far hillside and the tips of the foreground leaves.
  void almondGarden() {
    path(
      'M 64 375 Q 138 321 236 345 Q 316 354 477 283 L 474 449 L 60 447 Z',
      grad(0, 310, 0, 401, [0x67a899, 0x276a6d, 0x113e50]),
    );
    for (int i = 0; i < 29; i++) {
      final x = 83 + i * 13.0, y = 374 + 21 * sin(i * .36);
      leaf(x, y, 31 + 11 * cos(i * 3.2), .77 * sin(i * 5.2), pale: i % 5 == 2);
    }
    const wood =
        'M 315 399 Q 393 330 436 300 Q 469 274 477 223 L 490 233 Q 470 310 429 327 Q 371 359 340 405 Z';
    outline(
      wood,
      grad(379, 319, 401, 349, [0xefb973, 0x88412e, 0x432330]),
      0x662637,
      1.4,
    );
    path('M 366 363 Q 438 318 458 290 M 343 380 Q 418 328 434 309', honey, 1);
    path(
      'M 410 326 C 382 276 418 189 454 146 M 400 262 Q 354 223 359 173 M 187 367 Q 71 301 78 160',
      0x73352b,
      4.8,
    );
    path(
      'M 411 326 C 384 276 419 189 455 146 M 401 262 Q 355 223 360 173 M 188 367 Q 73 301 79 160',
      honey,
      1.25,
    );
    for (int i = 0; i < 18; i++) {
      double x = 398 + 33 * cos(i * 2.5), y = 172 + i * 7;
      leaf(
        x,
        y,
        (x < 380 ? 26 : 37) + 8 * cos(i * 4),
        i.isOdd ? -.84 : 1.2,
        pale: i % 3 == 0,
      );
      if (i % 3 != 0) bloom(x, y, 12 + 3 * cos(i), i * .45, second: i.isEven);
    }
    for (int i = 0; i < 9; i++) {
      leaf(90 + i * 4.0, 206 + 14.0 * i, 39, -.9 + sin(i * 3.5));
      bloom(93 + 14 * cos(i), 213 + 14.0 * i, 14, i * .6);
    }
    roseStem();
  }

  void almondSpray() {
    for (int i = 0; i < 11; i++) {
      leaf(
        137 + i * 21.0,
        389 + 16 * cos(i),
        34 + 12 * cos(i * 3),
        i.isOdd ? -.98 : 1.1,
      );
    }
    bloom(251, 383, 12, .48);
    bloom(276, 374, 16, -.27, second: true);
    bloom(298, 385, 10, .94);
  }

  // The serrated leaves carry the cooler blues of the sky down to the stem.
  void roseLeaf(
    double x,
    double y,
    double z,
    double angle, {
    bool back = false,
    bool wet = false,
  }) {
    place(x, y, z, angle, () {
      const blade =
          'M 0 0 Q -16 -6 -20 -24 L -22 -22 Q -21 -30 -23 -36 L -25 -34 L -21 -47 L -24 -46 Q -18 -56 -17 -61 L -19 -60 Q -12 -67 -9 -74 L -11 -74 Q 0 -78 7 -94 Q 8 -81 14 -73 L 12 -73 Q 14 -67 20 -61 L 17 -62 Q 19 -55 23 -49 L 21 -49 L 24 -36 L 22 -38 Q 22 -30 19 -24 L 18 -26 Q 15 -7 0 0 Z';
      final pigment = back
          ? [0x194545, 0x458274, 0xa9bd6e, 0xfad487]
          : [0x0e3349, 0x115870, 0x328995, 0x95c4aa];
      outline(blade, grad(-19, -14, 16, -86, pigment), 0xffe3a0, 1);
      mask(d(blade), () {
        path(
          'M 0 0 C 9 -35 -13 -51 7 -94 L 37 -66 L 22 -3 Z',
          0x0b3049,
          0,
          .44,
        );
        for (int i = 0; i < 10; i++) {
          final y = -5.0 - i * 7.4, x = 2.65 * sin(-y * .078);
          for (final side in [-1, 1]) {
            final end = x + side * (17 + 7 * sin(i * .36));
            path(
              Path()
                ..moveTo(x, y)
                ..quadraticBezierTo(end * .77, y - 8, end, y - 25),
              i.isEven ? 0xe3e4a5 : 0xc6dbb4,
              i.isEven ? .87 : .59,
              .8,
            );
            line(
              (end + x) / 2,
              y - 8,
              (end + x) / 2 + side * 3,
              y - 17,
              light,
              .54,
              .73,
            );
          }
        }
      });
      path('M 0 0 C 9 -35 -13 -51 7 -94', 0xe6dda0, 1.38);
      if (wet) {
        dew(-9, -48, 5.3);
        dew(-14, -37, 2.1);
        dew(9, -26, 3.2);
      }
    });
  }

  void dew(double x, double y, double r) {
    oval(x - 1, y + 1.6, r * 1.16, r, 0x0e2334, 0, .36);
    dot(
      x,
      y,
      r,
      radial(
        x + .07 * r,
        y - .34 * r,
        r * 1.39,
        [0xd6fdf4, 0x175673, 0x84dcdc, 0xfff5bb],
        [.15, .51, .79, 1],
      ),
    );
    oval(x, y, r, r, 0xffefb8, .7, .89);
    dot(x + r * .27, y - r * .43, r * .26, 0xffffef, .94);
    oval(x - .23 * r, y + r * .6, r * .34, r * .13, 0xf0ffef, 0, .78);
  }

  void roseStem() {
    outline(
      'M 239 413 C 262 353 201 360 215 279 L 221 279 C 208 351 270 350 247 413 Z',
      grad(216, 350, 249, 335, [0x092f3f, 0x145759, 0x499170, 0xbac069]),
      0x403338,
      1.22,
    );
    path(
      'M 245 402 C 256 353 207 351 220 282 M 235 355 Q 253 314 323 288 M 227 342 Q 190 316 165 312 M 239 362 Q 251 349 274 343',
      0x17454a,
      4.2,
    );
    path(
      'M 245 402 C 256 353 207 351 220 282 M 235 355 Q 253 314 323 288 M 227 342 Q 190 316 165 312 M 239 362 Q 251 349 274 343',
      0xd8ce87,
      1.15,
    );
    roseLeaf(180, 317, .72, -1.15, back: true);
    roseLeaf(207, 331, .77, -1.78, wet: true);
    roseLeaf(270, 317, .46, .35, back: true);
    roseLeaf(295, 301, .72, .96, wet: true);
    roseLeaf(246, 355, 1.08, 1.29, wet: true);
    roseLeaf(280, 342, .72, 1.95, back: true);
  }

  void roseBed() {
    place(241, 385, 1, .024 * sin(.95 * t), () {
      roseLeaf(0, 0, .89, -1.05, back: true);
      roseLeaf(-3, 1, .75, -1.49);
      bloom(-47, -9, 12, .13);
      bloom(-25, 0, 10, -.4, second: true);
    });
    place(316, 387, 1, -.035 * cos(.79 * t), () {
      roseLeaf(0, 0, .95, 1.12);
      roseLeaf(32, -9, .67, .27, back: true);
      bloom(22, -17, 14, -.36);
      bloom(42, -27, 10, .1, second: true);
    });
  }

  // Pigment gathers at the foot of each petal. A fine warm line
  // separates the turned edge from the darker petal behind it.
  void silkPetal(
    String shape,
    double x,
    double y,
    double depth, {
    int blush = 0xef6f70,
    int shadow = 0x981947,
    int rim = 0xffedcb,
  }) {
    outline(
      shape,
      grad(
        x,
        y,
        x - 8,
        y + depth,
        [rim, blend(rim, blush, .41), blush, shadow],
        [0, .19, .49, 1],
      ),
      0x942444,
      1.35,
    );
    path(shape, 0xffebbd, .78, .93);
  }

  void roseHeart(double open) {
    place(0, -76 + 6 * open, .45 + .55 * open, -.08 - .12 * open, () {
      // Back of the cup and the two high, turned edges.
      silkPetal(
        'M -46 19 C -71 -5 -43 -44 -22 -44 C -10 -55 3 -42 11 -45 C 36 -53 52 -23 42 14 L 2 42 Z',
        0,
        -48,
        65,
      );
      path(
        'M -42 -25 C -23 -31 -10 -47 10 -42 Q 3 -45 -15 -35 Q -34 -24 -42 -25',
        0xffefce,
      );
      silkPetal(
        'M -30 -11 Q -1 -53 29 -32 C 53 -27 62 -6 38 17 L -13 36 Z',
        14,
        -34,
        47,
        blush: 0xff9071,
      );
      silkPetal(
        'M -42 17 C -58 -15 -17 -42 4 -26 Q -21 -29 -21 -3 L 13 27 Z',
        -11,
        -30,
        46,
        blush: 0xe64d68,
      );
      silkPetal(
        'M -26 -1 C -17 -35 24 -31 29 -10 Q 35 13 11 21 L -19 22 Z',
        5,
        -25,
        34,
        blush: 0xef5a57,
      );
      // A continuous scroll at the centre, with a lighter inner curl.
      path(
        'M -18 0 C -20 -28 26 -23 19 -4 C 14 10 -16 9 -12 -6 C -9 -17 12 -17 12 -7 Q 12 -1 2 -1 C 9 -6 -2 -9 -5 -6 C -14 4 16 4 16 -7 C 16 -19 -15 -18 -18 0',
        grad(0, -19, 0, 5, [0xffedb5, 0xf79560, 0x92253b]),
      );
      path(
        'M -16 -8 C -8 -25 26 -19 19 -4 C 14 8 -17 9 -12 -6 C -9 -17 11 -16 12 -7 Q 11 -1 2 -1',
        0xffedba,
        1.27,
      );
      silkPetal(
        'M 27 -19 C 17 0 7 5 -9 9 Q 9 38 32 13 Q 42 -7 27 -19',
        25,
        -14,
        40,
      );
      silkPetal(
        'M -32 -14 Q -22 3 -2 6 C 9 9 18 15 18 27 C -13 36 -38 18 -32 -14',
        -15,
        -8,
        34,
        blush: 0xf66b74,
      );
      silkPetal(
        'M -45 1 C -20 37 24 15 42 -1 Q 33 44 2 47 C -24 47 -51 22 -45 1',
        -3,
        12,
        31,
        blush: 0xea626a,
      );
      path('M -32 15 Q -2 35 29 12 Q 1 29 -32 15', 0xfff7cd);
    }, .51 + .49 * open);
  }

  void outerPetals(double open) {
    // Each petal hinges at its own attachment to the calyx. The left
    // edge folds down first, exposing the inner scroll to the light.
    final a = e(0, .78, open), b = e(.1, .95, open);
    place(-3, -1, .66 + .34 * a, .49 * (1 - a), () {
      silkPetal(
        'M 1 0 C -58 -8 -53 -41 -78 -59 C -85 -66 -74 -76 -70 -80 C -71 -99 -47 -102 -37 -91 C -15 -75 9 -65 11 -33 Q 14 -12 1 0',
        -57,
        -92,
        95,
        blush: 0xf97c75,
        shadow: 0x89224d,
      );
      path(
        'M -69 -80 C -65 -95 -50 -95 -41 -89 Q -51 -89 -63 -77 L -77 -64 Q -78 -72 -69 -80',
        0xfff6d8,
      );
      path(
        'M -58 -82 C -56 -64 -24 -53 -21 -32 M -65 -70 C -56 -58 -33 -51 -31 -39 M -47 -83 Q -34 -71 -30 -62',
        0xaa2d49,
        .75,
        .64,
      );
    }, .81 + .19 * a);
    place(1, 0, .61 + .39 * b, -.42 * (1 - b), () {
      silkPetal(
        'M 4 -2 C 42 -6 71 -37 66 -54 Q 83 -73 64 -80 Q 63 -92 50 -92 C 32 -106 19 -65 -13 -60 C -39 -41 -8 -4 4 -2',
        34,
        -84,
        87,
        blush: 0xff9c82,
      );
      path(
        'M 65 -59 Q 73 -73 60 -78 Q 60 -90 47 -90 Q 65 -94 64 -80 Q 82 -76 65 -59',
        0xfff6da,
      );
      path(
        'M 31 -20 Q 59 -39 59 -63 M 27 -25 Q 52 -47 54 -72 M 41 -53 Q 49 -62 50 -76',
        0xa12b42,
        .83,
        .61,
      );
    }, .83 + .17 * b);
  }

  // The front guard petals part in opposite directions. Their rolled rims
  // catch the light at a shallower angle than the upright petals behind.
  void guardPetals(double open) {
    final left = e(.03, .86, open), right = e(.16, 1, open);
    place(-3, 0, .73 + .27 * left, .62 * (1 - left), () {
      silkPetal(
        'M 3 -1 C -36 5 -50 -26 -74 -36 C -82 -41 -67 -50 -68 -58 C -67 -69 -53 -59 -43 -59 Q -3 -58 17 -23 L 16 -10 Z',
        -42,
        -61,
        61,
        blush: 0xf07579,
        shadow: 0xaa2146,
      );
      path(
        'M -74 -37 C -78 -45 -64 -48 -65 -57 Q -64 -64 -42 -58 Q -20 -55 -10 -43 Q -44 -60 -59 -46 C -65 -41 -69 -38 -74 -37',
        grad(-51, -61, -54, -39, [0xffffe1, 0xffcd9c, 0xf7947b]),
      );
      path('M -74 -37 Q -67 -38 -59 -46 Q -49 -56 -29 -50', 0xffefc3, 1);
      for (int i = 0; i < 8; i++) {
        final x = -55.0 + 4 * i;
        path(
          Path()
            ..moveTo(x, -41 - 4 * sin(i * .48))
            ..quadraticBezierTo(x + 10, -27, x + 27, -18 + 4 * sin(i)),
          i.isOdd ? 0xffdbc0 : 0xbd2f55,
          .67,
          .55,
        );
      }
    }, 1.02 - .13 * left);
    place(1, 0, .64 + .36 * right, -.51 * (1 - right), () {
      silkPetal(
        'M -15 -6 Q -6 -46 35 -55 C 48 -56 50 -73 65 -63 C 73 -60 72 -49 80 -42 C 70 -26 57 -35 44 -16 C 29 1 6 2 -15 -6',
        35,
        -58,
        68,
        blush: 0xff9785,
      );
      path(
        'M 8 -38 C 30 -56 41 -49 53 -61 C 64 -70 70 -49 80 -42 Q 67 -39 59 -47 Q 52 -53 38 -48 Q 25 -46 8 -38',
        grad(44, -66, 56, -41, [0xffecba, 0xfff3d7, 0xf79777]),
      );
      path(
        'M 73 -43 C 55 -42 60 -57 39 -48 M 44 -40 Q 33 -22 13 -14 M 51 -40 Q 47 -33 35 -26',
        0xffefce,
        1.04,
      );
    }, 1 - .13 * right);
    place(0, 0, .64 + .36 * open, .13 * (1 - open), () {
      silkPetal(
        'M -45 -32 Q -42 -46 -22 -40 C -10 -36 -4 -47 14 -45 Q 33 -47 47 -24 C 22 15 -27 9 -45 -32',
        -11,
        -41,
        49,
        blush: 0xff8979,
      );
      path(
        'M -45 -32 Q -42 -46 -22 -40 C -10 -36 -4 -47 14 -45 Q 30 -46 40 -34 C 24 -38 19 -26 7 -29 C -15 -34 -26 -24 -45 -32',
        grad(0, -46, 0, -27, [0xfff8d8, 0xffcfac, 0xffa98c]),
      );
      path(
        'M -42 -32 C -26 -25 -15 -34 7 -29 C 19 -26 24 -38 40 -34',
        0xffeab6,
        1.17,
      );
      for (int i = -4; i <= 4; i++) {
        final x = 7.0 * i;
        path(
          Path()
            ..moveTo(x, -26 + 3 * cos(i))
            ..quadraticBezierTo(.85 * x, -16, .55 * x, -6 - i.abs() * 2),
          i.isEven ? 0xffe7aa : 0xb32154,
          .68,
          .66,
        );
      }
    }, 1.38 - .61 * open);
  }

  void firstRose() {
    final open = e(4.25, 13.7), heart = e(5.7, 18.6);
    place(217, 288, 1, .08 + .029 * sin(t * .9) + .018 * sin(t * 1.6), () {
      for (final side in [-1, 1]) {
        leaf(0, 6, 45, .48 * side + side * open * .86);
        leaf(0, 4, 36, .79 * side + side * open * 1.09, pale: true);
      }
      // The centre rises inside the outer petals, then gradually uncoils.
      silkPetal(
        'M 0 -6 C -36 -22 -47 -84 -7 -95 Q 8 -100 17 -90 Q 49 -81 27 -30 Q 16 -7 0 -6',
        -8,
        -95,
        77,
        blush: 0xf26d6e,
      );
      outerPetals(open);
      roseHeart(heart);
      guardPetals(open);
      outline(
        'M 0 14 C -12 10 -9 3 -26 -8 Q -7 -2 -4 -3 L -3 -12 Q 3 -1 21 -7 C 11 1 9 9 0 14',
        grad(0, -11, 0, 13, [0xc0c472, 0x387861, 0x123e47]),
        0xe6d986,
        1,
      );
    });
  }

  void rock(double x, double y, double w, double h, int k) {
    final r = Random((x * 10 + y).round());
    place(x, y, w / 100, 0, () {
      const shape =
          'M -7 3 Q 3 -13 -1 -30 L 8 -46 L 6 -71 Q 15 -103 51 -92 L 77 -97 L 99 -77 L 92 -57 L 106 -41 L 98 -6 L 54 4 Z';
      outline(
        shape,
        grad(0, -93, 20, 0, [
          blend(k, 0xc6ca91, .38),
          k,
          blend(k, 0x0d2731, .65),
        ]),
        0x28464a,
        .85,
      );
      path(
        'M 6 -71 L 34 -70 L 47 -78 L 86 -77 L 99 -77 L 77 -97 L 51 -92 Q 15 -103 6 -71',
        0x96af74,
      );
      for (int i = 0; i < 68; i++) {
        final dx = rand(r, 10, 87), dy = rand(r, -69, -5);
        line(
          dx,
          dy,
          dx + rand(r, -7, 11),
          dy - 2,
          i.isEven ? 0x24353a : 0xc9ca9b,
          .91,
          .37,
        );
      }
      for (int j = 0; j < 54; j++) {
        final dx = rand(r, 9, 92), dy = rand(r, -90, -68);
        dot(dx, dy, rand(r, .64, 3.1), j % 3 == 0 ? 0xe7da8b : 0x5d8d4c, .74);
      }
    }, h / 100);
  }

  void ravine() {
    rect(
      40,
      250,
      470,
      210,
      grad(0, 251, 0, 426, [0x365952, 0x103f4d, 0x6fc7b4, 0x0d7480]),
    );
    rock(143, 327, 206, 94, 0x4b7571);
    rock(233, 348, 142, 51, 0x455b52);
    for (int i = 0; i < 8; i++) {
      double x = i < 4 ? 41 + 29 * i.toDouble() : 316 + 28 * (i - 4).toDouble();
      rock(x, 301 + 24 * cos(i * 3.9), 92, 109 + 48 * cos(i * 2.1), 0x55746d);
      bush(x + 38, 220 + 27 * sin(i * 3.9), 40, 0x367867);
    }
    rock(108, 348, 113, 55, 0x426359);
    rock(341, 354, 103, 80, 0x245657);
    bush(119, 336, 48, 0x236243);
    bush(439, 335, 62, 0x2c6945);
  }

  void spring() {
    for (int i = 0; i < 2; i++) {
      final x = 221.0 + i * 17, y = 243.0 + i * 62;
      place(x, y, 1, 0, () {
        const fall =
            'M -9 0 Q 13 -4 36 0 L 62 -2 Q 84 -5 95 1 Q 89 31 106 62 Q 45 71 -10 60 Q 3 15 -9 0';
        path(
          fall,
          grad(0, -1, 0, 63, [
            0xe1f8e5,
            0x88cecb,
            0x518688,
            0xb1ded0,
            0xffffff,
          ]),
        );
        mask(d(fall), () {
          final r = Random(36);
          for (int j = 0; j < 180; j++) {
            double f = (r.nextDouble() + t * .75) % 1;
            final xx = rand(r, -10, 106), yy = 67 * f * f;
            line(
              xx,
              yy,
              xx + f * (xx - 30) * .053,
              yy + rand(r, 2, 18),
              j % 4 == 0 ? 0x307c8b : 0xfaffde,
              rand(r, .34, 2),
              .55,
            );
          }
        });
        for (int j = 0; j < 44; j++) {
          final x = -9 + j * 2.66;
          dot(
            x,
            61 + 2 * sin(j * 2 + t * 4),
            3 + 2 * cos(j * 8 - t * 2.3),
            0xf8ffeb,
            .61,
          );
        }
      });
    }
    final r = Random(70);
    for (int j = 0; j < 140; j++) {
      final x = rand(r, 60, 466) + 4 * sin(t * 1.54 + j),
          y = rand(r, 352, 420) + 1.23 * sin(t * 1.17 + j);
      line(
        x,
        y,
        x + rand(r, 2, 21),
        y,
        j.isEven ? 0xfaffd0 : 0x064d58,
        .94,
        .39,
      );
    }
  }

  void irisBank() {
    mirror(() {
      rock(80, 410, 127, 58, 0x284b51);
      for (int i = 0; i < 21; i++) {
        final x = 80 + i * 5.9;
        place(x, 430, .86, .64 * sin(i * 8.7), () {
          outline(
            'M 0 0 Q -18 -60 7 -112 Q -1 -61 10 0',
            grad(-8, 0, 7, 0, [0x144450, 0x4b8971, 0x9cbf69]),
            0xe1e299,
            .82,
          );
          path('M 2 0 Q -9 -60 7 -112', light, .69);
        }, .52 + .32 * cos(i * 3.23));
      }
      for (int j = 0; j < 4; j++) {
        final x = 111 + j * 21.0, y = 331 + j * 15.0 + 10 * sin(j * 4.3);
        path(
          Path()
            ..moveTo(x + 26, 420)
            ..quadraticBezierTo(x + 31, 358, x, y),
          0x235a42,
          3,
        );
        leaf(x + 13, y + 30, 32, .69, pale: true);
        bloom(x, y, 18 - 1.4 * j, .16 * j, second: j.isOdd);
      }
    });
  }

  void rain() {
    final r = Random(29);
    final q = 1 - e(2, 12);
    for (int j = 0; j < 160 && q > 0; j++) {
      final x = rand(r, 70, 470),
          y = 60 + ((r.nextDouble() + t * .6) % 1) * 410;
      line(x, y, x - 1.6, y + 10, 0xffffd3, .64, .6 * q);
    }
  }
}
