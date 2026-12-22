part of 'm9.dart';

extension M9Land on M9Stage {
  void tree(
    double x,
    double y,
    double h,
    int dark,
    int hi, {
    double wide = .3,
    int seed = 1,
    bool fruit = false,
  }) {
    final rng = Random(seed);
    place(x, y, h / 100, 0, () {
      path('M -5 0 Q -1 -32 -6 -62 L 3 -60 Q 1 -22 5 0', 0x563031);
      line(-3, -1, -2, -61, 0xd69a56, 1.2);
      for (int i = 0; i < 7; i++) {
        final a = i * tau / 7;
        line(0, -12, 40 * wide * cos(a), -56 + sin(a) * 24, 0x673532, 2);
      }
      oval(0, -58, wide * 91, 40, dark);
      for (int j = 0; j < 59; j++) {
        final angle = j * 2.4, l = sqrt(j / 59);
        double a = cos(angle) * l * wide * 81, b = -59 + sin(angle) * l * 32;
        oval(
          a,
          b,
          wide * rand(rng, 20, 38),
          rand(rng, 8, 15),
          radial(a - 6 * wide, b - 6, 17, [
            blend(dark, hi, rand(rng, .34, 1)),
            dark,
          ]),
        );
        for (int i = 0; i < 8; i++) {
          final dx = a + rand(rng, -16, 16) * wide, dy = b + rand(rng, -10, 6);
          line(dx, dy, dx + 2, dy - 3, hi, 1.4, rand(rng, .4, .99));
        }
        if (fruit && j % 3 == 0) {
          dot(a, b, 4, 0xba2e1c);
          dot(a - 1, b - 1, 2, honey);
        }
      }
    });
  }

  void spire(double x, double y, double h, int dark, int hi) {
    place(x, y, h / 100, 0, () {
      path('M -2 0 L 2 0 L 2 -25 L -2 -25 Z', dark);
      const shape = 'M 0 -100 Q 27 -7 0 -10 Q -23 -11 0 -100';
      outline(shape, grad(-10, 0, 9, 0, [hi, dark, dark]), dark, .8);
      final r = Random(63);
      for (int j = 0; j < 65; j++) {
        final b = rand(r, -89, -17), a = rand(r, -8, 8) * sin((b + 100) * .026);
        line(a, b, a - 1, b - 4, hi, rand(r, .6, 1.5), rand(r, .21, .88));
      }
    });
  }

  void stipple(Path f, int k, int n, int seed, {bool lines = false}) {
    final r = Random(seed), a = f.getBounds();
    mask(f, () {
      for (int j = 0; j < n; j++) {
        double x = rand(r, a.left, a.right), y = rand(r, a.top, a.bottom);
        line(
          x,
          y,
          x + rand(r, 1, lines ? 29 : 4),
          y + rand(r, -1, .3),
          j % 3 == 0 ? light : k,
          rand(r, .22, 1.5),
          rand(r, .08, .32),
        );
      }
    });
  }

  void boulder(double x, double y, double size, int k, int seed) {
    final r = Random(seed);
    place(x, y, size, rand(r, -.24, .24), () {
      double peak = rand(r, -5, 5);
      final edge = Path()
        ..moveTo(-11, 0)
        ..lineTo(-9, -5)
        ..lineTo(peak - 3, -10)
        ..lineTo(peak + 3, -10.7)
        ..lineTo(9, -7)
        ..lineTo(12, -1)
        ..lineTo(6, 1)
        ..close();
      path(
        edge,
        grad(-4, -11, 6, 1, [blend(k, light, .41), k, blend(k, 0x30142c, .37)]),
      );
      path(
        Path()
          ..moveTo(peak - 3, -10)
          ..lineTo(peak + 3, -10.7)
          ..lineTo(8, -7)
          ..lineTo(peak, -6)
          ..lineTo(-9, -5)
          ..close(),
        0xffca88,
        0,
        .57,
      );
      path(
        Path()
          ..moveTo(peak + 1, -6)
          ..lineTo(7, -7)
          ..lineTo(12, -1)
          ..lineTo(4, 1)
          ..close(),
        0x351838,
        0,
        .4,
      );
      line(-9, -5, peak - 3, -10, light, .51, .85);
      for (int j = 0; j < 10; j++) {
        double a = rand(r, -7, 7), b = rand(r, -6, 0);
        line(a, b, a + 1, b - 1, 0x381735, .52, .37);
      }
    });
  }

