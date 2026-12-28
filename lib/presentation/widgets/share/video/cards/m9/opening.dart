part of 'm9.dart';

extension M9Opening on M9Stage {
  Future<void> prepareOpening() async {
    if (id == 0 && !blue) {
      await bake('pocket', box(36, 49, 468, 411), pocket, 2.5);
      await bake('flap', box(34, 51, 472, 278), flap, 2.5);
    }
    if (id == 0 && blue) await bake('palm', field, palm, 3);
    if (id == 1) await bake('ledge', field, ledge, 3);
    await otherOpening();
  }

  void pattern(int a, int b) {
    for (int i = 0; i < 13; i++) {
      for (int j = 0; j < 11; j++) {
        place(52 + i * 36.0, 66 + j * 36.0, 1, 0, () {
          path(star(21, 8, .71), a, .8, .82);
          path(star(13, 8, .55), b, .85, .96);
          dot(0, 0, 4, a);
          dot(0, 0, 1.73, b);
          for (int k = 0; k < 4; k++) {
            c.rotate(pi / 2);
            path('M 0 10 L 2 14 L 0 18 L -2 14 Z', b);
          }
        });
      }
    }
  }

  void tag(double x, double y, String title, double a) {
    place(x, y, 1, a, () {
      final shape = d(
        'M -87 0 L -67 -23 L 77 -23 Q 78 -14 87 -15 L 87 15 Q 77 14 77 23 L -67 23 Z',
      );
      shade(shape, 1, 6, 6, .46);
      outline(
        shape,
        grad(0, -23, 0, 23, [0xffd785, 0xffffe3, 0xffcc72]),
        0x752b21,
        1.23,
      );
      place(2, 0, .952, 0, () {
        path(shape, bronze, .95);
      }, .824);
      dot(-67, 0, 5, bronze);
      dot(-67, 0, 3, 0x33152c);
      write(
        title,
        7,
        0,
        23,
        126,
        face(title, 'Ai'),
        0x502132,
        1,
        rtl: rtlText(title),
      );
    });
  }

  void rim(Path f) {
    path(f, 0x351528, 8);
    path(f, gilt(44, 72, 459, 395), 6);
    path(f, 0x8d3d20, 1);
  }

  void pocket() {
    const data = 'M 57 73 L 270 260 L 483 73 L 483 435 L 57 435 Z';
    shade(d(data), 0, 10, 8, .54);
    mask(d(data), () {
      rect(
        54,
        68,
        432,
        375,
        grad(54, 68, 481, 384, [0x8d1433, 0xd5442f, 0x722038]),
      );
      pattern(0x851839, honey);
      const low = 'M 55 435 L 270 238 L 485 435 Z';
      path(low, grad(270, 239, 270, 435, [0x7a1c2a, 0xbc2830, 0x73142f]));
      mask(d(low), () => pattern(0xcf5545, honey));
      rim(d(low));
    });
    rim(d(data));
  }

  void flap() {
    final f = d('M 57 73 L 483 73 L 313 255 Q 270 308 227 255 Z');
    shade(f, 2, 9, 8);
    path(f, grad(57, 73, 320, 288, [0x216970, 0x164350, 0x062436]));
    mask(f, () {
      pattern(0x418489, honey);
      path('M 55 79 L 270 307 L 483 79', 0x962632, 27);
      path('M 55 79 L 270 307 L 483 79', light, 1.9);
    });
    rim(f);
    place(270, 222, 1, 0, () {
      outline(star(59, 12, .83), gilt(-55, -42, 47, 54), 0x612227, 1.35);
      dot(0, 0, 43, 0x9b2030);
      oval(0, 0, 39, 39, honey, 1.5);
      bloom(0, 0, 33, .22);
    });
  }

