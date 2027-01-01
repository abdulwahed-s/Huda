import 'dart:math' hide e;
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'ink.dart';
import 'sketch.dart';

/// Lines of one size, broken where a reader would breathe.
class LineSetting {
  const LineSetting(this.lines, this.size, this.cost);
  final List<String> lines;
  final double size;

  /// How badly the lines break; lower is better.
  final double cost;
}

/// Plain lettering: whole lines that are simply there or fade as one sheet.
extension Lettering on Sketch {
  /// Paints [f] as one sheet at opacity [a].
  void veil(Rect bounds, double a, void Function() f) {
    if (a <= 0) return;
    if (a >= 1) return group(f);
    c.saveLayer(bounds, Paint()..color = color(0xffffff, a));
    f();
    c.restore();
  }

  Paragraph plain(
    String text,
    double size,
    double width, {
    int colour = 0,
    double a = 1,
    String face = FilmFonts.regular,
    double height = 1.42,
    double spacing = 0,
    List<Shadow>? shadows,
  }) => memo(
    (
      'plain',
      text,
      size,
      width,
      color(colour, a),
      face,
      height,
      spacing,
      shadows?.length,
    ),
    () {
      final rtl = arabicScript(text);
      final b =
          ParagraphBuilder(
              ParagraphStyle(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                textAlign: TextAlign.center,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                fontFamily: face == FilmFonts.hafs
                    ? FilmFonts.hafsFamily
                    : FilmFonts.amiriFamily,
                fontSize: size,
                height: height,
                letterSpacing: rtl ? 0 : spacing,
                color: color(colour, a),
                fontStyle: face == FilmFonts.italic
                    ? FontStyle.italic
                    : FontStyle.normal,
                fontWeight: face == FilmFonts.bold
                    ? FontWeight.w700
                    : FontWeight.w400,
                // The soft edge comes and goes with its letters.
                shadows: [
                  for (final s in shadows ?? const <Shadow>[])
                    Shadow(
                      color: s.color.withValues(alpha: s.color.a * a),
                      offset: s.offset,
                      blurRadius: s.blurRadius,
                    ),
                ],
              ),
            )
            ..addText(FilmFonts.display(text, face));
      return b.build()..layout(ParagraphConstraints(width: width));
    },
  );

  /// Draws [text] centred on [x], the middle of its first line at [y].
  ///
  /// It fades as one sheet: where joined letters overlap, letters that are
  /// each half there would show every join.
  void say(
    String text,
    double x,
    double y,
    double size,
    double width, {
    int colour = 0,
    double a = 1,
    String face = FilmFonts.regular,
    double height = 1.42,
    double spacing = 0,
    List<Shadow>? shadows,
  }) {
    if (a <= 0) return;
    final para = plain(
      text,
      size,
      width,
      colour: colour,
      face: face,
      height: height,
      spacing: spacing,
      shadows: shadows,
    );
    final top = y - size * height / 2, wide = para.longestLine;
    final all = box(x - wide / 2, top, wide, para.height);
    told?.add(all);
    // Marks and the soft edge reach out of the lines.
    veil(
      all.inflate(size * .5 + 40),
      a,
      () => c.drawParagraph(para, p(x - width / 2, top)),
    );
  }

  /// [size], or the smaller one at which [text] stays on one line.
  double oneLine(
    String text,
    double size,
    double width, {
    String face = FilmFonts.regular,
  }) => memo(('one line', text, size, width, face), () {
    final wide = plain(text, size, 4000, face: face, height: 1.2).longestLine;
    return wide <= width ? size : size * width / wide * .995;
  });

  /// Fewest lines first, then even ones: narrows the column until the last
  /// line would spill over.
  double evenWidth(
    String text,
    double size,
    double width, {
    double height = 1.42,
  }) => memo(('even', text, size, width, height), () {
    // Counted, not measured: a line may be taller for the letters in it.
    int lines(double w) => plain(text, size, w, height: height).numberOfLines;
    final fewest = lines(width);
    double low = width * .45, high = width;
    for (int i = 0; i < 12; i++) {
      final m = (low + high) / 2;
      if (lines(m) <= fewest) {
        high = m;
      } else {
        low = m;
      }
    }
    return min(width, high + 1);
  });

