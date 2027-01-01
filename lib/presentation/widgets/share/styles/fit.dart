import 'dart:math';
import 'dart:ui';
import '../share_pagination.dart';
import '../share_style.dart';
import 'palette.dart';

/// How much of its picture a page shows: all of it, a smaller one of the
/// same kind for a square, or an edging that leaves the page to long words.
enum Reach { full, middle, small }

/// Where the words go in one design and format, and how much room its
/// picture may take. Short words leave more to the picture.
class Fit {
  const Fit({
    this.tight = false,
    this.mid = false,
    this.story = false,
    this.top = 45,
    this.bottom = 32,
    this.start = 43,
    this.end = 43,
    this.title = 244,
    this.gap = 15,
    this.art = 0,
  });
  final bool tight, story;

  /// The smaller picture of a square card.
  final bool mid;

  /// The words' box: above the title, below the mark, and at each side.
  final double top, bottom, start, end;
  final double title, gap;

  /// The design's own measure (how deep the picture comes in).
  final double art;

  /// Whether a small thing (a star, a loose petal) may be at [p]: never
  /// among the words, where it could be read as a letter's dot.
  bool free(Offset p, Size s) {
    final side = min(start, end) - (tight ? 12 : 5);
    return p.dx < side || p.dx > s.width - side || p.dy < top - 3 || p.dy > s.height - bottom + 3;
  }

  static double _lines(String text, double size, double width, double wide) =>
      (text.length * size * wide * 1.09 / width).ceilToDouble();
  static final _marks = RegExp(r'[\u064b-\u065f\u0670\u06d6-\u06ed]');

  /// About how tall the words are at their full size.
  static double tall(ShareContent c, double width) {
    final card = c is CardShareContent, range = c is QuranShareContent && c.range;
    var y = 0.0;
    for (final (i, t) in c.texts.indexed) {
      final text = t.text.isEmpty ? (t.runs ?? const []).map((r) => r.text).join() : t.text;
      final bare = text.replaceAll(_marks, '');
      if (t.kind == ShareTextKind.label) {
        y += 34;
      } else if (t.kind == ShareTextKind.translation || t.kind == ShareTextKind.tafsir) {
        y += _lines(bare, 16.5, width, .40) * (range ? 20 : 22) + (i > 0 ? (range ? 4 : 30) : 0);
      } else {
        final size = card ? (bare.length > 90 ? 22.0 : 27.0) : range ? 22.0 : 28.0;
        y += _lines(bare, size, width, .33) * size * 1.85 + (i > 0 && !range ? 22 : 0);
      }
    }
    return y;
  }