  void palm() {
    for (int j = 0; j < 3; j++) {
      place(52, 368.0 - j * 99, 1, -.63 + j * .28, () {
        for (int i = 0; i < 26; i++) {
          double f = i / 26.0, x = 339 * f, y = 169 * f * f - 130 * f;
          place(x, y, 1, -.28 + .82 * f, () {
            for (double sign in [1.0, -1.0]) {
              place(0, 0, .34 + .69 * sin(f * pi), -.16, () {
                outline(
                  'M 0 0 C 2 -32 20 -104 81 -141 C 45 -96 33 -24 0 0',
                  grad(0, 0, 72, -130, [0x0a2035, 0x154654, 0x479383]),
                  0x142b38,
                  1,
                );
                path('M 0 0 Q 33 -79 74 -134', 0x92ab78, .83);
              }, sign * (.5 + .47 * sin(f * pi)));
            }
          });
        }
        path('M 0 0 Q 170 -65 339 39', 0x462630, 6);
        path('M 0 0 Q 170 -65 339 39', honey, 1.4);
      });
    }
  }

  void ledge() {
    final r = Random(309);
    path('M 0 16 L 182 18 L 198 188 L 277 310 L 340 459 L 0 466 Z', 0x6c3632);
    for (int j = 0; j < 19; j++) {
      final y = j * 24.0 + 28;
      for (double x = 15; x < 147 + .34 * y; x += 57) {
        boulder(
          x + rand(r, -18, 18),
          y + rand(r, -10, 14),
          rand(r, 2.7, 6.1),
          j.isEven ? 0x73322a : 0x59222b,
          r.nextInt(740),
        );
        for (int i = 0; i < 3; i++) {
          boulder(
            x + rand(r, -34, 34),
            y + rand(r, -12, 22),
            rand(r, .54, 1.74),
            0x683337,
            i,
          );
        }
      }
    }
    for (int j = 0; j < 36; j++) {
      double y = rand(r, 20, 402);
      leaf(
        149 + .32 * y,
        y,
        rand(r, 22, 72),
        rand(r, -.65, 1.45),
        green: 0x463829,
        tip: 0xad863d,
        width: .47,
      );
    }
  }

  void closeLayer() {
    if (id == 0 && blue && t < 6.5) {
      final f = e(.14, 6.41);
      place(-98 * f, -468 * f, 1.26, -.07 + .18 * f, () => layer('palm'));
    }
    if (id == 1 && t < 6.48) {
      final f = e(-.45, 6.4);
      place(-301 * f, 98 * f, 1, 0, () => layer('ledge'));
      place(566 + 318 * f, 75 + 86 * f, -1, 0, () => layer('ledge'), 1);
    }
    extraInside();
  }

  void cover() {
    if (id == 0 && !blue && t < 6.2) {
      double bend = cos(pi * e(1.94, 4.25));
      final down = e(3.28, 6.16);
      place(0, 910 * down, 1, 0, () {
        layer('pocket');
        if (bend > .00001) {
          place(270, 73, 1, 0, () {
            c.scale(1, bend);
            c.translate(-270, -73);
            layer('flap');
          }, 1);
        }
        if (t < 2.89) {
          place(383 * e(1.45, 2.87), -39 * e(1.45, 2.87), 1, 0, () {
            tag(305, 304, to, -.118 + .036 * sin(2 * t));
          });
        }
      });
    }
    extraOutside();
  }

  void behind() {
    if (id == 0 && !blue && t < 6.2) {
      double bend = cos(pi * e(1.94, 4.25));
      final down = e(3.28, 6.16);
      rect(
        57,
        73 + 910 * down,
        426,
        362,
        grad(55, 47, 420, 422, [0x661634, 0x951a29]),
      );
      line(57, 73 + 910 * down, 483, 73 + 910 * down, honey, 3);
      if (bend < -.00001) {
        place(270, 73 + 910 * down, 1, 0, () {
          c.scale(1, bend);
          c.translate(-270, -73);
          layer('flap');
        });
      }
    }
  }

