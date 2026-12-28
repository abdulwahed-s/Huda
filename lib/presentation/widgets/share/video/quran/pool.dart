part of 'm8.dart';

/// How the rose fountain sets one ayah: the Arabic size and lines, the
/// translation lines (dropped when they don't fit) and the pool's radius,
/// all on the film's 540-wide page.
typedef PoolSetting = ({
  double size,
  List<String> aLines,
  List<String> eLines,
  double leading,
  double radius,
});

extension PoolType on Sketch {
  PoolSetting poolSetting(String arab, String english, bool tRtl, String tFont) {
    var size = 43.0;
    var aLines = balanced(arab, size, true),
        eLines = balanced(english, 23, tRtl, 433, tFont);
    // Preserve the complete single reading. Reclaim the English measure
    // on a very long ayah before using the denser setting.
    double block() => size * 1.6 * (aLines.length - 1);
    while (size > 32 && block() + 34 * (eLines.length - 1) > 407) {
      size -= 1;
      aLines = balanced(arab, size, true);
    }
    if (block() + 34 * (eLines.length - 1) > 407) {
      eLines = [];
      while (block() > 564 && size > 23) {
        size -= 1;
        aLines = balanced(arab, size, true, 453);
      }
    }
    final leading = size * (eLines.isEmpty ? 1.48 : 1.6);
    final room = eLines.isEmpty ? 675.0 : 576.0 - (eLines.length - 1) * 34;
    final radius = min(236.0, (room - leading * (aLines.length - 1)) / 2);
    return (
      size: size,
      aLines: aLines,
      eLines: eLines,
      leading: leading,
      radius: radius,
    );
  }
}

/// The loop's legibility test, measured with the loop's own typesetting:
/// the Arabic of [surah]:[ayah] alone (a translation is dropped first when
/// it doesn't fit). An ayah fits when the Arabic keeps at least
/// [loopMinArabicSize] (of 43 on the 540-wide page; ×2 at 1080p) and the
/// fountain keeps a pool of at least [loopMinRadius].
const loopMinArabicSize = 30.0, loopMinRadius = 120.0;

PoolSetting loopSetting(String arabic, int ayah) =>
    Sketch(_palette(QuranLook.roseFountain.index)).poolSetting(
      '$arabic ﴿${arabicNumber(ayah)}﴾',
      '',
      false,
      FilmFonts.regular,
    );

bool loopFits(String arabic, int ayah) {
  final s = loopSetting(arabic, ayah);
  return s.size >= loopMinArabicSize && s.radius >= loopMinRadius;
}

extension M8Pool on QuranStage {
  // All animated arguments below are periodic over 2π. The camera belongs to
  // the pool and its mounting, so the text never moves by a pixel.
  Future<void> preparePool() async {
    await bake('stone', box(-110, -110, 220, 220), marble, 2.2);
    await bake('mosaic', box(-268, -259, 536, 518), mosaic, 2.15);
    await bake('porcelain', box(-230, -230, 460, 460), porcelain, 2.17);
  }

