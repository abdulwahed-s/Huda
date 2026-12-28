part of 'm7.dart';

extension M7Flowers on M7Stage {
  List<int> get greens => const [
    [0x113e36, 0x247463, 0xcbc868],
    [0x12334b, 0x24727c, 0xe1ba73],
    [0x1b3d60, 0x628ea3, 0xccdec7],
    [0x113331, 0x418367, 0xe6c769],
    [0x1f5054, 0x609684, 0xd5d67b],
    [0x1b4748, 0x5d9083, 0xcbd679],
  ][id];

  void leaf(
    double x,
    double y,
    double len,
    double r, {
    bool pale = false,
    double width = 1,
  }) {
    place(x, y, len / 32, r, () {
      final cols = greens;
      const shape = 'M 0 0 C -13 -11 -2 -24 4 -32 C 3 -21 14 -8 0 0 Z';
      outline(
        shape,
        grad(-8, -12, 9, -19, pale ? [cols[1], cols[2], cols[1]] : cols),
        gleam,
        .63,
      );
      path('M 0 0 C 4 -10 -3 -17 4 -32 C 2 -22 14 -7 0 0', cols[0], 0, .4);
      path('M 0 0 C 4 -10 -3 -17 4 -32', gleam, .7);
      path(
        'M 1 -7 Q 5 -10 6 -15 M 1 -13 Q 4 -16 5 -20 M 0 -10 Q -4 -13 -5 -18 M 1 -17 Q -2 -20 -1 -24',
        gleam,
        .48,
        .78,
      );
    }, len / 32);
  }

  void bloom(
    double x,
    double y,
    double radius,
    double rot, {
    double open = 1,
    int? variety,
    bool second = false,
  }) {
    if (open <= 0) return;
    final k = variety ?? id;
    place(x, y, radius / 25 * (.15 + .85 * open), rot, () {
      final palette = [
        [0x8f2014, 0xe84a0e, 0xffb622, 0xfff69b],
        [0x95281c, 0xe38027, 0xffd374, 0xfff6c8],
        [0x18235f, 0x1b52af, 0x679cda, 0xe8f3ff],
        [0x7c1532, 0xba254b, 0xf98286, 0xffd8af],
        [0xa8264e, 0xea7975, 0xffc7aa, 0xfffbed],
        [0x321658, 0x64429a, 0xaf8cc5, 0xfff3d8],
      ][k];
      final colors = second && k == 0
          ? [0x701033, 0xbf2715, 0xf56123, 0xffc768]
          : second
          ? [palette[0], palette[2], palette[3], 0xfffce9]
          : palette;
      final petal = [
        'M 0 1 Q -11 -17 -4 -24 Q -3 -26 0 -24 Q 6 -26 5 -19 Q 6 -11 0 1',
        'M 0 0 C -12 -12 -7 -20 0 -26 C 8 -19 12 -15 0 0',
        'M 0 2 C -2 -8 -9 -16 -6 -23 L -3 -21 L 0 -27 L 3 -21 L 6 -24 Q 6 -14 0 2',
        'M 0 3 C -4 -4 -15 -11 -10 -20 Q -8 -25 -4 -24 Q 1 -28 6 -23 C 16 -16 7 -9 0 3',
        'M 0 2 C -24 -16 -7 -30 0 -23 C 9 -31 21 -11 0 2',
        'M 0 0 C -8 -9 -17 -9 -10 -20 C -6 -28 1 -20 6 -24 C 15 -22 9 -6 0 0',
      ][k];
      int count = [13, 6, 9, 8, 5, 3][k], rings = [3, 1, 2, 3, 1, 2][k];
      for (int j = 0; j < rings; j++) {
        final z = (1 - j * .213) * (j == 0 ? 1 : (.5 + .5 * open));
        for (int i = 0; i < count; i++) {
          place(0, 0, z, tau * (i + .48 * j) / count, () {
            c.scale(
              (.4 + .6 * open) * (k == 5 && j > 0 ? .72 : 1),
              .96 + .05 * cos(3.8 * i),
            );
            outline(petal, grad(-6, -4, 4, -25, colors), 0xffedb7, .63);
            path(
              'M 0 -3 Q -5 -12 -3 -19 M 0 -5 Q 4 -11 3 -18 M 0 -9 L 0 -21',
              colors[0],
              .53,
              .49,
            );
            path(
              'M 1 -8 Q 3 -13 1 -17 M -1 -7 Q -3 -12 -2 -16',
              light,
              .72,
              .7,
            );
            if (k == 5) path('M 0 -3 Q -5 -11 0 -17 Q 4 -12 0 -3', honey);
          });
        }
      }
      dot(
        0,
        0,
        k == 1 ? 9 : 6,
        radial(-2, -2, 8, [colors[1], colors[0], 0x641c18]),
      );
      for (int j = 0; j < 16; j++) {
        final a = j * tau / 16, r = (j.isOdd ? 6.4 : 9.4) * (k == 0 ? .74 : 1);
        line(0, 0, r * cos(a), r * sin(a), light, .54);
        dot(r * cos(a), r * sin(a), 1.04, j.isOdd ? 0xf3a127 : 0xffefad);
      }
      dot(0, 0, 3.1, 0x802516);
      dot(-.8, -.8, 1.4, honey);
    });
  }

