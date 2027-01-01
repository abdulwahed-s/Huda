part of 'm7.dart';

const petalInk = [0xcd2524, 0xf67d13, 0xb11630, 0xffac05, 0xf24d14];

extension M7Architecture on M7Stage {
  void pointed(
    double x,
    double y,
    double w,
    double h,
    Object col, {
    Object? rim,
  }) {
    place(x, y, w / 20, 0, () {
      const door = 'M -10 0 L -10 -19 Q -10 -28 0 -33 Q 10 -28 10 -19 L 10 0 Z';
      path(door, col);
      if (rim != null) path(door, rim, .8);
    }, h / 33);
  }

  void distantCity(double y, int k) {
    final r = Random(519);
    for (int i = 0; i < 57; i++) {
      final x = 37 + i * 8.2, h = rand(r, 5, 24);
      rect(x, y - h, 19, 54, k);
      if (i % 8 == 0) dot(x + 6, y - h, 6, k);
      if (i % 13 == 0) {
        rect(x + 6, y - h - 23, 3, 25, k);
        rect(x + 5, y - h - 19, 5, 4, k);
        line(x + 7.5, y - h - 25, x + 7.5, y - h - 17, k, .85);
      }
      line(x, y - h, x + 12, y - h, light, .75, .66);
      for (int j = 0; j < 2; j++) {
        rect(x + 1 + 4 * j, y - h + 4, 1.5, 2, light, .62);
      }
    }
  }

  void palm(double x, double y, double z, int k, double tilt) {
    place(x, y, z, tilt, () {
      const trunk = 'M -6 0 Q -1 -41 -1 -91 L 3 -91 Q 5 -40 6 0';
      outline(
        trunk,
        grad(-4, 0, 5, 0, [0x512329, 0x9d5732, 0xd29153]),
        0x492532,
      );
      for (int i = 0; i < 19; i++) {
        final dy = -4.6 * i;
        line(-4.2 - i * (-.2), dy, 3, dy - 3, 0x442130, 1.5, .6);
      }
      place(0, -88, 1, 0, () {
        for (int i = 0; i < 13; i++) {
          place(0, 0, .78 + .22 * cos(i * 4.8), i * .37 - 2.25, () {
            final col = blend(k, 0x0a2130, .22 + .18 * sin(i * 2));
            path('M 0 0 Q -1 -33 32 -46 Q 12 -45 4 -27 Q 2 -20 0 0', col);
            for (int j = 0; j < 22; j++) {
              double f = j / 22, px = 32 * f * f, py = -65 * f + 19 * f * f;
              line(px, py, px + 7 * (1 - f), py + 11 * f, col, 1.6);
              line(px, py, px - 4 * (1 - f), py + 9 * f - 8 * (1 - f), col, 1);
            }
            path('M 0 0 Q 0 -32 32 -46', light, .7, .66);
          });
        }
        for (int i = 0; i < 7; i++) {
          oval(7 * cos(i * 3.2), 2 + 1.4 * i, 2, 4, honey);
        }
      });
    });
  }

  double road(double f) => 251 + 40 * sin(f * 6.5) * e(0, .35, f) - 10 * f;

