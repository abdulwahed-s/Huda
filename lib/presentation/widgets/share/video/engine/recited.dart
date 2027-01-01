import 'dart:math' hide e;
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'ink.dart';
import 'lettering.dart';
import 'sketch.dart';

/// The colours of recited words over one painting.
class WordInk {
  const WordInk({
    required this.ink,
    required this.lit,
    required this.glow,
    this.glowAlpha = .3,
    required this.second,
    this.dim = 0x808080,
    this.shadow = 0,
    this.shadowColor = 0,
  });

  /// Resting ink, the ink under the voice, and the light behind it.
  final int ink, lit, glow;
  final double glowAlpha;

  /// Translation and reference.
  final int second;

  /// Ayat that are not being recited, for a reciter without word times. A
  /// solid colour: see-through letters darken where they join.
  final int dim;

  /// A soft edge that keeps the words clear of a busy picture.
  final double shadow;
  final int shadowColor;
}

/// One word as it is recited: its place in the ayah, and its start and end in
/// seconds from the start of the recording.
typedef WordTime = (int word, double start, double end);

/// An ayah and its recording.
class SpokenAyah {
  const SpokenAyah(
    this.number,
    this.text,
    this.seconds, [
    this.words = const [],
  ]);
  final int number;
  final String text;
  final double seconds;

  /// The words of [text] in the order they are recited: a word comes again
  /// where the reciter goes back to repeat a phrase after a breath. Empty when
  /// this reciter's times aren't known.
  final List<WordTime> words;

  /// Every word has its time.
  bool get timed {
    final n = text.split(' ').length;
    int next = 0;
    for (final (word, _, _) in words) {
      if (word > next) return false;
      next = max(next, word + 1);
    }
    return next == n;
  }
}

class _Word {
  _Word(this.ayah, this.text, this.start);
  final int ayah;
  final String text;

  /// Film time.
  final double start;

  late final bool closes = text.contains('﴿');
  late final bool rests = closes || 'ۖۗۘۙۚۛۜ'.contains(text[text.length - 1]);

  /// "and", "so", "then": a line may end before it.
  late final bool joins = _joins.hasMatch(text);
  late final int letters = _letters.allMatches(text).length;
  static final _joins = RegExp('^(\u0648|\u0641|\u062b\u064f\u0645)');
  static final _letters = RegExp('[\u0621-\u064a\u0671]');
}

/// The words of recited ayat and when each is said, whatever their size.
class _Told {
  _Told(Sketch k, List<SpokenAyah> ayat, double at) {
    double clock = at;
    for (final a in ayat) {
      starts.add(clock);
      final tokens = a.text.split(' '), first = words.length;
      final n = tokens.fold<int>(0, (v, w) => v + w.length);
      final timed = a.timed, from = <int, double>{};
      for (final (word, start, _) in timed ? a.words : const <WordTime>[]) {
        from[word] ??= start;
      }
      double letters = 0;
      for (int i = 0; i < tokens.length; i++) {
        // Without times only for the order of things: nothing follows it.
        final start = from[i] ?? .1 + (a.seconds - .5) * letters / n;
        letters += tokens[i].length;
        words.add(
          _Word(
            a.number,
            i == tokens.length - 1
                ? markedAyah(tokens[i], a.number)
                : tokens[i],
            clock + start,
          ),
        );
      }
      int last = -1;
      for (final (word, from, to) in timed ? a.words : const <WordTime>[]) {
        if (said.isNotEmpty) {
          rests[first + word] ??= clock + from - said.last.$3;
        }
        said.add((first + word, clock + from, clock + to));
        for (int i = word + 1; i <= last; i++) {
          held.add(first + i);
        }
        last = word;
      }
      clock += a.seconds;
    }
    end = clock;
    double one(String t) =>
        k.plain(t, 100, 4000, face: FilmFonts.hafs).longestLine;
    wide = [for (final w in words) one(w.text)];
    space = one('ن ن') - one('ن') * 2;
  }

  final words = <_Word>[];