  void arafah() {
    final r = Random(91);
    rect(
      0,
      278,
      540,
      165,
      grad(0, 280, 0, 419, [0xeea45d, 0xffdd97, 0xd6894c, 0x853f31]),
    );
    for (int j = 0; j < 5; j++) {
      final y = 280 + j * 7.0;
      for (double x = 18; x < 533; x += 8 + j * 3) {
        place(
          x + rand(r, -3, 3),
          y + 3 * sin(x * .042) + rand(r, -1, 1),
          .34 + .15 * j,
          0,
          () {
            oval(2, 6, 11, 3, 0x822e36, 0, .44);
            path('M -10 0 L 0 -8 L 10 0 L 9 7 L -9 7 Z', 0xfffee3);
            path('M 0 -8 L 10 0 L 9 7 L 3 7 L 4 1 Z', 0xc79086);
            line(-10, 0, 10, 0, 0xbd6d56, .53);
            line(0, -8, 0, -10, bronze, .8);
          },
        );
      }
    }
    for (int i = 0; i < 74; i++) {
      double x = rand(r, 52, 490);
      tree(
        x,
        301 + sin(x * .04) * 7 + rand(r, -4, 8),
        rand(r, 7, 14),
        0x573746,
        0xb69545,
        wide: .6,
        seed: i,
      );
    }
    const hill =
        'M 105 344 L 136 318 L 167 310 L 196 289 L 215 283 L 234 263 L 266 246 L 271 233 L 305 230 L 351 265 L 377 288 L 411 301 L 472 345 Z';
    path(hill, 0x844336);
    stipple(d(hill), 0x2c1935, 740, 33);
    for (int i = 0; i < 24; i++) {
      double y = 235 + i * 4.36;
      for (
        double x = 286 - i * 6.96 - 19 * sin(i * .27);
        x < 302 + i * 6.7 + 12 * sin(i * .83);
        x += rand(r, 6, 16)
      ) {
        double k = (x - 282) * .009 + sin(x * .12 + y * .06) * .21;
        boulder(
          x,
          y + rand(r, -3, 4),
          rand(r, .33, 1.45),
          blend(0xd46e39, 0x452139, clamp(.42 + k)),
          i,
        );
      }
    }
    for (int i = 0; i < 38; i++) {
      final x = 282 + 17 * sin(i * .15) + i * 1.26, y = 237 + i * 2.61;
      line(x - 4, y, x + 6, y - 1, 0x703731, 3.3);
      line(x - 4, y - 1, x + 5, y - 1.6, 0xffdfab, 1.57);
    }
    rect(282, 197, 10, 35, 0xfff7da);
    rect(289, 197, 4, 35, 0xc6886b);
    rect(280, 196, 14, 2, 0xfffcdc);
    rect(279, 229, 16, 4, 0xfff5d6);
    const plain =
        'M 0 308 Q 170 356 272 338 Q 385 317 540 325 L 540 429 L 0 429 Z';
    path(plain, grad(0, 325, 0, 411, [0xeb985e, 0xffda91, 0xda6c38]));
    stipple(d(plain), 0x823236, 700, 55, lines: true);
    for (int i = 0; i < 90; i++) {
      double x = rand(r, 51, 470), y = rand(r, 342, 393);
      oval(x, y, rand(r, 1, 9), .8, 0x843325, 0, .6);
    }
  }