  void eidTown() {
    final rng = Random(79);
    for (int i = 0; i < 11; i++) {
      double x = 47 + 39.0 * i, y = rand(rng, 224, 259);
      rect(x, y, 47, 102, grad(x, y, x + 42, y, [0xe89649, 0xffce72]));
      rect(x, y, 8, 99, 0x91402b);
      for (int j = 0; j < 4; j++) {
        rect(x + 11 * j, y - 5, 6, 6, 0xf8c36b);
        pointed(x + 15 + 8.0 * j, y + 23, 4, 10, 0x682431);
      }
      rect(x, y + 3, 48, 2, 0xa54523);
    }
    palm(164, 287, .68, 0x34665a, .12);
    palm(402, 275, .78, 0x3f704b, -.12);
    for (int i = 0; i < 2; i++) {
      double x = 212 + 82.0 * i;
      rect(
        x - 17,
        191,
        34,
        106,
        grad(x - 17, 0, x + 17, 0, [0x9e3725, 0xd65924, 0xffbc55, 0xfbe488]),
      );
      rect(x - 20, 187, 40, 7, 0xe17d3a);
      for (int j = 0; j < 5; j++) {
        rect(x - 18 + j * 8, 180, 5, 9, 0xfab84e);
        pointed(x - 12 + 6.0 * j, 216, 4.4, 14, 0x712835, rim: light);
      }
      for (int j = 0; j < 6; j++) {
        line(
          x - 17,
          196 + j * 1.9,
          x + 16,
          196 + j * 1.9,
          j.isOdd ? 0xb6522a : light,
          .83,
        );
      }
    }
    rect(230, 225, 46, 72, 0xffb743);
    rect(230, 233, 46, 61, 0x11847d);
    rule(232, 236, 42, 59, light, 1.4);
    for (int j = 0; j < 5; j++) {
      place(237 + 8 * j.toDouble(), 241, 1, 0, () => path(star(3.7, 8), light));
    }
    pointed(253, 303, 37, 55, 0xffd66b);
    openGate();
    rect(
      35,
      297,
      459,
      139,
      grad(0, 297, 0, 400, [0xffc862, 0xd77323, 0x993922]),
    );
    final track = Path()..moveTo(242, 297);
    for (int i = -100; i <= 100; i++) {
      final f = 1 - i.abs() / 100;
      track.lineTo(road(f) + i.sign * (10 + f * 66), 297 + 136 * f * f);
    }
    outline(
      track,
      grad(0, 302, 0, 422, [0xffd574, 0xffebaa, 0xffa74d]),
      light,
      1.3,
    );
    for (int i = 0; i < 410; i++) {
      double x = rand(rng, 55, 475), y = rand(rng, 302, 428);
      line(
        x,
        y,
        x + rand(rng, 1, 9),
        y - .52,
        i.isEven ? 0xaa5026 : 0xffedd2,
        .73,
        .34,
      );
    }
    petalPath();
    for (int i = 0; i < 6; i++) {
      bush(113 + i * 20.0, 309 + 4 * cos(i * 2), 20, 0x186d54);
      bush(336 + i * 25.0, 304 + 7 * sin(i * 3), 22, 0x3d7745);
    }
  }

  // The open leaves are seen edge-on. A second, sunlit street recedes
  // behind them, leading straight into the first bend of the road.
  void openGate() {
    final arch = d(
      'M 235 298 L 235 274 Q 235 260 251 251 Q 267 260 267 274 L 267 298 Z',
    );
    mask(arch, () {
      rect(
        234,
        249,
        35,
        49,
        grad(0, 251, 0, 297, [0xe98e40, 0xffda79, 0xfff8c7, 0xffdc83]),
      );
      mirror(() {
        rect(236, 274, 10, 19, 0xe49b4b);
        rect(236, 273, 11, 1.8, light);
        pointed(244, 291, 2.8, 8, 0xad5030);
        path(
          'M 235 267 L 242 263 L 242 294 L 235 298 Z',
          grad(235, 0, 242, 0, [0x70232a, 0xb6502a, 0x75232b]),
        );
        path(
          'M 236 268 L 241 265 L 241 293 L 236 296 Z M 236 281 L 241 280',
          honey,
          .65,
        );
        for (int j = 0; j < 2; j++) {
          place(
            238.6,
            273 + j * 14.0,
            1,
            0,
            () => path('M 0 -4 L -1.6 0 L 0 4 L 1.6 0 Z', honey),
          );
        }
        line(242, 263, 242, 294, light, .9);
      }, 251);
    });
    // Two loops of strung flowers, pinned to the gate towers.
    mirror(() {
      const loop = 'M 211 220 Q 231.5 236 252 220';
      path(loop, 0x604121, 1.6);
      for (int j = 0; j < 15; j++) {
        final f = j / 14, x = 211 + 41 * f, y = 220 + 32 * f * (1 - f);
        oval(x, y + 1, 2.1, 2.7, 0x286044);
        dot(x, y, 2.05, j % 3 == 1 ? 0xe05021 : 0xffb016);
        dot(x + .45, y - .8, 1.1, light);
      }
      bloom(211, 220, 4.5, .12, second: true);
    }, 252);
    bloom(252, 220, 5, .46);
  }

