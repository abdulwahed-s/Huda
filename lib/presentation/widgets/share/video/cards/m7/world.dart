part of 'm7.dart';

const scene = Rect.fromLTWH(40, 56, 460, 400);

extension M7World on M7Stage {
  List<int> get skies => const [
    [0x14858b, 0x92ccc4, 0xffce67, 0xff9956],
    [0x12153e, 0x713f79, 0xe67176, 0xffbc73],
    [0x030925, 0x0b2157, 0x274994, 0x7a79a8],
    [0x49a898, 0xc2deac, 0xffd596, 0xf09c78],
    [0x8ebace, 0xf5d6bf, 0xffeeaf, 0xffb180],
    [0x7aafbd, 0xd0e0d6, 0xfff3cb, 0x81b1a8],
  ][id];

  void sky() {
    final r = Random(45 + id);
    rect(30, 40, 500, 450, grad(0, 83, 0, id == 2 ? 353 : 307, skies));
    if (id == 2 || id == 1) {
      for (int i = 0; i < (id == 2 ? 3200 : 590); i++) {
        final x = rand(r, 55, 480), y = rand(r, 66, 300);
        final f = exp(-pow((x - 1.7 * y + 40) / 52, 2));
        dot(
          x,
          y,
          rand(r, .16, i % 53 == 0 ? 1 : .56),
          i.isEven ? 0xffedaf : 0xcfebff,
          rand(r, .21, .98) * (1 - e(126, 300, y)) * (.27 + .72 * f),
        );
      }
      for (int j = 0; j < 22; j++) {
        final x = rand(r, 118, 431), y = rand(r, 79, 204);
        dot(x, y, rand(r, .48, 1.16), light, .88);
      }
    }
    for (int i = 0; i < 360; i++) {
      final x = rand(r, 50, 470), y = rand(r, 96, 313);
      line(
        x,
        y,
        x + rand(r, 7, 56),
        y - .58,
        0xfff5c4,
        rand(r, .25, 1.1),
        id == 2 ? .025 : .08,
      );
    }
  }

  void cloud(double x, double y, double z, int col) {
    place(x, y, z, 0, () {
      const puff =
          'M -85 0 Q -48 -3 -39 -8 Q -32 -14 -23 -11 C -12 -30 9 -21 13 -14 Q 28 -15 36 -6 Q 41 -9 52 -4 L 85 -1 C 33 1 0 -2 -18 1 Z';
      path(
        puff,
        grad(0, -24, 0, 2, [0xfff9ce, col, col], null, [.85, .69, .03]),
      );
      path(puff, 0xfff5c1, .55, .5);
      path(
        'M -59 -2 Q -36 -3 -29 -9 Q -23 -10 -18 -6 Q -12 -1 -8 -9 Q -4 -15 -13 -12 Q -19 -10 -14 -8 M 4 -4 C 10 -12 18 -12 23 -7 Q 28 -3 34 -4',
        0xfff3bf,
        .64,
        .63,
      );
    });
  }

  void ridges(int col, int count, double h, {double amp = 22}) {
    final r = Random(328 + id);
    for (int j = 0; j < count; j++) {
      final k = blend(col, 0x15273e, .67 * j / count);
      double height = h + j * 25;
      var shape = Path()..moveTo(14, 459);
      for (int i = 0; i <= 190; i++) {
        final x = 14 + 2.7 * i;
        double y =
            height +
            amp *
                (.6 * cos(i * .074 - j) +
                    .4 * sin(i * .122 + j * 4) +
                    .12 * sin(i * .45)) +
            rand(r, -1, 1);
        shape.lineTo(x, y);
      }
      shape.lineTo(535, 458);
      path(
        shape,
        grad(0, height - amp, 0, height + amp * 1.6, [
          k,
          blend(k, skies[2], .6),
        ]),
      );
      path(shape, light, .7, .49);
    }
  }

