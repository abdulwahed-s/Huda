part of 'm8.dart';

extension M8Sunflowers on QuranStage {
  // The sun is below the hills. The last light catches the edges of clouds
  // and the far side of the valley before it reaches the flowers.
  void shafaq() {
    rect(
      -80,
      -50,
      710,
      535,
      grad(0, -22, 0, 205, [
        0x422251,
        0x952751,
        0xe94b48,
        0xff9447,
        0xffde81,
        0xfff6af,
      ]),
    );
    final r = Random(238);
    for (int i = 0; i < 96; i++) {
      final x = rand(r, -50, 590), y = rand(r, -22, 87);
      dot(x, y, rand(r, .32, 1), 0xffedbc, rand(r, .34, .85));
    }
    for (int i = 0; i < 39; i++) {
      final a = rand(r, -1.46, 1.46);
      place(267, 205, 1, a, () {
        path(
          'M 0 0 L -18 -308 L 8 -308 Z',
          grad(
            0,
            0,
            0,
            -254,
            [0xffefac, 0xffab6b],
            null,
            [rand(r, .06, .23), 0],
          ),
        );
      });
    }
    dot(
      267,
      208,
      187,
      radial(267, 208, 187, [0xfffee3, 0xffdc74, 0xfda543], [1, .55, 0]),
    );
    for (int i = 0; i < 14; i++) {
      final x = rand(r, -30, 599), y = rand(r, 20, 149), z = rand(r, .43, 1.6);
      place(x, y, z * .72, (x - 264) * .00034, () {
        const cloud =
            'M -140 3 Q -73 3 -50 -4 Q -34 -10 -24 -6 C -12 -7 -19 -15 14 -13 Q 28 -18 38 -8 Q 52 -11 64 -4 Q 92 0 158 1 C 68 2 -29 10 -140 3';
        path(cloud, grad(0, -14, 0, 7, [0x7b2954, 0xe76258, 0xffbb66]), 0, .58);
        path(
          'M -140 3 C -29 10 68 2 158 1 Q 31 10 -140 3 M -71 10 Q -10 7 99 9 Q 31 10 -71 10',
          0xffdb8b,
          0,
          .59,
        );
      }, z * rand(r, .51, .97));
    }
    for (int j = 0; j < 3; j++) {
      final ridge = Path()..moveTo(-76, 315);
      for (int x = -75; x <= 624; x += 2) {
        final y =
            162 +
            19 * j +
            14 * sin(x * .016 + j * 4) +
            5 * cos(x * .042 + j) +
            rand(r, -1.7, 1.7);
        ridge.lineTo(x * 1.0, y);
      }
      ridge
        ..lineTo(627, 364)
        ..lineTo(-76, 364)
        ..close();
      path(
        ridge,
        grad(0, 144.0 + j * 22, 0, 214.0 + j * 22, [
          blend(0xde6853, 0x772850, j / 2),
          0xffb367,
        ]),
      );
      path(ridge, 0xffde86, .86);
    }
  }

  void lastLight() {
    dot(
      259,
      171,
      159,
      radial(
        259,
        171,
        159,
        [0xffef9d, 0xffb448, 0xffac64],
        [.89 + .08 * sin(t * .46), .23, 0],
      ),
    );
    for (int i = 0; i < 6; i++) {
      final x = (i * 139 + t * 3.3) % 842 - 151, y = 110.0 + 24 * sin(i * 7);
      place(x, y, 1, (x - 264) * .00065, () {
        path(
          'M -127 0 Q -28 -1 24 -4 Q 61 -1 138 0 Q -53 4 -127 0',
          0xffeda1,
          0,
          .38,
        );
      });
    }
  }

