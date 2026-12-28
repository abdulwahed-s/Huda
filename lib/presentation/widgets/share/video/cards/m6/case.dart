part of 'm6.dart';

extension M6Case on M6Stage {
  Future<void> prepareCase() async {
    await bake('velvet', box(0, 0, 540, 960), velvet);
    await bake('doors', box(0, 0, 540, 960), brocade, 2.35);
    await bake('posy', box(-172, -220, 374, 244), posy, 2.6);
  }

  void velvet() {
    rect(
      0,
      0,
      540,
      960,
      radial(201, 282, 723, [0x175760, 0x0c3444, 0x05172a, 0x050e1c]),
    );
    for (int j = 0; j < 4; j++) {
      place(j.isEven ? 0 : 540, j < 2 ? 0 : 960, j.isEven ? 1 : -1, 0, () {
        for (int i = 0; i < 4; i++) {
          place(i * 24.0, i * 24.0, 1, 0, () {
            const curlicue =
                'M 0 181 Q 3 91 56 89 C 148 86 76 -2 52 43 C 33 80 90 79 77 51 C 71 40 55 58 67 61 M 89 56 Q 91 3 181 0';
            path(curlicue, honey, .82, .23 - i * .04);
          }, 1);
        }
        for (int i = 0; i < 3; i++) {
          leaf(10 + 22.0 * i, 13, 27 + 12.0 * i, 2.16, pale: false);
        }
        bloom(20, 23, 14, .52, kind: 2);
      }, j < 2 ? 1 : -1);
    }
  }

  void brocade() {
    rect(
      0,
      0,
      540,
      960,
      grad(40, -31, 481, 960, [
        0x286b6a,
        0x12565b,
        0x08374b,
        0x0c5660,
        0x063d49,
      ]),
    );
    final dye = gilt(0, 0, 540, 960);
    for (int j = -1; j < 11; j++) {
      for (int i = -1; i < 6; i++) {
        place(112.0 * i + 46 + (j.isOdd ? 56.0 : 0.0), 24 + j * 94.0, 1, 0, () {
          for (int side = 0; side < 2; side++) {
            place(0, 0, side == 0 ? 1 : -1, 0, () {
              const scroll = 'M 0 -94 C 4 -46 50 -62 56 0 C 43 61 1 41 0 94';
              path(scroll, 0x79a788, 2.65, .46);
              path(scroll, 0xf7c36c, .7, .78);
              path(
                'M 0 55 C -2 28 37 41 41 4 C 44 -27 13 -25 23 -7 Q 29 2 35 -8 M 0 -69 Q 2 -42 21 -35 Q 34 -29 43 -39',
                0xd59f4e,
                1.1,
                .88,
              );
              path(
                'M 1 50 Q 20 36 12 25 Q 2 26 1 50 M 16 37 Q 31 39 36 22 Q 25 21 16 37 M 32 -9 Q 26 -14 33 -19 Q 39 -15 32 -9',
                0x5b9c86,
              );
              path('M 0 18 C 22 12 4 -13 13 -29 Q -1 -22 0 -6', 0xe8ba6a, 1.08);
              dot(0, -60, 2.7, honey);
              dot(45, -13, 1.45, gleam);
              dot(48, -19, 1.14, gleam);
            }, 1);
          }
          bloom(0, 2, 13, .15, kind: (i + j) % 3 == 0 ? 3 : 2);
          bud(0, -25, 9, 0);
        });
      }
    }
    for (int j = 0; j < 4; j++) {
      place(j.isEven ? 0 : 540, j < 2 ? 0 : 960, j.isEven ? 1 : -1, 0, () {
        const lobe =
            'M 14 230 L 14 14 L 230 14 C 158 21 203 66 133 63 C 93 62 126 115 85 109 C 30 102 96 173 46 174 Q 20 174 14 230 Z';
        path(lobe, grad(14, 12, 118, 118, [0x15575c, 0x102c40]));
        path(lobe, gilt(0, 0, 131, 129), 3);
        path(
          'M 29 115 C 66 86 63 38 109 31 Q 55 23 33 76 L 29 115',
          0xeeb659,
          1.52,
        );
        leaf(50, 69, 45, .3, pale: true);
        bloom(66, 64, 26, .28, kind: 3);
        bloom(36, 35, 15, 0, kind: 2);
        leaf(94, 49, 35, 1.44, pale: true);
        leaf(42, 89, 42, 3);
      }, j < 2 ? 1 : -1);
    }
    for (int i = 0; i < 2; i++) {
      place(i * 540.0, 0, i == 0 ? 1 : -1, 0, () {
        rule(3, 3, 264, 954, dye, 6);
        rule(13, 13, 244, 934, dye, 2.7);
        rule(19, 19, 232, 922, honey, 1);
        for (int j = 0; j < 93; j++) {
          dot(9, 20 + j * 10.0, 1.7, honey);
          dot(261, 20 + j * 10.0, 1.6, honey);
        }
      }, 1);
    }
  }

