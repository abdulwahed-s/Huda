part of 'm6.dart';

extension M6World on M6Stage {
  Path get view => d(
    'M 73 417 L 73 258 C 73 181 138 167 195 145 Q 246 126 270 96 Q 294 126 345 145 C 402 167 467 181 467 258 L 467 417 Z',
  );

  void sky() {
    rect(
      40,
      68,
      460,
      280,
      grad(
        0,
        90,
        0,
        325,
        night
            ? [0x091731, 0x17375b, 0x466178, 0x758486]
            : [0x519ab3, 0x90c3c3, 0xfbd895, 0xffae6a, 0xe97952],
      ),
    );
    final rng = Random(44);
    for (int j = 0; j < 130; j++) {
      double x = 50 + rng.nextDouble() * 450, y = 96 + rng.nextDouble() * 182;
      if (night) {
        dot(
          x,
          y,
          .22 + rng.nextDouble() * .74,
          0xffe5b0,
          .28 + rng.nextDouble() * .66,
        );
      } else {
        line(
          x,
          y,
          x + rng.nextDouble() * 27,
          y - rng.nextDouble() * 2,
          0xfff5c0,
          .3 + rng.nextDouble() * 1.2,
          .22,
        );
      }
    }
    if (night) {
      dot(296, 183, 94, radial(296, 183, 94, [0xffedbd, 0xffedbd], [.23, 0]));
      Path orb = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: p(296, 183), radius: 23)),
        Path()..addOval(Rect.fromCircle(center: p(305, 174), radius: 22.7)),
      );
      path(orb, grad(275, 160, 310, 200, [0xffefd0, 0xf5dfa3]));
    }
  }

  void mist(double x, double y, double k) {
    place(x, y, k, 0, () {
      const cloud =
          'M -79 4 C -64 -2 -50 5 -32 -6 Q -25 -12 -14 -10 C -8 -28 12 -19 14 -11 Q 28 -16 37 -4 Q 52 -5 53 0 Q 74 4 93 4 Q 1 12 -79 4 Z';
      path(
        cloud,
        grad(0, -20, 0, 8, night ? [0xb4b8bb, 0x526486] : [0xfff6cf, 0xfcb789]),
        0,
        night ? 0.13 : .76,
      );
      path(
        'M -78 4 C -52 0 -43 4 -32 -6 Q -25 -12 -14 -10 C -8 -28 12 -19 14 -11 Q 28 -16 37 -4 Q 52 -5 53 0',
        night ? 0x8598a1 : 0xfff3bb,
        .92,
        .73,
      );
      path(
        'M -21 1 C 1 -1 -6 -12 4 -12 C 18 -12 8 7 2 -3 M 11 -3 Q 26 -13 38 2 M 35 9 Q 54 7 80 10',
        gleam,
        .82,
        .69,
      );
    }, k * .73);
  }

  void distance() {
    const mountains = [
      'M 38 284 Q 69 263 109 281 L 202 267 L 253 279 Q 301 272 319 259 Q 328 252 337 260 C 360 254 379 232 394 241 L 406 238 Q 422 243 437 236 L 497 218 L 500 346 L 38 346 Z',
      'M 40 254 Q 89 250 127 273 L 208 292 Q 252 271 274 282 Q 291 287 316 282 Q 360 261 368 274 Q 389 288 429 268 Q 446 253 511 249 L 511 343 L 35 344 Z',
      'M 123 313 Q 211 278 265 297 Q 294 306 330 298 Q 418 288 438 270 L 514 267 L 514 341 L 122 341 Z',
    ];
    for (int i = 0; i < 3; i++) {
      path(
        mountains[i],
        grad(
          0,
          244 + i * 18.0,
          0,
          323,
          night
              ? [
                  [0x354d64, 0x607480],
                  [0x253f58, 0x476475],
                  [0x1b334c, 0x364e63],
                ][i]
              : [
                  [0xbb7470, 0xffba76],
                  [0x9f6470, 0xe59a6b],
                  [0x565c73, 0xc47c67],
                ][i],
        ),
      );
      path(mountains[i], night ? 0x749095 : 0xffd38a, .88, .62);
    }
    final rng = Random(7);
    for (int i = 0; i < 72; i++) {
      double x = 260 + rng.nextDouble() * 250,
          b = 321 - rng.nextDouble() * 13 - 11 * u(343, 460, x),
          w = 3 + rng.nextDouble() * 8;
      rect(x, b, w, 326 - b, night ? 0x243b53 : 0x986062);
      line(x, b, x + w, b, night ? 0x63767d : 0xffcc8b, .68);
      if (i % 3 == 0) {
        line(x + 1, b + 2, x + 1, b + 5, gleam, 1, .8);
      }
    }
  }

  void pool() {
    rect(
      41,
      321,
      466,
      134,
      grad(
        0,
        321,
        0,
        430,
        night
            ? [0x52697a, 0x244566, 0x102f51, 0x081f38]
            : [0xffc575, 0x74afac, 0x23818e, 0x0f566f],
      ),
    );
    final rng = Random(35);
    for (int i = 0; i < 790; i++) {
      double x = 43 + rng.nextDouble() * 450,
          y = 322 + rng.nextDouble() * 100,
          len = 1 + rng.nextDouble() * 19;
      line(
        x,
        y,
        x + len,
        y - .65,
        i % 2 == 0
            ? gleam
            : night
            ? 0x051526
            : 0x0d4f71,
        .31 + rng.nextDouble() * .9,
        .08 + rng.nextDouble() * .32,
      );
    }
  }

  void reflection(double x) {
    final time = t - (night ? 5.85 : 7.0);
    final contact = time >= 0 && night;
    final rnd = Random(49);
    for (int i = 0; i < 80; i++) {
      final y = 322 + i * 1.21;
      final radius = (night ? 14 : 23) + i * .22;
      double off =
          (rnd.nextDouble() - .5) * radius * 2 + 4 * sin(i * .73 + t * 1.56);
      if (contact) {
        double delta = (y - 371).abs() - time * 16;
        off +=
            18 * sin(delta * .54) * exp(-delta * delta / 128) * exp(-time * .5);
      }
      double len =
          (.5 + rnd.nextDouble() * .9) *
          radius *
          (.4 + .25 * cos(i * 4.0 + t * 1.1));
      double dy = sin(t * 1.3 + i * 4.0) * .82;
      line(
        x + off - len,
        y + dy,
        x + off + len,
        y + dy - .4,
        night ? 0xffe5af : 0xffed9e,
        .35 + .98 * rnd.nextDouble(),
        (.49 + .3 * cos(t * 1.24 + i * 38.0)) * (night ? 0.77 : 1),
      );
    }
    if (night && contact) {
      for (int j = 0; j < 3; j++) {
        double age = time - j * .39;
        if (age <= 0 || age >= 4.5) continue;
        final r = age * 45;
        for (int k = 0; k < 5; k++) {
          var arc = Path()
            ..addArc(
              Rect.fromCenter(
                center: p(297, 371),
                width: r * 2,
                height: r * .58,
              ),
              1.25 * k + .1 * j,
              .6 + .3 * sin(k + age),
            );
          path(
            arc,
            k % 2 == 0 ? 0xcac595 : 0x6e989f,
            .8,
            .74 * (1 - e(.15, 4.5, age)),
          );
        }
      }
    }
  }

  void mast(double x, double y, double z) {
    place(x, y, z, 0, () {
      const hull = 'M -30 0 Q -7 3 34 -4 Q 22 6 11 7 L -16 7 Q -23 6 -30 0 Z';
      for (int j = 0; j < 6; j++) {
        line(
          -14 + j * 2.0,
          9 + 2.9 * j,
          21 - j * .8,
          9 + 2.9 * j,
          0xffdf9d,
          1.2,
          .5 - j * .07,
        );
      }
      path(hull, 0x653537);
      path(hull, light, .84);
      line(0, 0, 0, -56, 0x583339, 1.35);
      path(
        'M 19 -59 Q 1 -46 -28 -6 Q 0 -5 13 -10 Q 4 -23 19 -59',
        grad(-12, -50, 11, -17, [0xf6b963, 0xfff7cc, 0xffdfa1]),
      );
      path('M 21 -48 Q 13 -22 18 -11 L 32 -8 Q 22 -25 21 -48', 0xf6ce85);
      line(-31, -5, 22, -63, 0x603636, 1);
      path('M 0 -54 Q -8 -60 -17 -52 Q -9 -54 0 -48 Z', 0xb7362d);
      for (int j = 0; j < 3; j++) {
        path(
          Path()
            ..moveTo(-18 + 6.0 * j, -7)
            ..quadraticBezierTo(-13 + j * 5.0, -17, 12, -48),
          0xb27254,
          .59,
          .55,
        );
      }
    });
  }

  void lancet(
    double x,
    double y,
    double w,
    double h,
    int k, {
    bool lit = false,
  }) {
    place(x, y, w / 10, 0, () {
      const arch = 'M -5 0 L -5 -12 Q -5 -17 0 -20 Q 5 -17 5 -12 L 5 0 Z';
      path(arch, k);
      path(arch, night ? 0xb59361 : 0xe5a655, .9);
      if (lit) {
        path(
          'M -3 0 L -3 -11 Q -2 -15 1 -16 L 1 0 Z',
          night ? 0xffce76 : 0xffe19c,
          0,
          .8,
        );
        line(-4, -9, 4, -9, 0x633b2c, .85);
      }
    }, h / 20);
  }

  void finial(double x, double y, double k) {
    place(x, y, k, 0, () {
      line(0, 1, 0, -21, 0x684028, 1.25);
      for (int i = 0; i < 3; i++) {
        dot(0, -3 - i * 4.0, 3 - i * .62, gilt(-3, 0, 2, 0));
      }
      path('M -4 -24 Q -2 -17 4 -25 C 6 -15 -7 -15 -4 -24', 0xffdd7b);
      path('M -4 -24 C -7 -15 6 -15 4 -25', bronze, .72);
    });
  }

  void dome(double x, double y, double r, {bool tile = false}) {
    place(x, y, r / 50, 0, () {
      const shape = 'M -50 0 C -49 -30 -25 -39 0 -53 C 22 -39 48 -31 50 0 Z';
      path(
        shape,
        grad(
          -48,
          -30,
          48,
          3,
          night
              ? [0x365461, 0x759288, 0x152f46, 0x0b1b30]
              : tile
              ? [0x184453, 0x277679, 0x40a59b, 0x92c696, 0xe3b15c]
              : [0x7c3c36, 0xc0613c, 0xe89042, 0xfade85, 0xffedac],
        ),
      );
      path(shape, gilt(-45, -10, 50, -45), 1.7);
      for (int j = -8; j <= 8; j++) {
        double end = 48 * sin(j * pi / 18);
        final rib = Path()
          ..moveTo(0, -52)
          ..cubicTo(end * .52, -37, end * .99, -29, end, 0);
        path(rib, night ? 0xceb980 : 0xffd77a, j % 2 == 0 ? 0.84 : .47, .91);
        if (tile) {
          var m = rib.computeMetrics().first;
          for (int i = 2; i < 9; i++) {
            var pt = m.getTangentForOffset(i * m.length / 9.5)!.position;
            dot(pt.dx + 1.3, pt.dy, .6, gleam, .63);
          }
        }
      }
      rect(-52, 0, 104, 6, gilt(0, -2, 0, 7));
      line(-53, 6, 53, 6, night ? 0x091a30 : 0x6a3432, 1.8);
      finial(0, -52, .97);
    });
  }

  void tower(double x, double y, double k) {
    place(x, y, k, 0, () {
      final stone = grad(-10, 0, 9, 0, [
        0x693d40,
        0xc78255,
        0xffca7a,
        0xffe2a0,
      ]);
      path('M -9 15 L -6 -127 L 6 -127 L 10 15 Z', stone);
      for (int i = 0; i < 10; i++) {
        line(-7, -i * 10.0, 7, -i * 10.0, 0x81454a, .6, .53);
      }
      for (double h in [-58.0, -102.0]) {
        lancet(0, h - 5, 3.7, 10, 0x62343b);
        path(
          Path()
            ..moveTo(-6, h + 11)
            ..lineTo(-13, h)
            ..lineTo(13, h)
            ..lineTo(6, h + 11),
          stone,
        );
        rect(-13, h - 5, 26, 6, 0x794539);
        for (int j = -6; j <= 6; j++) {
          line(2.0 * j, h, 2.0 * j, h - 6, honey, 1);
        }
        line(-14, h - 6, 14, h - 6, light, 1);
        line(-14, h + 1, 14, h + 1, 0xffc465, 1.75);
      }
      for (int i = -1; i <= 1; i++) {
        lancet(i * 4.0, -111, 2.7, 11, 0x694146);
      }
      rect(-8, -127, 16, 4, honey);
      path(
        'M -9 -127 Q 0 -146 0 -165 Q 2 -144 9 -127 Z',
        grad(-7, 0, 8, 0, [0x0d3f50, 0x257872, 0xeaba5a]),
      );
      path('M 0 -165 Q 2 -144 9 -127', light, 1);
      finial(0, -164, .48);
    });
  }

  void mosque() {
    tower(126, 321, .72);
    tower(252, 318, 1.02);
    for (int k = 0; k < 2; k++) {
      double x = k == 0 ? 99 : 268;
      rect(x - 29, 282, 58, 46, 0xde9761);
      dome(x, 281, 29, tile: true);
    }
    rect(
      133,
      248,
      104,
      68,
      grad(130, 0, 232, 0, [0x864b49, 0xdc8851, 0xffdf8d]),
    );
    dome(185, 244, 55, tile: true);
    for (int i = -5; i <= 5; i++) {
      lancet(185 + i * 9.1, 271, 5.9, 16, 0x443247, lit: i % 3 == 0);
    }
    rect(127, 274, 115, 4, gilt(123, 0, 226, 0));
    for (int i = 0; i < 4; i++) {
      double x = 77 + i * 54.0;
      rect(x - 26, 304, 52, 31, 0xc07a54);
      dome(x, 303, 26, tile: i == 1);
    }
    rect(
      49,
      312,
      254,
      26,
      grad(50, 0, 312, 0, [0x894542, 0xffd989, 0xc07753, 0xfbbc69]),
    );
    for (int i = 0; i < 14; i++) {
      lancet(62 + i * 17.6, 335, 12, 20, 0x542c37, lit: i % 4 == 1);
    }
    rect(49, 336, 261, 9, 0x703b3c);
    line(50, 336, 310, 336, light, 1.6);
    for (int i = 0; i < 7; i++) {
      line(70, 346 + i * 2.0, 310 - i * 5.0, 346 + i * 2.0, 0x563751, 1, .33);
    }
    for (int i = 0; i < 11; i++) {
      tree(67 + i * 8.0, 351, 33 + 21 * sin(i * 7.0), i);
    }
    tree(273, 341, 50, 5);
    tree(283, 342, 36, 0);
  }

  void tree(double x, double y, double h, int seed) {
    final rand = Random(44 + seed);
    place(x, y, h / 100, .036 * sin(seed * 2), () {
      const shape =
          'M 1 -102 C -4 -88 -7 -83 -7 -72 C -11 -60 -9 -57 -10 -52 C -24 -15 -9 -6 0 -4 Q 17 -3 14 -32 C 12 -41 15 -43 10 -56 Q 4 -86 1 -102 Z';
      line(0, 0, 0, -16, 0x512e2e, 4);
      path(
        shape,
        grad(
          -14,
          -27,
          11,
          -30,
          night
              ? [0x08182a, 0x12323b, 0x225051]
              : [0x153635, 0x2f6150, 0x909755],
        ),
      );
      path(shape, night ? 0x8c967d : 0xeeb867, .73);
      for (int j = 0; j < 94; j++) {
        double h = 9 + rand.nextDouble() * 79,
            b = (rand.nextDouble() - .5) * 22 * (1 - h / 112);
        line(
          b,
          -h,
          b + 2,
          -h - 3,
          j % 3 == 0
              ? 0x041f32
              : night
              ? 0x7a9683
              : 0xebd474,
          1.38,
          .47,
        );
      }
    });
  }

  void garden() {
    for (int i = 0; i < 7; i++) {
      tree(66 + 27.0 * i, 320, 55 + 35 * sin(i * 5.7), i);
    }
    rect(
      46,
      289,
      448,
      39,
      grad(0, 284, 0, 329, [0x936c57, 0x51414a, 0x2f3246]),
    );
    for (int i = 0; i < 21; i++) {
      lancet(55 + 22.0 * i, 322, 14, 25, 0x122539, lit: i % 7 == 0);
    }
    for (int i = 0; i < 4; i++) {
      line(
        44,
        288 + i * 1.8,
        500,
        288 + i * 1.8,
        i.isEven ? 0xbf985c : 0x2b3147,
        .85,
      );
    }
    rect(40, 325, 460, 7, 0x0a1f35);
    line(40, 326, 501, 326, 0x958764, 1.2);
    for (int i = 0; i < 6; i++) {
      tree(
        [104, 132, 166, 187, 207, 447][i].toDouble(),
        341,
        [103, 130, 92, 170, 121, 148][i].toDouble(),
        i,
      );
    }
    rect(
      353,
      256,
      80,
      75,
      grad(350, 0, 426, 0, [0x917157, 0x62464a, 0x2e273e]),
    );
    dome(393, 253, 46, tile: true);
    for (int i = -2; i <= 2; i++) {
      lancet(393 + i * 15.0, 278, 9, 15, 0x111d33, lit: i.isOdd);
    }
    rect(346, 279, 94, 4, gilt(361, 276, 416, 283));
    for (int i = -1; i <= 1; i++) {
      lancet(393 + i * 25.0, 326, 19, 38, 0x131e32, lit: true);
    }
    rect(340, 326, 96, 8, 0x453542);
    for (int i = 0; i < 3; i++) {
      line(
        340 - i * 5.0,
        326 + i * 4.0,
        442 + i * 5.0,
        326 + i * 4.0,
        0xb69a6f,
        1,
      );
    }
    tree(346, 339, 112, 3);
    tree(332, 338, 74, 1);
    for (int i = 0; i < 39; i++) {
      double y = 337 + i * 1.7;
      for (int k = -1; k <= 1; k++) {
        double x = 387 + k * 25 + sin(i * 3.0) * 5;
        line(x, y, x + 4 + 6 * sin(i * .5), y, 0xfccc73, 1, .49 * (1 - i / 40));
      }
    }
    for (int j = 0; j < 2; j++) {
      place(j * 540.0, 0, j == 0 ? 1 : -1, 0, () {
        path('M 0 324 Q 152 304 222 341 L 143 430 L 0 430 Z', 0x112e34);
        path(
          'M 60 327 L 229 341 L 151 430 L 121 430 L 210 343 Z',
          grad(142, 370, 154, 384, [0x9d8468, 0x494854, 0x152039]),
        );
        line(224, 343, 135, 430, 0xbdaa84, .72);
        for (int i = 0; i < 18; i++) {
          double x = 59 + i * 8.0;
          leaf(
            x,
            331 + i * .45,
            16 + 11 * cos(i * 7.0),
            .7 * sin(i * 4.0),
            slim: true,
          );
          if (i % 3 == 2) bloom(x, 324 + i * .6, 4.2, i * .65, kind: 1);
        }
      }, 1);
    }
  }

  void bank() {
    for (int j = 0; j < 2; j++) {
      place(540.0 * j, 0, j == 0 ? 1 : -1, 0, () {
        path(
          'M 14 336 Q 49 334 88 377 Q 123 370 147 403 Q 192 398 206 436 L 0 440 Z',
          night ? 0x071e2a : 0x0b4a48,
        );
        for (int i = 0; i < 27; i++) {
          double x = 64 + i * 4.6, y = 381 + i * 1.83 + 8 * sin(i * 2.6);
          leaf(
            x,
            y,
            28 + 19 * cos(i * 7.0),
            1.3 * sin(i * 8.3),
            pale: i % 4 == 2,
            slim: i % 3 == 1,
          );
          if (i % 5 == 1) {
            bloom(
              x,
              y - 12,
              7 + i % 5,
              i * .85,
              kind: night
                  ? 1
                  : i % 2 == 1
                  ? 3
                  : 0,
            );
          }
        }
      }, 1);
    }
  }

  void world(double camera) {
    mask(view, () {
      layer('sky');
      double sunX = 351, sunY = 292 - 61 * e(5.8, 13) - 23 * e(12, 46);
      if (!night) {
        dot(
          sunX,
          sunY,
          108,
          radial(
            sunX,
            sunY,
            108,
            [0xffffbd, 0xffce5c, 0xf9b965],
            [.96, .33, 0],
          ),
        );
        dot(sunX, sunY, 25, 0xfff5bd);
        oval(sunX, sunY, 28, 28, 0xffef9e, .68, .84);
      }
      mist(154 + t * .84, 178 + camera * 8, .79);
      mist(444 - t * .9, 216 + camera * 4, .79);
      mist(305 + t * .63, 235, .54);
      group(() {
        c.translate(-5 * camera, 0);
        layer('distance');
      });
      layer('water');
      reflection(night ? 296 : sunX);

      if (!night) {
        for (int j = 0; j < 4; j++) {
          double x = 505 - (t - 5) * 15 + j * 18.0,
              y = 182 + j * 7.0 + 12 * sin(t * .68 + j);
          place(x, y, .72 + .19 * sin(j * 3.0), -.12 * sin(t * 2 + j), () {
            double flap = -5 - 4.2 * sin(t * 4 + j * 1.7);
            path(
              Path()
                ..moveTo(-11, flap)
                ..quadraticBezierTo(-4, flap - 1, 0, -1)
                ..quadraticBezierTo(5, flap, 10, flap - 1)
                ..quadraticBezierTo(5, flap + 1, 0, 2)
                ..quadraticBezierTo(-4, flap + 1, -11, flap),
              0x40323c,
            );
          });
        }
      }
      group(() {
        c.translate(camera * 6, 0);
        layer('buildings');
      });
      if (!night) {
        mast(344 - t * .35, 341 + sin(t * 1.55), .45);
        mast(428 - t * 1.08, 362 + 1.15 * sin(t * 1.67), .81);
      } else {
        // A branch dipping out over the courtyard.
        place(74, 212, 1.0, -.012 * sin(t * .88), () {
          path('M 0 25 C 49 22 70 -13 114 7 Q 136 22 164 25', 0x355044, 3.8);
          path('M 0 24 C 49 21 70 -14 114 6 Q 136 21 164 24', gold, 1);
          for (int i = 0; i < 11; i++) {
            double x = 19 + 12.5 * i, y = 14 + 11 * cos(x * .036);
            leaf(
              x,
              y,
              16 + 4 * sin(i * 3.7),
              i.isEven ? 1.14 : 2.37,
              pale: i % 4 == 0,
            );
            if (i % 4 == 1) bloom(x, y, 6.5, i * .64, kind: 1);
          }
        });

        final f = u(3.46, 5.85), a = max(0.0, t - 5.85);
        double x =
                297 +
                sin(t * 1.04) * min(1.0, a) * 3 -
                a * .9 +
                (1 - f) * (-59 + 47 * sin(6.3 * f)),
            y = 237 + 134 * pow(f, 1.44).toDouble() + 1.5 * sin(a);
        if (a > 0) oval(x + 1, y + 4, 12, 3, 0x092136, 0, .7);
        place(
          x,
          y,
          1,
          (sin(f * 8) * .24) * (1 - e(5.65, 6.1)),
          () {
            bloom(0, 0, 12, 3.2 * f + .15 * a, kind: 1);
          },
          (.94 + .06 * cos(f * 14) - .45 * e(5.7, 6.05)),
        );
      }
      group(() {
        c.translate(0, 8 * camera);
        layer('bank');
      });
    });
  }
}