  /// Film time where each ayah's recording starts, and where the last ends.
  final starts = <double>[];
  late final double end;

  /// Every word in the order it is recited, by its place in the whole text,
  /// in film time.
  final said = <WordTime>[];

  /// Words that may not begin a page: the reciter goes back over them.
  final held = <int>{};

  /// How long the reciter rests before a word, where he does.
  final rests = <int, double>{};

  /// How wide each word is at size 100, and the space between two.
  late final List<double> wide;
  late final double space;
}

/// The light that goes with the voice along one line of words, however they
/// came to stand there: set by us, or printed on a page.
class VoiceLight {
  VoiceLight(this.said, this.visits, this._places);

  /// The light on the [count] words from place [first] on, out of all that is
  /// recited. [places] are their left and right edges.
  factory VoiceLight.of(
    List<WordTime> all,
    int first,
    int count,
    List<(double, double)> Function() places,
  ) {
    bool holds(int word) => word >= first && word < first + count;
    final visits = <(double, double)>[];
    int before = -9;
    for (final (word, from, to) in all) {
      final here = holds(word);
      if (here && word == before + 1 && visits.isNotEmpty && word > first) {
        visits.last = (visits.last.$1, to);
      } else if (here) {
        visits.add((from, to));
      }
      before = word;
    }
    return VoiceLight(
      [
        for (final (word, from, to) in all)
          if (holds(word)) (word - first, from, to),
      ],
      visits,
      places,
    );
  }

  /// What is recited on this line, in order, by the word's place on it.
  final List<WordTime> said;

  /// From when to when the voice is here: once, or again after a repeat.
  final List<(double, double)> visits;
  final List<(double, double)> Function() _places;
  late final List<(double, double)> _boxes = _places();

  /// Where the light is at [time], how wide it is and how bright. It stays
  /// [inside] the edges of a word.
  (double, double, double) at(
    double time, {
    double inside = 10,
    double more = 18,
    double least = 56,
    double most = 150,
  }) {
    double pos(double at) {
      final (first, start, _) = said.first;
      if (at <= start) return _boxes[first].$2 - inside - 4;
      for (int i = 0; i < said.length; i++) {
        final (word, from, to) = said[i];
        final b = _boxes[word];
        final next = i + 1 < said.length ? said[i + 1] : null;
        if (at >= (next?.$2 ?? to)) continue;
        // During a breath the light goes back with him.
        return next != null && next.$1 <= word && at > to
            ? mix(
                b.$1 + inside,
                _boxes[next.$1].$2 - inside,
                s((at - to) / (next.$2 - to)),
              )
            : mix(
                b.$2 - inside,
                b.$1 + inside,
                clamp((at - from) / max(.05, to - from)),
              );
      }
      return _boxes[said.last.$1].$1 + inside;
    }

    // A short glide keeps the light calm, and just ahead of the voice.
    double at = 0, wide = 0;
    const span = .34, lead = .14, steps = 9;
    for (int i = 0; i < steps; i++) {
      final q = time + lead + span * (i / (steps - 1) - .5);
      at += pos(q) / steps;
      final under = said[max(0, said.lastIndexWhere((w) => w.$2 <= q))].$1;
      wide += (_boxes[under].$2 - _boxes[under].$1) / steps;
    }
    double on = 0;
    for (final (i, (from, to)) in visits.indexed) {
      // Between two visits it is low, so the words it crosses stay unlit.
      double rise = .38, fall = .55;
      if (i > 0) rise = min(rise, (from - visits[i - 1].$2) * .5);
      if (i + 1 < visits.length) fall = min(fall, (visits[i + 1].$1 - to) * .5);
      on = max(
        on,
        s(clamp((time - from + rise) / max(.01, rise))) *
            (1 - s(clamp((time - to - .02) / max(.01, fall)))),
      );
    }
    return (at, (wide * .62 + more).clamp(least, most), on);
  }
}

/// One line of recited words, shaped whole.
class VerseLine {
  VerseLine._(this._verse, this._words, this._first);
  final Verse _verse;
  final List<_Word> _words;

