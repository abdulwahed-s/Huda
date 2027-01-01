import 'dart:math' hide e;

import '../../engine/lanterns.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import '../m7/m7.dart';

/// Marigolds, jasmine and leaves on cords over the street with three small
/// lanterns, the same for both Eids.
mixin EidGarland on CardPage {
  /// Whose leaves and flowers hang on the cords.
  M7Stage get street;

  Future<void> bakeGarland() => Future.wait([
    bake('garland', box(-60, -30, 660, 190), _garland, 2.2),
    for (final (i, glass) in const [
      [0xd6362a, 0xf6a21d, 0x1b8a7a, 0xf6a21d, 0xd6362a],
      [0x1b8a7a, 0xf6b22d, 0xd6362a, 0xf6b22d, 0x1b8a7a],
      [0xf08a1d, 0xffd05a, 0xf08a1d, 0xffd05a, 0xf08a1d],
    ].indexed)
      bake('lamp$i', box(-40, -4, 80, 130), () => fanoos(glass: glass), 2.2),
  ]);

  void _garland() {
    street.begin(c, 0);
    void cord(
      double x0,
      double y0,
      double x1,
      double y1,
      double sag,
      int n,
      int seed,
    ) {
      swag(x0, y0, x1, y1, sag, n * 2, (i, x, y, angle) {
        street.leaf(
          x,
          y,
          15 + 4 * sin(i * 3.1),
          angle + pi / 2 + (i.isEven ? .7 : 2.3),
          pale: i % 3 == 0,
        );
      }, cord: 0x3f5a33);
      swag(x0, y0, x1, y1, sag, n, (i, x, y, _) {
        final jasmine = i % 4 == 2;
        street.bloom(
          x,
          y + 1,
          jasmine ? 7 : 11 + 2.2 * sin(i * 2.7),
          i * .8,
          second: (i + seed) % 3 == 0,
          variety: jasmine ? 4 : 0,
        );
      }, thick: 0);
    }

    cord(-50, 22, 214, -14, 34, 13, 0);
    cord(590, 22, 326, -14, 34, 13, 1);
    cord(196, -18, 344, -18, 22, 7, 2);
  }

  /// Strung over the street, swaying a little.
  void paintGarland() {
    place(270, -30, 1, .006 * sin(t * .62), () {
      c.translate(-270, 30 + 1.5 * sin(t * .9));
      layer('garland');
    });
    for (final (i, x, y, z) in const [
      (0, 84.0, 40.0, .52),
      (1, 456.0, 40.0, .52),
      (2, 270.0, 6.0, .44),
    ]) {
      place(x, y, z, .05 * sin(t * .95 + i * 1.9), () {
        line(0, -40, 0, 6, 0x4b2a1c, 1.6);
        layer('lamp$i');
        lanternLight(.85, i * 2.0);
      });
    }
  }
}