  Future<void> otherOpening() async {
    if (id == 2) {
      // The zoom redraws the metalwork as vectors for sharpness. Blurring
      // the ring there would grow the filter input to over 100 MP.
      await bake('dialShadow', box(-214, -214, 428, 428), () {
        shade(dialDisk, 3, 4, 5);
      });
      await bake('dial', box(-207, -207, 414, 414), volvelle, 3);
    }
    if (id == 3) await bake('lock', box(-290, -467, 580, 934), escutcheon, 2);
    if (id == 4) await bake('weave', box(31, 26, 478, 452), basket, 2.6);
    if (id == 6) await bake('gate', field, gate, 3);
  }

  Path get dialDisk => Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(box(-192, -192, 384, 384))
    ..addOval(box(-54, -54, 108, 108));

  void volvelle() {
    layer('dialShadow');
    path(dialDisk, radial(0, 0, 193, [0x1c3553, 0x236077, 0x123345, 0x071e2d]));
    for (int j = 0; j < 32; j++) {
      place(0, 0, 1, tau * j / 32, () {
        path(
          'M 0 -56 C -7 -98 38 -123 0 -156 C -38 -123 7 -98 0 -56',
          honey,
          1.04,
        );
        path('M 0 -74 Q 10 -112 0 -125 Q -10 -112 0 -74', 0x429c96);
        path('M 0 -78 L 0 -116 M 0 -87 L 4 -105 M 0 -87 L -4 -105', gleam, .84);
        if (j.isEven) {
          dot(0, -138, 18, 0x091f37);
          oval(0, -138, 18, 18, honey, 1.93);
          moon(0, -138, 13, 1 - (j - 16).abs() / 17, j < 16);
        }
        dot(0, -180, 3, light);
        dot(0, -63, 2.14, light);
        if (j % 4 == 0) bloom(0, -172, 13, .1);
      });
    }
    for (double r in [54.0, 58.0, 68.0, 117.0, 159.0, 163.0, 185.0, 191.0]) {
      oval(
        0,
        0,
        r,
        r,
        gilt(-117, -130, 102, 156),
        r == 54 || r == 191 ? 5 : 1.83,
      );
    }
    for (int j = 0; j < 180; j++) {
      double a = tau * j / 180;
      line(
        cos(a) * 164,
        sin(a) * 164,
        cos(a) * 174,
        sin(a) * 174,
        honey,
        j % 5 == 0 ? 2 : .7,
      );
    }
  }

  void escutcheon() {
    final hole = d(
      'M -14 24 C -46 8 -30 -34 0 -34 C 30 -34 46 8 14 24 L 31 94 Q 0 109 -31 94 Z',
    );
    final f = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(box(-289, -466, 578, 932))
      ..addPath(hole, Offset.zero);
    mask(f, () {
      final r = Random(241);
      for (int j = -3; j < 3; j++) {
        double x = j * 99.0;
        rect(
          x,
          -467,
          99,
          934,
          grad(x, 0, x + 99, 0, [0x3a1821, 0x904431, 0x692633, 0x30192b]),
        );
        for (int i = 0; i < 44; i++) {
          double px = x + rand(r, 1, 98);
          path(
            Path()
              ..moveTo(px, -468)
              ..cubicTo(px + rand(r, -5, 20), -150, px - 19, 251, px, 475),
            i.isEven ? 0xffbc71 : 0x1a0a16,
            rand(r, .6, 1.7),
            .19,
          );
        }
        line(x, -467, x, 467, 0xb17545, 1.4);
      }
      for (double dir in [1.0, -1.0]) {
        place(0, 30, 1, 0, () {
          path(
            'M -228 0 L -228 -391 L 228 -391 L 228 0 M -220 0 L -220 -384 L 220 -384 L 220 0',
            gilt(-224, -384, 218, -10),
            2,
          );
          for (double x in [-187.0, 187.0]) {
            place(x, -308, 1, 0, () {
              outline(star(38, 8, .71), 0x175054, honey, 2.5);
              outline(star(24, 8, .38), bronze, light, 1.4);
              dot(0, 0, 9, honey);
            });
          }
          place(0, 0, 1, 0, () {
            outline(
              'M -154 0 C -209 -109 -103 -112 -115 -180 Q -23 -163 0 -276 Q 23 -163 115 -180 C 103 -112 209 -109 154 0',
              grad(-134, -151, 148, 0, [0x154150, 0x266d71, 0x0e2a3e]),
              gilt(-119, -166, 130, 0),
              6,
            );
            for (double sign in [-1.0, 1.0]) {
              place(0, 0, sign, 0, () {
                path(
                  'M 140 0 C 178 -83 85 -104 104 -166 C 51 -168 18 -169 0 -231 M 123 0 Q 152 -48 112 -80 Q 72 -72 88 -40 C 126 -13 128 -71 98 -58',
                  honey,
                  2,
                );
                leaf(4, -137, 62, .94, pale: true);
                leaf(14, -133, 50, 1.53);
                bloom(73, -133, 24, 0);
                dot(99, -58, 5, gleam);
                dot(96, 0, 8, honey);
              }, 1);
            }
            outline(
              'M -61 1 C -134 -111 -10 -116 0 -154 C 10 -116 134 -111 61 1',
              gilt(-68, -120, 60, -11),
              0x562028,
              3,
            );
            dot(0, -118, 6, 0x8d4e27);
          });
        }, dir);
      }
    });
    path(hole, 0x311626, 5);
    path(hole, light, 1);
  }