  /// The place of its first word in the whole text.
  final int _first;

  /// Where the voice is on this line.
  late final VoiceLight _light = VoiceLight.of(
    _verse.said,
    _first,
    _words.length,
    () => _boxes,
  );

  late final String text = _words.map((w) => w.text).join(' ');

  /// When its first word starts, in film time.
  double get from => _words.first.start;

  /// Whether the word at this place in the whole text is on this line.
  bool holds(int word) => word >= _first && word < _first + _words.length;
  late final Paragraph _shaped = _verse._shape(text);
  late final double width = _shaped.longestLine;

  /// Each word's left and right edge, from the line's own left edge.
  late final List<(double, double)> _boxes = () {
    final left = Verse._sheet - width;
    int at = 0;
    return [
      for (final w in _words)
        () {
          double l = double.infinity, r = double.negativeInfinity;
          for (final b in _shaped.getBoxesForRange(at, at + w.text.length)) {
            l = min(l, b.left);
            r = max(r, b.right);
          }
          at += w.text.length + 1;
          return (l - left, r - left);
        }(),
    ];
  }();
}

/// The lines that are on the screen together, or all of them where they flow.
class VersePage {
  VersePage._(this.lines);
  final List<VerseLine> lines;

  /// When its first word starts, and when the voice leaves it.
  double get from => lines.first.from;
  late final double until = lines
      .map((l) => l._light.visits.isEmpty ? from : l._light.visits.last.$2)
      .reduce(max);

  /// The ayat it shows, whole or in part.
  late final Set<int> ayat = {
    for (final l in lines)
      for (final w in l._words) w.ayah,
  };
}

/// Recited text in whole lines, with a light that goes with the voice.
///
/// Everything is on the page from the start. With word times the light moves
/// from word to word; without them the ayah being recited is the clear one.
class Verse {
  Verse(
    this.k, {
    required this.ayat,
    required this.at,
    required this.size,
    required this.look,
    this.measure = 470,
    double? step,
    this.x = 270,
    this.maxLines = 6,
    this.flows = false,
  }) : step = step ?? size * 1.86 {
    final lines = _lines();
    if (flows) {
      turn = 0;
      pages = [VersePage._(lines)];
    } else {
      _pages(lines);
    }
  }

  final Sketch k;
  final List<SpokenAyah> ayat;

  /// Film time of the first recording's first sample.
  final double at;
  final double size, measure, step, x;

  /// The most lines that are seen together.
  final int maxLines;

  /// All lines are one long page that rises behind a window of [maxLines],
  /// instead of pages that turn.
  final bool flows;
  final WordInk look;

  late final List<VersePage> pages;

  late final _Told _told = k.memo(('told', ayat, at), () => _Told(k, ayat, at));

  /// Film time where each ayah's recording starts, and where the last ends.
  List<double> get starts => _told.starts;
  double get end => _told.end;

  /// How well the lines break, and how well the pages turn; lower is better.
  late final double ease, turn;

  /// Every ayah has the real times of its words.
  late final bool timed = ayat.every((a) => a.timed);

  /// Every word in the order it is recited, by its place in the whole text,
  /// in film time.
  List<WordTime> get said => _told.said;

  /// When the voice comes to a line, and to which of them all: one after the
  /// other, or back again where the reciter repeats.
  late final List<(double, int)> course = () {
    final lines = [for (final page in pages) ...page.lines];
    if (!timed) return [for (final (i, l) in lines.indexed) (l.from, i)];
    final out = <(double, int)>[];
    int on = 0;
    for (final (word, from, _) in said) {
      while (!lines[on].holds(word)) {
        on += word < lines[on]._first ? -1 : 1;
      }
      if (out.isEmpty || out.last.$2 != on) out.add((from, on));
    }
    return out;
  }();

  /// Lines are shaped on a sheet this wide, against its right edge.
  static const _sheet = 1600.0;