  void desert() {
    final r = Random(32);
    for (int i = 0; i < 78; i++) {
      final x = rand(r, 37, 490);
      double y = 406 - 36 * pow((x - 270).abs() / 210, 2) + rand(r, -5, 24);
      boulder(x, y, rand(r, .64, 2.11), 0x7e3630, i);
    }
    for (int i = 0; i < 32; i++) {
      double x = rand(r, 103, 433);
      for (int j = -3; j < 4; j++) {
        leaf(
          x,
          413,
          rand(r, 12, 33),
          j * .39,
          green: 0x4a3025,
          tip: 0xaaa750,
          width: .53,
        );
      }
    }
  }

  void sand() {
    for (double x in [121.0, 152.0, 181.0, 365.0, 415.0]) {
      place(x, 406, 1, .08 * sin(t + x), () {
        path('M 0 0 Q -5 -29 7 -42', 0x54572a, 1.6);
        leaf(-1, -14, 20, -.95, pale: true);
        leaf(1, -24, 19, .7);
        bloom(7, -42, 7 + 3 * sin(x), x, open: e(2, 7));
      });
    }
  }

  void pool() {
    for (int i = 0; i < 62; i++) {
      double x = 90 + i * 6.0;
      spire(
        x,
        295,
        10 + (1 + sin(i * .24)) * 8 + (x - 270).abs() * .25,
        0x0f2848,
        0x327281,
      );
    }
    rect(
      0,
      293,
      540,
      156,
      grad(0, 293, 0, 409, [0x52939d, 0x145b76, 0x102e57]),
    );
    path(
      'M 80 290 Q 157 285 255 294 L 179 299 L 227 304 L 134 310 L 80 315 Z M 480 281 Q 400 294 299 293 L 352 301 L 311 317 L 456 319 Z',
      0x123057,
      0,
      .91,
    );
    oval(
      269,
      328,
      59,
      76,
      radial(269, 326, 68, [0xfff9b3, 0x50decc, 0x28368f], [.78, .48, 0]),
    );
    stipple(
      d('M 68 293 L 465 293 L 465 435 L 68 435 Z'),
      0x053048,
      480,
      39,
      lines: true,
    );
  }

  void ripples() {
    final r = Random(122);
    for (int i = 0; i < 100; i++) {
      final y = rand(r, 295, 414);
      final a = i * .73 + t * (.55 + i % 3 * .19);
      final x = 270 + rand(r, -17, 17) + sin(a) * 5;
      final w = rand(r, .7, 17) * (1 + .48 * sin(a + 3));
      line(
        x - w,
        y + sin(a),
        x + w,
        y + sin(a),
        i.isEven ? light : 0xc4ffeb,
        rand(r, .54, 1.75),
        .55 + .37 * cos(a),
      );
    }
  }

  List<String> get twigs => const [
    'M 112 354 C 139 325 157 294 149 242 Q 139 213 162 171',
    'M 151 279 Q 161 242 192 227 Q 215 218 216 195',
    'M 148 255 Q 126 242 115 218',
    'M 149 211 Q 206 175 215 149',
    'M 424 369 C 411 331 381 310 393 272 Q 414 216 362 178',
    'M 390 294 C 349 262 367 230 329 216',
    'M 394 269 Q 398 249 431 237',
    'M 391 208 Q 378 179 346 171',
  ];