  void mosaic() {
    shade(Path()..addOval(box(-243, -243, 486, 486)), 2, 7, 8, .78);
    for (int j = 0; j < 2; j++) {
      for (int i = 0; i < 32; i++) {
        place(0, 0, 1, tau * (i + .5 * j) / 32, () {
          const tess = 'M 0 -205 L -21 -226 L 0 -250 L 21 -226 Z';
          outline(
            tess,
            i.isEven ? 0x0f5967 : 0x0a2b4b,
            gilt(0, -202, 0, -248),
            1.5,
          );
          path(
            'M -10 -226 L 0 -242 L 10 -226 L 0 -216 Z',
            j == 0 ? 0x29a9a2 : 0xf5c677,
            .98,
          );
          dot(0, -236, 2, j == 0 ? 0x148881 : gleam);
        });
      }
    }
    for (int i = 0; i < 16; i++) {
      place(0, 0, 1, tau * i / 16, () {
        place(0, -233, 1, 0, () {
          jewel(16);
        });
      });
    }
    for (double r in [217, 224, 228]) {
      oval(0, 0, r, r, gilt(-r, 0, r, r), r == 224 ? 6 : 2);
    }
    dot(
      0,
      0,
      218,
      radial(-64, -91, 357, [0x39c1b2, 0x08777b, 0x023c51, 0x03263a]),
    );
    for (int i = 0; i < 24; i++) {
      place(0, 0, 1, tau * i / 24, () {
        path('M 0 0 L -27 -215 L 0 -185 L 27 -215 Z', 0x89ebc6, .8, .3);
        path('M 0 -40 L 17 -142 L 0 -172 L -17 -142 Z', 0x024959, 1, .53);
        path('M 0 -36 L 11 -125 L 0 -152 L -11 -125 Z', 0x65dcb2, .8, .42);
        path('M 0 -194 L -9 -207 L 0 -215 L 9 -207 Z', 0x93e1ca, 0, .38);
      });
    }
    path(star(112, 12, .43), 0x8cdbc1, 1, .39);
    path(star(84, 12, .51), 0x0f827e, 1.5, .39);
    final rnd = Random(84);
    for (int i = 0; i < 1320; i++) {
      double a = rand(rnd, 0, tau), l = 214 * sqrt(rnd.nextDouble());
      dot(
        l * cos(a),
        l * sin(a),
        rand(rnd, .34, 1.34),
        i % 2 == 0 ? 0xffeca7 : 0x00454d,
        .32,
      );
    }
    dot(
      0,
      0,
      219,
      radial(
        0,
        0,
        219,
        [0x031934, 0x052532, 0x052233, 0x00172d],
        [0, .04, .11, .62],
      ),
    );
  }

  void porcelain() {
    oval(0, 0, 218, 218, gilt(-220, -83, 200, 80), 2.4);
    oval(0, 0, 222, 222, 0x006063, 3);
    for (int i = 0; i < 224; i++) {
      final a = tau * i / 224;
      dot(222 * cos(a), 222 * sin(a), 1.43, gleam);
    }
  }

  // The scallops meet on the bisectors of an eight-pointed tile. Stack the
  // stone mouldings on one side of a shadow to keep the lip above the water.
  Path scallop(double r) {
    final shape = Path();
    for (int i = 0; i < 8; i++) {
      final a = tau * i / 8;
      double x(double d) => r * sin(a + d);
      double y(double d) => -r * cos(a + d);
      if (i == 0) shape.moveTo(x(-pi / 8), y(-pi / 8));
      shape.cubicTo(
        x(-.34) * 1.39,
        y(-.34) * 1.39,
        x(.34) * 1.39,
        y(.34) * 1.39,
        x(pi / 8),
        y(pi / 8),
      );
    }
    return shape..close();
  }

  void marble() {
    final rim = scallop(64);
    shade(rim, 8, 12, 7, .73, 0x001629);
    path(rim.shift(p(2, 6)), 0x305558, 3);
    final stone = grad(-43, -72, 52, 73, [
      0xfff7d6,
      0xf6deb6,
      0xfff9dd,
      0xdbac73,
      0xe2c693,
    ]);
    path(
      rim.shift(p(2, 5)),
      grad(-68, -30, 74, 42, [0x8b654d, 0xd4a96a, 0x683d33, 0x86614a]),
    );
    path(rim, stone);
    path(rim, 0xfff1b5, 1.8);
    path(scallop(61), 0x97603c, 1.1);
    path(scallop(54), gilt(-56, -42, 56, 47), 3);
    for (int j = 0; j < 8; j++) {
      place(0, 0, 1, tau * (j + .5) / 8, () {
        path(
          'M 0 -59 C -9 -65 -16 -65 -20 -61 M 0 -59 C 9 -65 16 -65 20 -61',
          0xac6538,
          .8,
        );
        place(0, -59, 1, 0, () {
          outline(star(5, 8, .71), 0x187574, gold, .86);
          dot(0, 0, 1.3, gleam);
        });
      });
    }
    path(scallop(52), grad(-34, -45, 34, 45, [0x8f633d, 0xf3cd8e, 0xfff7cc]));
    final inside = scallop(48);
    outline(
      inside,
      radial(8, 5, 65, [0x1f9793, 0x36bbaa, 0x076277, 0x082c47]),
      0x735339,
      1.1,
    );
    for (int i = 0; i < 16; i++) {
      place(0, 0, 1, tau * i / 16, () {
        path('M 0 -17 L -8 -41 L 0 -48 L 8 -41 Z', 0xbfffe3, .85, .48);
      });
    }
    path(star(40, 8, .55), 0x023954, 1.5, .8);
    path(star(37, 8, .55), 0xffeda3, 1.1, .76);
  }

