part of 'm7.dart';

extension M7Opening on M7Stage {
  List<int> get brass => const [
    0x682a1a,
    0xdb8734,
    0xffdc79,
    0xb9611f,
    0xffdf86,
    0x873e20,
  ];

  void band() {
    final muted = night ? gold : enamel;
    final shade = grad(0, 0, 0, 111, [enamel, night ? sheet[2] : sheet[1]]);
    rect(0, 0, 540, 87, shade);
    for (int i = 0; i < 12; i++) {
      place(i * 45.0 + 22.5, 21, 1, 0, () {
        path(
          'M -23 0 L -12 0 Q -12 28 0 44 Q 12 28 12 0 L 23 0 M 0 44 Q -16 53 -22 59 M 0 44 Q 16 53 22 59',
          gold,
          1.15,
        );
        path(star(16, 8, .62), gold, 1.21);
        place(0, 56, 1, 0, () {
          path(star(10, 8), muted);
          dot(0, 0, 2.7, gleam);
        });
      });
    }
    rect(0, 81, 540, 3, gilt(0, 0, 515, 0));
    line(0, 88, 540, 88, gold, 1.4);
    mirror(() {
      for (int j = 0; j < 7; j++) {
        double x = 18 + j * 35.0;
        double y = 102 + 10 * cos(j * .61);
        path(
          Path()
            ..moveTo(x - 8, 84)
            ..quadraticBezierTo(x - 7, y, x, y + 4)
            ..quadraticBezierTo(x + 7, y, x + 8, 84),
          gold,
          .93,
        );
        dot(x, y + 4, 2.2, gold);
      }
    });
    if (id != 1 && id != 3) {
      place(270, 86, 1, 0, () {
        outline(star(33, 8, .79), enamel, gilt(-26, -27, 16, 30), 2.8);
        bloom(0, 0, 21, .2);
      });
    }
  }

  void mirrorTopAndBottom(double q) {
    if (q <= 0) return;
    place(0, -146 * (1 - q), 1, 0, () => layer('band'));
    place(0, 960 + 146 * (1 - q), 1, 0, () => layer('band'), -1);
  }

  void tag(String text, double x, double y, double angle, {double z = 1}) {
    place(x, y, z, angle, () {
      final shape = d(
        'M 0 0 L 24 -26 L 178 -26 Q 179 -14 189 -14 L 189 14 Q 179 14 178 26 L 24 26 Z',
      );
      shade(shape, 3, 5, 4, .51);
      outline(
        shape,
        grad(1, -17, 162, 37, [0xdfa957, 0xfff4d1, 0xffeab1, 0xe3b164]),
        0x82432a,
        1.1,
      );
      path(
        'M 8 0 L 27 -21 L 174 -21 Q 174 -13 184 -10 L 184 10 Q 174 10 174 21 L 27 21 Z',
        bronze,
        .83,
      );
      dot(21, 0, 6, gilt(14, -4, 27, 6));
      dot(21, 0, 3.8, 0x4b241e);
      write(
        text,
        101,
        0,
        21,
        134,
        face(text, 'Ai'),
        0x5f271e,
        1,
        rtl: rtlText(text),
      );
    });
  }

  void knots(double x, double y, double z) {
    place(x, y, z, 0, () {
      for (int i = 0; i < 21; i++) {
        double x = 8 * sin(i * 2.4);
        line(.35 * x, 12, x * 1.54, 47 + 4 * cos(i * 1.72), brass[i % 6], 2.2);
      }
      dot(0, 7, 8, radial(-3, 4, 12, brass));
      rect(-8, 14, 16, 5, gilt(-8, 0, 8, 0));
      dot(0, 0, 3, honey);
    });
  }