  void fallenPetal(
    double x,
    double y,
    double z,
    double a,
    int k, {
    double lift = 0,
  }) {
    if (lift < 6) {
      oval(
        x - 1 - lift,
        y + .7,
        3 * z,
        z * .9,
        0x933823,
        0,
        .27 * (1 - lift / 6),
      );
    }
    place(x, y - lift, z, a, () {
      path(
        'M -4 0 Q 0 -1 2 -2 Q 5 -2 4 0 Q 4 2 2 2 Q -2 2 -4 0',
        grad(0, -2, .5, 2, [0xffcd5f, k, blend(k, 0x851431, .44)]),
      );
      path('M -3 0 Q 0 1 3 -1', light, .47, .82);
    });
  }

  void petalPath() {
    final r = Random(119);
    for (int i = 0; i < 139; i++) {
      final f = rand(r, .13, .91), w = 10 + 66 * f;
      final x = road(f) + rand(r, -.94, .94) * w, y = 297 + 136 * f * f;
      fallenPetal(
        x,
        y,
        rand(r, .52, 1.28) * f,
        rand(r, -.6, .6),
        petalInk[i % 5],
      );
    }
    // Ocher and vermilion heads tucked into a narrow green verge.
    for (int i = 0; i < 16; i++) {
      final f = .31 + i * .033,
          x = road(f) + 14 + 79 * f,
          y = 297 + 136 * f * f;
      oval(x - 3, y + 4, 14 * f, 4 * f, 0x743024, 0, .42);
      for (int j = 0; j < 4; j++) {
        leaf(x, y + 4, rand(r, 12, 26) * f, rand(r, -.85, 1.65), pale: j == 2);
      }
      if (i % 3 != 0) {
        bloom(
          x,
          y - 5 * f,
          (i.isEven ? 9 : 12) * f,
          i * .69,
          second: i % 3 == 1,
        );
      }
    }
  }

  void morning() {
    for (int i = 0; i < 6; i++) {
      final f = .31 + i * .099,
          x = road(f) + 17 + 84 * f,
          y = 297 + 136 * f * f;
      final sway = sin(t * 1.43 - i) * 2 * f,
          z = e(3.6 + .56 * i, 7.1 + .74 * i);
      line(x, y + 3, x + sway, y - 14 * f, 0x21503d, 1.5);
      leaf(x, y + 1, 17 * f, 1 + sway * .09);
      bloom(
        x + sway,
        y - 14 * f,
        (i.isEven ? 13 : 16) * f,
        .37 + sway * .06,
        open: .27 + .73 * z,
        second: i.isOdd,
      );
    }
    // A light breeze lifts loose petals a few inches above the path.
    for (int i = 0; i < 10; i++) {
      final q = (t * (.091 + .004 * (i % 3)) + .38197 * i) % 1;
      final f = .36 + .047 * i,
          h = sin(pi * q),
          x = road(f) + (q - .5) * (20 + f * 66);
      fallenPetal(
        x,
        297 + 136 * f * f,
        1.23 * f * e(0, .15, q) * e(1, .82, q),
        .68 * sin(12 * q + i),
        petalInk[i % 5],
        lift: h * h * (19 + 11 * cos(9 * q + i)),
      );
    }
  }

  void tower(double x, double y, double z, bool nightView) {
    place(x, y, z, 0, () {
      final wall = grad(
        -12,
        0,
        13,
        0,
        nightView
            ? [0x0a1c34, 0x254478, 0x5189b2, 0x203e77, 0x07152c]
            : [0x412042, 0x963456, 0xff9765, 0x74304a],
      );
      for (int j = 0; j < 2; j++) {
        place(0, -j * 70.0, j == 0 ? 1 : .74, 0, () {
          rect(-12, -74, 24, 75, wall);
          for (int i = 0; i < 5; i++) {
            line(-10 + 5.0 * i, -64, -10 + 5.0 * i, -4, light, .66, .52);
            pointed(-10 + i * 5.0, -41, 2.9, 15, light);
          }
          for (int i = 0; i < 3; i++) {
            rect(-14, -7 - i * 3.0, 28, 1.2, honey);
          }
          for (int i = 0; i < 9; i++) {
            line(-16 + i * 4, -79, -12 + 3.0 * i, -69, 0xffbd66, 1);
          }
          rect(-18, -80, 36, 3, honey);
          rect(-19, -83, 38, 2, 0xefc187);
          rect(-10, -99, 20, 17, wall);
          for (int i = 0; i < 3; i++) {
            pointed(-6 + 6.0 * i, -84, 4, 12, light);
          }
        });
      }
      outline('M -10 -144 Q -9 -158 0 -173 Q 9 -158 10 -144 Z', wall, honey, 1);
      line(0, -171, 0, -184, honey, 1);
      dot(0, -178, 2.7, light);
    });
  }