  Paragraph _shape(String text, {Shader? shader, List<Shadow>? shadows}) {
    final b =
        ParagraphBuilder(
            ParagraphStyle(
              fontFamily: FilmFonts.hafsFamily,
              fontSize: size,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              maxLines: 1,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              fontFamily: FilmFonts.hafsFamily,
              fontSize: size,
              color: shader != null
                  ? null
                  : shadows != null
                  ? const Color(0x00000000)
                  : color(look.ink),
              foreground: shader == null ? null : (Paint()..shader = shader),
              shadows: shadows,
            ),
          )
          ..addText(FilmFonts.display(text, FilmFonts.hafs));
    return b.build()..layout(const ParagraphConstraints(width: _sheet));
  }

  /// Breaks lines where the meaning pauses when that costs little.
  List<VerseLine> _lines() {
    final words = _told.words, n = words.length;
    final wide = [for (final w in _told.wide) w * size / 100];
    final space = _told.space * size / 100;
    final cost = List.filled(n + 1, double.infinity), next = List.filled(n, n);
    cost[n] = 0;
    for (int i = n - 1; i >= 0; i--) {
      double w = -space;
      int inside = 0;
      for (int j = i + 1; j <= n; j++) {
        w += space + wide[j - 1];
        if (w > measure && j > i + 1) break;
        final last = words[j - 1];
        final slack = (measure - w) / measure;
        final joins = j < n && words[j].joins;
        final v =
            cost[j] +
            .35 +
            slack * slack * 1.5 +
            (slack > .5 && n > 4 ? (slack - .5) * 3 : 0) +
            (last.rests || j == n
                ? -1.0
                : joins
                ? -.45
                : .35) +
            // An ayah starts on a line of its own when it can.
            inside * 1.5 +
            (!last.rests && !joins && j < n && last.letters <= 3 ? .7 : 0) +
            (j - i == 1 && n > 3 ? .5 : 0);
        if (v < cost[i]) {
          cost[i] = v;
          next[i] = j;
        }
        if (last.closes) inside++;
      }
    }
    ease = cost[0];
    return [
      for (int i = 0; i < n; i = next[i])
        VerseLine._(this, words.sublist(i, next[i]), i),
    ];
  }

  /// Pages end where the meaning allows a stop and the reciter really rests,
  /// even if they differ in length. Without word times a page may only turn
  /// between two ayat.
  void _pages(List<VerseLine> lines) {
    final m = lines.length;
    final _Told(:held, :rests) = _told;
    final pay = List.filled(m + 1, double.infinity), to = List.filled(m, m);
    pay[m] = 0;
    for (int i = m - 1; i >= 0; i--) {
      for (int j = i + 1; j <= min(m, i + maxLines); j++) {
        double v = pay[j] + .7;
        if (j < m) {
          final last = lines[j - 1]._words.last;
          if (!timed && !last.closes || held.contains(lines[j]._first)) {
            continue;
          }
          v += last.closes
              ? 0
              : last.rests
              ? .15
              : lines[j]._words.first.joins
              ? 2.6
              : 4;
          if (timed) {
            v += 2.4 * (1 - clamp((rests[lines[j]._first] ?? 0) / .4));
          }
        }
        final short = 1 - (j - i) / min(m, maxLines);
        v += short * short * .9;
        if (v < pay[i]) {
          pay[i] = v;
          to[i] = j;
        }
      }
    }
    turn = pay[0];
    pages = [
      if (turn.isFinite)
        for (int i = 0; i < m; i = to[i]) VersePage._(lines.sublist(i, to[i])),
    ];
  }

  /// The reciter rests wherever a page turns.
  late final bool calm =
      !timed ||
      pages
          .skip(1)
          .every((page) => (_told.rests[page.lines.first._first] ?? 0) >= .2);

  /// An ayah goes on from one page to the next.
  late final bool breaks = [
    for (int i = 1; i < pages.length; i++)
      pages[i - 1].ayat.last == pages[i].ayat.first,
  ].contains(true);

