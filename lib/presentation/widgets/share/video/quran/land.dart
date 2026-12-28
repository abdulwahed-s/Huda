part of 'm8.dart';

extension M8Land on QuranStage {
  Path get edge => d(
    [
      'M -3 333 C 57 377 151 358 191 390 C 220 414 245 393 270 424 C 295 393 320 414 349 390 C 389 358 483 377 543 333',
      'M -3 347 L 65 347 L 101 379 L 208 379 L 235 406 L 254 406 L 270 423 L 286 406 L 305 406 L 332 379 L 439 379 L 475 347 L 543 347',
      'M -3 334 Q 20 357 62 346 C 79 377 111 382 154 370 Q 179 402 218 393 Q 247 412 270 412 Q 293 412 322 393 Q 361 402 386 370 C 429 382 461 377 478 346 Q 520 357 543 334',
    ][id],
  );

  Path get cut => memo(
    #cut,
    () => Path.from(edge)
      ..lineTo(546, -4)
      ..lineTo(-4, -4)
      ..close(),
  );

  Rect get area => const Rect.fromLTWH(-65, -36, 670, 512);

  double get breeze => sin(t * .24);

  Future<void> prepareLand() async {
    if (id == 2) {
      for (int i = 1; i <= 2; i++) {
        await bake('bloom$i', box(-80, -80, 160, 160), () {
          sunflower(i);
        }, 3.25);
      }
    }
    await bake('far', area, [mountains, nightSky, shafaq][id], 2.55);
    await bake('mid', area, [bridge, dunes, village][id], 2.55);
    await bake('front', area, [nearWood, sand, hedge][id], 2.55);
    await bake('trim', box(0, 0, 540, 470), () {
      path(edge, enamel, 14);
      path(edge, gilt(30, 320, 501, 414), 10);
      path(edge, enamel, 6);
      final metric = edge.computeMetrics().first;
      for (double i = 2; i < metric.length; i += 5.2) {
        var pos = metric.getTangentForOffset(i)!.position;
        dot(pos.dx, pos.dy, 1.32, gleam);
      }
      place(270, id == 2 ? 412 : 423, 1, 0, () {
        jewel(16);
      });
    });
    await bake('cover', box(-12, -9, 564, 990), cover);
  }

  void landscape() {
    final zoom = 1 + .28 * (1 - e(0, 3.2)) + .018 * sin(.29 * t);
    mask(cut, () {
      place(270, 202, zoom, 0, () {
        c.translate(-270, -202);
        place(breeze * 5, 3 * sin(t * .16), 1, 0, () {
          layer('far');
          if (id == 0) {
            vapour();
          } else if (id == 1) {
            skyWheel();
          } else {
            lastLight();
          }
        });
        place(breeze * 12, 3 * cos(t * .21), 1, 0, () {
          layer('mid');
          if (id == 0) {
            current();
          } else if (id == 1) {
            wind();
          }
        });
        place(breeze * 19, 4 * sin(t * .2), 1, 0, () {
          layer('front');
          if (id == 2) flowers();
        });
      });
    });
    layer('trim');
    mirror(() {
      final sprig = d(
        [
          'M 34 405 C 74 351 125 424 207 414',
          'M 32 397 Q 82 363 104 405 Q 135 433 198 403',
          'M 26 394 C 76 355 138 433 203 412',
        ][id],
      );
      var m = sprig.computeMetrics().first;
      double q = e(1.54, 5.1);
      trace(sprig, q, gold, 1.5);
      for (int i = 0; i < 14; i++) {
        final f = (i + .15) / 14, pt = m.getTangentForOffset(m.length * f)!;
        final g = e(0, .17, q - f + .105) * (.92 + .08 * sin(t * 1.3 + i));
        final a = -pt.angle;
        place(pt.position.dx, pt.position.dy, g, a, () {
          if (i % 5 == 1) {
            place(0, 0, 1, .07 * sin(t * 1.7 + i), () {
              if (id == 0) {
                maple(13);
              } else if (id == 1) {
                jewel(10);
              } else {
                floret(11);
              }
            });
          } else {
            place(
              0,
              0,
              1,
              (i.isEven ? -1 : 1) * .7 + pi / 2 + .1 * sin(t * 1.4 + i),
              () {
                blade(
                  16 + 3 * sin(i * 3),
                  id == 1 ? gold : enamel,
                  id == 1 ? gleam : gold,
                );
              },
            );
          }
        });
      }
    });
  }

  void blade(double len, int dark, int bright) {
    place(0, 0, len / 20, 0, () {
      outline(
        'M 0 0 Q -10 -8 3 -21 C 2 -14 9 -10 0 0',
        grad(-4, 0, 4, -14, [dark, bright]),
        dark,
        .45,
      );
      path('M 0 0 Q -2 -11 2 -19', gleam, .63, .82);
      for (int i = 1; i < 4; i++) {
        line(-.6, -3.0 * i, 3, -3.0 * i - 4, gleam, .45, .6);
      }
    });
  }

