part of 'm9.dart';

extension M9Folio on M9Stage {
  String get half => const [
    'M 270 96 C 200 96 145 120 129 157 Q 123 171 102 170 L 102 193 Q 102 204 77 211 L 77 385 Q 101 386 102 410 L 270 410',
    'M 270 96 C 228 150 98 125 76 211 L 76 376 L 113 410 L 270 410',
    'M 270 96 C 160 96 96 172 96 253 C 96 341 175 410 270 410',
    'M 270 96 L 161 96 L 77 167 L 77 352 L 144 410 L 270 410',
    'M 270 96 C 251 125 220 82 195 119 Q 139 102 130 147 Q 74 143 84 207 Q 62 250 83 297 Q 70 354 107 366 Q 117 410 163 399 Q 199 417 227 405 Q 251 404 270 410',
    'M 270 96 C 256 116 231 110 221 128 L 164 128 Q 164 159 127 159 L 127 183 Q 127 201 88 207 L 88 410 L 270 410',
    'M 270 96 L 115 96 Q 115 135 77 135 L 77 410 L 270 410',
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
      path(shape, 0x41222b, 12.5);
      path(shape, gilt(119, 25, 195, 413), 11.3);
      path(shape, enamel, 7.2);
      final arc = shape.computeMetrics().first;
      // Alternating gold wheat and enamel pearls in the channel.
      final count = (arc.length / 14).round();
      for (int i = 1; i < count; i++) {
        final v = arc.getTangentForOffset(i * arc.length / count)!;
        place(v.position.dx, v.position.dy, 1, v.vector.direction, () {
          path('M -6 0 Q -4 -4 0 0 Q 4 4 6 0 Q 4 -4 0 0 Q -4 4 -6 0', gleam);
          dot(0, 0, 1.6, honey);
          dot(-.4, -.4, .74, light);
        });
      }
    });
    for (double y in [96.0, 410.0]) {
      place(270, y, 1, 0, () {
        outline(
          'M -13 0 Q -3 -2 0 -7 Q 3 -2 13 0 Q 3 2 0 7 Q -3 2 -13 0',
          enamel,
          gleam,
          1.1,
        );
        dot(0, 0, 3.46, honey);
        dot(-.4, -.4, 1.7, light);
      });
    }
  }

  void edges() {
    final edge = gilt(22, 14, 487, 937);
    rule(10, 10, 520, 940, edge, 2.4);
    rule(15, 15, 510, 930, gold, .65);
    rule(20, 20, 500, 920, edge, 1.37);
    for (int j = 0; j < 4; j++) {
      place(j.isEven ? 20 : 520, j < 2 ? 20 : 940, j.isEven ? 1 : -1, 0, () {
        const cap =
            'M 0 74 L 0 0 L 74 0 C 52 2 55 17 35 15 Q 21 16 23 23 Q 15 22 15 35 C 17 55 2 52 0 74';
        outline(cap, enamel, gilt(3, 5, 41, 49), 1.32);
        path(
          'M 3 51 Q 9 45 7 29 Q 7 20 16 16 Q 20 7 29 7 Q 45 9 51 3 M 14 14 L 38 38',
          gleam,
          1.1,
        );
        leaf(18, 10, 27, 1.49, pale: true, width: .76);
        leaf(10, 18, 27, 3.01, pale: true, width: .76);
        bloom(12, 12, 11, pi / 4);
        place(32, 32, 1, 0, () {
          outline(star(8, 4, .42), enamel, edge, 1);
          dot(0, 0, 1.8, honey);
        });
        path('M 13 53 Q 21 50 22 40 M 40 22 Q 50 21 53 13', gold, .85);
        dot(22, 40, 1.63, gold);
        dot(40, 22, 1.63, gold);
      }, j < 2 ? 1 : -1);
    }
    mirror(() {
      for (int i = 0; i < 36; i++) {
        double y = 95 + i * 22.0;
        oval(15, y, 1.87, 3.8, gold);
        dot(15, y, 1, gleam);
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
    await bake('trim', box(0, 0, 540, 103), trim);
    await prepareWorld();
    await prepareOpening();
  }

  double get retreat => e(base - 3.36, base - .12);

  void paintFolio() {
    layer('paper');
    final near = 1 - retreat;
    if (near > 0) {
      final off = -103 * retreat;
      place(0, off, 1, 0, () => layer('trim'));
      place(0, 960 - off, 1, 0, () => layer('trim'), -1);
    }
    if (near < 1) {
      mirror(() {
        final distance = retreat * 746;
        group(() {
          c.clipRect(
            box(
              0,
              480 - distance,
              26 + 247 * e(390, 741, distance),
              2 * distance,
            ),
          );
          layer('edges');
        });
      });
    }
    // A long reading or message keeps the miniature small (card 15 in the
    // approved sheets), growing back as the leaf turns after a long reading.
    final settle = e(turn + flip - .12, turn + flip + 1.36);
    final scale = deepLetter && !single
        ? (silent ? .79 : mix(deepVerse ? .91 : 1.0, .79, settle))
        : deepVerse
        ? .91 + .09 * settle
        : 1.0;
    place(
      270,
      mix(26 + 227 * scale, 475, near),
      mix(
        scale,
        (id == 0 && !blue ? 1.09 : 1.16) +
            (id == 0 && !blue ? .105 : .139) * e(0, 5.7),
        near,
      ),
      0,
      () {
        c.translate(-270, -253);
        behind();
        mask(window, () {
          if (id == 5) {
            final nearWick = 1 - e(-.42, 6.47);
            final z = 1 + .53 * nearWick;
            place(270, 253, z, 0, () {
              c.translate(-270 + 33 * nearWick, -253);
              world();
              closeLayer();
            });
          } else {
            world();
            closeLayer();
          }
        });
        layer('frame');
        cover();
        final growth = e(base - 1.82, base + 2.16);
        if (growth >= 1) {
          layer('vines');
        } else if (growth > 0) {
          vines(growth);
        }
      },
    );
    manuscript();
  }

  void trim() {
    rect(0, 0, 540, 33, grad(0, 0, 0, 34, [sheet[2], enamel]));
    line(0, 28, 540, 28, gold, 2);
    line(0, 34, 540, 34, gilt(0, 34, 540, 34), 3);
    for (int i = -1; i <= 19; i++) {
      place(i * 30.0, 18, 1, 0, () {
        path(star(15, 8), gleam, .86);
        path(star(9, 4), gold);
        dot(0, 0, 2.5, gleam);
        path('M -15 17 Q -3 18 0 26 Q 3 18 15 17', gold, 1.25);
        dot(0, 29, 1.56, gold);
      });
    }
    for (int i = -2; i <= 2; i++) {
      place(270 + 108.0 * i, 34, i == 0 ? 1 : .71, 0, () {
        path('M 0 13 L 0 33', gold, 1.24);
        dot(0, 36, 2.8, gold);
        outline(star(24, 8), enamel, gold, 2);
        bloom(0, 0, 16, .2);
      });
    }
  }
}