  /// The moment close to [time] where a page turns, or else where the reciter
  /// goes on after a rest; [time] itself when there is none.
  double pause(double time) {
    double? nearest(Iterable<double> all, double within) => all
        .where((at) => (at - time).abs() < within)
        .fold<double?>(
          null,
          (best, at) => best == null || (at - time).abs() < (best - time).abs()
              ? at
              : best,
        );
    return nearest(pages.skip(1).map((page) => page.from), 3) ??
        nearest([
          for (final (word, from, _) in said)
            if ((_told.rests[word] ?? 0) >= .2) from,
        ], 1.6) ??
        time;
  }

  /// Paints [page] centred on [centre]. [seen] says how much of a line is
  /// there at a height.
  void paint(
    VersePage page,
    double centre,
    double time, {
    double Function(double y)? seen,
  }) {
    final n = page.lines.length;
    for (final (i, line) in page.lines.indexed) {
      final y = centre + (i - (n - 1) / 2) * step, a = seen?.call(y) ?? 1;
      if (a <= 0) continue;
      k.group(() {
        k.c.translate(x - line.width / 2, y);
        k.veil(box(-60, -size * 1.4, line.width + 120, size * 2.8), a, () {
          if (look.shadow > 0) _put(_edge(line));
          timed ? _lit(line, time) : _clear(line, time);
        });
      });
    }
  }

  void _put(Paragraph para) => k.c.drawParagraph(
    para,
    p(para.longestLine - _sheet, size * .28 - para.alphabeticBaseline),
  );

  Paragraph _edge(VerseLine line) => k.memo(('edge', line), () {
    Shadow soft(double a, double blur) =>
        Shadow(color: color(look.shadowColor, a), blurRadius: blur);
    return _shape(
      line.text,
      shadows: [soft(.62, look.shadow), soft(.5, look.shadow * .32)],
    );
  });

  void _lit(VerseLine line, double time) {
    final (at, half, on) = line._light.at(time);
    if (on <= .003) return _put(line._shaped);
    // The light lies behind the ink, never over it.
    k.place(at, -size * .06, 1, 0, () {
      final r = half + size * .95, a = look.glowAlpha * on;
      k.c.scale(1, .56);
      k.dot(
        0,
        0,
        r,
        k.radial(0, 0, r, List.filled(4, look.glow), [a, a * .62, a * .2, 0]),
      );
    });
    final wide = line.width + 40;
    double stop(double at) => clamp((at + 20) / wide);
    final ink = color(look.ink), lit = Color.lerp(ink, color(look.lit), on)!;
    _put(
      _shape(
        line.text,
        shader: ui.Gradient.linear(
          p(-20, 0),
          p(wide - 20, 0),
          [ink, ink, lit, lit, ink, ink],
          [
            0,
            stop(at - half - 46),
            stop(at - half * .5),
            stop(at + half * .5),
            stop(at + half + 46),
            1,
          ],
        ),
      ),
    );
  }

  /// No word times: the ayah being recited is the clear one, and at rest,
  /// before and after the voice, all of it is clear.
  void _clear(VerseLine line, double time) {
    if (ayat.length == 1) return _put(line._shaped);
    final rest = max(
      1 - s(clamp((time - at + .5) / .7)),
      s(clamp((time - end - .1) / .8)),
    );
    double on(int number) {
      final i = number - ayat.first.number, from = starts[i];
      final first = i == 0 ? 1.0 : s(clamp((time - from + .45) / .6));
      final last = i == ayat.length - 1
          ? 1.0
          : 1 - s(clamp((time - from - ayat[i].seconds + .1) / .6));
      return max(first * last, rest);
    }

    final wide = line.width + 40;
    final inks = <Color>[], stops = <double>[];
    for (int i = line._words.length - 1; i >= 0; i--) {
      final (l, r) = line._boxes[i];
      final ink = color(blend(look.dim, look.ink, on(line._words[i].ayah)));
      inks.addAll([ink, ink]);
      stops.addAll([clamp((l + 20) / wide), clamp((r + 20) / wide)]);
    }
    _put(
      _shape(
        line.text,
        shader: ui.Gradient.linear(p(-20, 0), p(wide - 20, 0), inks, stops),
      ),
    );
  }
}