  void posy() {
    for (int j = 0; j < 9; j++) {
      final a = -1.1 + .25 * j, h = 102 + 50 * sin(j * 7.3);
      place(0, 0, h / 126, a, () {
        const stem = 'M 0 0 C -8 -53 20 -78 2 -126';
        path(stem, 0x07312d, 5);
        path(stem, honey, 2);
        for (int i = 0; i < 4; i++) {
          double y = -46.0 - i * 18;
          leaf(
            i == 0 ? 1 : 7,
            y,
            52 - 4.0 * i,
            (i.isEven ? -1 : 1) * .78,
            pale: (i + j) % 3 == 1,
          );
        }
        if (j.isEven) {
          bud(2, -126, 17, .12);
        } else {
          bloom(0, -129, 17, j + .35, kind: 2);
        }
      });
    }
    bloom(-46, -72, 33, .96, kind: 3);
    bloom(53, -83, 34, .45, kind: 2);
    bloom(19, -107, 44, -.08);
    bloom(-11, -52, 49, .31, kind: 0);
    bloom(39, -43, 21, .23, kind: 3);
  }

  void tag() {
    const cord =
        'M 0 0 C 32 39 12 85 -6 105 C -16 114 -27 103 -12 94 C 23 67 42 32 4 0';
    path(cord, 0x511827, 5);
    path(cord, gilt(0, 0, 56, 92), 2.95);
    place(
      -7,
      101,
      1,
      -.26 - .18 * sin(t * 3.3) * exp(-max(0.0, t - 1.9)) + .7 * e(3.6, 4.85),
      () {
        c.translate(21, -1);
        const edge =
            'M -24 -24 L 124 -24 Q 124 -12 138 -10 L 138 51 Q 124 52 124 66 L -24 66 Q -24 51 -38 51 L -38 -10 Q -24 -10 -24 -24 Z';
        shade(d(edge), 6, 11, 6, .42);
        path(edge, grad(-37, -22, 139, 70, [0xfffadf, 0xfbe7bd, 0xf0bc78]));
        path(edge, gilt(-38, -24, 138, 68), 3);
        place(3, 1.8, .93, 0, () {
          path(edge, bronze, 1.23);
        }, .91);
        dot(-21, 1, 6, bronze);
        dot(-21, 1, 3.5, 0x432235);
        path('M -21 1 Q -32 -8 -27 -24', honey, 2.65);
        write(
          to,
          51,
          23,
          24,
          142,
          face(to, 'Ai'),
          0x70372c,
          1,
          rtl: rtlText(to),
        );
      },
    );
  }

  void bowSide(double loose, int side) {
    final a = loose;
    place(0, 0, 1, side == 1 ? -.13 : .07, () {
      final back = Path()
        ..moveTo(-6, 2)
        ..cubicTo(
          51,
          -28 - 20 * a,
          117,
          -156 + 76 * a,
          164 + 24 * a,
          -80 + 69 * a,
        )
        ..cubicTo(198, -7, 91, 18, 8, 4)
        ..close();
      final deep = grad(37, -50, 176, 14, [
        0x6d142b,
        0xa72130,
        0x561426,
        0xb52231,
      ]);
      path(back, deep);
      path(back, 0xe89351, 1.25);
      final silk = grad(0, -67, 167, 4, [
        0x8e1526,
        0xf65b40,
        0xa61e29,
        0xed4737,
        0xff9863,
        0xb3212a,
        0x72172c,
      ]);
      final front = Path()
        ..moveTo(-7, -21)
        ..cubicTo(43, -35, 155, -124 + 95 * a, 173, -65 + 62 * a)
        ..cubicTo(164, 7 + 36 * a, 101, 45 + 17 * a, -1, 20)
        ..close();
      path(front, silk);
      path(front, 0xffcd71, 1.92);
      mask(front, () {
        for (int j = 0; j < 20; j++) {
          double z = j / 20;
          path(
            Path()
              ..moveTo(6, -19 + 39 * z)
              ..cubicTo(
                24,
                -51 + z * 91,
                132,
                -102 + 155 * z + 55 * a,
                169,
                -55 + 70 * a,
              ),
            z < .06 || z > .92
                ? light
                : j.isOdd
                ? 0xfcb07c
                : 0x591528,
            j % 3 == 1 ? 1.9 : .8,
            j == 1 || j == 19 ? 0.8 : .22,
          );
        }
      });
    }, 1 - a * .85);
  }