  void key() {
    place(
      270 + 431 * e(.9, 3.26),
      210 - 173 * e(.9, 3.26),
      1 + .31 * e(.37, 2.11),
      -.29 + .24 * e(.2, 2),
      () {
        final k = gilt(0, -16, 36, 145);
        final shaft = d(
          'M -10 0 L -10 108 L 10 108 L 10 38 L 35 38 L 35 24 L 24 24 L 24 17 L 36 17 L 36 0 Z',
        );
        shade(shaft, 4, 6, 3);
        outline(shaft, k, 0x38162c, 2);
        line(-5, 0, -5, 106, light, 2.7);
        for (double y in [47.0, 53.0, 95.0, 103.0]) {
          rect(-15, y, 30, 5, k);
        }
        oval(0, 136, 32, 32, 0x41142a, 16);
        oval(0, 136, 32, 32, k, 13);
        oval(0, 136, 27, 27, light, 1);
        path('M 0 168 Q 24 197 -30 214', light, 2.15);
        tag(37, 216, to, .03);
      },
    );
  }

  void basket() {
    final body = d(
      'M 55 54 Q 270 76 485 54 L 474 387 Q 470 449 408 451 L 132 451 Q 70 449 66 387 Z',
    );
    shade(body, 3, 11, 9);
    mask(body, () {
      rect(43, 47, 450, 428, 0x583024);
      for (int i = 0; i < 27; i++) {
        final y = 54 + i * 15.0;
        for (int j = -1; j < 20; j++) {
          final x = 48 + j * 24.0 + 12 * (i % 2);
          final k = (i > 15 && i < 20 || i < 4)
              ? [0x401f2d, 0xb43231, 0xf37249, 0x731e31]
              : [0x592318, 0xb9682f, 0xffdc83, 0x9e5524];
          place(x, y, 1, i.isEven ? .18 : -.18, () {
            final r = RRect.fromRectAndRadius(
              box(-13, -8, 25, 16),
              const Radius.circular(3),
            );
            c.drawRRect(r, brush(grad(-12, -4, 13, 4, k)));
            line(-10, 4, 11, 4, light, .8, .48);
            line(-9, -3, 10, -3, 0x622723, .7, .68);
          });
        }
      }
      rect(
        45,
        35,
        446,
        428,
        grad(58, 0, 484, 0, [0x31172c, 0xffc055, 0x36122a], [0, .45, 1], [
          .6,
          0,
          .62,
        ]),
      );
    });
    rim(body);
    for (int i = -2; i <= 2; i++) {
      place(270 + 80.0 * i, 210, i == 0 ? 1 : .62, i * .15, () {
        outline(star(72, 8, .71), 0x1e4d42, honey, 3);
        outline(star(55, 8, .64), 0x871132, light, 1.6);
        bloom(0, 0, 36, .2);
      });
    }
    for (int i = 0; i < 48; i++) {
      double x = 56 + i * 9.0;
      line(
        x - 4,
        49 + 11 * sin(i * pi / 48),
        x + 4,
        68 + 11 * sin(i * pi / 48),
        0x712e15,
        10,
      );
      line(
        x - 5,
        49 + 11 * sin(i * pi / 48),
        x + 4,
        68 + 11 * sin(i * pi / 48),
        honey,
        6,
      );
    }
  }