  void lid() {
    oval(0, 13, 207, 186, grad(-200, 0, 204, 0, brass));
    oval(0, 17, 205, 186, grad(-200, 0, 204, 0, brass), 3);
    oval(
      0,
      0,
      207,
      188,
      radial(-48, -67, 240, [0xff7737, 0xd63417, 0x881813, 0x521222]),
    );
    final g = gilt(-144, -164, 84, 190);
    for (double r in [204, 199, 190, 181, 128, 123, 119, 58]) {
      oval(0, 0, r, .91 * r, g, r == 204 || r == 128 ? 4 : 1.43);
    }
    place(0, 0, 1, 0, () {
      for (int i = 0; i < 48; i++) {
        place(0, 0, 1, i * pi / 24, () {
          path('M -12 -180 Q 0 -165 12 -180', honey, 1.3);
          dot(0, -186, 2.3, gleam);
          dot(0, -133, 2, honey);
        });
      }
      for (int i = 0; i < 16; i++) {
        place(0, 0, 1, tau * i / 16, () {
          path('M -30 -151 Q -5 -166 30 -151', honey, 1.54);
          leaf(-16, -148, 22, -1.89);
          leaf(14, -154, 22, .78, pale: true);
          bloom(0, -154, 18, .26, second: i.isOdd);
          outline(
            'M 0 -119 C 2 -102 27 -98 17 -81 Q 10 -66 0 -57 Q -10 -66 -17 -81 C -27 -98 -2 -102 0 -119',
            grad(0, -115, 0, -49, [0x227160, 0x154942, 0x091e2b]),
            honey,
            1.6,
          );
          path(
            'M 0 -110 Q -3 -98 -11 -92 Q -17 -85 0 -66 Q 17 -85 11 -92 Q 3 -98 0 -110',
            light,
            1,
          );
          place(0, -87, 1, 0, () => path(star(9, 8), g));
        });
      }
    }, .91);
    outline(star(75, 16, .73), 0x911326, g, 2);
    oval(0, 0, 54, 50, g);
    oval(0, 0, 47, 44, 0x902727);
    oval(0, 0, 43, 40, radial(-15, -13, 63, brass));
    oval(0, 4, 32, 26, 0x562417);
    tag(to, 15, 40, .26, z: .91);
    path('M -9 0 C -27 26 7 69 35 44 Q 45 33 18 16', 0x642816, 4);
    path('M -9 0 C -27 26 7 69 35 44 Q 45 33 18 16', g, 2.2);
    dot(
      0,
      -6,
      28,
      radial(-11, -19, 43, [0xfffbcc, 0xffda72, 0xb9611f, 0x7d3319, 0xea9b3f]),
    );
    oval(0, -6, 27, 27, honey, 1.4);
  }

  void lacquer() {
    final rise = e(2.21, 3.71), away = e(2.94, 5.53), z = 1 + .08 * rise;
    place(
      270 + 236 * away,
      253 - 17 * rise - 822 * away,
      z,
      -.11 + .11 * e(0, 2.5) + .51 * away,
      () {
        final pat = Path()..addOval(box(-208, -189, 416, 383));
        shade(pat, 7 + 6 * rise, 23 + 35 * rise, 11 + 10 * rise, .58);
        layer('lid');
      },
      z * (1 - .31 * rise),
    );
  }

  void brassBar(double x, double y, double w, double h) {
    rect(
      x,
      y,
      w,
      h,
      w > h ? grad(0, y, 0, y + h, brass) : grad(x, 0, x + w, 0, brass),
    );
    rule(x, y, w, h, 0x742b16, .74);
  }

  void pierce() {
    rect(
      66,
      72,
      408,
      349,
      grad(57, 190, 484, 206, [
        0x5e241a,
        0xa45926,
        0x461d1c,
        0xa95a24,
        0x5d2618,
      ]),
    );
    for (int j = 0; j < 11; j++) {
      for (int i = 0; i < 12; i++) {
        place(70 + 36.0 * i, 76 + 36.0 * j, 1, 0, () {
          path('M -18 0 L 0 -18 L 18 0 L 0 18 Z', honey, 1.17);
          outline(star(19, 8, .68), 0x301229, honey, 1.1);
          outline(star(13, 8, .6), 0xe08432, light, .58);
          dot(0, 0, 4.2, 0xffeb9e);
          path('M 13 18 L 18 13 L 23 18 L 18 23 Z', 0xffd573);
        });
      }
    }
  }