  void tail(double loose) {
    place(0, 0, 1, .235 * loose + .77 * e(4.23, 4.97), () {
      const shape =
          'M -8 3 C 30 60 29 117 66 160 Q 86 149 77 195 Q 120 207 167 175 L 138 160 L 153 133 C 61 151 131 16 27 -15 Z';
      shade(d(shape), 6, 8, 6, .38);
      path(
        shape,
        grad(23, 0, 87, 211, [
          0x821328,
          0xe43730,
          0xff8451,
          0xa21c2a,
          0x67142c,
          0xf06043,
          0xa6152e,
        ]),
      );
      path(shape, honey, 2.1);
      path('M 72 155 Q 100 138 122 163 Q 65 149 78 193', 0x73102a);
      path(
        'M 12 25 C 36 57 40 131 68 152 M 83 189 Q 104 201 155 174 M 37 16 C 98 73 66 135 140 138',
        light,
        1.25,
        .72,
      );
    }, 1 - loose * .32);
  }

  void silk() {
    final gather = e(2.77, 3.25), pull = e(3.18, 4.36), run = e(3.91, 5.54);
    final arrive = e(.79, 1.56);
    final dist = 648 * run - 8 * gather;
    for (int j = 0; j < 2; j++) {
      place(270, 469, j == 0 ? 1 : -1, 0, () {
        double x = 270 * (1 - arrive) + dist, w = 270 - x;
        if (w > 0) {
          final bend = (j == 0 ? -1 : 1) * sin(run * pi);
          final rise = -41 * sin(run * pi) + run * (j == 0 ? -91 : 126);
          Path stripe(double y) {
            return Path()
              ..moveTo(x, y + rise)
              ..cubicTo(
                x + w * .30,
                y + rise + 28 * bend,
                x + w * .7,
                y - 44 * bend,
                270,
                y,
              );
          }

          final band = stripe(-40)
            ..lineTo(270, 40)
            ..cubicTo(
              x + w * .7,
              40 - 44 * bend,
              x + w * .30,
              40 + rise + 28 * bend,
              x,
              40 + rise,
            )
            ..quadraticBezierTo(x - 21 * pull, rise, x, rise - 40)
            ..close();
          shade(band, 2, 7, 5, .47);
          path(
            band,
            grad(x, rise - 41, x - rise * .28, rise + 41, [
              0xffbd75,
              0xe84a36,
              0xc02b2c,
              0xa51b2b,
              0xe03431,
              0x891728,
            ]),
          );
          for (double y in [-36.0, -32.0, 32.0, 36.0]) {
            path(stripe(y), gilt(0, 0, 269, 0), 1.3);
          }
        }
      }, 1);
    }
    final z = e(1.02, 1.72) + .047 * sin(pi * e(1.02, 1.72));
    if (z <= 0) return;
    for (int j = 1; j >= 0; j--) {
      final dir = j == 0 ? 1.0 : -1.0;
      place(
        270 + dir * dist,
        469 - 41 * sin(run * pi) + run * (j == 0 ? -91 : 126),
        dir * z,
        dir * (.08 * gather + .38 * run),
        () {
          place(0, 0, 1, j == 0 ? -.02 : .07, () {
            tail(pull);
          });
        },
        z,
      );
    }
    place(
      270 + dist,
      469 - 41 * sin(run * pi) - run * 91,
      z,
      -.05 * pull + .38 * run,
      () {
        layer('posy');
        tag();
      },
    );
    for (int j = 1; j >= 0; j--) {
      final dir = j == 0 ? 1.0 : -1.0;
      place(
        270 + dir * dist,
        469 - 41 * sin(run * pi) + run * (j == 0 ? -91 : 126),
        dir * z * (1 - .1 * gather + .1 * pull),
        dir * (.08 * gather + .38 * run),
        () {
          final unroll = 1 - e(.49, 1, pull);
          place(0, 0, unroll, 0, () {
            bowSide(pull, j);
          }, .45 + .55 * unroll);
        },
        z,
      );
    }
    place(
      270 + dist,
      469 - 41 * sin(run * pi) - run * 91,
      z * (1 - .22 * pull),
      .38 * run,
      () {
        const knot =
            'M -28 -25 Q -5 -39 29 -24 Q 18 -3 29 28 Q 12 40 -27 29 Q -17 -4 -28 -25';
        path(
          knot,
          grad(-27, 0, 30, 5, [
            0x851229,
            0xee5440,
            0xff9664,
            0xbf2633,
            0x65152c,
          ]),
        );
        path(knot, honey, 2);
        path('M -18 -26 Q -8 0 -17 31 M 17 -25 Q 6 6 19 31', 0xffcf76, 1.39);
      },
    );
  }

