import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'noise.dart';
import 'sketch.dart';
import 'strokes.dart';

/// Water with what it holds: ripples, a mirrored shore and a path of light.
extension WaterBrush on Sketch {
  /// Water [depth] deep with its far edge at 0: [stops] are its colours from
  /// far to near, under two sheets of [light] and [dark] brush strokes. Less
  /// [calm] is stiller.
  Future<void> layWater(
    String id,
    double depth,
    List<(double, int)> stops, {
    required int light,
    required int dark,
    required int seed,
    double calm = 1,
  }) async {
    for (int k = 0; k < 2; k++) {
      final r = Random(seed + k);
      await bake('$id ripples $k', box(-30, 0, leafWidth + 60, depth), () {
        for (int i = 0; i < 620; i++) {
          final f = pow(r.nextDouble(), 1.35).toDouble();
          final y = 1 + f * (depth - 4);
          final x = -30 + r.nextDouble() * (leafWidth + 60);
          final long = (2 + r.nextDouble() * 17) * mix(.55, 2.7, f);
          final lit = i % 5 < (k == 0 ? 3 : 2);
          line(
            x,
            y,
            x + long,
            y - .7 * calm,
            lit ? light : dark,
            mix(.35, 1.5, f) * mix(.6, 1.2, r.nextDouble()),
            (.07 + r.nextDouble() * (lit ? .26 : .22)) * calm,
          );
        }
      });
    }
    await bakePixels(
      this,
      '$id body',
      box(0, 0, leafWidth, depth),
      1,
      seed,
      _body(depth, stops, calm),
    );
  }

  static PixelField _body(
    double depth,
    List<(double, int)> stops,
    double calm,
  ) {
    final ramp = Ramp(stops);
    return (n, x, y) {
      final f = y / depth;
      final v = n.fbm(x * .010 / (.35 + f), y * .055 / (.3 + f), 4) - .5;
      return (ramp.read(f) * (1 + v * .26 * calm), 1);
    };
  }

  /// [layWater]'s water with its far edge at [y]; the two sheets of strokes
  /// slide past each other.
  void water(String id, double y) => group(() {
    c.translate(0, y);
    layer('$id body');
    for (int k = 0; k < 2; k++) {
      group(() {
        c.translate(
          (k == 0 ? 7 : -9) * sin(t * (.55 + k * .2) + k * 2),
          .9 * sin(t * (1.25 + k * .3) + k),
        );
        layer('$id ripples $k');
      });
    }
  });

  /// Layer [id] upside down in the water, broken by the ripples: its line
  /// [foot] lies on [y].
  void mirrored(
    String id, {
    required double foot,
    required double y,
    required double a,
    required int rows,
    required double squash,
    double shake = 1,
    double band = 3,
  }) {
    final image = layers[id]!, area = bounds[id]!;
    final k = image.width / area.width;
    for (int i = 0; i < rows; i++) {
      final from = foot - (i + 1) * band;
      if (from < area.top) break;
      final sway =
          sin(i * .9 + t * 1.9) * (.6 + i * .085) +
          sin(i * .31 - t * 1.1) * (.4 + i * .05);
      c.drawImageRect(
        image,
        box(0, (from - area.top) * k, image.width.toDouble(), band * k),
        box(
          area.left + sway * shake,
          y + i * band * squash,
          area.width,
          band * squash + .6,
        ),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = color(0xffffff, a * (1 - i / rows)),
      );
    }
  }

  /// The path of light a sun or a moon at [x] lays on water, [reach] long.
  void lightPath(
    double x,
    double y,
    double reach,
    int k, {
    double a = 1,
    double narrow = 16,
    double wide = 62,
    int count = 150,
  }) {
    final r = Random(49), light = Strokes();
    for (int i = 0; i < count; i++) {
      final f = i / count;
      final yy = y + 2 + pow(f, 1.25) * reach + sin(t * 1.3 + i * 4);
      final off =
          (r.nextDouble() - .5) * (narrow + f * wide) * 1.7 +
          (3 + 5 * f) * sin(i * .73 + t * 1.56);
      final long =
          (.4 + r.nextDouble() * .9) *
          (5 + 15 * f) *
          (.75 + .35 * cos(i * 4.0 + t * 1.1));
      light.line(
        x + off - long,
        yy,
        x + off + long,
        yy - .5,
        k,
        .6 + 1.6 * f * r.nextDouble(),
        (.42 + .34 * cos(t * 1.24 + i * 38.0)) * (1 - f * .72) * a,
      );
    }
    light.paint(this);
  }
}