  String get branch => const [
    'M 186 426 C 72 427 36 346 54 234 C 75 118 180 72 270 69',
    'M 151 429 C 51 438 52 360 51 276 C 50 203 55 166 127 149 C 187 142 196 89 270 66',
    'M 155 427 C 24 439 57 338 51 250 Q 44 183 87 149 L 151 86 Q 169 63 270 65',
    'M 169 429 C 63 438 43 380 54 290 C 27 218 64 153 125 147 C 159 103 202 81 270 67',
    'M 238 436 C 134 435 49 373 54 254 C 57 139 151 74 270 70',
    'M 158 429 C 49 437 57 364 50 274 C 45 138 146 65 270 65',
  ][id];

  void vines(double q) {
    if (q <= 0) return;
    final stem = d(branch);
    final m = stem.computeMetrics().first;
    mirror(() {
      trace(stem, q, greens[0], 2.6);
      trace(stem, q, gilt(48, 67, 168, 395), 1.55);
      for (int i = 0; i < 29; i++) {
        final f = .015 + i * .0339;
        final z = e(f - .007, min(1, f + .085), q);
        if (z <= 0) continue;
        final pos = m.getTangentForOffset(f * m.length)!;
        final a = pos.vector.direction + pi / 2;
        final x = pos.position.dx, y = pos.position.dy;
        if (i % 5 == 2) {
          place(x, y, z, a, () {
            if (i == 2 || i == 22 || i == 12) {
              path(
                'M 0 0 C -12 4 -29 -2 -24 -14 C -19 -25 -8 -16 -14 -10 Q -17 -7 -19 -11',
                gold,
                1.13,
              );
              dot(-17, -11, 2.1, gold);
            }
          });
          bloom(
            x,
            y,
            (i == 2 || i == 17) ? 19 : 15.5,
            a + .44,
            open: z,
            second: i % 2 == 1,
          );
        } else {
          leaf(
            x,
            y,
            (i.isOdd ? 21 : 18) * z,
            a + (i.isOdd ? -.98 : .75),
            pale: i % 4 == 1,
          );
          if (i % 3 == 0) {
            place(x, y, z, a, () {
              path('M 0 0 Q -14 -8 -12 -19', gold, 1);
              dot(-12, -19, 2.7, gilt(-15, -22, -10, -16));
            });
          }
        }
      }
    });
    bloom(270, id == 4 ? 69 : 65, 24, -.2, open: e(.89, 1, q));
  }
}
