part of 'm9.dart';

extension M9World on M9Stage {
  bool get blue => card == '23';

  bool get travel => card == '22';

  double get life => clamp(t / painting);

  double get advance => e(0, base - 2);

  double get lum => e(1, painting);

  Rect get field => const Rect.fromLTWH(0, 28, 540, 440);

  Future<void> prepareWorld() async {
    await bake('clouds', box(-120, 30, 780, 335), clouds, 3);
    await bake('range', field, range, 3);
    await bake('main', field, () {
      [roofs, arafah, pool, hills, orchard, sill, meadow][id]();
    }, 3);
    await bake('near', field, () {
      [supper, desert, almond, verge, harvest, jasmine, portal][id]();
    }, 3);
  }

  void world() {
    final drift = (1 - advance) * 14 + 4 * sin(.196 * t);
    sky();
    place(270 + drift * .24, 253, 1.01 + .035 * (1 - retreat), 0, () {
      c.translate(-270, -253);
      layer('range');
    });
    place(270 + drift * .41, 253, 1.01 + .02 * (1 - retreat), 0, () {
      c.translate(-270, -253);
      layer('main');
      if (id == 2) ripples();
      if (id == 3) hearth();
      if (id == 6) river();
    });
    place(270 + drift * .68, 253, 1.01 + .06 * (1 - retreat), 0, () {
      c.translate(-270, -253);
      layer('near');
      [tea, sand, blossoms, wildFlowers, grapes, fire, sapling][id]();
    });
  }

  void sky() {
    final palette = [
      blue
          ? [0x101535, 0x344e89, 0x72a7c9, 0xffc999]
          : [0x322257, 0xb34a75, 0xfa715d, 0xffce72],
      [
        card == "27" ? 0x73b7ce : 0x567591,
        card == "27" ? 0xffbc80 : 0xf09688,
        0xffbf73,
        0xffefbc,
      ],
      [0x070d38, 0x193573, 0x3b83a1, 0xf4bbab],
      [0x295884, 0x80b0c5, 0xffc493, 0xffefbe],
      [0x68acc1, 0xffd77c, 0xffdf8b, 0xfcb752],
      [
        0x111739,
        card == "37" ? 0x213568 : 0x423d7c,
        blend(0x73538b, 0xe58187, lum),
        blend(0xe19087, 0xffdc97, lum),
      ],
      [0x6abcc0, 0xffed98, 0xffc165, 0xfff3bf],
    ][id];
    final y =
        [263.0, 251.0, 304.0, 261.0, 310.0, 314.0, 275.0][id] -
        (id == 5 ? 45 * lum : 0);
    rect(0, 0, 540, 470, grad(0, 84, 0, y, palette, [0, .45, .78, 1]));
    if (id == 0 || id == 2 || id == 5) {
      final r = Random(412);
      for (int i = 0; i < 152; i++) {
        double x = rand(r, 57, 481), y = rand(r, 90, 248);
        dot(
          x,
          y,
          rand(r, .27, i % 14 == 0 ? 1.52 : .86),
          light,
          (1 - e(165, 251, y)) * rand(r, .42, 1),
        );
      }
    }
    final x =
        [305.0, 184.0, 270.0, 173.0, 253.0, 279.0, 213.0][id] +
        life * 6 +
        (id == 1 && card != "08" ? (int.parse(card) % 4) * 8 : 0);
    final my =
        [
          blue ? 165.0 : 245.0,
          222.0,
          187.0 + 58 * (1 - e(1.71, 5.88)),
          185.0,
          210.0,
          172.0,
          231.0,
        ][id] -
        (advance * 14 + life * 14) * (id == 0 && !blue ? -.43 : 1);
    final rad = [blue ? 16.0 : 24.0, 25.0, 39.0, 24.0, 35.0, 16.0, 36.0][id];
    final lunar = (id == 0 && blue) || id == 2 || id == 5;
    dot(
      x,
      my,
      rad * 4,
      radial(
        x,
        my,
        rad * 4,
        lunar ? [0xfefbea, 0x83ddff, 0x687edd] : [light, 0xffe282, 0xffba70],
        [.91, .26, 0],
      ),
    );
    if (lunar) {
      double phase =
          {
            '13': .74,
            '14': .19,
            '15': .42,
            '16': .54,
            '17': 1.0,
            '28': .37,
            '29': .86,
          }[card] ??
          .18;
      moon(x, my, rad, phase, id == 5 || blue || card == '29');
    } else {
      dot(x, my, rad, grad(x, my - rad, x, my + rad, [0xffffe7, 0xffed94]));
    }
    group(() {
      c.translate((life - .5) * 65 + 5 * sin(.27 * t), 0);
      layer('clouds', id == 2 ? .49 : .82);
    });
  }