  void bush(double x, double y, double size, int k, {bool flowers = false}) {
    final rng = Random((x * 41 + y * 22).round());
    place(x, y, size / 30, 0, () {
      for (int i = 0; i < 51; i++) {
        final a = i * 2.39, rad = sqrt(1 - i / 52) * 24;
        final dx = rad * cos(a), dy = rad * sin(a) - 19;
        final col = blend(k, 0x081c30, clamp(.29 + dy * .012 + dx * .009));
        double z = rand(rng, 5.2, 10);
        dot(
          dx,
          dy,
          z,
          radial(dx - 1, dy - 4, z * 1.2, [
            blend(col, 0xe7df89, rand(rng, .1, .5)),
            col,
          ]),
        );
        for (int j = 0; j < 5; j++) {
          final fx = dx + rand(rng, -5, 5), fy = dy + rand(rng, -5, 1);
          line(fx, fy, fx + 1, fy - 1.8, light, .81, .42);
        }
      }
      if (flowers) {
        for (int i = 0; i < 90; i++) {
          final a = i * 2.39, rad = rand(rng, 0, 28);
          final dx = rad * cos(a), dy = rad * sin(a) - 21;
          dot(
            dx,
            dy,
            rand(rng, .64, 1.85),
            [0xe9505f, 0xffc7a3, 0xff8769, 0xb62743][i % 4],
          );
          dot(dx - .42, dy - .59, .7, light);
        }
      }
    });
  }

  void sun(double x, double y, double rad) {
    dot(
      x,
      y,
      rad * 3.6,
      radial(x, y, rad * 3.6, [0xffe689, 0xffba37, 0xffdb94], [.89, .35, 0]),
    );
    dot(x, y, rad, grad(x, y - rad, x, y + rad, [0xfffcde, 0xffef95]));
    oval(x, y, rad + 2, rad + 2, light, .7, .77);
  }

  void crescent() {
    final a = Path()..addOval(box(239, 144, 55, 55));
    final b = Path()..addOval(box(244, 136, 53, 54));
    final moon = Path.combine(PathOperation.difference, a, b);
    shade(moon, 0, 0, 7, .53, 0xffcb73);
    path(moon, grad(255, 144, 259, 199, [0xffcb7c, 0xfff9d8]));
  }

  Future<void> prepareWorld() async {
    await bake('sky', scene, sky, 3);
    await bake('hills', scene, () {
      switch (id) {
        case 0:
          ridges(0xe98d46, 2, 224);
          distantCity(243, 0xad5a37);
          break;
        case 1:
          ridges(0x91425d, 2, 270);
          distantCity(291, 0x61334e);
          break;
        case 2:
          ridges(0x172952, 2, 295, amp: 11);
          break;
        case 3:
          ridges(0x81a68d, 3, 230);
          for (int i = 0; i < 30; i++) {
            bush(45.0 + i * 16, 321, 35 + 11 * sin(i * 1.4), 0x3c7562);
          }
          break;
        case 4:
          ridges(0xe99872, 4, 239, amp: 31);
          for (int i = 0; i < 23; i++) {
            bush(42.0 + i * 21, 334 + 18 * cos(i * .57), 30, 0x629889);
          }
          break;
        case 5:
          ridges(0x619a98, 3, 203, amp: 43);
          for (int i = 0; i < 18; i++) {
            bush(50.0 + i * 26, 279 + 14 * sin(i * .55), 34, 0x417d74);
          }
          break;
      }
    }, 3);
    await bake(
      'main',
      scene,
      [eidTown, rooftops, prayerHall, pavilion, almondGarden, ravine][id],
      3,
    );
    await bake(
      'front',
      scene,
      [street, lampCord, tiles, roseGarden, almondSpray, irisBank][id],
      3,
    );
  }

  double get travel => sin((t - 4) * .136) + 1.6 * (1 - e(4, base));

  void plane(String name, double delta) {
    place(delta * travel, 0, 1, 0, () => layer(name));
  }

  void world() {
    layer('sky');
    if (id == 0) sun(334, 218 - 49 * e(3, 17), 26);
    if (id == 1) crescent();
    if (id == 4) sun(315, 209 - 34 * e(1, 25), 31);
    if (id == 5) sun(287, 171, 20);
    if (id == 2) {
      final q = e(5, duration);
      rect(
        37,
        160,
        460,
        164,
        grad(0, 160, 0, 324, [0xc4bbff, 0xeca9a8, 0xffbb68], null, [0, .38, 1]),
        q,
      );
    } else {
      final dx = 23 * sin(t * .085);
      cloud(124 + dx, 185, .78, skies[3]);
      cloud(362 + dx, 206, .64, skies[3]);
      cloud(211 + dx, 228, .45, skies[3]);
    }
    plane('hills', 1.7);
    plane('main', 3.1);
    place(travel * 3.1, 0, 1, 0, () {
      [morning, lighting, reflection, fountain, firstRose, spring][id]();
    });
    plane('front', id == 4 || id == 2 ? 3.1 : 5.3);
    place(travel * (id == 4 || id == 2 ? 3.1 : 5.3), 0, 1, 0, () {
      [banners, lanterns, prayerLights, lampFlames, roseBed, rain][id]();
    });
  }
}
