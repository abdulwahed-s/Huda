part of 'm7.dart';

extension M7Folio on M7Stage {
  String get half => const [
    'M 270 94 Q 241 113 217 105 Q 194 135 163 128 Q 154 159 120 164 Q 119 193 88 202 Q 100 234 79 254 Q 100 277 88 306 Q 119 316 120 346 Q 155 351 163 383 Q 194 376 217 405 Q 244 397 270 412',
    'M 270 91 C 253 117 211 113 194 141 L 179 163 Q 178 175 143 175 L 143 197 C 105 197 79 218 79 254 L 79 413 L 270 413',
    'M 270 93 L 179 93 L 79 193 L 79 388 L 104 413 L 270 413',
    'M 270 94 Q 254 109 235 111 Q 197 107 188 139 Q 152 134 142 175 Q 106 168 102 207 Q 66 211 79 258 L 79 413 L 270 413',
    'M 270 98 C 162 98 79 163 79 256 C 79 347 162 410 270 410',
    'M 270 94 C 153 94 79 167 79 268 L 79 413 L 270 413',
  ][id];

  Path get window => memo(#window, () {
    final h = d(half);
    final m = h.computeMetrics().first;
    final f = Path.from(h);
    for (double a = m.length; a >= 0; a -= .65) {
      var pt = m.getTangentForOffset(a)!.position;
      f.lineTo(540 - pt.dx, pt.dy);
    }
    return f..close();
  });

  void frame(double q) {
    final shape = d(half);
    mirror(() {
      trace(shape, q, 0x402027, 12);
      trace(shape, q, gilt(90, 89, 174, 398), 11);
      trace(shape, q, enamel, 7);
      trace(shape, q, gleam, .65);
      final m = shape.computeMetrics().first;
      for (double r = 3; r < m.length * q; r += 8) {
        final pt = m.getTangentForOffset(r)!;
        place(pt.position.dx, pt.position.dy, 1, pt.vector.direction, () {
          path('M -3 0 L 0 -2 L 3 0 L 0 2 Z', gleam);
        });
      }
    });
    for (double y in [
      id == 1
          ? 91.0
          : id == 4
          ? 98.0
          : id == 2
          ? 93.0
          : 94.0,
      id == 0
          ? 412.0
          : id == 4
          ? 410.0
          : 413.0,
    ]) {
      place(270, y, y > 320 ? e(.92, 1, q) : q, 0, () {
        outline(star(8, 8, .75), enamel, gleam, 1.18);
        dot(0, 0, 2.5, honey);
      });
    }
  }

  void edges() {
    final gild = gilt(20, 16, 520, 930);
    rule(10, 10, 520, 940, gild, 2);
    rule(14, 14, 512, 932, gold, .72);
    rule(20, 20, 500, 920, gold, .84);
    for (int j = 0; j < 4; j++) {
      place(j.isEven ? 20 : 520, j < 2 ? 20 : 940, j.isEven ? 1 : -1, 0, () {
        const shape =
            'M 0 86 L 0 0 L 86 0 C 58 1 57 17 42 13 Q 31 9 30 21 Q 30 31 42 28 Q 29 32 30 42 Q 29 30 21 30 Q 9 31 13 42 C 17 57 1 58 0 86';
        outline(shape, enamel, gilt(0, 0, 49, 60), 1.5);
        path(
          'M 2 59 Q 14 50 7 30 Q 7 16 21 21 Q 16 6 30 7 Q 50 14 59 2 M 21 21 L 36 36',
          gleam,
          .84,
        );
        leaf(23, 7, 21, 1.5, pale: true);
        leaf(7, 23, 21, pi - .32, pale: true);
        bloom(12, 12, 10, .6, second: true);
        dot(35, 35, 2, gold);
      }, j < 2 ? 1 : -1);
    }
    mirror(() {
      for (int j = 0; j < 32; j++) {
        dot(17, 109 + 24.0 * j, 1, gold);
      }
    });
  }

  void paper() {
    rect(0, 0, 540, 960, radial(228, 454, 610, sheet));
    rect(
      0,
      0,
      540,
      960,
      grad(
        0,
        0,
        540,
        960,
        [gleam, sheet[0], enamel],
        null,
        [night ? .06 : .19, 0, .16],
      ),
    );
    final r = Random(294);
    for (int i = 0; i < 26000; i++) {
      double x = r.nextDouble() * 540, y = r.nextDouble() * 960;
      line(
        x,
        y,
        x + r.nextDouble() * 3,
        y + rand(r, -.6, .6),
        i.isEven ? 0x281122 : 0xfff6b6,
        rand(r, .16, .82),
        rand(r, .05, .15),
      );
    }
  }

  Future<void> prepareFolio() async {
    t = 0;
    await bake('paper', box(0, 0, 540, 960), paper);
    await bake('edges', box(0, 0, 540, 960), edges);
    await bake('vines', box(0, 0, 540, 460), () => vines(1));
    await bake('frame', box(60, 62, 420, 370), () => frame(1), 3);
    await prepareWorld();
    await prepareOpening();
  }

  double get retreat => e(base - 3.43, base - .15);

  void paintFolio() {
    layer('paper');
    final detail = 1 - retreat;
    if (detail > 0 && id != 2) {
      mirrorTopAndBottom(detail);
    }
    if (retreat == 1) {
      layer('edges');
    } else if (retreat > 0) {
      mirror(() {
        final f = retreat * 755;
        group(() {
          c.clipRect(box(0, 480 - f, 26 + 247 * e(390, 741, f), 2 * f));
          layer('edges');
        });
      });
    }
    final shrink = deepVerse
        ? .91 + .09 * e(turn + flip - .12, turn + flip + 1.39)
        : 1.0;
    final zoom =
        [1.12, 1.01, 1.18, 1.21, 1.13, 1.18][id] +
        e(.35, 5.6) * [.067, .159, .069, .045, .093, .065][id];
    final angle =
        [-.073, .041, -.013, .0, -.043, .0][id] * (1 - e(0, 5)) +
        (id == 4 ? .028 * sin(1.7 * t) * (1 - e(2, 5)) : 0);
    place(
      270,
      mix(26 + 228 * shrink, 476, detail),
      mix(shrink, zoom, detail),
      angle,
      () {
        c.translate(-270, -254);
        if (id == 2 && t < 6.5) {
          devotion();
        } else {
          mask(window, world);
          if (id == 3 && t < 6.2) mask(window, wedding);
          if (id == 4 && t < 5.6) mask(window, quilt);
          if (id == 5 && t < 6) mask(window, blind);
          layer('frame');
          if (id == 0 && t < 5.65) lacquer();
          if (id == 1 && t < 6.45) fanous();
          if (id == 3 && t < 3.1) lanyard();
        }
        final grow = e(base - 1.76, base + 2.18);
        if (grow >= 1) {
          layer('vines');
        } else if (grow > 0) {
          vines(grow);
        }
      },
    );
    manuscript();
  }
}