  void rooftops() {
    tower(182, 333, .77, false);
    tower(359, 318, .63, false);
    final r = Random(125);
    for (int row = 0; row < 3; row++) {
      for (int j = 0; j < 8; j++) {
        double x = 26 + 64.0 * j - row * 14, y = rand(r, 273, 317) + row * 36;
        final k = [0x993e52, 0x562247, 0x281937][row];
        rect(
          x,
          y,
          69,
          124,
          grad(x, y, x, y + 88, [blend(k, 0xff9471, .23), k, 0x211836]),
        );
        rect(x, y, 14, 119, k);
        if ((j + row) % 3 == 0) {
          rect(x + 24, y - 26, 31, 26, k);
          rect(x + 21, y - 27, 37, 3, 0xf08a67);
          for (int i = 0; i < 4; i++) {
            rect(x + 27 + 7 * i, y - 22, 3.9, 17, 0x211531);
          }
        } else if (j.isEven) {
          path(
            Path()
              ..moveTo(x + 14, y)
              ..quadraticBezierTo(x + 33, y - 40, x + 53, y),
            k,
          );
        }
        rect(x - 3, y - 6, 73, 6, k);
        line(x - 3, y - 6, x + 69, y - 6, 0xffbf73, 1.5);
        for (int i = 0; i < 5; i++) {
          if (row == 2 && i.isEven) lights.add(p(x + 22 + i * 9.4, y + 17));
          pointed(
            x + 22 + i * 9.4,
            y + 21,
            5.3,
            14,
            i.isEven ? 0xffb15e : 0x21152c,
          );
        }
        for (int i = 0; i < 7; i++) {
          rect(x + 5 + 9.0 * i, y - 4, 4, 1.3, 0xffbc6b);
        }
      }
    }
    palm(107, 406, .93, 0x251636, .13);
    palm(442, 420, .84, 0x231633, -.11);
  }

  void fountain() {
    oval(270, 365, 82, 18, 0xae5145);
    oval(270, 361, 82, 16, 0xffd587);
    oval(270, 362, 74, 12, grad(270, 348, 270, 374, [0x276866, 0x7dcfba]));
    outline(
      'M 256 363 Q 270 352 265 328 Q 247 325 246 316 L 294 316 Q 293 325 275 328 Q 270 352 284 363 Z',
      grad(252, 330, 289, 323, [0xc85e44, light, 0xd26545]),
      0x972834,
    );
    oval(270, 316, 24, 5, light);
    oval(270, 316, 19, 3, 0x35958e);
    mirror(() {
      final up = Path(), over = Path();
      for (int j = 0; j < 3; j++) {
        for (int i = 0; i < 22; i++) {
          final f = ((i / 22 + t * .9 + j * .25) % 1);
          up.dot(
            270 - f * (9 + 4 * j),
            315 - (1 - f) * f * (118 - 30 * j),
            .92,
          );
          over.dot(254 - 23 * f - j * 4, 317 + 43 * f * f, 1);
        }
      }
      path(up, 0xfff8d6, 0, .8);
      path(over, 0xfff7df, 0, .72);
    });
  }

  // Leave space above each finial even at the furthest camera offset.
  void atLamp(void Function() draw) => place(197, 367, .91, 0, draw);