  static Fit of(Design d, ShareFormat f, ShareContent content, {bool signed = false, Reach? reach}) {
    final story = f == ShareFormat.story, square = f == ShareFormat.square;
    final long = tall(content, 280) + (signed ? 80 : 0);
    final spare = (story ? 640 - 83 - 134 : f.height) - (story ? 60 : 118) - long;
    final tight = reach == null ? spare < 14 : reach == Reach.small;
    // Only a square with short words is given the middle picture: its last
    // line is short, and the corners beside it are free.
    final mid = reach == Reach.middle && square;
    double room(double low, double high, double rest) => (f.height - long - rest).clamp(low, high);
    switch (d) {
      case Design.plaster:
        return Fit(
          tight: tight, story: story,
          art: tight ? 10 : story ? 58 : square ? 8 : 20,
          top: story ? 98 : tight ? 28 : square ? 30 : 46,
          bottom: story ? 140 : tight ? 21 : 28,
          start: tight ? 29 : 43, end: tight ? 29 : 43,
          title: tight ? 236 : square ? 176 : 164,
          gap: square || tight ? 2 : 10,
        );
      case Design.garland:
        // The outer lanterns hang beside the title and end above the words.
        final deep = tight ? (story ? 102.0 : 58.5) : story ? 214.0 : room(112, 186, 92), top = tight ? (story ? 106.0 : 26.0) : deep * .70 + 2;
        return Fit(
          tight: tight, story: story, art: deep,
          top: top, bottom: story ? 142 : tight ? 16 : square ? 36 : 48,
          start: tight ? 26 : 34, end: tight ? 26 : 34,
          title: tight ? 186 : 190,
          gap: tight ? 2 : max(2, deep + 7 - top - 36),
        );
      case Design.sprigs:
        return Fit(
          tight: tight, story: story, mid: mid,
          art: tight ? .43 : story ? .98 : square ? .58 : .86,
          top: story ? 118 : tight ? 24 : square ? 34 : 60,
          bottom: story ? 140 : tight ? 16 : 28,
          start: tight ? 28 : 40, end: tight ? 28 : 40,
          title: tight ? 190 : 150,
          gap: tight || square ? 2 : 12,
        );
      case Design.ebru:
        final band = tight ? 10.5 : square ? 20.0 : 28.8;
        return Fit(
          tight: tight, story: story, art: band,
          top: story ? 96 : tight ? 21 : square ? 32 : 48,
          bottom: story ? 142 : tight ? 19 : square ? 32 : 44,
          start: tight ? 28 : square ? 40 : 48, end: tight ? 28 : square ? 40 : 48,
          gap: tight || square ? 2 : 10,
        );
      case Design.tiles:
        final foot = tight ? 25.2 : story ? 150.0 : room(56, 132, 128);
        return Fit(
          tight: tight, story: story, art: foot,
          top: story ? (tight ? 90 : 96) : tight ? 22 : square ? 26 : 34,
          bottom: story ? (tight ? 142 : 178) : tight ? 39 : foot + 18,
          start: tight ? 24 : 34, end: tight ? 24 : 34,
          gap: tight || square ? 2 : 8,
        );
      case Design.iznik:
        final deep = tight ? 30.0 : story ? 150.0 : mid ? 66.0 : room(74, 132, 112);
        return Fit(
          tight: tight, story: story, mid: mid, art: deep,
          top: story ? 92 : tight ? 22 : square ? 20 : 30,
          bottom: story ? (tight ? 140 : 170) : tight ? 22 : mid ? 40 : deep + 6,
          start: tight ? 28 : mid ? 49 : 52, end: tight ? 28 : mid ? 49 : 50,
          title: tight ? 244 : 210,
          gap: tight || square ? 2 : 8,
        );
      case Design.dome:
        // The words begin below this; the dome itself ends a little higher.
        final deep = tight ? (story ? 92.0 : 40.0) : story ? 190.0 : mid ? 52.2 : room(88, 166, 112);
        return Fit(
          tight: tight, story: story, mid: mid, art: deep - (tight ? 2 : 1.7),
          top: deep + (tight ? 4 : 5),
          bottom: story ? 140 : tight ? 16 : mid ? 15 : 22,
          start: tight ? 24 : 32, end: tight ? 24 : 32,
          gap: tight || square ? 1 : 6,
        );
      case Design.mashrabiya:
        // A strip of bare wall is kept between the screen and the words: the
        // light falls and dies there.
        final card = content is CardShareContent && !square;
        final wide = tight ? (square ? 15.0 : 22.0) : mid ? 58.0 : card ? 64.0 : 76.0;
        return Fit(
          tight: tight, story: story, mid: mid, art: wide,
          top: story ? 96 : tight ? (square ? 15 : 20) : square ? 24 : 40,
          bottom: story ? 140 : tight ? (square ? 11 : 15) : 26,
          start: tight ? (square ? 17 : 22) : mid || card ? 18 : 20, end: wide + (tight ? (square ? 15 : 21) : mid ? 38 : card ? 40 : 48),
          title: tight ? 236 : 200,
          gap: tight || square ? 2 : 10,
        );
      case Design.letter || Design.sadu || Design.paper || Design.asiri || Design.khayamiya:
        return const Fit();
    }
  }
}