  void gate() {
    final k = grad(0, 120, 0, 400, [0x152d2b, 0x51806a, 0x183a37]);
    rect(92, 58, 353, 57, k);
    for (int i = 0; i < 10; i++) {
      double x = 105 + i * 37.0;
      rect(x, 105, 7, 310, k);
      line(x + 2, 106, x + 2, 414, honey, 1.1);
      for (int j = 0; j < 4; j++) {
        place(x + 3.5, 151 + j * 72.0, 1, 0, () {
          final hook = d(
            'M 0 -36 Q 34 0 0 35 Q -34 0 0 -36 M -13 8 Q -7 -10 7 -7 Q 17 9 2 6',
          );
          path(hook, 0x172d25, 5);
          path(hook, gilt(-14, -22, 17, 32), 2.3);
          dot(0, 0, 4, honey);
        });
      }
    }
    for (double y in [121.0, 350.0, 398.0]) {
      rect(88, y, 363, 14, k);
      rule(88, y, 363, 14, honey, 1.33);
      for (int j = 0; j < 20; j++) {
        dot(99 + j * 18.0, y + 7, 3, honey);
      }
    }
    place(270, 237, 1, 0, () {
      oval(0, 0, 89, 89, 0x183e35, 13);
      oval(0, 0, 89, 89, honey, 2);
      for (int j = 0; j < 24; j++) {
        c.rotate(pi / 12);
        outline(
          'M 0 -38 Q -13 -60 0 -89 Q 13 -60 0 -38',
          gilt(-6, -60, 10, -54),
          0x593424,
          1.1,
        );
      }
      dot(0, 0, 46, 0x1d483d);
      oval(0, 0, 46, 46, honey, 3);
      bloom(0, 0, 39, 0);
    });
  }

  void extraInside() {
    if (id == 5 && t < 6.67) {
      final r = 42 + 617 * e(.15, 6.64);
      rect(
        0,
        0,
        540,
        480,
        radial(
          238,
          260,
          r,
          [0x542332, 0x291630, 0x141429, 0x130d24],
          [0, 0, .57, .84],
        ),
      );
    }
    if (id == 6 && t < 5.9) {
      // A grille on a track behind the stationary piers.
      group(() {
        c.clipRect(box(118, 80, 304, 334));
        place(-366 * e(1.12, 5.87), 0, 1, 0, () => layer('gate'));
      });
    }
  }

  void extraOutside() {
    if (id == 2 && t < 6.42) {
      final f = e(1.15, 6.39);
      place(
        270,
        253,
        1 + 8.7 * f * f,
        -1.27 + 1.4 * e(-.5, 5.4),
        () => f > .39 ? volvelle() : layer('dial'),
      );
    }
    if (id == 3 && t < 6.25) {
      final f = e(travel ? .05 : 2.21, 6.23);
      place(
        270,
        210 + 43 * f,
        1 + 18 * f * f,
        0,
        () => f > .27 ? escutcheon() : layer('lock'),
      );
      if (!travel && t < 3.36) key();
    }
    if (id == 4 && t < 6.2) {
      final f = e(1.68, 6.15);
      place(
        270,
        253 + 715 * f,
        1 - .062 * e(.66, 3.6),
        .044 * sin(t * 1.3),
        () {
          c.translate(-270, -253);
          layer('weave');
          path('M 270 273 Q 234 289 248 348', light, 3);
          tag(314, 344, to, -.114 + .044 * sin(2.6 * t));
        },
      );
    }
  }
}