  void almond() {
    final r = Random(209);
    for (int j = 0; j < twigs.length; j++) {
      final branch = d(twigs[j]), m = branch.computeMetrics().first;
      for (int i = 0; i < 80; i++) {
        final pt = m.getTangentForOffset(i / 80 * m.length)!;
        final end = m.getTangentForOffset((i + 1) / 80 * m.length)!;
        final w = (1 - i / 81) * (j % 4 == 0 ? 19 : 8);
        c.drawLine(pt.position, end.position, brush(0x2c1d37, w + 1));
        c.drawLine(
          pt.position - p(w * .32, 0),
          end.position - p(w * .32, 0),
          brush(0xa36455, w * .23),
        );
        if (i > 25 && i % 4 == 0) {
          final pos = pt.position;
          double dx = rand(r, -21, 21), dy = rand(r, -17, 1);
          line(pos.dx, pos.dy, pos.dx + dx, pos.dy + dy, 0x4a2746, 1.32);
          leaf(pos.dx + dx, pos.dy + dy, 14, rand(r, -1.5, 1.5));
          bloom(pos.dx + dx, pos.dy + dy, rand(r, 3.3, 8.7), dx);
        }
      }
    }
    for (int i = 0; i < 70; i++) {
      final x = rand(r, 106, 433);
      double y = 406 - .0027 * (x - 270) * (x - 270) + rand(r, -4, 24);
      boulder(x, y, rand(r, .74, 1.64), 0x173452, i);
      leaf(x, y, rand(r, 13, 48), rand(r, -.7, .7), width: .38);
    }
  }

  void blossoms() {
    for (int i = 0; i < twigs.length; i++) {
      final m = d(twigs[i]).computeMetrics().first;
      final pos = m.getTangentForOffset(m.length * .92)!.position;
      bloom(
        pos.dx,
        pos.dy,
        10,
        i + .1 * sin(t + i),
        open: e(3 + i * .22, 6 + i * .22),
      );
    }
  }

  void hills() {
    final r = Random(35);
    for (int j = 0; j < 5; j++) {
      final y = 214 + j * 29.0;
      final f = Path()
        ..moveTo(0, 455)
        ..lineTo(0, y);
      for (double x = 0; x < 550; x += 4) {
        f.lineTo(x, y + 21 * sin(.014 * x + j * 2.3) + .8 * sin(x));
      }
      f
        ..lineTo(550, 455)
        ..close();
      int k = [0xd39559, 0xbe873b, 0x8a9948, 0x58744a, 0x29564b][j];
      path(f, grad(0, y - 17, 0, y + 45, [blend(k, light, .33), k]));
      mask(f, () {
        for (int i = 0; i < 62; i++) {
          double x = i * 9.0, h = y + 20 * sin(.014 * x + j * 2.3);
          path(
            Path()
              ..moveTo(x, h)
              ..quadraticBezierTo(x - 6, h + 20, x + rand(r, -81, 82), h + 60),
            i % 3 == 0 ? 0xffdf86 : 0x283644,
            rand(r, .54, 3),
            .28,
          );
        }
      });
      stipple(f, 0x411d29, 740, j);
    }
    for (int j = 0; j < 35; j++) {
      double x = rand(r, 62, 470);
      tree(
        x,
        243 + 24 * sin(x * .03) + rand(r, -10, 10),
        rand(r, 11, 35),
        0x1f3540,
        0xabab49,
        seed: j,
        wide: .54,
      );
    }
    final y = travel ? 248.0 : 296.0;
    final road = Path()
      ..moveTo(341, y)
      ..cubicTo(330, y + 18, 136, 266, 140, 320)
      ..cubicTo(137, 357, 382, 341, 219, 423)
      ..lineTo(342, 425)
      ..cubicTo(429, 320, 182, 351, 174, 318)
      ..cubicTo(173, 294, 357, y + 38, 354, y)
      ..close();
    outline(
      road,
      grad(0, 255, 0, 418, [0xffecbd, 0xf4c888, 0xe3955e]),
      0x8b532e,
      1.14,
    );
    stipple(road, 0x833731, 1491, 824);
    for (int j = 0; j < 22; j++) {
      double x = rand(r, 46, 449);
      if (x > 117 && x < 373) continue;
      tree(
        x,
        rand(r, 312, 376),
        rand(r, 30, 78),
        0x12343c,
        0xa2b148,
        seed: j,
        wide: .55,
      );
    }
    for (int i = 0; i < 5; i++) {
      spire(102.0 + i * 19, 308.0 - i * 7, 86 - i * 7.0, 0x13323b, 0x689664);
    }
    place(345, y, travel ? .49 : 1, 0, house);
  }

