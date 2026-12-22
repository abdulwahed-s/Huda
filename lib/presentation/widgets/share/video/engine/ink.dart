import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'sketch.dart';

/// Type faces used by the films. The codes are the short names the approved
/// mocks used; [FilmFonts] maps them to the app's bundled families.
abstract final class FilmFonts {
  /// Amiri regular, italic and bold, and the KFGQPC Hafs face.
  static const regular = 'Am', italic = 'Ai', bold = 'Ab', hafs = 'uthmanic';

  /// The app bundles both families (pubspec `fonts:`), so the engine never
  /// downloads a face. Tests register the same files with [FontLoader].
  static const amiriFamily = 'Amiri', hafsFamily = 'uthmanic';

  static ui.TextStyle style(String face, double size, Color color) =>
      ui.TextStyle(
        fontFamily: face == hafs ? hafsFamily : amiriFamily,
        fontSize: size,
        color: color,
        fontStyle: face == italic ? FontStyle.italic : FontStyle.normal,
        fontWeight: face == bold ? FontWeight.w700 : FontWeight.w400,
      );

  /// The bundled Uthmani text uses older open tanwin code points. In the Hafs
  /// face only U+08F0..U+08F2 carry the anchors, so map them for display. The
  /// source strings stay untouched.
  static String display(String text, String face) => face == hafs
      ? text
            .replaceAll('\u0657', '\u08f0')
            .replaceAll('\u065e', '\u08f1')
            .replaceAll('\u0656', '\u08f2')
      : text;
}

/// Shaping, writing and fitting text. Every line is shaped whole before the
/// ink edge moves across it, from the right for Arabic script.
extension FilmInk on Sketch {
  Paragraph typeset(String text, double size, String family, bool rtl, int k) =>
      memo(('typeset', text, size, family, rtl, k), () {
        final b =
            ParagraphBuilder(
                ParagraphStyle(
                  fontFamily: family == FilmFonts.hafs
                      ? FilmFonts.hafsFamily
                      : FilmFonts.amiriFamily,
                  fontSize: size,
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                ),
              )
              ..pushStyle(FilmFonts.style(family, size, color(k)))
              ..addText(FilmFonts.display(text, family));
        return b.build()..layout(const ParagraphConstraints(width: 1200));
      });

  /// Writes one shaped line centred on ([x], [y]), shrunk to [maxw]. [q] is
  /// the position of the ink edge, 0 to 1.
  void write(
    String text,
    double x,
    double y,
    double size,
    double maxw,
    String family,
    int k,
    double q, {
    bool rtl = false,
  }) {
    if (q <= 0) return;
    var para = typeset(text, size, family, rtl, k);
    final w = para.longestLine;
    final sc = min(1.0, maxw / w);
    place(x, y, sc, 0, () {
      final pad = family == FilmFonts.hafs ? -2.0 : 4.0;
      wash(
        box(-w * .5 - pad, -size * 1.35, w + pad * 2, size * 2.7),
        q,
        () {
          c.drawParagraph(
            para,
            p(-600, -para.alphabeticBaseline + size * (rtl ? 0.28 : .29)),
          );
        },
        right: rtl,
        narrow: family == FilmFonts.hafs,
      );
    });
  }