  void covers(double f) {
    for (int j = 0; j < 2; j++) {
      place(540.0 * j, 480, j == 0 ? 1 : -1, 0, () {
        double theta = f * pi * .968;
        double depth = sin(theta) / 938;
        final a = cos(theta) - 270 * depth;
        if (a.abs() < .00005) return;
        final m = Float64List.fromList([
          a,
          0,
          0,
          -depth,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
        ]);
        c.transform(m);
        c.translate(0, -480);
        c.clipRect(box(0, 0, 270, 960));
        if (a > 0) {
          if (j == 1) {
            c.translate(540, 0);
            c.scale(-1.0, 1.0);
          }
          layer('doors');
          rect(0, 0, 540, 960, 0x040425, .55 * sin(theta));
        } else {
          rect(
            0,
            0,
            270,
            960,
            grad(0, 0, 270, 0, [0x38272a, 0xb2763e, 0xe8b35e, 0x92623b]),
          );
          rule(9, 10, 251, 940, light, 2.3);
          rule(15, 16, 239, 928, bronze, 2);
          for (int i = 0; i < 8; i++) {
            place(136, 66 + i * 118.0, 1, i * pi, () {
              path(
                'M 0 -54 C 11 -8 85 -26 0 53 C -84 -24 -9 -4 0 -54',
                light,
                2,
              );
              bloom(0, 0, 24, 0, kind: 2);
            });
          }
        }
      }, 1);
    }
  }

  void presentation() {
    layer('velvet');
    double f = e(5.61, 7.64), zoom = e(5.87, 7.66), arrive = e(-.25, 2.5);

    double scale = .673 + .045 * arrive + .032 * e(2.2, 4.9) - .016 * e(5, 5.6);
    final z = mix(scale, 1, zoom);
    place(270, 480, z, -.092 + .084 * e(0, 5.56) + .008 * zoom, () {
      c.translate(-270, -480);
      if (zoom < .88) {
        shade(
          Path()..addRect(box(0, 0, 540, 960)),
          10,
          23,
          28,
          .72 * (1 - zoom),
        );
      }
      if (t < 5.61) {
        c.save();
        c.clipRect(box(0, 0, 540, 960));
        rect(0, 0, 540, 960, 0x09283a);
        for (int j = 0; j < 2; j++) {
          place(j * 540.0, 0, j == 0 ? 1 : -1, 0, () {
            trace(
              d('M 270 480 L 270 7 L 7 7 L 7 953 L 270 953 L 270 480'),
              e(-.36, 1.23),
              gilt(0, 0, 270, 960),
              3,
            );
            for (int i = 0; i < 8; i++) {
              place(136, 66 + i * 118.0, 1, 0, () {
                trace(
                  d('M 0 -54 C 11 -8 85 -26 0 53 C -84 -24 -9 -4 0 -54'),
                  e(-.08 + i * .04, .73 + i * .04),
                  honey,
                  1.2,
                );
              });
            }
          }, 1);
        }
        for (int i = 0; i < 5; i++) {
          for (int j = 0; j < 10; j++) {
            place(46 + 112.0 * i + (j.isOdd ? 56 : 0), 24 + 94.0 * j, 1, 0, () {
              for (int sign in [-1, 1]) {
                place(0, 0, sign.toDouble(), 0, () {
                  trace(
                    d(
                      'M 0 55 C -2 28 37 41 41 4 C 44 -27 13 -25 23 -7 Q 29 2 35 -8',
                    ),
                    e(-.19 + (i + j) * .035, .95),
                    honey,
                    1.02,
                    .77,
                  );
                }, 1);
              }
            });
          }
        }
        final w = e(.14, 1.48);
        if (w > 0 && w < 1) {
          group(() {
            final edge = Path();
            for (int j = 0; j < 200; j++) {
              double angle = tau * j / 200,
                  rad = w * (625 + 12 * sin(13 * angle) + 8 * sin(angle * 31));
              double x = 270 + rad * .86 * cos(angle),
                  y = 480 + rad * sin(angle);
              if (j == 0) {
                edge.moveTo(x, y);
              } else {
                edge.lineTo(x, y);
              }
            }
            c.clipPath(edge..close());
            layer('doors');
          });
        } else if (w >= 1) {
          layer('doors');
        }
        c.restore();
        if (t < 5.56) silk();
      } else {
        folio(zoom * (1 - e(7.58, 9.51)));
        if (f < 1) {
          double w = 270 * (1 - e(.06, .5, f));
          if (w > 0) {
            rect(
              0,
              0,
              w,
              960,
              grad(0, 0, w, 0, [0x20142b, 0x20142b], null, [.56, 0]),
            );
            rect(
              540 - w,
              0,
              w,
              960,
              grad(540, 0, 540 - w, 0, [0x20142b, 0x20142b], null, [.56, 0]),
            );
          }
          covers(f);
        }
      }
    });
  }
}