  void moon(double x, double y, double r, double k, bool left) {
    place(x, y, left ? -r : r, 0, () {
      final disk = Path()..addOval(box(-1, -1, 2, 2));
      path(disk, 0x071731, 0, k < .25 ? .13 : .49);
      final limb = Path()
        ..moveTo(0, -1)
        ..arcToPoint(p(0, 1), radius: const Radius.circular(1))
        ..cubicTo((1 - 2 * k) * 1.333, .99, (1 - 2 * k) * 1.333, -.99, 0, -1)
        ..close();
      path(limb, grad(0, -1, 0, 1, [0xfffffd, light, 0xfff4cd]));
      if (r > 25) {
        mask(limb, () {
          final g = Random(62);
          for (int i = 0; i < 160; i++) {
            double a = rand(g, -1, 1), b = rand(g, -1, 1);
            dot(
              a,
              b,
              rand(g, .01, .17),
              i % 2 == 0 ? 0xb77255 : 0xfffce4,
              rand(g, .04, .16),
            );
          }
        });
      }
    }, r);
  }

  void clouds() {
    final r = Random(740 + id);
    bool cold = blue || id == 2 || id == 5;
    for (int j = 0; j < 20; j++) {
      double x = rand(r, -41, 581), y = rand(r, 130, 252);
      if ((x - 270).abs() < 78 && y < 210) continue;
      place(x, y, rand(r, .43, 1.23), -.063, () {
        const mist =
            'M -86 0 Q -69 -4 -41 -5 Q -31 -12 -18 -9 Q -6 -22 14 -11 Q 25 -13 30 -7 Q 51 -8 59 -4 L 88 -2 C 34 2 0 0 -31 3 Z';
        path(
          mist,
          grad(
            0,
            -14,
            0,
            3,
            cold ? [0x545885, 0xfbb5ba] : [0xf69283, 0xffffb2],
          ),
          0,
          cold ? .4 : .63,
        );
        path(
          'M -59 0 Q -41 4 32 0 M -21 6 L 57 2',
          cold ? 0xffb8bd : light,
          .97,
          .68,
        );
      });
    }
  }

  void range() {
    final r = Random(2024 + id);
    final palette = [
      blue ? [0x696294, 0x433e71, 0x24234f] : [0xda6061, 0x994360, 0x572752],
      [0xd58276, 0x995370, 0x643655],
      [0x6680a3, 0x264e7c, 0x11335a],
      [0xbf7c76, 0x746289, 0x3a5370],
      [0xd38548, 0x929547, 0x616c39],
      [0xa45f83, 0x634474, 0x37335d],
      [0xea974e, 0xada34f, 0x488371],
    ][id];
    final floor = [252.0, 258.0, 273.0, 225.0, 251.0, 289.0, 240.0][id];
    for (int j = 0; j < 3; j++) {
      double ridge(double x) =>
          floor +
          18 * j -
          42 * pow((x - 270).abs() / 200, 1.1) +
          sin(x * .043 + 2 * j) * 10 +
          sin(x * .088 + j) * 5 +
          sin(x * .31 + j) * 1.4;
      final f = Path()..moveTo(-10, 450);
      for (double x = -10; x <= 556; x += 2) {
        f.lineTo(x, ridge(x) + rand(r, -1, 1));
      }
      f
        ..lineTo(555, 450)
        ..close();
      path(
        f,
        grad(0, floor - 43 + 18 * j, 0, floor + j * 18 + 30, [
          palette[j],
          blend(palette[j], light, .4),
        ]),
      );
      mask(f, () {
        for (int i = 0; i < 118; i++) {
          final x = rand(r, 0, 540), y = ridge(x);
          place(x, y, rand(r, .38, 1.4), rand(r, -.28, .28), () {
            path(
              'M 0 -7 L 2 5 L 19 29 L 9 22 L 14 32 L 0 12 L -4 15 Z',
              j == 2 ? 0x161938 : palette.last,
              0,
              rand(r, .05, .28),
            );
            line(1, 6, 10, 20, gleam, .7, .24);
          });
        }
      });
    }
  }
}