  void village() {
    const k = 0x6f2849;
    final r = Random(57);
    // Low rooftops and a warm skyline in the dip between two cypress stands.
    for (int i = 0; i < 74; i++) {
      final x = rand(r, -62, 601),
          y = 193 + 11 * sin(.044 * x) + rand(r, -10, 14);
      rect(
        x,
        y,
        rand(r, 10, 32),
        45,
        grad(x, y, x, y + 40, [0x963f50, 0xf08055]),
      );
      line(x, y, x + 10, y, 0xffcb74, .85);
      for (int j = 0; j < 3; j++) {
        rect(x + 2 + j * 3, y + 4, 1.5, 3, k);
      }
    }
    place(304, 195, 1, 0, () {
      for (final x in [-43.0, 40.0]) {
        place(x, 0, x < 0 ? .84 : 1, 0, () {
          rect(-3, -68, 6, 127, grad(-3, 0, 3, 0, [0xf18955, k, 0x502144]));
          for (final y in [-57.0, -41.0]) {
            rect(-5, y, 10, 3, k);
            line(-5, y, -5 + 10, y, 0xffdc75, .86);
            path(
              Path()
                ..moveTo(-5, y + 3)
                ..lineTo(0, y + 10)
                ..lineTo(5, y + 3),
              k,
            );
          }
          path('M -4 -66 L 0 -89 L 4 -66 Z', k);
          line(-4, -66, 0, -89, 0xffdb79, .74);
          dot(0, -90, 1.3, 0xffe17c);
        });
      }
      for (final dome in [
        (0.0, -17.0, 1.0),
        (-24.0, 0.0, .53),
        (24.0, 0.0, .53),
      ]) {
        place(dome.$1, dome.$2, dome.$3, 0, () {
          final fill = grad(-25, -3, 29, -9, [0xe06846, k, 0x57214b]);
          path(
            'M -24 92 L -24 -4 C -24 -22 -8 -24 0 -30 C 8 -24 24 -22 24 -4 L 24 92 Z',
            fill,
          );
          path(
            'M -24 -4 C -24 -22 -8 -24 0 -30 L 0 -36 M -26 -4 L 26 -4',
            0xffcf70,
            1.1,
          );
          dot(0, -33, 1.9, 0xfdd478);
          for (int i = -4; i <= 4; i++) {
            rect(i * 5.0 - 1, 1, 2, 5, 0xffbb56);
          }
        });
      }
    });
    for (int i = 0; i < 69; i++) {
      final x = rand(r, -55, 610);
      if ((x - 305).abs() < 56) continue;
      place(
        x,
        218 + sin(x * .022) * 7,
        rand(r, .61, 1.36),
        rand(r, -.07, .07),
        () {
          line(0, -7, 0, 72, k, 2.7);
          path(
            'M 0 7 Q -15 -8 0 -85 Q 14 -19 0 7',
            grad(-7, -4, 7, -4, [k, 0x542045, 0xc3664f]),
          );
          path(
            'M 0 0 L 0 -73 M 0 -22 Q -4 -29 -4 -40 M 0 -43 Q 4 -48 3 -60',
            0xffae58,
            .73,
            .66,
          );
        },
        rand(r, .38, 1.36),
      );
    }
    final shrubs = Random(122);
    for (int i = 0; i < 470; i++) {
      final x = rand(shrubs, -60, 610);
      dot(
        x,
        211 + sin(.013 * x) * 15 + 7 * cos(x * .026) + rand(shrubs, -4, 2),
        rand(shrubs, 2, 7),
        blend(0x562244, 0x9d4043, shrubs.nextDouble()),
      );
    }
    for (int j = 0; j < 4; j++) {
      final hill = Path()..moveTo(-76, 406);
      double height(double x) =>
          211 +
          33 * j +
          15 * sin(.013 * x + 2.6 * j) +
          7 * cos(x * .026 + .2 * j);
      for (int x = -75; x < 622; x += 2) {
        hill.lineTo(x * 1.0, height(x * 1.0));
      }
      hill
        ..lineTo(628, 468)
        ..lineTo(-76, 468)
        ..close();
      path(
        hill,
        grad(0, 200.0 + 33 * j, 0, 274.0 + 33 * j, [
          blend(0xf19a40, 0x537153, j / 3),
          0x6d3b45,
          0x352137,
        ]),
      );
      path(hill, 0xffad42, 2.5);
      for (int i = 0; i < 950; i++) {
        final x = rand(r, -65, 615), y = height(x) + rand(r, 0, 51);
        final z = rand(r, .22, .92) + j * .32;
        line(x, y, x - 1, y + 7 * z, 0x3c3135, z, .77);
        oval(
          x,
          y,
          2.48 * z,
          1.77 * z,
          blend(0xd95312, 0xffde55, r.nextDouble()),
        );
        dot(x, y + .3 * z, .92 * z, 0x6c282c);
      }
    }
    dot(254, 187, 107, radial(254, 187, 107, [0xffbf57, 0xfdbf72], [.55, 0]));
  }

  void sunflowerLeaf() {
    const shape =
        'M 0 0 C -13 2 -34 -16 -15 -36 L -17 -40 L -12 -42 Q -5 -50 -4 -64 Q 27 -45 21 -26 L 24 -23 L 21 -21 C 22 -3 11 6 0 0';
    outline(
      shape,
      grad(-24, -14, 14, -38, [0x212737, 0x13514b, 0x508451, 0xc9af41]),
      0x342336,
      1,
    );
    path('M 0 2 Q 3 -40 -4 -64 Q 8 -43 0 2', 0xffdb76);
    for (int k = 0; k < 4; k++) {
      final y = -5.0 - k * 11;
      path(
        Path()
          ..moveTo(1, y)
          ..quadraticBezierTo(13, y - 3, 18 - k * 3.0, y - 13)
          ..moveTo(1, y - 2)
          ..quadraticBezierTo(-10, y - 7, -16.0 + k * 2, y - 15),
        0xf8cb72,
        .76,
        .73,
      );
    }
    path(
      'M -4 -64 Q 25 -45 21 -26 L 24 -23 L 21 -21 Q 20 -7 16 -6',
      0xffd177,
      1,
    );
  }