  /// The Huda mark: the logo's own shape in one quiet ink.
  void mark(ui.Image logo, double x, double y, double size, int k, double a) {
    if (a <= 0) return;
    c.drawImageRect(
      logo,
      box(0, 0, logo.width.toDouble(), logo.height.toDouble()),
      Rect.fromCenter(
        center: p(x, y),
        width: size * logo.width / logo.height,
        height: size,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = ColorFilter.mode(color(k, a), BlendMode.srcIn),
    );
  }

  /// The width of one word at 100, measured once.
  double _word(String text, String face) => memo(('word', text, face), () {
    double wide(String t) =>
        plain(t, 100, 4000, face: face, height: 1.5).longestLine;
    return text == ' ' ? wide('ن ن') - wide('ن') * 2 : wide(text);
  });

  static final _pause = RegExp('[،:؛.﴾\u06d6-\u06dc]\$');

  /// Breaks [text] at [size] into lines within [measure], at most [most], and
  /// wherever it has a line break of its own. No lines when it doesn't fit.
  LineSetting breakAt(
    String text,
    double size,
    String face,
    double measure, {
    int most = 9,
  }) {
    final words = <String>[], ends = <int>{};
    for (final part in text.split('\n')) {
      words.addAll(part.split(' '));
      ends.add(words.length);
    }
    final n = words.length;
    final wide = [for (final w in words) _word(w, face) * size / 100];
    final space = _word(' ', face) * size / 100;
    // cost[i][k]: the best way to set words i… in k more lines.
    final cost = List.generate(
      n + 1,
      (_) => List.filled(most + 1, double.infinity),
    );
    final next = List.generate(n + 1, (_) => List.filled(most + 1, n));
    cost[n][0] = 0;
    for (int i = n - 1; i >= 0; i--) {
      double run = -space;
      for (int j = i + 1; j <= n; j++) {
        run += space + wide[j - 1];
        if (run > measure) break;
        final slack = (measure - run) / measure;
        final v =
            slack * slack * 1.6 +
            (ends.contains(j)
                ? (slack > .62 && n > 3 ? .9 : 0)
                : _pause.hasMatch(words[j - 1])
                ? -.75
                : .3) +
            (j - i == 1 && n > 4 ? .8 : 0);
        for (int k = 1; k <= most; k++) {
          if (cost[j][k - 1] + v < cost[i][k]) {
            cost[i][k] = cost[j][k - 1] + v;
            next[i][k] = j;
          }
        }
        if (ends.contains(j)) break;
      }
    }
    int best = 0;
    double least = double.infinity;
    for (int k = 1; k <= most; k++) {
      if (cost[0][k] + k * .16 < least) {
        least = cost[0][k] + k * .16;
        best = k;
      }
    }
    if (best == 0) return LineSetting(const [], size, double.infinity);
    final lines = <String>[];
    for (int i = 0, k = best; k > 0; k--) {
      lines.add(words.sublist(i, next[i][k]).join(' '));
      i = next[i][k];
    }
    return LineSetting(lines, size, least);
  }

  /// The largest setting of [text] whose [height] fits [room] and that still
  /// breaks well.
  LineSetting settle(
    String text,
    String face,
    double measure, {
    required double largest,
    required double smallest,
    required double room,
    required double Function(LineSetting s) height,
    int most = 9,
    double weight = .045,
  }) {
    LineSetting? best;
    double score = double.negativeInfinity;
    for (double z = largest; z >= smallest; z -= 1) {
      final set = breakAt(text, z, face, measure, most: most);
      if (set.lines.isEmpty || height(set) > room) continue;
      final v = z * weight - set.cost;
      if (v > score) {
        score = v;
        best = set;
      }
    }
    return best ?? breakAt(text, smallest, face, measure, most: 12);
  }
}

/// Short bracketed words stay on one line: [O Muhammad], [who is]; and no
/// line begins with a dash.
String heldTogether(String text) => text
    .replaceAllMapped(
      RegExp(r'\[[^\]]{1,14}\]'),
      (m) => m[0]!.replaceAll(' ', '\u00a0'),
    )
    .replaceAllMapped(RegExp(' ([-–—]) '), (m) => '\u00a0${m[1]} ');