  /// Writes [strings] as consecutive lines, sharing [q] in proportion to
  /// their length. With [verseSeconds] the closing ayah number only takes
  /// the recording's trailing third of a second.
  void lines(
    List<String> strings,
    double y,
    double step,
    double size,
    String family,
    int k,
    double q, {
    bool rtl = false,
    double? verseSeconds,
    double x = 270,
    double measure = 427,
  }) {
    if (strings.isEmpty) return;
    final w = strings
        .map((str) => typeset(str, size, family, rtl, k).longestLine)
        .reduce(max);
    double sz = min(size, measure / w * size);
    final n = strings.fold<int>(0, (a, v) => a + v.length);
    double pos = 0;
    for (int i = 0; i < strings.length; i++) {
      double portion = strings[i].length / n;
      double a = clamp((q - pos) / portion);
      double progress = a * .8 + .2 * s(a);
      final row = strings[i];
      final mark = row.lastIndexOf(' ﴿');
      if (verseSeconds != null && i == strings.length - 1 && mark > 0) {
        double width(String str) =>
            typeset(str, sz, family, rtl, k).longestLine;
        final share = width(row.substring(0, mark)) / width(row);
        final cut = 1 - .33 / (portion * verseSeconds);
        final text = u(0, cut, a);
        progress =
            share * (.8 * text + .2 * s(text)) + (1 - share) * u(cut, 1, a);
      }
      write(
        row,
        x,
        y + i * step,
        sz,
        measure + 5,
        family,
        k,
        progress,
        rtl: rtl,
      );
      pos += portion;
    }
  }

  /// A centred reference between two growing gold rules. [legacy] keeps the
  /// first round's fixed size (M6).
  void divider(String text, double y, double q, {bool legacy = false}) {
    final rtl = arabicScript(text);
    final size = legacy
        ? 17.0
        : min(
            17.0,
            290 *
                17 /
                typeset(text, 17, FilmFonts.bold, rtl, accent).longestLine,
          );
    var w =
        typeset(text, size, FilmFonts.bold, rtl, accent).longestLine * .5 +
        (legacy ? 16 : 13);
    for (int j = 0; j < 2; j++) {
      place(270, y, j == 0 ? 1 : -1, 0, () {
        double grow = e(0, .65, q);
        line(w, 0, w + 54 * grow, 0, gold, .78, grow);
        if (grow > 0) {
          place(w + 54 * grow, 0, grow, 0, () {
            path('M -6 0 Q -1 -1 1 -4 Q 4 -1 8 0 Q 4 1 1 4 Q -1 1 -6 0', gold);
            dot(12, 0, 1.4, gold);
          });
        }
      }, 1);
    }
    write(
      text,
      270,
      y,
      size,
      legacy ? 192 : 290,
      FilmFonts.bold,
      accent,
      q,
      rtl: rtl,
    );
  }

  double lineWidth(String text, String font, bool rtl, [double size = 16]) =>
      typeset(text, size, font, rtl, ink).longestLine;

  /// Breaks [text] into exactly [n] lines, minimising unevenness. Ayah
  /// marks, slashes and dashes never start a line. The words are never
  /// changed, so the lines join back into [text].
  List<String> wrap(String text, int n, String font, bool rtl) =>
      memo(('wrap', font, text, n), () {
        final tokens = text.split(' ');
        if (n <= 1 || tokens.length < 2) return [text];
        n = min(n, tokens.length);
        int count = tokens.length;
        double measure(String a) => lineWidth(a, font, rtl);
        double target = measure(text) / n;
        List<String>? best;
        double score = double.infinity;
        void visit(int i, List<String> rows, double cost) {
          final left = n - rows.length;
          if (cost >= score) return;
          for (int j = left == 1 ? count : i + 1; j <= count - left + 1; j++) {
            if (j < count &&
                (tokens[j].startsWith('﴿') ||
                    tokens[j] == '/' ||
                    tokens[j] == '-')) {
              continue;
            }
            final row = tokens.sublist(i, j).join(' ');
            final dif = measure(row) - target;
            final next = cost + dif * dif * (dif > 0 ? 2 : 1);
            if (next >= score && dif > 0) break;
            if (left == 1) {
              if (next < score) {
                score = next;
                best = [...rows, row];
              }
            } else if (dif > -target * .58) {
              visit(j, [...rows, row], next);
            }
          }
        }

        visit(0, [], 0);
        return best ?? _greedy(tokens, n);
      });

  List<String> _greedy(List<String> tokens, int n) {
    final per = (tokens.length / n).ceil();
    return [
      for (int i = 0; i < tokens.length; i += per)
        tokens.sublist(i, min(tokens.length, i + per)).join(' '),
    ];
  }