  void fountain(double q) {
    layer('stone');
    // Reflected rings on the upper bowl, then four spills from the
    // carved channels. Irregular bright threads travel out to each landing.
    for (int i = 0; i < 4; i++) {
      final f = (q * 6 / tau + i / 4) % 1;
      oval(0, 0, 14 + f * 36, 14 + f * 36, 0xd8fff4, 1.5, .49 * sin(pi * f));
    }
    for (int i = 0; i < 4; i++) {
      final a = tau * i / 4;
      place(0, 0, 1, a, () {
        final hit = 112 + 4 * sin(3 * q + i * 2) + 2 * cos(5 * q + i);
        final spray = 2 * sin(q * 4 + i);
        dot(
          0,
          -hit,
          25,
          radial(0, -hit, 25, [0xd2ffed, 0x54cac3, 0x0a80a4], [.77, .26, 0]),
        );
        for (int j = 0; j < 4; j++) {
          final f = (j / 4 + q * 4 / tau + .122 * i) % 1;
          final r = 6 + f * 58;
          oval(0, -hit, r, r, 0x064961, 2, .24 * sin(pi * f));
          oval(0, -hit, r + 1, r + 1, 0xdcffe7, 1, .46 * sin(pi * f));
        }
        // Broad water over the lip breaks into a narrowing, broken cascade.
        const fall =
            'M -13 -52 C -11 -63 -16 -75 -8 -88 Q -2 -99 -6 -112 Q 2 -105 5 -113 C 4 -93 13 -90 13 -74 Q 11 -68 13 -52 Q 0 -48 -13 -52';
        path(d(fall).shift(p(2, 3)), 0x082b33, 0, .35);
        path(
          fall,
          grad(
            0,
            -51,
            0,
            -112,
            [0x299f9d, 0xadf1dc, 0x75d4c8, 0x299fa4],
            null,
            [.54, .92, .76, 0],
          ),
        );
        for (int j = 0; j < 10; j++) {
          final dx = (j - 4.5) * 2.5;
          final flow = Path()
            ..moveTo(dx, -49)
            ..cubicTo(dx * .8, -64, dx * 1.3, -78, dx * .62 + spray, -92)
            ..quadraticBezierTo(dx * .44 + spray * 2, -100, dx * .56, -hit);
          path(
            flow,
            grad(
              0,
              -49,
              0,
              -hit,
              [0xa1eee3, 0xfffff3, 0xfffec7, 0xb1fff2],
              null,
              [0, .8, .52, 0],
            ),
            1.62,
            .73 + .22 * sin(q * 5 + j),
          );
        }
        for (int j = 0; j < 54; j++) {
          final f = (16 * q / tau + j * .618) % 1;
          final x = sin(j * 17.0 + q * 3) * (11 - 5 * f) + spray * f;
          final y = -53 - (hit - 53) * f;
          line(x, y, x * .96, y - 2 - 4 * f, 0xfcffde, 1.4, sin(pi * f) * .8);
          final d = sin(j * 9 + i + 3 * q), z = cos(j * 3 + 4 * q + i);
          final rad = 6 + 9 * sin(16.74 * j);
          dot(rad * d, -hit + rad * z, 1.4 + .76 * z, 0xebfff1, .69 + .29 * d);
        }
      });
    }
    dot(0, 1, 17, 0x08566b);
    dot(0, 0, 16, gilt(-12, -13, 12, 13));
    dot(0, 0, 12, 0xc37331);
    dot(0, 0, 10, 0x71d4c2);
    for (int i = 0; i < 19; i++) {
      final a = tau * i / 19, h = 8 + 6 * sin(i + q * 4);
      dot(h * cos(a), h * sin(a), 2 + .73 * cos(3 * q + i), 0xecfff1, .83);
    }
    dot(-2, -2, 6, 0xfffee3);
  }

