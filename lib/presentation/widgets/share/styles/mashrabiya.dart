part of 'art.dart';

/// Cache only the projected ground. No text or user data enters the raster.
/// Even the sharpest shadow is blurred by 2.6 logical pixels. Sample it
/// once per logical pixel, then interpolate under the full-resolution type.
/// Four 360px-wide backgrounds use under 4 MiB even with tall Cards.
abstract final class CastLight {
  static final _images =
      <(LatticePattern, Palette, Size, bool, bool, double), ui.Image>{};

  @visibleForTesting
  static int get cachedGrounds => _images.length;

  @visibleForTesting
  static void clearCache() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
  }

  static void paint(Scene page, Canvas canvas, Size size) {
    final key = (page.pattern, page.m, size, page.rtl, page.long, page.head);
    var image = _images.remove(key);
    if (image == null) {
      final recorder = ui.PictureRecorder();
      final c = Canvas(recorder);
      if (!page.rtl) {
        c.translate(size.width, 0);
        c.scale(-1, 1);
      }
      final area = Offset.zero & size;
      final m = page.m;
      c.drawRect(area, grad(area, [m.edge, m.base, m.base, m.edge]));
      _lattice(page, c, size);
      final picture = recorder.endRecording();
      try {
        image = picture.toImageSync(size.width.ceil(), size.height.ceil());
      } finally {
        picture.dispose();
      }
      if (_images.length >= 4) _images.remove(_images.keys.first)!.dispose();
    }
    _images[key] = image;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  static Path _screen(Size s, LatticePattern screen) {
    final bars = Path();
    final projection = Matrix4.identity()
      ..translateByDouble(s.width / 2, s.height * .5, 0, 1)
      ..setEntry(0, 1, -.48)
      ..setEntry(1, 0, .18)
      ..setEntry(1, 1, 1.14);
    final bounds = (Offset.zero & s).inflate(110);
    bool visible(Offset p) =>
        bounds.contains(MatrixUtils.transformPoint(projection, p));
    void ball(Offset p, double r) =>
        bars.addOval(Rect.fromCircle(center: p, radius: r));
    // The section of a single turning from joint to joint.
    final sections = <double, Path>{};
    void spindle(
      Offset start,
      Offset end, {
      double gauge = 1,
      double swell = 1,
    }) {
      final delta = end - start;
      final lathe = sections.putIfAbsent(
        swell,
        () => Path()
          ..moveTo(0, -2.15)
          ..lineTo(3, -2.15)
          ..lineTo(3, -2.7)
          ..lineTo(4.3, -2.7)
          ..cubicTo(5, -.95, 7, -1, 8, -1.45)
          ..cubicTo(8.8, -4.7 * swell, 15.2, -4.7 * swell, 16, -1.45)
          ..cubicTo(17, -1, 19, -.95, 19.7, -2.7)
          ..lineTo(21, -2.7)
          ..lineTo(21, -2.15)
          ..lineTo(24, -2.15)
          ..lineTo(24, 2.15)
          ..lineTo(21, 2.15)
          ..lineTo(21, 2.7)
          ..lineTo(19.7, 2.7)
          ..cubicTo(19, .95, 17, 1, 16, 1.45)
          ..cubicTo(15.2, 4.7 * swell, 8.8, 4.7 * swell, 8, 1.45)
          ..cubicTo(7, 1, 5, .95, 4.3, 2.7)
          ..lineTo(3, 2.7)
          ..lineTo(3, 2.15)
          ..lineTo(0, 2.15)
          ..close(),
      );
      final tr = Matrix4.identity()
        ..translateByDouble(start.dx, start.dy, 0, 1)
        ..rotateZ(delta.direction)
        ..scaleByDouble(delta.distance / 24, gauge, 1, 1);
      bars.addPath(lathe, Offset.zero, matrix4: tr.storage);
    }

    switch (screen) {
      case LatticePattern.sahrawi:
        // Rows of wide and narrow turnings. Each new row reverses
        // the sequence. The short connecting pins sit at the collars.
        for (int i = -18; i <= 18; i++) {
          for (int j = -12; j <= 12; j++) {
            final p = Offset(30.0 * i + 6, 45.0 * j + 7);
            if (!visible(p)) continue;
            final big = (i + j).isEven;
            ball(p, 3.8);
            spindle(
              p,
              p + const Offset(0, 45),
              gauge: big ? 1.8 : 1.12,
              swell: big ? 1.72 : .89,
            );
            spindle(p, p + const Offset(30, 0), gauge: .95);
          }
        }
      case LatticePattern.honeycomb:
        // Flat-topped hexagons. Three adjacent sides per cell share
        // their ends with neighbours. No centre, spokes or diagonals.
        const r = 26.0;
        final dy = sqrt(3) * r;
        for (int i = -16; i <= 16; i++) {
          for (int j = -13; j <= 13; j++) {
            final center = Offset(
              1.5 * r * i + 9,
              dy * (j + (i.isOdd ? .5 : 0)) + 5,
            );
            if (!visible(center)) continue;
            for (int k = 0; k < 3; k++) {
              final a = polar(center, r, k * pi / 3);
              spindle(
                a,
                polar(center, r, (k + 1) * pi / 3),
                gauge: 1.06,
                swell: .82,
              );
              if (k < 2) ball(a, 3.95);
            }
          }
        }
      case LatticePattern.quatrefoil:
        // A quatrefoil is cut as four outward semicircles on
        // the sides of a square. Adjacent rows are half a pitch apart.
        const r = 12.5;
        final aperture = Path();
        for (int k = 0; k < 4; k++) {
          final a = k * pi / 2;
          aperture.arcTo(
            Rect.fromCircle(center: polar(Offset.zero, r, a), radius: r),
            a - pi / 2,
            pi,
            k == 0,
          );
        }
        aperture.close();
        bars
          ..fillType = PathFillType.evenOdd
          ..addRect(const Rect.fromLTRB(-640, -640, 640, 640));
        for (int i = -10; i <= 10; i++) {
          for (int j = -12; j <= 12; j++) {
            final p = Offset(i * 56.0 + (j.isOdd ? 28 : 0) + 10, j * 43.0 + 15);
            if (visible(p)) bars.addPath(aperture, p);
          }
        }
      case LatticePattern.basra:
        // A panelled Iraqi bay. Wide structural uprights and narrow
        // vertical turned lights run between paired transoms.
        for (int i = -6; i <= 6; i++) {
          for (int j = -7; j <= 7; j++) {
            final p = Offset(96.0 * i + 13, 82.0 * j + 18);
            if (!visible(p)) continue;
            bars.addRect(Rect.fromLTWH(p.dx - 5, p.dy - 5, 10, 92));
            for (final y in [-4.0, 3.0]) {
              bars.addRect(Rect.fromLTWH(p.dx, p.dy + y, 96, 3));
            }
            for (int k = 1; k < 4; k++) {
              final post = p + Offset(24.0 * k, 0);
              spindle(
                post,
                post + const Offset(0, 82),
                gauge: 1.35,
                swell: 1.06,
              );
              for (final y in [17.0, 65.0]) {
                bars.addRect(
                  Rect.fromCenter(
                    center: post + Offset(0, y),
                    width: 10,
                    height: 3,
                  ),
                );
              }
            }
          }
        }
    }
    return bars.transform(projection.storage);
  }

  static void _lattice(Scene page, Canvas c, Size s) {
    final m = page.m;
    final area = Offset.zero & s;
    final h = s.height;
    final dark = m.dark;
    final ink = dark ? m.edge : m.deep;
    final light = dark ? m.blush : m.light;
    haze(c, Offset(45, h * .15), 275, h * .73, light, dark ? .16 : .88);
    haze(c, Offset(337, h * .85), 205, h * .7, m.blush, dark ? .14 : .46);
    c.saveLayer(area, Paint());
    haze(c, Offset(38, h * .03), 240, h * .38, light, dark ? .55 : .8);
    haze(c, Offset(347, h * .95), 188, 205, light, dark ? .45 : .6);
    c.drawPath(
      _screen(s, page.pattern),
      fill(ink.at(dark ? .90 : .53))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6),
    );
    // Feather the centre, letting the projection survive in the margins.
    final textWide = page.long || !page.rtl;
    final story = page.head == 123;
    final extra = page.long || story
        ? 0.0
        : page.head == 56
        ? 10.0
        : 14.0;
    final foot = h - (story ? 162 : 36);
    final inset = textWide ? 12.0 : 43.0;
    final top = page.head + (page.long ? -1 : 9) + extra;
    final body = Rect.fromLTRB(
      inset,
      top,
      360 - inset,
      foot - (page.long ? 4 : 5) - extra,
    );
    void clear(Rect r, double radius, double blur) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    clear(body, 58, 28);
    if (textWide) clear(body, 38, 16);
    clear(
      Rect.fromCenter(center: Offset(180, page.head), width: 232, height: 96),
      41,
      22,
    );
    clear(
      Rect.fromCenter(center: Offset(180, foot), width: 350, height: 70),
      33,
      18,
    );
    c.restore();
    haze(
      c,
      Offset(180, h * .44),
      239,
      h * .64,
      dark ? m.base : m.light,
      dark ? .77 : .51,
    );
    // Wide lines can reach the corners of the feather. Limit only the
    // deepest shadows (or brightest light at Night) under the body.
    final paper = dark
        ? mix(m.base, m.blush, .20)
        : mix(m.edge, m.base, m.id == 'honey' ? .4 : .59);
    final room = Rect.fromLTRB(
      28,
      page.head + (page.long ? 21 : 22) + extra,
      332,
      foot - (page.long ? 18 : 19) - extra,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(room.inflate(15), const Radius.circular(18)),
      fill(paper)
        ..blendMode = dark ? BlendMode.darken : BlendMode.lighten
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
  }
}

/// A small crop of the same projection. Build only the paths that intersect
/// the swatch and reuse them across moods and repaints.
class LatticeSwatch extends CustomPainter {
  const LatticeSwatch(this.pattern, this.mood);
  final LatticePattern pattern;
  final Palette mood;
  static final _paths = <LatticePattern, Path>{};
  @override
  void paint(Canvas c, Size s) {
    const sample = Size.square(114);
    c.save();
    c.clipPath(Path()..addOval(Offset.zero & s));
    c.scale(s.width / sample.width);
    c.drawColor(
      mood.dark ? mix(mood.base, mood.blush, .64) : mood.base,
      BlendMode.srcOver,
    );
    final path = _paths.putIfAbsent(
      pattern,
      () => CastLight._screen(sample, pattern),
    );
    c.drawPath(
      path,
      fill((mood.dark ? mood.edge : mood.deep).at(.83))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(LatticeSwatch old) =>
      old.pattern != pattern || old.mood != mood;
}