  void hedge() {
    rect(-68, 352, 680, 150, grad(0, 352, 0, 424, [0x414332, 0x361134]));
    final r = Random(49);
    for (int j = 0; j < 198; j++) {
      final x = rand(r, -60, 600);
      place(
        x,
        rand(r, 351, 432),
        rand(r, .41, 1.35),
        rand(r, -1.5, 1.5),
        sunflowerLeaf,
      );
    }
  }

  // Two uneven whorls of folded rays around a spiral of disc florets.
  void sunflower(int variant) {
    final r = Random(509 + variant);
    for (int j = 0; j < 2; j++) {
      for (int k = 0; k < 27; k++) {
        final a = tau * (k + j * .5) / 27 + rand(r, -.037, .037);
        place(0, 0, rand(r, .86, 1.14), a, () {
          const petal =
              'M -2 -21 C -9 -34 -10 -43 -6 -51 Q -1 -58 -2 -67 C 12 -55 10 -44 7 -36 Q 4 -28 -2 -21';
          outline(
            petal,
            grad(
              -5,
              -29,
              3,
              -65,
              j == 0
                  ? [0x94312a, 0xe3630a, 0xffb21c]
                  : [0x9e3115, 0xf68a0d, 0xffd638, 0xffefa2],
            ),
            0x96391f,
            .72,
          );
          path(
            'M -2 -65 Q 0 -54 -6 -48 Q -10 -40 -1 -25 Q -6 -43 -2 -49 Q 0 -55 -2 -65',
            0xffea72,
            0,
            .85,
          );
          path(
            'M 0 -32 Q 6 -49 0 -58 M 3 -35 Q 8 -46 5 -51',
            0xc04d12,
            .62,
            .75,
          );
        }, rand(r, .89, 1.095) * (j == 0 ? 1 : .94));
      }
    }
    dot(0, 0, 31, radial(-5, -8, 39, [0x7c3123, 0x481728, 0x381623, 0xb14515]));
    for (int j = 0; j < 524; j++) {
      final a = 2.39996323 * j, radius = sqrt(j) * 1.34;
      final x = radius * cos(a), y = radius * sin(a);
      dot(x, y, 1.13, 0x321732);
      dot(
        x - .21,
        y - .55,
        rand(r, .44, 1.02),
        blend(0x9f4420, 0xffca2f, clamp((radius - 18) / 13)),
        rand(r, .49, 1),
      );
    }
    for (int j = 0; j < 86; j++) {
      final a = j * tau / 86;
      dot(31.5 * cos(a), 31.5 * sin(a), rand(r, .41, 1.4), 0xffc52e);
    }
  }

  void flowers() {
    // Pivot each plant at the root. A second, slightly later movement
    // carries the weight of the heads at the ends of their stems.
    for (final bloom in [
      (30.0, 368.0, 115.0, .55, .06, .68),
      (503.0, 374.0, 180.0, .58, -.02, .75),
      (227.0, 425.0, 151.0, .54, -.07, .8),
      (405.0, 404.0, 182.0, 1.03, .08, .87),
      (98.0, 395.0, 213.0, 1.27, .085, .9),
      (307.0, 442.0, 103.0, .76, .07, .97),
      (495.0, 393.0, 82.0, .7, -.1, .94),
    ]) {
      final x = bloom.$1, h = bloom.$3, z = bloom.$4, phase = .014 * x;
      final sway =
          .044 * sin(t * .95 + phase) + .016 * sin(t * 1.73 + phase * .75);
      place(x, bloom.$2, 1, bloom.$5 + sway, () {
        final stalk = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-16, -h * .52, 0, -h);
        path(stalk, 0x302337, z * 9);
        path(stalk, 0x50814b, z * 6.5);
        path(stalk.shift(p(-1.7 * z, 0)), 0xffcf6f, z * 1.6);
        for (int i = 0; i < 4; i++) {
          final f = .12 + i * .135, side = i.isEven ? 1.0 : -1.0;
          place(
            -32 * f * (1 - f),
            -h * f,
            z * (1.32 - i * .13),
            side * (.94 + i * .19 + .1 * sin(t * 1.36 + i + phase)),
            sunflowerLeaf,
          );
        }
        place(
          0,
          -h,
          z * bloom.$6,
          .17 * sin(phase) + .064 * sin(t * 1.09 + phase - .5),
          () {
            layer(x < 250 ? 'bloom1' : 'bloom2');
          },
          z * (.96 + .037 * cos(t * .81 + phase)),
        );
      });
    }
    // Warm specks caught in the last light between the flower heads.
    for (int i = 0; i < 53; i++) {
      final x = (64.2 * i + 5 * t) % 638 - 46,
          y = 180 + 182 * (.5 + .5 * cos(i * 9)) + 11 * sin(i + t * .72);
      dot(
        x,
        y,
        1.35 + .62 * sin(i + t),
        0xffed91,
        .43 + .34 * cos(t * 1.4 + i),
      );
    }
  }
}
