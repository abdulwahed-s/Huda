import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../engine/ink.dart';
import '../engine/lettering.dart';
import '../engine/recited.dart';
import '../engine/sketch.dart';
import 'mushaf_source.dart';

/// One page of the print as it lies in the picture, in leaf units from the top
/// left corner of its image.
class PrintedPage {
  PrintedPage(this.source, this.number)
    : scale = source.madani ? 540 / source.layout.imageWidth : _cut(source) {
    // Both pages of an opening are as tall as the fuller one.
    final open = [
      for (final n in [number.isOdd ? number : number - 1])
        for (final page in [source.layout.pages[n], source.layout.pages[n + 1]])
          if (page != null)
            for (final r in [
              for (final a in page.ayahs) a.rect,
              for (final b in page.banners) b.rect,
            ])
              r,
    ];
    top = open.map((r) => r.top).reduce(min) * scale;
    bottom = open.map((r) => r.bottom).reduce(max) * scale;
  }

  final MushafSource source;
  final int number;
  final double scale;

  /// Where the lines of the page begin and end.
  late final double top, bottom;

  /// The IndoPak images are cut at the text: they get a margin.
  static double _cut(MushafSource source) => 508 / source.layout.imageWidth;
  double get left => (540 - source.layout.imageWidth * scale) / 2;

  /// Odd pages lie on the right, with the spine on their left.
  bool get right => number.isOdd;

  Rect _onLeaf(Rect r) => Rect.fromLTRB(
    left + r.left * scale,
    r.top * scale,
    left + r.right * scale,
    r.bottom * scale,
  );

  late final List<(int, Rect)> banners = [
    for (final b in source.layout.pages[number]!.banners)
      (b.surah, _onLeaf(b.rect)),
  ];

  /// The parts of its lines that an ayah has here, in reading order.
  List<Rect> linesOf(int surah, int ayah) => [
    for (final r in _exact(surah, ayah)) _onLeaf(r),
  ];

  /// The same in pixels of the image.
  List<Rect> _exact(int surah, int ayah) => [
    for (final r in source.layout.pages[number]!.ayahs)
      if (r.surah == surah && r.ayah == ayah)
        source.madani && source.layout.imageWidth == 1260
            ? _checked(r.ayah, r.line, r.rect)
            : r.rect,
  ];

  /// Gutters checked by eye, where a medallion reaches into the next ayah's
  /// box in the layout.
  Rect _checked(int ayah, int line, Rect r) {
    double l = r.left, right = r.right;
    switch ((number, line, ayah)) {
      case (23, 14, 153):
        right = 488;
      case (24, 2, 154):
        l = 851;
      case (24, 2, 155):
        right = 851;
      case (24, 3, _):
        right = 1228;
      case (604, 3, 1):
        l = 803;
      case (604, 3, 2):
        l = 456;
        right = 803;
      case (604, 3, 3):
        right = 456;
    }
    return Rect.fromLTRB(l, r.top, right, r.bottom);
  }

  /// The number of an ayah, and those of all the others on the page.
  Rect? medalOf(int surah, int ayah) {
    for (final m in source.layout.pages[number]!.markers) {
      if (m.surah == surah && m.ayah == ayah) return _onLeaf(m.rect);
    }
    return null;
  }

  /// Exactly the ink of an ayah: its lines and its number, without a
  /// neighbour's number that reaches into them.
  Path inkOf(int surah, int ayah) {
    final lines = linesOf(surah, ayah), medal = medalOf(surah, ayah);
    Path ink = Path();
    for (final r in [...lines, ?medal]) {
      ink = Path.combine(PathOperation.union, ink, Path()..addRect(r));
    }
    for (final m in source.layout.pages[number]!.markers) {
      if (m.surah == surah && m.ayah == ayah) continue;
      final other = _onLeaf(m.rect).inflate(1.2);
      if (lines.any(other.overlaps)) {
        ink = Path.combine(
          PathOperation.difference,
          ink,
          Path()..addRect(other),
        );
      }
    }
    return ink;
  }

  /// Gives every word of [ayah] its place on its printed lines: first by the
  /// width it has in the same script, then moved to the nearest gap in the
  /// ink. [pixels] are those of the image, and [said] says when each word is
  /// recited. Only for the Madani print, whose spelling is our own.
  List<VoiceLight> lightOf(
    Sketch k,
    int surah,
    SpokenAyah ayah,
    List<WordTime> said,
    Uint8List pixels,
  ) {
    final boxes = _exact(surah, ayah.number);
    final words = ayah.text.split(' '), n = words.length, m = boxes.length;
    final wide = [
      for (final (i, w) in words.indexed)
        k
                .plain(
                  i == n - 1 ? markedAyah(w, ayah.number) : w,
                  80,
                  4000,
                  face: FilmFonts.hafs,
                )
                .longestLine +
            18,
    ];
    final cuts = _cuts([for (final b in boxes) b.width], wide);
    final w = source.layout.imageWidth, h = source.layout.imageHeight;
    return [
      for (int l = 0; l < m; l++)
        () {
          final b = boxes[l], first = cuts[l], count = cuts[l + 1] - first;
          final sum = wide.sublist(first, first + count).fold<double>(0, _add);
          // The ink in each column of the line, away from its marks.
          final y0 = (b.top + b.height * .30).round();
          final y1 = min(h - 1, (b.top + b.height * .74).round());
          int column(int x) {
            int v = 0;
            for (int y = y0; y < y1; y += 2) {
              if (pixels[(y * w + x) * 4 + 3] > 60) v++;
            }
            return v;
          }

          final places = <(double, double)>[];
          double right = b.right, run = 0;
          for (int j = 0; j < count; j++) {
            run += wide[first + j];
            double edge = b.right - b.width * run / sum;
            if (j < count - 1) {
              double least = double.infinity, at = edge;
              final from = max(1, (edge - 46).round());
              for (int x = from; x < min(w - 1, edge + 46); x++) {
                final v =
                    column(x - 1) +
                    column(x) * 2 +
                    column(x + 1) +
                    (x - edge).abs() * .05;
                if (v < least) {
                  least = v;
                  at = x.toDouble();
                }
              }
              edge = at;
            }
            places.add((left + edge * scale, left + right * scale));
            right = edge;
          }
          return VoiceLight.of(said, first, count, () => places);
        }(),
    ];
  }

  static double _add(double a, double b) => a + b;

  /// Which words stand on which line: the split whose lines are evenly full.
  static List<int> _cuts(List<double> room, List<double> wide) {
    final n = wide.length, m = room.length;
    final k = room.fold<double>(0, _add) / wide.fold<double>(0, _add);
    final cost = List.generate(
      m + 1,
      (_) => List.filled(n + 1, double.infinity),
    );
    final from = List.generate(m + 1, (_) => List.filled(n + 1, 0));
    cost[0][0] = 0;
    for (int l = 1; l <= m; l++) {
      for (int j = 1; j <= n; j++) {
        double sum = 0;
        for (int i = j - 1; i >= 0; i--) {
          sum += wide[i] * k;
          final off = (sum - room[l - 1]) / 100;
          final v = cost[l - 1][i] + off * off;
          if (v < cost[l][j]) {
            cost[l][j] = v;
            from[l][j] = i;
          }
        }
      }
    }
    final cuts = [n];
    for (int l = m; l > 0; l--) {
      cuts.insert(0, from[l][cuts.first]);
    }
    return cuts;
  }
}