  void cap() {
    mirror(() {
      path(d(half), 0x4a1c24, 26);
      path(d(half), grad(80, 143, 378, 245, brass), 22);
      path(d(half), 0x742a25, 13);
      path(d(half), light, 1.58);
    });
    for (double x in [62, 449]) {
      brassBar(x, 237, 28, 178);
    }
    for (double x in [92, 437]) {
      brassBar(x, 258, 9, 152);
    }
    for (double y in [226, 259, 376]) {
      mirror(() => brassBar(53, y, 48, 14));
    }
    for (double x in [77, 462]) {
      for (int j = 0; j < 4; j++) {
        place(x, 285 + 25.0 * j, 1, 0, () {
          outline(star(12, 8), 0x752622, light);
          dot(0, 0, 5, 0xffd169);
        });
      }
    }
    for (double x in [146, 394]) {
      dot(x, 165, 12, radial(x - 5, 161, 15, brass));
      line(x, 138, x, 162, honey, 2.6);
      dot(x, 144, 5, light);
    }
    for (int j = 0; j < 14; j++) {
      oval(
        270,
        35 - 17.0 * j,
        j.isOdd ? 4 : 8,
        12,
        grad(260, 0, 281, 0, brass),
        3.4,
      );
    }
    oval(270, 59, 19, 19, grad(250, 60, 293, 65, brass), 6.4);
    dot(270, 85, 13, radial(267, 79, 21, brass));
    brassBar(243, 92, 54, 9);
  }

  void foot() {
    brassBar(48, 401, 444, 24);
    brassBar(58, 425, 424, 17);
    brassBar(72, 442, 396, 9);
    for (int i = 0; i < 19; i++) {
      place(
        72 + i * 22.0,
        416,
        1,
        0,
        () => outline(star(9, 8), 0x47202a, light),
      );
    }
    path('M 268 427 Q 284 481 239 485', honey, 2.7);
    tag(to, 215, 489, -.12);
    path('M 268 427 C 252 470 261 479 236 486', light, 1.7);
    line(190, 439, 190, 458, honey, 2.2);
    knots(190, 458, .95);
  }

  void fanous() {
    final slide = e(2.75, 5.12), lift = e(4.6, 6.18);
    if (slide < 1) {
      mask(window, () {
        place(0, -354 * slide, 1, 0, () {
          layer('pierced');
          final f = e(.13, 2.92);
          rect(
            65,
            65,
            410,
            359,
            radial(
              270,
              285,
              269,
              [0xffbf39, 0xff8825, 0x281529],
              [.32, .12, .14],
            ),
            f,
          );
          rect(65, 65, 410, 359, 0x2c1027, .81 * (1 - f));
          brassBar(50, 395, 442, 23);
        });
      });
    }
    place(0, -864 * lift, 1, 0, () => layer('cap'));
    place(0, 582 * e(3.01, 5.8), 1, 0, () => layer('foot'));
  }