  void house() {
    spire(-61, 0, 122, 0x23313a, 0x568a58);
    spire(45, 2, 110, 0x162c38, 0x689455);
    rect(-49, -86, 88, 84, grad(-48, -72, 33, -9, [0xffdd96, 0xd78448]));
    path('M 39 -86 L 65 -70 L 65 0 L 39 -2 Z', 0x803b30);
    rect(-56, -92, 100, 10, 0x933433);
    rect(-57, -94, 102, 4, honey);
    for (int i = -52; i < 42; i += 6) {
      rect(i.toDouble(), -87, 3, 7, 0x69282a);
    }
    for (double x in [-33.0, -4.0, 24.0]) {
      rect(x - 8, -71, 16, 22, 0x25474d);
      rect(x - 6, -69, 12, 18, 0xffbc5c);
      for (int k = -2; k <= 2; k++) {
        line(x - 6, -60 + k * 3, x + 6, -60 + k * 3, 0x723422, 1.4);
      }
      line(x, -70, x, -51, 0x532b26, 2.4);
      rect(x - 11, -51, 22, 3, 0x512932);
    }
    rect(-21, -45, 42, 47, 0x126068);
    rule(-18, -42, 36, 42, light, .88);
    const door = 'M -14 0 L -14 -25 Q -14 -32 0 -39 Q 14 -32 14 -25 L 14 0 Z';
    outline(door, grad(0, -41, 0, 0, [0xff9a23, 0xffffc8]), 0x452035, 2);
    rect(-24, -2, 48, 4, 0x5e3431);
    rect(-26, 2, 52, 4, 0xdf8750);
    for (int i = -2; i <= 2; i += 4) {
      tree(
        17.0 * i,
        4,
        41,
        0x274337,
        0xc5bc57,
        wide: .34,
        seed: i.abs(),
        fruit: true,
      );
    }
  }

  void hearth() {
    place(345, travel ? 248 : 296, travel ? .49 : 1, 0, () {
      dot(
        0,
        -11,
        37,
        radial(0, -11, 37, [0xffef69, 0xffb449], [.35 + .22 * sin(t * .82), 0]),
      );
    });
  }

  void verge() {
    final r = Random(385);
    for (int j = 0; j < 48; j++) {
      final x = rand(r, 65, 457);
      if (x > 200 && x < 353) continue;
      tree(
        x,
        rand(r, 398, 441),
        rand(r, 36, 74),
        0x102f37,
        0x729c4f,
        wide: .67,
        seed: j,
      );
    }
  }

  void wildFlowers() {
    for (int j = 0; j < 15; j++) {
      double x = j < 9 ? 124 + j * 10.0 : 258 + j * 11.0;
      place(x, 416, 1, sin(t + j * .5) * .11, () {
        double h = 45 + 17 * sin(j * 5);
        line(0, 0, 0, -h, 0xb3b964, 1);
        leaf(0, -19, 24, -.89, pale: true);
        bloom(
          0,
          -h,
          8 + 3 * cos(j * 45),
          j * 1.6,
          open: e(1 + j * .22, 4 + j * .21),
          second: j % 3 == 0,
        );
      });
    }
  }