  void floret(double r) {
    place(0, 0, r / 10, 0, () {
      for (int i = 0; i < 6; i++) {
        place(0, 0, 1, tau * i / 6, () {
          outline(
            'M 0 0 Q -8 -8 -2 -10 Q 0 -9 2 -10 Q 8 -8 0 0',
            grad(0, 0, 1, -10, [0x8f2146, 0xe76675, 0xffdbbe]),
            0x923051,
            .5,
          );
          path('M 0 0 L -2 -7 M 0 -1 L 1 -8', 0xffecc8, .5);
          dot(0, -3, 1, gold);
        });
      }
      dot(0, 0, 2.2, gleam);
      dot(0, 0, 1, 0x70203f);
    });
  }

  void maple(double r) {
    place(0, 0, r / 13, 0, () {
      outline(
        'M 0 2 L -9 5 L -7 2 L -14 -3 L -10 -3 L -11 -8 L -4 -5 L -6 -11 L -3 -9 L 0 -16 L 3 -9 L 6 -11 L 4 -5 L 11 -8 L 10 -3 L 14 -3 L 7 2 L 9 5 Z',
        grad(-4, 4, 4, -13, [0x8c1b1a, 0xe04a1a, 0xffbb37]),
        0x8d3420,
        .5,
      );
      path(
        'M 0 5 L 0 -13 M -10 -5 L 0 2 L 10 -5 M -8 3 L 0 2 L 8 3',
        0xffd05b,
        .6,
      );
    });
  }

  void clouds(double x, double y, double z, int k) {
    place(x, y, z, 0, () {
      const sh =
          'M -104 3 C -62 3 -80 -4 -50 -3 C -32 -14 -22 -4 -14 -9 C -5 -27 21 -22 29 -8 Q 42 -11 53 -2 Q 82 -5 93 1 C 29 4 -21 3 -104 3';
      path(sh, k, 0, .47);
      path(
        'M -77 8 Q 6 5 65 8 M -6 -10 C 0 -23 24 -17 18 -9 Q 10 -4 8 -10',
        k,
        1.2,
        .73,
      );
    });
  }

  void sun(double x, double y, double r, int k) {
    dot(x, y, r * 2.7, radial(x, y, r * 2.7, [k, k, k], [.7, .19, 0]));
    dot(x, y, r, grad(x, y - r, x, y + r, [0xfffce4, k]));
  }

  void mountains() {
    rect(
      -80,
      -45,
      710,
      520,
      grad(0, -18, 0, 250, [0x2a899e, 0x97d2cc, 0xffefbb, 0xffce87]),
    );
    sun(376, 89, 41, 0xffde85);
    // Brush an irregular profile over each snow field.
    final rng = Random(51);
    for (final summit in [
      (96.0, 105.0, .76),
      (460.0, 99.0, .82),
      (317.0, 94.0, .81),
      (212.0, 49.0, 1.0),
    ]) {
      place(summit.$1, summit.$2, summit.$3, 0, () {
        final prof = Path()..moveTo(-204, 179);
        for (int j = -51; j <= 51; j++) {
          final a = j.abs().toDouble(),
              y =
                  a * 3.35 +
                  min(1, a * .08) *
                      (13 * sin(j * .46) + 8 * sin(j * .74) + rand(rng, -4, 4));
          prof.lineTo(j * 4, y);
        }
        prof
          ..lineTo(210, 279)
          ..lineTo(-210, 279)
          ..close();
        path(
          prof,
          grad(0, 0, 0, 191, [0xfff9dc, 0xf6d4a9, 0x74a4a7, 0x47848e]),
        );
        mask(prof, () {
          path(
            'M 0 -4 L -9 43 L 4 34 L -24 90 L 9 63 L -12 115 L 38 92 L 14 189 L 230 257 L 200 -8 Z',
            grad(-13, 0, 30, 180, [0x668ba4, 0x3a7189, 0x9bb6b0]),
          );
          for (int j = 0; j < 146; j++) {
            final x = rand(rng, -164, 167),
                a = x.abs(),
                y = a * .8 + rand(rng, -26, 98);
            final h = rand(rng, 6, 43),
                dx = h * (x < 0 ? -1 : 1) * rand(rng, .35, 1.64);
            final pat = Path()
              ..moveTo(x, y)
              ..lineTo(x + dx * .27, y + h * .53)
              ..lineTo(x + dx * .47, y + h * .46)
              ..lineTo(x + dx, y + h)
              ..lineTo(x + dx * .4, y + h * .36)
              ..close();
            path(
              pat,
              rng.nextBool() ? 0xfff6dc : 0x285c73,
              0,
              rand(rng, .18, .72),
            );
          }
          for (int j = 0; j < 260; j++) {
            final x = rand(rng, -165, 165),
                y = x.abs() * .86 + rand(rng, -4, 110);
            line(
              x,
              y,
              x + x.sign * rand(rng, 1, 8),
              y + 6,
              rng.nextBool() ? 0xfffdea : 0x346778,
              .63,
              .51,
            );
          }
        });
        path(prof, 0xfff5c3, 1.25, .83);
      });
    }
    for (int i = 0; i < 4; i++) {
      var pat = Path()..moveTo(-80, 290);
      for (int x = -75; x < 635; x += 3) {
        pat.lineTo(
          x * 1.0,
          184 +
              14.0 * i +
              25 * cos(x * .016 + i) +
              sin(x * .05) * 6 +
              rand(rng, -3, 3),
        );
      }
      pat
        ..lineTo(640, 320)
        ..lineTo(-80, 320)
        ..close();
      path(
        pat,
        grad(0, 150 + i * 17, 0, 266, [
          blend(0x357b88, 0x073944, i / 3),
          0x9fc9ac,
        ]),
      );
    }
  }