  // Damask roses, from broad recurved outer petals down to the folded heart.
  void rose(double q, int variety) {
    final r = Random(96 + variety);
    final dark = variety == 0 ? 0x8f153a : 0x992145;
    final hot = variety == 0 ? 0xd2123c : 0xff796b;
    final pearl = variety == 0 ? 0xff9c8f : 0xffdeac;
    shade(Path()..addOval(box(-38, -38, 76, 76)), 3, 6, 4, .67);
    dot(0, 0, 33, dark);
    const petal =
        'M -26 -9 C -39 -23 -27 -39 -15 -37 C -8 -45 2 -39 10 -39 Q 30 -36 30 -17 C 25 -1 13 -22 -2 -12 Q -16 -6 -26 -9';
    for (int j = 0; j < 5; j++) {
      final n = 6 - j ~/ 2;
      final open = 1 + .096 * sin(q + j * .62);
      for (int k = 0; k < n; k++) {
        final a = tau * k / n + j * 1.71 + rand(r, -.22, .22);
        place(0, 0, (1 - j * .171) * open * rand(r, .94, 1.04), a, () {
          outline(
            petal,
            radial(-4, -7, 37, [0x741337, dark, hot, pearl]),
            dark,
            .77,
          );
          path(
            'M -28 -16 Q -21 -31 -11 -32 Q 8 -38 21 -27 Q 8 -41 -13 -36 Q -25 -35 -28 -16',
            pearl,
            0,
            .68,
          );
          path(
            'M -27 -12 Q -31 -32 -15 -37 Q -2 -39 7 -38 M 7 -37 Q 26 -37 30 -18',
            0xffedc1,
            .95,
            .88,
          );
          path(
            'M -14 -25 Q -3 -32 12 -22 M -22 -21 Q -20 -26 -15 -28',
            pearl,
            .78,
            .6,
          );
        });
      }
    }
    dot(0, 0, 8, dark);
    path(
      'M -7 3 C -12 -10 11 -14 8 -1 C 7 7 -5 10 -5 0 Q -3 -6 3 -2 Q 6 2 0 2',
      pearl,
      2.2,
    );
  }

  void roseSpray(double q) {
    final vine = d('M 153 -115 Q 235 -15 158 111');
    path(vine, 0x173038, 4.5);
    path(vine, 0xeaba5b, 1);
    final m = vine.computeMetrics().first;
    for (int i = 0; i < 19; i++) {
      final pos = m.getTangentForOffset(i * m.length / 18)!.position;
      final a = atan2(pos.dy, pos.dx);
      final bend = i.isEven ? -.33 : 1.21;
      place(
        pos.dx,
        pos.dy,
        1,
        -pi * .5 + a + bend * pos.dy.sign + .08 * sin(q + i),
        () {
          blade(i.isEven ? 35 : 42, 0x0d443c, 0x9aab43);
        },
      );
    }
    for (final side in [-1.0, 1.0]) {
      place(158, side * 38, 1, 0, () {
        for (int i = 0; i < 4; i++) {
          place(
            0,
            0,
            1,
            -pi * .5 + side * (-.4 + .56 * i + .06 * sin(q + i)),
            () {
              blade(41, 0x0a4739, 0x829c3f);
            },
          );
        }
      });
    }
    place(170, -48, .56, .4, () {
      rose(q + .88, 1);
    });
    place(181, 37, .67, 1.7, () {
      rose(q - .5, 1);
    });
    place(158, -2, 1, .7, () {
      rose(q, 0);
    });
  }

  void petals(double q) {
    final r = Random(594);
    const shape =
        'M -9 -4 C -12 -10 -6 -12 -2 -11 C 3 -13 11 -12 11 -6 Q 12 2 2 9 Q -6 8 -9 -4';
    for (int j = 0; j < 25; j++) {
      final a = j * 2.4 + .23 * sin(q + j * .37) + .055 * sin(2 * q - j);
      final radius = rand(r, 134, 196) + 7 * cos(2 * q - 3 * j);
      final z = rand(r, .38, 1.0);
      final x = radius * cos(a), y = radius * sin(a);
      place(x, y, z, .44 * j + .68 * sin(2 * q + j), () {
        path(d(shape).shift(p(3, 4)), 0x002039, 0, .56);
        outline(
          shape,
          grad(-7, -9, 6, 8, [0xffb190, 0xf44758, 0xc21849, 0xffb595]),
          0xffb398,
          .66,
        );
        path(
          'M -9 -5 Q 3 -9 10 -4 Q 3 -12 -9 -5 M -5 -3 Q -2 4 2 8 Q -3 4 -5 -3',
          0xffdeae,
          0,
          .73,
        );
      }, z * (.83 + .15 * sin(3 * q + j)));
    }
  }