  void devotion() {
    final q = e(-.64, 3.57);
    final open = e(2.1, 6.28);
    if (open < .98) {
      final a = 1 - e(2.85, 5.87);
      mask(window, () {
        place(travel * 3.1, 0, 1, 0, () {
          final pat = d(
            'M 181 328 L 138 328 L 138 237 L 135 232 L 227 232 L 224 237 L 224 328 L 181 328 M 181 328 L 149 328 L 149 295 Q 149 266 181 245 Q 213 266 213 295 L 213 328 L 181 328 M 388 328 L 345 328 L 345 237 L 342 232 L 434 232 L 431 237 L 431 328 L 388 328 M 388 328 L 356 328 L 356 295 Q 356 266 388 245 Q 420 266 420 295 L 420 328 L 388 328 M 294 268 L 294 245 L 287 234 L 297 233 L 297 181 L 292 162 L 299 162 Q 298 148 307 133 Q 316 148 315 162 L 322 162 L 317 181 L 317 233 L 327 234 L 320 245 L 320 268',
          );
          trace(pat, q, gilt(111, 110, 420, 327), 1.6, a);
          trace(
            d(
              'M 270 328 L 47 328 M 270 328 L 486 328 M 268 268 L 224 268 M 268 268 L 345 268 M 138 268 L 46 268 M 431 268 L 490 268',
            ),
            out(q),
            light,
            1.5,
            a,
          );
          for (int i = 0; i < 20; i++) {
            final x = 45 + i * 23.0;
            if ((x - 181).abs() < 53 || (x - 388).abs() < 53) continue;
            place(x, 325, 1, 0, () {
              trace(
                d('M -10 0 L -10 -25 Q -10 -39 0 -44 Q 10 -39 10 -25 L 10 0'),
                e(.12, .76, q),
                gleam,
                1.17,
                a,
              );
            });
          }
        });
      });
    }
    if (open > 0) {
      mask(window, () {
        final r = open * 270;
        final edge = Path()..moveTo(35, 324);
        for (int i = 0; i <= 230; i++) {
          double x = 40 + 2.0 * i;
          edge.lineTo(
            x,
            324 -
                r *
                    (1 +
                        .082 * cos(x * .039) +
                        .025 * sin(x * .13) +
                        .009 * cos(x * 1.5)),
          );
        }
        edge.lineTo(500, 324 + r * .54);
        edge.lineTo(35, 324 + r * .54);
        edge.close();
        c.saveLayer(scene, Paint());
        world();
        final outside = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(scene)
          ..addPath(edge, Offset.zero);
        c.drawPath(
          outside,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        c.restore();
      });
    }
    if (t < 5.93) {
      final s = e(1.76, 5.92);
      for (final m in window.computeMetrics()) {
        if (s <= 0) continue;
        final start = m.length * .417;
        for (final dir in [-1, 1]) {
          double a = min(start, start + dir * m.length * s),
              b = max(start, start + dir * m.length * s);
          var cut = m.extractPath(max(a, 0.0), min(b, m.length));
          if (a < 0) {
            cut.addPath(m.extractPath(m.length + a, m.length), Offset.zero);
          }
          if (b > m.length) {
            cut.addPath(m.extractPath(0, b - m.length), Offset.zero);
          }
          path(cut, gilt(77, 87, 391, 402), 4.2);
        }
      }
      if (t > 3.1) frame(e(3.1, 5.91));
    } else {
      layer('frame');
    }
  }

  void velvet() {
    for (int j = 0; j < 6; j++) {
      final x = 41 + j * 39.0;
      rect(
        x,
        62,
        40,
        386,
        grad(x, 0, x + 39, 0, [
          0x4d0a23,
          0x962244,
          0xca384f,
          0xee7060,
          0x901133,
          0x520f2c,
        ]),
      );
      for (int i = 0; i < 47; i++) {
        line(
          x + i * .81,
          68,
          x + i * .81,
          437,
          i.isOdd ? 0xffca8a : 0x470925,
          .43,
          .21,
        );
      }
      for (int k = 0; k < 8; k++) {
        place(x + 19, 94 + k * 47.0 + j % 2 * 23, 1, 0, () {
          const vine =
              'M 0 -24 C -1 -14 -18 -10 -17 0 C -15 11 -4 12 0 24 C 4 12 15 11 17 0 Q 17 -10 0 -24';
          path(vine, honey, .91, .85);
          path(
            'M 0 14 Q -2 7 -10 5 Q -8 13 0 14 Q 8 13 10 5 Q 2 7 0 14',
            honey,
          );
          bloom(0, -4, 9, .82, second: true);
        });
      }
    }
    rect(247, 69, 23, 368, gilt(247, 0, 270, 0));
    rect(251, 69, 14, 368, 0x6b1428);
    for (int i = 0; i < 23; i++) {
      place(258, 74 + 16.0 * i, 1, 0, () => outline(star(7, 8), honey, light));
    }
  }

  void wedding() {
    mirror(() {
      final q = e(2.69, 6.14);
      if (q >= 1) return;
      for (int j = 0; j < 350; j++) {
        double y = 70 + j * 1.0;
        double pull = q * 231 + sin(q * pi) * (34 * sin((y - 111) * .012) + 14);
        group(() {
          c.clipRect(box(37, y, 234, 1), doAntiAlias: false);
          c.translate(46, 0);
          c.scale(1 - .49 * q, 1);
          c.translate(-46 - pull * .73, 0);
          layer('silk');
        });
      }
    });
  }

  void lanyard() {
    place(270, 227 - 582 * e(1.71, 3.0), 1, .06 * sin(t * 2.4), () {
      line(0, -456, 0, 13, 0x6f2323, 7);
      line(0, -456, 0, 13, gilt(-2, 0, 2, 0), 5);
      path('M -3 12 C -69 21 -57 131 -69 114', light, 2.4);
      tag(to, -88, 104, .081);
      path('M 5 7 Q -26 17 -67 105', honey, 2.7);
      knots(1, 15, 1.45);
      outline(star(41, 12, .79), 0x126355, gilt(-26, -35, 31, 29), 2.7);
      bloom(0, 0, 29, .4);
    });
  }

  void blanket() {
    rect(
      43,
      18,
      455,
      427,
      grad(77, 90, 365, 398, [0xffefd7, 0xfadbaf, 0xeaa790, 0xd57464]),
    );
    for (int i = -2; i < 10; i++) {
      for (int j = -2; j < 18; j++) {
        place(61 + i * 56.0 + 28 * (j % 2), j * 28.0, 1, 0, () {
          const quilt = 'M 0 -28 L 28 0 L 0 28 L -28 0 Z';
          outline(
            quilt,
            radial(-6, -6, 33, [0xffe0bc, 0xf7b698, 0xd07d6d]),
            0xffe8b9,
            1.2,
          );
          for (int j = 0; j < 4; j++) {
            place(0, 0, 1, pi * .5 * j, () {
              for (int k = 0; k < 5; k++) {
                line(
                  5.0 * k,
                  -24 + k * 5,
                  5.0 * k + 2.7,
                  -21.3 + k * 5,
                  0xa64445,
                  .78,
                );
              }
            });
          }
          if (i.isEven) {
            bloom(0, 0, 10, .8, second: j.isOdd);
          } else {
            leaf(0, 8, 18, .7);
            leaf(0, 8, 18, -.72, pale: true);
            dot(0, 5, 2, honey);
          }
        });
      }
    }
    const seam = 'M 43 124 Q 243 208 503 118 L 503 39 Q 258 116 43 42 Z';
    path(seam, grad(0, 63, 0, 173, [0x2f6571, 0x6eb197, 0x97c3ae, 0x487774]));
    for (int j = 0; j < 25; j++) {
      final x = 43 + j * 19.0;
      double y = 120 + 42 * sin(j * .132);
      oval(x, y, 10, 11, 0xfff6db);
      oval(x, y, 6, 7, 0x578178, 1);
      dot(x, y, 2, 0xd87862);
    }
    for (double h in [99, 103, 109]) {
      path(
        Path()
          ..moveTo(41, h)
          ..quadraticBezierTo(246, h + 79, 502, h - 2),
        0xfff0b8,
        1.6,
      );
    }
    path('M 44 42 Q 263 119 502 39 L 502 0 L 44 0 Z', sheet[0]);
    path('M 45 44 Q 263 121 502 41', gold, 2.3);
    tag(to, 203, 241, -.13);
    path('M 181 204 Q 165 284 224 238 M 181 204 Q 232 185 224 238', bronze, 2);
    bloom(181, 204, 26, -.41);
    leaf(176, 229, 37, -2.32);
  }

  void quilt() {
    final q = e(2.1, 5.45);
    place(270 + 24 * q, 255 + 405 * q, 1, -.14 * q + .028 * sin(2 * t), () {
      c.translate(-270, -255);
      final edge = d('M 43 42 Q 263 119 502 39 L 502 452 L 43 452 Z');
      shade(edge, 2, -5, 8, .43);
      mask(edge, () => layer('quilt'));
    });
  }

  void blindPanel() {
    final r = Random(1127);
    for (int j = 0; j < 23; j++) {
      double y = 46 + j * 18.0;
      rect(
        53,
        y,
        437,
        18,
        grad(0, y, 0, y + 18, [
          0x411c1b,
          0x804123,
          0xc28949,
          0xe6b364,
          0x57241b,
        ]),
      );
      for (int i = 0; i < 120; i++) {
        double x = rand(r, 55, 480), dy = y + rand(r, 2, 16);
        line(
          x,
          dy,
          x + rand(r, 4, 46),
          dy - .39,
          i.isEven ? 0x4c1a17 : light,
          .51,
          .23,
        );
      }
      for (int k = 0; k < 14; k++) {
        place(55 + 33.0 * k, y + 9, 1, 0, () {
          path(
            'M -17 0 L -10 -5 L 10 5 L 17 0 M -17 0 L -10 5 L 10 -5 L 17 0',
            0x512020,
            .98,
          );
          outline(star(6, 8), 0x194847, honey, .93);
        });
      }
    }
    for (double x in [121, 419]) {
      rect(
        x - 7,
        33,
        14,
        430,
        grad(x - 7, 0, x + 7, 0, [0x5b3817, 0xf6c47c, 0xffefa1, 0xa57639]),
      );
      for (int i = 0; i < 75; i++) {
        line(x - 5, i * 6.0, x + 5, i * 6 + 3, bronze, .7);
      }
    }
  }

  void blind() {
    final q = e(.48, 5.7);
    final y = 383 - 361 * q;
    group(() {
      c.clipRect(box(40, 38, 461, max(0, y - 37)));
      layer('blind');
    });
    place(0, y, 1, 0, () {
      rect(
        41,
        28,
        463,
        13,
        grad(0, 28, 0, 41, [0x38251b, 0x38251b], null, [.49, 0]),
      );
      rect(
        41,
        0,
        463,
        29,
        grad(0, 0, 0, 30, [0x4c2115, 0xcf8440, 0xffdd86, 0x732c1e]),
      );
      rect(40, 6, 462, 15, grad(0, 6, 0, 21, [0x103535, 0x376e59, 0x123941]));
      for (int i = 0; i < 18; i++) {
        place(
          60 + 26.0 * i,
          13,
          1,
          0,
          () => outline(star(7, 8), gold, light, .68),
        );
      }
    });
  }

  Future<void> prepareOpening() async {
    if (id != 2) await bake('band', box(0, 0, 540, 140), band);
    if (id == 0) await bake('lid', box(-212, -198, 424, 422), lid, 3);
    if (id == 1) {
      await bake('cap', box(35, -236, 470, 686), cap, 3);
      await bake('foot', box(34, 390, 470, 157), foot, 3);
      await bake('pierced', scene, pierce, 3);
    }
    if (id == 3) await bake('silk', box(40, 64, 230, 376), velvet, 3);
    if (id == 4) await bake('quilt', box(43, 20, 455, 426), blanket, 3);
    if (id == 5) await bake('blind', scene, blindPanel, 3);
  }
}