  void vapour() {
    for (int i = 0; i < 6; i++) {
      clouds(
        ((t * (2 + i * .6) + 162 * i) % 900) - 155,
        [55, 136, 166, 108, 39, 151][i] * 1.0,
        .5 + i * .15,
        0xfff5d7,
      );
    }
    for (int j = 0; j < 4; j++) {
      double x = ((t * 21 + 24 * j) % 804) - 120,
          y = 93 + j * 11 + 22 * cos(x * .014 + j * .38),
          wing = sin(t * 5 + j);
      place(x, y, .73 + j * .12, .21 * cos(x * .015), () {
        final wings = Path()
          ..moveTo(-12, wing * 7)
          ..quadraticBezierTo(-6, -4, 0, 1)
          ..quadraticBezierTo(6, -6, 12, wing * 7)
          ..quadraticBezierTo(6, -3, 0, 4)
          ..close();
        path(wings, 0x153c50);
      });
    }
  }

  void pine(double x, double y, double h, int k, Random r) {
    place(x, y, h / 75, 0, () {
      line(0, 0, 0, -72, k, 2);
      for (int j = 0; j < 11; j++) {
        double w = 2 + j * 1.06, v = -74 + j * 5.9;
        for (int side in [-1, 1]) {
          final pat = Path()
            ..moveTo(0, v)
            ..quadraticBezierTo(
              w * .52 * side,
              v + 9,
              w * side,
              v + rand(r, 7, 14),
            )
            ..lineTo(w * side * .48, v + 12)
            ..lineTo(w * side * .7, v + 15)
            ..lineTo(0, v + 14)
            ..close();
          path(pat, k);
          path(pat, side > 0 ? 0xffda70 : 0x021d29, .78, .35);
        }
      }
    });
  }

  void grove(double x, double y, double r, Random rng) {
    for (int i = 0; i < 70; i++) {
      final a = rand(rng, 0, tau),
          l = r * sqrt(rng.nextDouble()),
          dx = l * cos(a),
          dy = l * sin(a);
      double sz = rand(rng, r * .07, r * .24);
      dot(
        x + dx,
        y + dy,
        sz,
        blend(
          0x821d23,
          0xffb221,
          clamp(.38 - dy / r * .53 + rand(rng, -.17, .18)),
        ),
      );
      dot(x + dx + 1, y + dy - sz * .57, sz * .4, 0xffdb60, .65);
    }
  }