  void surface(double q) {
    // Wandering reflected lattice. No expanding circles.
    final r = Random(56);
    for (int j = 0; j < 9; j++) {
      final v = Path();
      for (int x = -245; x <= 245; x += 4) {
        double a = x * .026 + q + j,
            y = sin(a) * 9 + sin(2 * a + j) * 4 + 6 * sin(x * .018 - 2 * q);
        if (x == -245) {
          v.moveTo(x * 1.0, y);
        } else {
          v.lineTo(x * 1.0, y);
        }
      }
      place(0, -193 + j * 46.0 + 9 * sin(q + j * 2), 1, .16 * cos(q + j), () {
        c.drawPath(
          v,
          brush(0xdbffcc, 5, .1)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        path(v, 0xc0feea, 1.2, .12 + .06 * cos(q * 2 + j));
      });
    }
    for (int j = 0; j < 168; j++) {
      final x = rand(r, -205, 205), y = rand(r, -209, 209), a = j * .67 + q * 2;
      place(
        x + 7 * sin(a),
        y + 3 * cos(a),
        rand(r, .47, 1.4),
        .13 * sin(a),
        () {
          path(
            'M -16 0 Q -2 -3 8 0 Q 17 3 22 -2 Q 17 5 6 1 Q -2 -2 -16 0',
            0xb4ffdf,
            0,
            .16 + .12 * cos(q * 3 + j),
          );
        },
      );
    }
    for (int i = 0; i < 12; i++) {
      final x = 128 * cos(q + i * 4.3), y = 140 * sin(2 * q + i * 2.4);
      place(x, y, 1, -.28, () {
        oval(0, 0, 142, 15, radial(0, 0, 143, [0xf7ffbf, 0x9ee7d1], [.07, 0]));
      });
    }
  }

  void pool() {
    final q = cycle % tau;
    final aText = rows.first;
    final english = aText.translation?.trim() ?? '';
    final tFont = translationFont(english), tRtl = translationRtl(english);
    final (:size, :aLines, :eLines, :leading, :radius) = poolSetting(
      '${aText.arabic} ﴿${arabicNumber(aText.ayah)}﴾',
      english,
      tRtl,
      tFont,
    );
    assert(radius >= 43, 'Insufficient headroom for pool');
    if (radius > 214) {
      mirror(() {
        place(31, 32, 1, 0, () {
          const fil =
              'M 0 98 C 12 28 66 60 107 0 Q 67 33 40 19 C 8 1 -5 52 18 53 Q 38 51 24 34 Q 17 31 16 40';
          path(fil, gilt(0, 0, 93, 77), 1.4);
          place(20, 40, 1, 0, () {
            jewel(9);
          });
          final stem = d('M 15 27 Q 30 9 52 15 Q 75 23 105 1');
          path(stem, gold, 1.2);
          final m = stem.computeMetrics().first;
          for (int j = 0; j < 7; j++) {
            final a = m.getTangentForOffset(m.length * (.08 + j * .12))!;
            place(a.position.dx, a.position.dy, .84, -a.angle + .77, () {
              blade(14, 0x298474, gold);
            });
          }
        });
      });
    }
    place(
      270,
      29 + radius,
      (radius / 250) * (1 + .006 * cos(q)),
      .007 * sin(q),
      () {
        layer('mosaic');
        mask(Path()..addOval(box(-218, -218, 436, 436)), () {
          surface(q);
          fountain(q);
          petals(q);
          place(0, 0, 1, -.67 + .017 * sin(q), () {
            roseSpray(q);
          });
          place(0, 0, 1, 2.42 + .019 * cos(q), () {
            roseSpray(q + 2.2);
          });
        });
        layer('porcelain');
      },
    );
    final first = 584 + 2 * (radius - 236);
    lines(aLines, first, leading, size, 'uthmanic', ink, 1, rtl: true);
    final ruleY =
        first + leading * (aLines.length - 1) + (eLines.isEmpty ? 55 : 84);
    divider(labels.reference(title, aText.ayah), ruleY, 1);
    if (eLines.isNotEmpty) {
      lines(eLines, ruleY + 59, 34, 23, tFont, ink, 1, rtl: tRtl);
    }
    huda(270, 893, .83);
  }
}