  /// The number of lines [text] needs at [size] within [measure].
  int rowsFor(
    String text,
    String font,
    bool rtl,
    double size, [
    double measure = 425,
  ]) => max(1, (lineWidth(text, font, rtl, 13) * size / 13 / measure).ceil());

  /// Wraps [text] into as many balanced lines as it needs at [size], up to
  /// [maxRows].
  List<String> fit(
    String text,
    String font,
    bool rtl,
    double size,
    int maxRows,
  ) => wrap(text, rowsFor(text, font, rtl, size).clamp(1, maxRows), font, rtl);

  /// Width of [str] in the reading faces (Hafs or Amiri).
  double measureReading(String str, double size, bool rtl, [String? font]) =>
      typeset(
        str,
        size,
        font ?? (rtl ? FilmFonts.hafs : FilmFonts.regular),
        rtl,
        ink,
      ).maxIntrinsicWidth;

  /// Breaks with a raggedness cost (M8). The ayah number stays with the
  /// last word.
  List<String> balanced(
    String text,
    double size,
    bool rtl, [
    double width = 433,
    String? font,
  ]) => memo(('balanced', text, size, rtl, width, font), () {
    if (text.isEmpty) return const <String>[];
    final words = text.split(' ');
    if (rtl && words.last.startsWith('﴿') && words.length > 1) {
      final mark = words.removeLast();
      words.last += ' $mark';
    }
    final n = words.length,
        cost = List.filled(words.length + 1, double.infinity),
        end = List.filled(words.length, 0);
    cost[n] = 0;
    for (int i = n - 1; i >= 0; i--) {
      for (int j = i + 1; j <= n; j++) {
        final str = words.sublist(i, j).join(' '),
            w = measureReading(str, size, rtl, font);
        if (w > width && j > i + 1) break;
        double score = cost[j] + (width - w) * (width - w) + width * width * .3;
        if (score < cost[i]) {
          cost[i] = score;
          end[i] = j;
        }
      }
    }
    return [
      for (int i = 0; i < n; i = end[i]) words.sublist(i, end[i]).join(' '),
    ];
  });

  /// The printed ink of one line, including the highest Hafs marks and the
  /// lowest descenders, in units of the font size. Font line boxes reserve
  /// much more room than the visible lines.
  Future<Rect> inkBounds(String str, bool rtl, [String? font]) async {
    const size = 48.0;
    final paragraph = typeset(
      str,
      size,
      font ?? (rtl ? FilmFonts.hafs : FilmFonts.regular),
      rtl,
      ink,
    );
    final recorder = PictureRecorder();
    Canvas(recorder).drawParagraph(
      paragraph,
      p(0, 80 - paragraph.alphabeticBaseline + size * (rtl ? .28 : .29)),
    );
    final pic = recorder.endRecording();
    final im = await pic.toImage(1200, 160);
    final Uint8List bytes = (await im.toByteData())!.buffer.asUint8List();
    pic.dispose();
    im.dispose();
    int first = 3, last = bytes.length - 1;
    while (first < bytes.length && bytes[first] == 0) {
      first += 4;
    }
    while (last > 0 && bytes[last] == 0) {
      last -= 4;
    }
    if (first > last) throw StateError('Empty line');
    return Rect.fromLTRB(
      0,
      (first ~/ 4800 - 80) / size,
      paragraph.maxIntrinsicWidth / size,
      (last ~/ 4800 + 1 - 80) / size,
    );
  }
}

/// Text in Arabic script (Arabic, Urdu) is written right to left and set
/// upright.
bool arabicScript(String s) => RegExp(r'[\u0600-\u06ff]').hasMatch(s);

/// Arabic-Indic digits for ayah marks.
String arabicNumber(int n) =>
    String.fromCharCodes(n.toString().codeUnits.map((x) => x + 0x660 - 48));

/// An ayah with its end mark, as printed: the mark never starts a line.
String markedAyah(String text, int number) => '$text ﴿${arabicNumber(number)}﴾';
