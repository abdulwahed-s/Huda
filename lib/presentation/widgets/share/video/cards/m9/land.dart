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
}
