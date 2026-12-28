part of 'm6.dart';

extension M6Folio on M6Stage {
  Future<void> prepareFolio() async {
    t = 0;
    for (final item in <String, void Function()>{
      'sky': sky,
      'distance': distance,
      'water': pool,
      'buildings': night ? garden : mosque,
      'bank': bank,
    }.entries) {
      await bake(item.key, box(42, 65, 460, 385), item.value, 3);
    }
    await bake('paper', box(0, 0, 540, 960), paper);
    await bake('edges', box(0, 0, 540, 960), edges);
    await bake('vines', box(0, 0, 540, 458), () => garland(1));
    if (!night) await prepareCase();
  }

  void paper() {
    rect(
      0,
      0,
      540,
      960,
      radial(
        228,
        454,
        601,
        night ? [0x172f44, 0x0e2239, 0x09172b] : [0xfff5dc, 0xfcecc9, 0xeac582],
      ),
    );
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
        night ? [0x295264, 0x0c1525, 0x0d1e2b] : [0xfff8df, 0xf5d99b, 0xca8e4f],
        null,
        [.24, 0, .28],
      ),
    );
    final rng = Random(291);
    for (int j = 0; j < 24000; j++) {
      double x = rng.nextDouble() * 540, y = rng.nextDouble() * 960;
      line(
        x,
        y,
        x + rng.nextDouble() * 3.2,
        y + .5 - rng.nextDouble(),
        j.isEven ? 0x643b20 : 0xffffc3,
        .18 + rng.nextDouble() * .7,
        .06 + rng.nextDouble() * .09,
      );
    }
  }

  void edges() {
    final gild = gilt(34, 12, 474, 944);
    rule(10, 10, 520, 940, gild, 2.1);
    rule(14, 14, 512, 932, gold, .72);
    rule(20, 20, 500, 920, gold, .84);
    for (int i = 0; i < 4; i++) {
      place(i.isEven ? 20 : 520, i < 2 ? 20 : 940, i.isEven ? 1 : -1, 0, () {
        const corner =
            'M 0 85 L 0 0 L 85 0 Q 60 1 55 13 C 49 22 29 14 25 25 C 14 29 22 49 13 55 Q 1 60 0 85 Z';
        path(corner, night ? 0x213f4b : 0x125153);
        path(corner, gilt(0, 0, 65, 60), 1.4);
        path(
          'M 0 61 C 15 45 1 24 20 20 C 24 1 45 15 61 0 M 1 2 L 26 26',
          gleam,
          .89,
        );
        leaf(25, 10, 21, 1.29, pale: true);
        leaf(10, 25, 21, .32 + pi);
        bloom(11, 11, 9, 1, kind: night ? 1 : 3);
      }, i < 2 ? 1 : -1);
    }
    for (int j = 0; j < 2; j++) {
      place(j * 540.0, 0, j == 0 ? 1 : -1, 0, () {
        for (int i = 0; i < 16; i++) {
          dot(17, 457 + i * 24.0, 1.1, gold, .78);
        }
      }, 1);
    }
  }

  void arch(double q) {
    for (int i = 0; i < 2; i++) {
      place(540.0 * i, 0, i == 0 ? 1 : -1, 0, () {
        final half = d(
          'M 270 96 Q 246 126 195 145 C 138 167 73 181 73 258 L 73 417 L 270 417',
        );
        trace(half, q, night ? 0x06172b : 0x744725, 10);
        trace(half, q, gilt(77, 98, 258, 410), 8);
        trace(half, q, night ? 0x15313e : 0x0c5255, 4.9);
        trace(half, q, gleam, .84);
        if (q > 0) {
          final m = half.computeMetrics().first;
          for (double dist = 3; dist < m.length * q; dist += 7) {
            final pt = m.getTangentForOffset(dist)!.position;
            dot(pt.dx, pt.dy, 1.2, gleam);
          }
        }
      }, 1);
    }
  }

  void folio(double camera) {
    layer('paper');
    final retreat = night ? e(5.34, 9.69) : e(7.58, 9.51);
    final detail = 1 - retreat;
    final frame = e(.22, .97, retreat);
    if (frame > 0) {
      if (frame >= 1) {
        layer('edges');
      } else {
        for (int i = 0; i < 2; i++) {
          group(() {
            final reach = 752 * frame;
            final cut = Path()
              ..addRect(box(i == 0 ? 0 : 270, 480 - reach, 270, 2 * reach));
            c.clipPath(cut);
            final w = clamp((reach - 470) / 282) * 270;
            c.clipRect(
              i == 0 ? box(0, 0, 26 + w, 960) : box(514 - w, 0, 26 + w, 960),
            );
            layer('edges');
          });
        }
      }
    }
    final scale = 1 + (night ? 0.222 + .056 * e(0, 5.74) : .185) * detail;
    place(270, 255 + detail * (night ? 214 + 10 * e(0, 5) : 161), scale, 0, () {
      c.translate(-270, -255);
      double q = night ? e(-.83, 3.41) : 1;
      if (night && t < 4.26) {
        c.saveLayer(box(56, 70, 430, 368), Paint());
        world(camera);
        final h = mix(52, 475, e(-.12, 4.26));
        final brushEdge = Path()
          ..moveTo(42, 39)
          ..lineTo(42, h);
        for (double x = 42; x < 501; x += 2) {
          brushEdge.lineTo(
            x,
            h + 8 * sin(x * .049) + 3 * sin(x * .163) + 1.8 * cos(x * 1.79),
          );
        }
        brushEdge
          ..lineTo(505, 40)
          ..close();

        // The layer mask must cover pixels beyond the path as well.
        final shadeOut = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(box(30, 18, 500, 530))
          ..addPath(brushEdge, Offset.zero);
        c.drawPath(
          shadeOut,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        c.restore();
      } else {
        world(camera);
      }
      arch(q);
      if (q >= .03) {
        final z = e(.03, .16, q);
        place(270, 96, z, 0, () {
          path(
            'M 0 -9 Q 3 -3 9 0 Q 3 3 0 10 Q -3 3 -9 0 Q -3 -3 0 -9',
            night ? 0x233c4b : 0x0c5255,
          );
          path(
            'M 0 -9 Q 3 -3 9 0 Q 3 3 0 10 Q -3 3 -9 0 Q -3 -3 0 -9',
            gilt(-9, 0, 10, 0),
            1.51,
          );
          dot(0, 0, 2, gleam);
        });
      }

      double grow = night ? e(7.65, 11.49) : e(8.48, 11.53);
      if (grow == 1) {
        layer('vines');
      } else {
        garland(grow);
      }
    });
    manuscript();
  }

  void paintFolio() {
    if (!night && t < 7.66) {
      presentation();
      return;
    }
    folio(night ? 1 - e(5.34, 9.69) : 1 - e(7.58, 9.51));
  }
}
