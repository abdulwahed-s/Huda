import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/land.dart';
import '../../engine/plants.dart';
import '../../engine/sketch.dart';

const plantCell = 120.0, plantTall = 170.0, plantKinds = 12;

/// Grass 0 to 3, daisies 4, poppies 5, lavender 6, a rose bush 7, a stone 8, a
/// cypress 9, an orange bush 10, marigolds 11, and how high each is in metres.
const plantMetres = [
  .34,
  .40,
  .30,
  .44,
  .46,
  .58,
  .50,
  .95,
  .42,
  1.75,
  1.15,
  .62,
];

/// What is painted of each cell of the sheet: from, to and how high. Many
/// plants stand over each other, so no empty paper is drawn with them.
const plantCuts = [
  (0.0, 120.0, 116.0),
  (0.0, 120.0, 116.0),
  (0.0, 120.0, 116.0),
  (0.0, 120.0, 116.0),
  (10.0, 100.0, 146.0),
  (7.0, 109.0, 144.0),
  (21.0, 110.0, 160.0),
  (7.0, 113.0, 107.0),
  (8.0, 111.0, 62.0),
  (38.0, 82.0, 157.0),
  (2.0, 116.0, 126.0),
  (15.0, 110.0, 141.0),
];

/// Small plants on one sheet, drawn many at a time.
extension SmallPlants on Sketch {
  static final plantsArea = const Rect.fromLTWH(
    0,
    0,
    plantCell * plantKinds,
    plantTall,
  );

  /// Bake it into [plantsArea].
  void plantSheet() {
    for (int i = 0; i < plantKinds; i++) {
      final r = Random(30 + i);
      c.save();
      // Nothing may reach into the next picture on the sheet.
      c.clipRect(Rect.fromLTWH(i * plantCell + 1, 0, plantCell - 2, plantTall));
      c.translate(i * plantCell + plantCell / 2, plantTall - 8);
      if (i < 4) {
        grass(
          -34,
          34,
          (x) => 6 + x.abs() * .05,
          46,
          i,
          const [0x2f7a4a, 0x6fab55, 0xd8df82],
          tall: 92,
          lean: .55,
          w: 3,
        );
      } else if (i == 9) {
        cypress(
          0,
          6,
          150,
          dark: 0x1f5a47,
          mid: 0x4d8b58,
          hi: 0xe2e08a,
          seed: 4,
          side: 1,
        );
      } else if (i == 8) {
        path(
          'M -44 6 L -34 -26 L -10 -48 L 20 -40 L 42 -10 L 46 6 Z',
          grad(-44, 0, 46, 0, const [0x7f8a86, 0xb9b6a2, 0xf2e6c2]),
        );
        path(
          'M -34 -26 L -10 -14 L -10 -48 M -10 -14 L 14 6 M 20 -40 L 16 -10 L 42 -10',
          0x5f6d6c,
          1.4,
          .6,
        );
        for (int j = 0; j < 12; j++) {
          blade(
            -40 + r.nextDouble() * 84,
            8,
            18 + r.nextDouble() * 10,
            r.nextDouble() - .5,
            dark: 0x2f7a4a,
            hi: 0xb9cf70,
          );
        }
      } else if (i == 7 || i == 10) {
        // A round bush, with roses or oranges.
        final h = i == 7 ? 92.0 : 112.0;
        roundTree(
          0,
          6,
          h,
          dark: 0x2c7048,
          mid: 0x73a956,
          hi: 0xf0e88f,
          seed: i,
          wide: i == 7 ? 1.25 : 1.05,
          fruit: i == 10 ? 0xf0852a : null,
          side: 1,
        );
        if (i == 7) {
          for (int j = 0; j < 19; j++) {
            final a = r.nextDouble() * tau, l = sqrt(r.nextDouble()) * 36;
            blossom(
              cos(a) * l * 1.1,
              -58 + sin(a) * l * .85,
              7 + r.nextDouble() * 3,
              a,
              k: const [0xc9345c, 0xf587a2, 0xffd6dd],
            );
          }
        }
      } else {
        // Stalks with flowers.
        final k = const {
          4: [0xe6e2d2, 0xffffff, 0xffffff],
          5: [0xb81f1c, 0xf0503a, 0xffa27a],
          6: [0x6457b8, 0x9d8fe0, 0xd9d2fb],
          11: [0xe39a22, 0xffd45c, 0xfff3b4],
        }[i]!;
        grass(
          -30,
          30,
          (x) => 6,
          16,
          50 + i,
          const [0x2f7a4a, 0x6fab55, 0xbfd272],
          tall: 58,
          lean: .5,
          w: 2.6,
        );
        for (int j = 0; j < 7; j++) {
          final x = -26.0 + j * 8.6,
              b = (r.nextDouble() - .5) * 20,
              h = 62 + r.nextDouble() * 62;
          path('M $x 6 Q ${x + b * .3} ${-h * .5} ${x + b} ${-h}', 0x4a8a4c, 2);
          if (i == 6) {
            for (int q = 0; q < 11; q++) {
              final wide = 5.4 * (1 - q / 12.5);
              for (final s in const [-1.0, 1.0]) {
                oval(
                  x + b + s * wide * .72,
                  -h + 16 - q * 4.6 - (s > 0 ? 1.6 : 0),
                  wide * .62,
                  1.9,
                  blend(k[0], k[2], q / 11 + (s > 0 ? .25 : 0)),
                );
              }
            }
          } else {
            blossom(
              x + b,
              -h,
              i == 5 ? 13 : 11,
              j * 1.1,
              turn: .74,
              k: k,
              heart: i == 5 ? 0x2a1018 : 0xd8902c,
            );
          }
        }
      }
      c.restore();
    }
  }

  /// Draws plants of the sheet [id]: the place of the foot, the height, the
  /// kind and how far it leans.
  void plantsAt(
    Iterable<(double, double, double, int, double)> all, {
    String id = 'plants',
    double light = 1,
  }) {
    final sheet = layers[id]!, k = sheet.height / plantTall;
    final at = <double>[], cut = <double>[];
    for (final (x, y, high, kind, lean) in all) {
      if (high < .8) continue;
      final z = high / 150 / k * (kind < 4 ? 1.45 : 1.1);
      final (from, to, tall) = plantCuts[kind];
      final cs = cos(lean) * z,
          sn = sin(lean) * z,
          ax = (plantCell / 2 - from) * k,
          ay = (tall - 6) * k;
      at.addAll([cs, sn, x - cs * ax + sn * ay, y - sn * ax - cs * ay]);
      cut.addAll([
        (kind * plantCell + from) * k,
        (plantTall - tall) * k,
        (kind * plantCell + to) * k,
        plantTall * k,
      ]);
    }
    if (at.isEmpty) return;
    final v = (255 * light).round();
    c.drawRawAtlas(
      sheet,
      Float32List.fromList(at),
      Float32List.fromList(cut),
      light < 1
          ? Int32List.fromList(
              List.filled(at.length ~/ 4, 0xff000000 | v << 16 | v << 8 | v),
            )
          : null,
      light < 1 ? BlendMode.modulate : null,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}
