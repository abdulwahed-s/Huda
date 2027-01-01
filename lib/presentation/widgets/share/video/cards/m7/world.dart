part of 'm7.dart';

extension M7World on M7Stage {
  List<int> get skies => const [
    [0x14858b, 0x92ccc4, 0xffce67, 0xff9956],
    [0x12153e, 0x713f79, 0xe67176, 0xffbc73],
    [0x030925, 0x0b2157, 0x274994, 0x7a79a8],
    [0x49a898, 0xc2deac, 0xffd596, 0xf09c78],
    [0x8ebace, 0xf5d6bf, 0xffeeaf, 0xffb180],
    [0x7aafbd, 0xd0e0d6, 0xfff3cb, 0x81b1a8],
  ][id];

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
}