  void bridge() {
    rect(
      -80,
      252,
      710,
      240,
      grad(0, 244, 0, 409, [0xffdb80, 0x5eaf99, 0x087384, 0x084055]),
    );
    final r = Random(365);
    for (int i = 0; i < 500; i++) {
      double x = rand(r, 0, 540), y = rand(r, 255, 433);
      line(
        x,
        y,
        x + rand(r, 2, 19),
        y,
        i.isEven ? 0xf7ebaa : 0x092f40,
        rand(r, .41, 1.6),
        .3,
      );
    }
    mirror(() {
      path(
        'M -80 170 Q 129 169 213 244 Q 266 267 181 267 L -80 309 Z',
        grad(0, 177, 0, 290, [0x1d5762, 0x689375, 0x133c40]),
      );
      for (int i = 0; i < 78; i++) {
        final x = rand(r, -34, 215);
        pine(
          x,
          189 + pow(x * .042, 2).toDouble(),
          rand(r, 19, 69) * (1 - x / 325),
          blend(0x0b3845, 0x387365, r.nextDouble()),
          r,
        );
      }
    });
    const arch =
        'M 66 300 L 66 245 Q 270 164 474 245 L 474 300 L 341 300 C 336 262 304 235 270 224 C 236 235 204 262 199 300 Z';
    path(arch, 0x713833, 12);
    path(arch, grad(0, 204, 0, 301, [0xffdd87, 0xc37a32, 0x5f3430]));
    mask(d(arch), () {
      for (int j = 0; j < 13; j++) {
        for (int i = 0; i < 28; i++) {
          double x = 61.0 + i * 16 + 8 * (j % 2), y = 197 + 8.0 * j;
          rect(x, y, 15.4, 7.5, r.nextBool() ? 0x603233 : 0xffffa0, .19);
          rule(x, y, 16, 8, 0x693732, .47, .45);
        }
      }
    });
    mirror(() {
      const arc = 'M 184 302 C 197 248 234 222 270 213';
      path(arc, 0x6b3830, 11);
      path(arc, 0xfec775, 9);
      final m = d(arc).computeMetrics().first;
      for (double i = 1; i < m.length; i += 7) {
        final pt = m.getTangentForOffset(i)!;
        place(pt.position.dx, pt.position.dy, 1, -pt.angle, () {
          line(0, -5, 0, 5, 0x813e24, .85);
        });
      }
      for (int i = 0; i < 5; i++) {
        double x = 117 + 15.0 * i,
            y = 221 + pow((x - 270) * .035, 2).toDouble();
        oval(x, y, 4.5, 8, 0x533330);
        oval(x, y, 5.5, 9, 0xffca71, 1);
      }
    });
    for (int j = 0; j < 3; j++) {
      var pat = Path()
        ..moveTo(66, 245 - j * 4)
        ..quadraticBezierTo(270, 164 - j * 4, 474, 245 - j * 4);
      path(pat, j == 1 ? 0x812c1c : 0xffdb81, 3.8);
    }
    for (int j = -14; j <= 14; j++) {
      final x = 270 + j * 12.0, y = 204 + 41 * j * j / 289;
      line(x, y - 1, x, y - 13, 0x713627, 3);
      dot(x, y - 14, 2.4, 0xffd078);
    }
    mirror(() {
      const bank =
          'M -80 168 Q 92 179 159 245 L 207 289 L 183 306 L 227 310 Q 179 330 -80 346 Z';
      path(bank, grad(43, 182, 144, 313, [0x143e40, 0x062b33, 0x57836b]));
      for (int j = 0; j < 780; j++) {
        double x = rand(r, 0, 189), y = rand(r, 180 + .58 * x, 300 + .12 * x);
        if (y < 193 + .33 * x + .001 * x * x) continue;
        final k = j % 2 == 0 ? 0xced766 : 0x0e303c;
        path(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 2, y - 1, x + 6, y + 2),
          k,
          .85,
          .45,
        );
      }
      for (int j = 0; j < 44; j++) {
        double x = rand(r, 0, 213),
            y = 296 + rand(r, -3, 24) + 13 * cos(x * .06);
        final width = rand(r, 6, 25), h = rand(r, 3, 12);
        oval(x, y + h, width * 1.29, 2.65, 0x123938, 0, .59);
        line(x - width, y + h, x + width, y + h, 0xffdb84, .8, .61);
        oval(
          x,
          y,
          width,
          h,
          grad(x, y - 9, x + 3, y + 9, [0xe1b361, 0x284a44, 0x092b37]),
        );
      }
      for (int j = 0; j < 12; j++) {
        double x = rand(r, -8, 170);
        grove(x, 254 + .21 * x + rand(r, -12, 10), rand(r, 11, 23), r);
      }
    });
  }

  void current() {
    for (int j = 0; j < 95; j++) {
      final y = 261 + (j * 79 % 142) + 2 * sin(t + j * 5),
          x = 266 + (6 + y * .081) * sin(j * 49) + 12 * sin(t * .8 + j);
      line(
        x,
        y,
        x + 13 + 9 * cos(t + j),
        y,
        0xffeda1,
        1 + .64 * sin(t + j),
        .35 + .3 * cos(1.6 * t + j),
      );
    }
  }

  void planeTree(double x, double y, double z, Random r) {
    place(x, y, z, 0, () {
      const trunk =
          'M -14 0 C 12 -48 -22 -74 -6 -120 Q -8 -77 9 -54 Q 4 -96 41 -120 Q 10 -87 14 -52 Q 15 -29 5 0 Z';
      outline(
        trunk,
        grad(-14, 0, 12, 0, [0x271823, 0x502628, 0xc45b20]),
        0x271e28,
        1.1,
      );
      path('M 3 0 Q 13 -42 0 -72 M 8 -29 Q 7 -80 21 -95', 0xedac56, 1);
      for (int j = 0; j < 12; j++) {
        double x = rand(r, -46, 54), y = rand(r, -154, -95);
        final branch = Path()
          ..moveTo(4, -60)
          ..quadraticBezierTo(x * .66, -82, x, y);
        path(branch, 0x321d24, 4);
        path(branch, 0xde9443, .92);
        grove(x, y, rand(r, 19, 32), r);
      }
    });
  }

  void nearWood() {
    final r = Random(19);
    mirror(() {
      path('M -70 206 Q 24 245 58 324 Q 143 339 203 414 L -70 436 Z', 0x092e36);
      for (int j = 0; j < 18; j++) {
        double x = rand(r, -27, 108);
        pine(
          x,
          339 + x * .3,
          (173 - x) * rand(r, .4, 1.26),
          blend(0x041e2c, 0x226255, r.nextDouble()),
          r,
        );
      }
      for (int j = 0; j < 16; j++) {
        double x = rand(r, 12, 169);
        grove(x, 308 + x * .45 + rand(r, -14, 12), rand(r, 14, 33), r);
      }
    });
    planeTree(53, 311, 1.09, r);
    planeTree(475, 316, .67, r);
    for (int i = 0; i < 19; i++) {
      final x = rand(r, 415, 555);
      grove(x, 318 + (488 - x) * .3 + rand(r, -4, 17), rand(r, 11, 22), r);
    }
    for (int i = 0; i < 24; i++) {
      final x = rand(r, -20, 123);
      grove(x, 307 + .42 * x + rand(r, -8, 9), rand(r, 11, 24), r);
    }
  }

  void nightSky() {
    rect(
      -76,
      -50,
      700,
      545,
      grad(0, 0, 0, 250, [0x030e34, 0x203e73, 0x755579, 0xf49b69]),
    );
    final r = Random(732);
    for (int i = 0; i < 3200; i++) {
      final x = rand(r, -60, 638),
          y = 230 - x * .47 + rand(r, -63, 63) * r.nextDouble();
      dot(x, y, rand(r, .25, 1.3), i.isEven ? 0x809cec : 0xffd8a3, .12);
    }
    for (int i = 0; i < 510; i++) {
      dot(
        rand(r, -70, 626),
        rand(r, -44, 213),
        rand(r, .33, 1.1),
        0xffe6bd,
        rand(r, .25, .87),
      );
    }
  }

  void skyWheel() {
    place(197, 94, 1, t * .003, () {
      for (int i = 0; i < 92; i++) {
        final x = 327 * cos(i * 3.83) * sin(i * 7.5), y = 236 * sin(i * 1.76);
        if (y > 98 || x * x + y * y < 3000) continue;
        place(x, y, 1, 0, () {
          path(
            star(i % 7 == 0 ? 3.9 : 1.7, 4, .22),
            0xffe1ae,
            0,
            .67 + .24 * sin(t * .9 + i),
          );
        });
      }
    });
    final x = 202 + 19 * sin(.06 * t), y = 107 + 19 * cos(t * .051);
    sun(x, y, 47, 0xffd179);
    place(x, y, 1, 0, () {
      final r = Random(17);
      for (int j = 0; j < 95; j++) {
        double a = rand(r, 0, tau), z = rand(r, 26, 41);
        dot(cos(a) * z, sin(a) * z, rand(r, .4, 5), 0xe8a368, .13);
      }
      oval(0, 0, 52, 52, light, .78, .7);
    });
    for (int i = 0; i < 4; i++) {
      clouds(
        ((t * 2.6 + 185 * i) % 890) - 130,
        151 + 19.0 * (i % 3),
        .66 + i * .14,
        0xd3908b,
      );
    }
  }

  double crest(double x) => 298 + 22 * sin((x - 150) * .010);

  void dunes() {
    final r = Random(51);
    for (int j = 0; j < 5; j++) {
      if (j == 3) {
        for (int i = 0; i < 3; i++) {
          place(i == 0 ? 409 : 98 + i * 377.0, 234, i == 0 ? 1 : .62, 0, () {
            const rock =
                'M -70 0 L -48 -12 L -37 -14 L -32 -43 L -26 -52 L -19 -52 L -13 -62 L 15 -62 L 20 -27 L 24 -31 L 27 -52 L 35 -52 L 41 -19 L 76 0 Z';
            path(rock, grad(0, -65, 0, 0, [0x321e45, 0x643658, 0xb66863]));
            mask(d(rock), () {
              for (int j = 0; j < 36; j++) {
                final x = rand(r, -39, 38);
                line(
                  x,
                  -68,
                  x - 6,
                  -4,
                  0xec9266,
                  rand(r, .44, 3),
                  rand(r, .08, .42),
                );
              }
              path(
                'M -37 -14 L -32 -43 L -26 -52 L -19 -52 L -13 -62 L 15 -62 M 24 -31 L 27 -52 L 35 -52',
                0xffba73,
                3.3,
              );
            });
          });
        }
      }
      final y = 196 + 18.0 * j;
      Path shape = Path()..moveTo(-78, 331);
      for (int i = -77; i < 620; i += 2) {
        final h = y + 13 * sin(i * .017 + j * 2.55) + 7 * cos(i * .035 + j * 2);
        shape.lineTo(i * 1.0, h + (j < 2 ? rand(r, -1.1, 1.1) : 0));
      }
      shape
        ..lineTo(647, 420)
        ..lineTo(-90, 420)
        ..close();
      path(
        shape,
        grad(140, y - 19, 150, y + 37, [0x9d5864, 0x49355e, 0xe79869]),
      );
      path(shape, 0xffb459, j < 2 ? .46 : 1.1, .75);
      mask(shape, () {
        for (int k = 0; k < 11; k++) {
          place(0, y + k * 3.8, 1, 0, () {
            path(
              'M -60 16 Q 118 -19 220 15 Q 363 54 485 4 L 643 -17',
              0xffc069,
              .64,
              .42,
            );
          });
        }
      });
    }
    caravanserai();
    final ridge = Path()..moveTo(-75, 422);
    for (int i = -75; i <= 620; i += 2) {
      ridge.lineTo(i + 0.0, crest(i + 0.0));
    }
    ridge
      ..lineTo(630, 419)
      ..close();
    path(ridge, grad(0, 275, 0, 380, [0xffc36e, 0xdf7143, 0x802c46, 0x53213f]));
    path(ridge, 0xffdd80, 2.2);
    mask(ridge, () {
      for (int j = 0; j < 4200; j++) {
        double x = rand(r, -55, 593), y = rand(r, 279, 396);
        line(
          x,
          y,
          x + rand(r, .2, 4),
          y + .25,
          j.isEven ? 0xffcf72 : 0x993442,
          .68,
          .53,
        );
      }
    });
  }

  // Backlit plaster and blue tile. Build the inn behind the nearest dune
  // so its foundations follow the ridge throughout the camera move.
  void caravanserai() {
    const shadow = 0x291936, lit = 0xffc66c, dark = 0x1d1835;
    final r = Random(41);
    place(205, 298, 1, 0, () {
      path(
        'M -152 13 Q -99 -14 -44 -13 Q 63 -12 135 26 L 137 42 L -148 42 Z',
        grad(0, -9, 0, 24, [0x582742, 0xc26243, 0xec9749]),
      );
      // A few palms above the enclosure.
      for (final tree in [
        (-86.0, -9.0, .72),
        (-69.0, -14.0, .48),
        (75.0, -5.0, .82),
        (90.0, -4.0, 1.05),
        (109.0, 0.0, .61),
      ]) {
        place(tree.$1, tree.$2, tree.$3, rand(r, -.25, .2), () {
          const trunk = 'M -2 20 Q -6 -20 1 -43 Q -2 -21 3 20 Z';
          path(trunk, shadow);
          path('M -2 0 Q -6 -20 1 -43', lit, .7);
          for (int k = 0; k < 10; k++) {
            place(
              1,
              -42,
              (k.isEven ? -1 : 1) * rand(r, .68, 1.18),
              (k.isEven ? -1 : 1) *
                  (-.98 + .44 * (k ~/ 2) + rand(r, -.09, .09)),
              () {
                const frond =
                    'M -1 1 Q 7 -13 23 2 Q 17 -1 14 -1 L 15 1 L 11 -1 L 12 1 L 8 -1 L 9 1 L 5 0 Z';
                path(frond, shadow);
                path('M 0 0 Q 8 -10 22 1', lit, .56, .83);
              },
              1,
            );
          }
        });
      }
      path(
        'M 55 0 Q 80 -4 101 4 Q 122 10 156 23 L 93 27 Z',
        grad(0, 1, 0, 18, [0x331d39, 0xb7553c]),
      );
      for (int j = 0; j < 90; j++) {
        final x = rand(r, 73, 121), y = .28 * (x - 72);
        place(x, y + 2, rand(r, .17, .50), rand(r, -1.17, 1.17), () {
          blade(17, shadow, 0xb55c49);
        });
      }
      // Ribbed turquoise dome, with a sliver of light along its left edge.
      rect(-21, -61, 42, 28, shadow);
      const dome = 'M -23 -58 C -29 -77 -9 -79 0 -92 C 9 -79 29 -77 23 -58 Z';
      outline(
        dome,
        grad(-24, -79, 23, -66, [0xffda7f, 0x69919b, 0x275076, 0x19183d]),
        shadow,
        1,
      );
      for (int j = -3; j <= 3; j++) {
        final x = j * 7.2;
        path(
          Path()
            ..moveTo(x, -58)
            ..cubicTo(x * 1.32, -74, x * .38, -80, 0, -92),
          0xffce7e,
          .6,
          .79,
        );
      }
      path('M -23 -58 C -29 -77 -9 -79 0 -92 M -23 -58 L 23 -58', lit, 1.3);
      line(0, -92, 0, -102, lit, .87);
      for (int j = 0; j < 3; j++) {
        dot(0, -92 - j * 3.2, 2.1 - j * .55, lit);
      }
      for (int j = -3; j <= 3; j++) {
        rect(j * 5.5 - 1, -56, 2, 5, lit);
      }
      const vault = 'M -5 0 L -5 -10 Q -5 -14 0 -17 Q 5 -14 5 -10 L 5 0 Z';
      // Staggered parapets, lit reveals and cool recesses.
      mirror(() {
        path(
          'M -81 3 L -77 -25 L -59 -29 L -59 -38 L -1 -38 L -1 11 Z',
          grad(-68, -15, -3, -22, [shadow, 0x703148, shadow]),
        );
        line(-59, -38, -4, -38, lit, 1.25);
        for (int j = 0; j < 9; j++) {
          final x = -58 + j * 5.0;
          rect(x, -41, 3, 4, shadow);
          line(x, -41, x + 3, -41, lit, .71);
        }
        for (int j = 0; j < 3; j++) {
          place(-50 + j * 12, -13, 1, 0, () {
            outline(vault, dark, 0xe69256, .74);
            place(0, 0, .65, 0, () {
              path(vault, grad(0, -11, 0, 0, [0x9f4842, lit]));
            });
          });
        }
        rect(-58, -17, 51, 17, shadow);
        line(-58, -17, -7, -17, 0xd78249, 1);
        for (int j = 0; j < 2; j++) {
          place(j == 0 ? -63 : -21, j == 0 ? -7 : 1, j == 0 ? .86 : 1.12, 0, () {
            const tower =
                'M -9 5 L -6 -38 L -8 -42 L -8 -47 L 8 -47 L 8 -42 L 6 -38 L 9 5 Z';
            path(
              tower,
              grad(-8, -40, 7, -40, [0xeb9053, 0x8a4049, shadow, dark]),
            );
            path(
              'M -9 5 L -6 -38 L -8 -42 L -8 -47 L 8 -47 M -7 -41 L 7 -41',
              lit,
              .86,
            );
            for (int i = -1; i <= 1; i++) {
              rect(i * 6.0 - 1.65, -50, 3.3, 4, shadow);
              line(i * 6.0 - 1.65, -50, i * 6.0 + 1.65, -50, lit, .8);
            }
            for (int i = 0; i < 3; i++) {
              rect(-1, -35 + i * 10, 1.5, 4, i == 2 ? lit : dark);
            }
          });
        }
      }, 0);
      rect(-17, -51, 34, 54, shadow);
      rule(-16, -51, 32, 49, lit, 1.25);
      rule(-13, -47.5, 26, 48, 0x558990, 2);
      for (int j = -3; j <= 3; j++) {
        dot(j * 3.5, -48, 1, light);
      }
      place(0, 0, 2.31, 0, () {
        outline(vault, 0x863843, lit, .52);
        place(0, 0, .76, 0, () {
          path(vault, grad(0, -17, 0, 0, [0xf66124, 0xffc549, 0xfff8ba]));
        });
      });
      path(
        'M -98 -5 Q -25 -4 -9 -1 L 9 -1 Q 57 1 112 21 L 65 29 L -95 17 Z',
        grad(0, -1, 0, 14, [0x9e4641, 0xe97940]),
      );
      path(
        'M -9 -1 L 9 -1 Q 18 4 38 7 Q 8 9 2 15 L -41 13 Q -29 8 9 6 Q -9 4 -9 -1',
        grad(0, 0, 0, 13, [0xfff9ba, 0xffbf53, 0xe47443]),
      );
    });
  }

  void wind() {
    final r = Random(73);
    final light = .69 + .09 * sin(1.8 * t) + .044 * sin(4.5 * t);
    dot(
      205,
      292,
      46,
      radial(205, 292, 46, [0xffef93, 0xff963b, 0xf47b2b], [light, .25, 0]),
    );
    // Translucent ribbons lifted off the sunward face, fading at both ends.
    for (int j = 0; j < 6; j++) {
      final f = (t * (.051 + .004 * j) + j * .38) % 1.0;
      final x = mix(-152, 650, f), y = crest(x) + 9 - 6.0 * j, a = sin(pi * f);
      place(x, y, 1, .19 * cos((x - 150) * .01), () {
        final shape = Path()..moveTo(-140, 3);
        final h = 10 + 7 * sin(.85 * t + j);
        shape
          ..cubicTo(-58, -4 - h, 6, 10 + h, 139, -h)
          ..cubicTo(22, 23 + h, -77, 7 - h, -140, 3);
        path(
          shape,
          grad(
            -125,
            0,
            134,
            0,
            [0xffb853, 0xffebb3, 0xffbf67],
            null,
            [0, .28 * a, 0],
          ),
        );
        for (int k = 0; k < 21; k++) {
          final dx = rand(r, -106, 109),
              dy = rand(r, -9, 10) + h * cos(dx * .03);
          line(dx, dy, dx + rand(r, 1, 5), dy - .2, 0xffeab3, .77, a * .47);
        }
      });
    }
  }

  void sand() {
    path(
      'M -80 298 C 126 296 272 421 429 319 Q 514 269 632 310 L 626 465 L -80 466 Z',
      grad(0, 300, 0, 401, [0xefa450, 0xa54a3c, 0x401e48]),
    );
    for (int j = 0; j < 22; j++) {
      place(0, j * 3.8, 1, 0, () {
        path(
          'M -80 298 C 126 296 272 421 429 319 Q 514 269 632 310',
          0xffcb69,
          j == 0 ? 2 : .71,
          .8 - j * .03,
        );
      });
    }
    path(
      'M -70 333 C 102 305 205 399 620 324 L 620 460 L -70 460 Z',
      grad(0, 315, 0, 418, [0xc05a3e, 0x502043, 0x140f31]),
    );
    final r = Random(129);
    mirror(() {
      for (int j = 0; j < 9; j++) {
        double x = rand(r, 11, 122);
        for (int k = 0; k < 12; k++) {
          place(x, 339 + x * .28, rand(r, .42, 1.16), rand(r, -1.4, 1.4), () {
            blade(40, 0x211332, 0x923855);
            if (k.isEven) {
              line(0, 0, 0, -44, 0x18112e, 1);
              oval(0, -44, 2.4, 6, 0x191332);
              oval(0, -44, 2.4, 6, honey, .56);
            }
          });
        }
      }
    });
  }

  void cover() {
    rect(
      -12,
      -9,
      564,
      990,
      radial(270, 391, 620, [blend(enamel, gold, .33), enamel, 0x13102a]),
    );
    if (id != 1) {
      for (int i = 0; i < 10; i++) {
        for (int j = 0; j < 17; j++) {
          place(i * 62.0 + (j % 2) * 31, j * 60.0, 1, 0, () {
            path(
              'M 0 -60 Q 0 -33 31 0 Q 0 33 0 60 Q 0 33 -31 0 Q 0 -33 0 -60',
              gold,
              .72,
              .62,
            );
            path(
              'M 0 -35 Q 0 -13 19 0 Q 0 15 0 35 Q 0 15 -19 0 Q 0 -13 0 -35',
              gleam,
              .68,
              .35,
            );
            path(star(9, 8), gold, .82, .8);
            dot(0, 0, 2, gleam);
          });
        }
      }
    }
    if (id == 1) {
      place(270, 460, 1, 0, () {
        for (int i = 0; i < 48; i++) {
          place(0, 0, 1, tau * i / 48, () {
            path(
              'M 0 -179 Q 20 -218 0 -263 Q -20 -218 0 -179',
              honey,
              .85,
              .78,
            );
            path('M 0 -249 L 0 -237 M 0 -196 L 0 -209', gleam, .82);
            path('M 0 -263 Q 85 -327 0 -426 Q -85 -327 0 -263', gold, .88, .44);
            place(0, -220, 1, 0, () {
              path(star(7, 6, .36), gold);
            });
            place(0, -332, 1, 0, () {
              path(star(12, 8, .4), gleam, .84);
            });
          });
        }
        for (double r in [196, 203, 232, 255, 265, 270, 404, 413]) {
          oval(0, 0, r, r, gilt(-r, -r, r, r), 1.42);
        }
      });
    }
    for (double d in [13, 18, 27]) {
      rule(
        d,
        d,
        540 - 2 * d,
        960 - 2 * d,
        gilt(0, 0, 540, 960),
        d == 18 ? 3 : 1,
      );
    }
    place(270, 460, 1, 0, () {
      for (int i = 0; i < 16; i++) {
        place(0, 0, 1, tau * i / 16, () {
          outline(
            'M -26 -118 Q -34 -158 0 -191 Q 34 -158 26 -118 Z',
            enamel,
            gilt(0, -118, 0, -191),
            2,
          );
          path(
            'M -15 -133 Q -17 -153 0 -178 Q 17 -153 15 -133 Q 0 -145 -15 -133',
            gleam,
            1,
          );
          place(0, -152, .75, 0, () {
            if (id == 0) {
              maple(16);
            } else if (id == 1) {
              jewel(16);
            } else {
              floret(16);
            }
          });
        });
      }
      outline(star(142, 16, .88), gilt(-112, -120, 158, 126), gold, 3);
      outline(star(134, 16, .83), enamel, gleam, 2);
      oval(0, 0, 103, 103, gold, 1.4);
      oval(0, 0, 97, 97, gleam, .68);
      write(
        title,
        0,
        -21,
        32,
        159,
        arabicScript(title) ? 'Am' : 'Ai',
        gleam,
        1,
        rtl: arabicScript(title),
      );
      write(
        labels.range(passage.first, passage.last),
        0,
        23,
        21,
        152,
        'Am',
        gleam,
        1,
      );
      place(0, 62, 1, 0, () {
        jewel(10);
      });
    });
  }

  void opening() {
    if (t >= 3.16) return;
    double f = e(.36, 3.15);
    if (id == 0) {
      for (int i in [-1, 1]) {
        group(() {
          final x = i * 279 * f;
          c.translate(x, 0);
          rect(
            261,
            0,
            18,
            960,
            grad(
              261,
              0,
              279,
              0,
              [0x130610, 0x211427, 0x130610],
              null,
              [0, .38, 0],
            ),
          );
          c.clipRect(box(i < 0 ? -10 : 270, -3, 280, 968));
          layer('cover');
          line(270, 0, 270, 362, gold, 1.3);
          line(270, 558, 270, 960, gold, 1.3);
        });
      }
    } else if (id == 1) {
      final r = 587 * f;
      final shape = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box(-2, -2, 544, 964))
        ..addOval(Rect.fromCircle(center: p(270, 460), radius: r));
      mask(shape, () {
        layer('cover');
        if (r > 1) {
          place(270, 460, 1, t * .23, () {
            oval(0, 0, r + 14, r + 14, enamel, 28);
            for (double d in [1, 5, 23, 28]) {
              oval(0, 0, r + d, r + d, gilt(-r, -r, r, r), 1.6);
            }
            final n = max(16, (r * .27).round());
            for (int i = 0; i < n; i++) {
              place(0, 0, 1, tau * i / n, () {
                place(0, -r - 14, min(.86, r / 112), 0, () {
                  jewel(10);
                });
              });
            }
          });
        }
      });
    } else {
      double y = 1008 * f;
      place(0, y, 1, 0, () {
        layer('cover');
        rect(
          -6,
          -12,
          552,
          43,
          grad(0, -12, 0, 31, [
            0x561434,
            0xffcd77,
            0xee7558,
            0x681134,
            0x340f29,
          ]),
        );
        for (int i = 0; i < 14; i++) {
          place(13 + 39.0 * i, 7, 1, 0, () {
            floret(12);
          });
        }
      });
    }
  }
}