  void meadow() {
    final r = Random(694);
    for (int j = 0; j < 5; j++) {
      final y = 242 + j * 24.0;
      final f = Path()..moveTo(-2, 443);
      for (double x = -2; x <= 544; x += 3) {
        f.lineTo(
          x,
          y +
              27 * sin(x * .014 + j * 2.0) -
              .00063 * pow(x - 270, 2) +
              rand(r, -1, 1),
        );
      }
      f
        ..lineTo(548, 443)
        ..close();
      int k = [0xd2a338, 0x839d41, 0x5e973a, 0x2c7b48, 0x18563d][j];
      path(f, grad(0, y - 17, 0, y + 37, [blend(k, light, .39), k]));
      stipple(f, 0x203643, 1059, j, lines: true);
    }
    const stream =
        'M 267 236 C 357 245 160 263 271 270 C 382 275 368 295 289 306 Q 118 326 238 368 L 302 359 C 147 330 315 320 354 303 C 428 261 229 275 253 259 Q 335 236 267 236';
    path(stream, grad(0, 247, 0, 361, [light, 0xfffbb2, 0x75c7ad, 0x428c82]));
    for (int j = 0; j < 42; j++) {
      double x = rand(r, 98, 438);
      if (x > 185 && x < 366) continue;
      tree(
        x,
        327 + 24 * sin(j * .4),
        rand(r, 18, 48),
        0x235344,
        0xabbf4a,
        wide: .55,
        seed: j,
      );
    }
  }

  void river() {
    for (int j = 0; j < 11; j++) {
      final y = 282.0 + j * 1.5, x = 332 + 8 * cos(t + j * 1.6);
      line(x - 5, y, x + 6, y, 0xfff9ca, .95, .88);
    }
  }

  void portal() {
    mirror(() {
      rect(
        66,
        72,
        52,
        380,
        grad(64, 0, 119, 0, [0x59593c, 0xc07a35, 0xffdd7f, 0xefac47, 0x794227]),
      );
      rect(85, 104, 19, 255, 0x206053);
      for (double y = 150; y < 355; y += 21) {
        place(94, y, 1, 0, () {
          outline(star(11, 6), 0x579258, light, .8);
          path(star(6, 6), light);
        });
      }
      for (double y in [136.0, 332.0, 344.0, 359.0]) {
        rect(56, y, 71, 11, gilt(55, 0, 130, 0));
        line(56, y, 127, y, bronze, 1.6);
      }
    });
    path(
      'M 45 340 Q 178 389 253 360 Q 366 323 512 360 L 512 440 L 45 440',
      grad(0, 341, 0, 411, [0xcfbd4e, 0x598930, 0x12462a]),
    );
    final r = Random(845);
    for (int i = 0; i < 516; i++) {
      double x = rand(r, 82, 466), y = rand(r, 377, 425);
      leaf(x, y, rand(r, 12, 36), rand(r, -1, 1), width: .31, pale: i.isEven);
      if (i % 6 == 0) {
        bloom(x, y - 19, rand(r, 3, 8), i * 2.0, second: i % 4 == 0);
      }
    }
  }

  void sapling() {
    final g = e(2, 8);
    place(319, 380, 1, .04 * sin(t), () {
      c.scale(1, .26 + .74 * g);
      const trunk =
          'M 0 0 C -17 -48 9 -109 -19 -175 M -6 -54 Q -14 -97 -61 -110 M -6 -88 Q 24 -97 42 -135 M -9 -114 Q -37 -119 -52 -149';
      path(trunk, 0x57341e, 4.3);
      path(trunk, 0xcb892c, 1.45);
      int j = 0;
      for (final m in d(trunk).computeMetrics()) {
        for (double a = .28; a <= 1; a += .18) {
          double b = a > .96 ? 1 : a;
          final p = m.getTangentForOffset(m.length * b)!;
          leaf(
            p.position.dx,
            p.position.dy,
            (21 + 8 * sin(j * 6.7)) * e(.02, .8 + .2 * a, g),
            p.vector.direction + pi / 2 + (j.isEven ? 1 : -1) * .84,
            pale: j % 3 != 0,
            width: 1.4,
          );
          j++;
        }
      }
    });
    for (double x in [148.0, 179.0, 391.0]) {
      place(x, 415, 1, .12 * sin(t * .9 + x), () {
        final y = x == 179 ? -58.0 : -92.0;
        line(0, 0, 0, y, 0x437432, 4);
        leaf(0, -21, 41, 1, width: 1.27);
        leaf(0, -35, 39, -.84, pale: true, width: 1.3);
        bloom(0, y, 22, x, open: e(3, 7));
      });
    }
  }
}