  void roseGarden() {
    mirror(() {
      for (int i = 0; i < 5; i++) {
        bush(82 + i * 27.0, 400 + 12 * sin(i * 2), 35, 0x156054, flowers: true);
      }
      atLamp(gardenLamp);
      leaf(183, 373, 19, -1.14);
      leaf(206, 376, 17, .84, pale: true);
      bloom(181, 370, 7.5, -.65, second: true);
      bloom(214, 370, 7, .56);
      for (int i = 0; i < 6; i++) {
        leaf(
          125 + i * 21.0,
          419,
          33 + 13 * sin(i * 5),
          -.58 + .97 * sin(4 * i),
        );
        bloom(120 + i * 20.0, 396 + 9 * cos(i * 4), 10 + 4 * sin(i * 3.4), .38);
      }
    });
  }

  // Twin enamel lamps seated among the roses. The folded roofs echo
  // the pavilion above, with a pierced frieze over three glass panes.
  void gardenLamp() {
    final metal = gilt(-18, -19, 17, -14);
    const rim = 0x672436, green = 0x104641;
    oval(0, 2, 23, 5.5, 0x131e1c, 0, .52);
    outline(
      'M -18 1 L -18 -4 L -14 -8 L -16 -36 L 16 -36 L 14 -8 L 18 -4 L 18 1 Z',
      grad(-17, 0, 17, 0, [0x662435, green, 0x236f59, green, 0x421c2a]),
      rim,
      1.2,
    );
    for (int i = -1; i <= 1; i++) {
      final x = i * 10.0;
      pointed(
        x,
        -10,
        i == 0 ? 12 : 6.1,
        i == 0 ? 24 : 20,
        grad(x, -33, x, -10, [0xe26131, 0xffb338, 0xfff2ae, 0xfa7723]),
        rim: light,
      );
      place(x, -6.4, 1, 0, () => path(star(2.2, 6), light));
    }
    for (final x in [-15.0, -6.8, 6.8, 15.0]) {
      line(x, -36, x * .94, -8, metal, 1.4);
    }
    outline(
      'M -18 -37 C -16 -47 -6 -44 0 -56 C 6 -44 16 -47 18 -37 Z',
      grad(-18, 0, 18, 0, [0x65182e, 0xac3441, 0xffb052, 0xe0563b, 0x622635]),
      rim,
      1.1,
    );
    for (int i = -2; i <= 2; i++) {
      final dx = i * 5.8;
      path(
        Path()
          ..moveTo(0, -54)
          ..quadraticBezierTo(dx * .15, -47, dx, -37),
        light,
        .86,
      );
    }
    line(0, -54, 0, -60, bronze, 1.3);
    outline('M 0 -62 L 2.6 -58 L 0 -55 L -2.6 -58 Z', metal, rim, .86);
    rect(-17, -37, 34, 5, green);
    for (int i = -3; i <= 3; i++) {
      place(
        4.6 * i,
        -34.4,
        1,
        0,
        () => path('M 0 -1.6 L 1.3 0 L 0 1.6 L -1.3 0 Z', light),
      );
    }
    for (final y in [-38.0, -32.7, -9.4, -4.3, -1.0]) {
      final w = y == -38
          ? 19.0
          : y == -9.4
          ? 15.5
          : 17.6;
      line(-w, y, w, y, rim, 2.75);
      line(-w, y, w, y, metal, 1.72);
      line(-w * .53, y - .3, w * .27, y - .3, light, .77);
    }
  }

  void lampFlames() {
    mirror(() {
      atLamp(() {
        final warm = .62 + .38 * e(3.6, 6.6);
        final glow = warm * (.93 + .046 * sin(t * 3.8) + .021 * sin(t * 6.2));
        dot(
          0,
          -18,
          39,
          radial(
            0,
            -18,
            39,
            [0xffe797, 0xffab3e, 0xff793a],
            [.89 * glow, .31 * glow, 0],
          ),
        );
        dot(0, -18, 10, radial(0, -18, 10, [0xfffdd5, 0xffe260], [glow, 0]));
        final lean = .12 * sin(t * 3.8) + .08 * cos(t * 5);
        place(0, -12, 1, lean, () {
          path(
            'M 0 0 C -6 -4 0 -8 1 -13 C 1 -6 6 -4 0 0',
            grad(0, -13, 0, 0, [0xfff690, 0xffffef, 0xfff49b]),
          );
        }, .95 + .068 * cos(t * 4.2));
      });
    });
  }
}
