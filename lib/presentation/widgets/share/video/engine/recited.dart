import 'dart:math' hide e;
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'ink.dart';
import 'lettering.dart';
import 'sketch.dart';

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

  final int ink, lit, glow;
  final double glowAlpha;

  final int second;

  final int dim;

  final double shadow;
  final int shadowColor;
}

typedef WordTime = (int word, double start, double end);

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

  final List<WordTime> words;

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

  final double start;

  late final bool closes = text.contains('﴿');
  late final bool rests = closes || 'ۖۗۘۙۚۛۜ'.contains(text[text.length - 1]);

  late final bool joins = _joins.hasMatch(text);
  late final int letters = _letters.allMatches(text).length;
  static final _joins = RegExp('^(\u0648|\u0641|\u062b\u064f\u0645)');
  static final _letters = RegExp('[\u0621-\u064a\u0671]');
}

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

  final starts = <double>[];
  late final double end;

  final said = <WordTime>[];

  final held = <int>{};

  final rests = <int, double>{};

  late final List<double> wide;
  late final double space;
}

class VoiceLight {
  VoiceLight(this.said, this.visits, this._places);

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

  final List<WordTime> said;

  final List<(double, double)> visits;
  final List<(double, double)> Function() _places;
  late final List<(double, double)> _boxes = _places();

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

class VerseLine {
  VerseLine._(this._verse, this._words, this._first);
  final Verse _verse;
  final List<_Word> _words;

  final int _first;

  late final VoiceLight _light = VoiceLight.of(
    _verse.said,
    _first,
    _words.length,
    () => _boxes,
  );

  late final String text = _words.map((w) => w.text).join(' ');

  double get from => _words.first.start;

  bool holds(int word) => word >= _first && word < _first + _words.length;
  late final Paragraph _shaped = _verse._shape(text);
  late final double width = _shaped.longestLine;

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

class VersePage {
  VersePage._(this.lines);
  final List<VerseLine> lines;

  double get from => lines.first.from;
  late final double until = lines
      .map((l) => l._light.visits.isEmpty ? from : l._light.visits.last.$2)
      .reduce(max);

  late final Set<int> ayat = {
    for (final l in lines)
      for (final w in l._words) w.ayah,
  };
}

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

  final double at;
  final double size, measure, step, x;

  final int maxLines;

  final bool flows;
  final WordInk look;

  late final List<VersePage> pages;

  late final _Told _told = _measured(k, ayat, at);

  static _Told _measured(Sketch k, List<SpokenAyah> ayat, double at) =>
      k.memo(('told', ayat, at), () => _Told(k, ayat, at));

  static void measureWords(Sketch k, List<SpokenAyah> ayat, double at) =>
      _measured(k, ayat, at);

  List<double> get starts => _told.starts;
  double get end => _told.end;

  late final double ease, turn;

  late final bool timed = ayat.every((a) => a.timed);

  List<WordTime> get said => _told.said;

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

  late final bool calm =
      !timed ||
      pages
          .skip(1)
          .every((page) => (_told.rests[page.lines.first._first] ?? 0) >= .2);

  late final bool breaks = [
    for (int i = 1; i < pages.length; i++)
      pages[i - 1].ayat.last == pages[i].ayat.first,
  ].contains(true);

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
          if (look.shadow > 0) _shade(line);
          timed ? _lit(line, time) : _clear(line, time);
        });
      });
    }
  }

  void _put(Paragraph para) => k.c.drawParagraph(para, _place(para));

  Offset _place(Paragraph para) =>
      p(para.longestLine - _sheet, size * .28 - para.alphabeticBaseline);

  void _shade(VerseLine line) => k.wordShade(('edge', line), Offset.zero, () {
    Shadow soft(double a, double blur) =>
        Shadow(color: color(look.shadowColor, a), blurRadius: blur);
    final para = _shape(
      line.text,
      shadows: [soft(.62, look.shadow), soft(.5, look.shadow * .32)],
    );
    return (
      (c) => c.drawParagraph(para, _place(para)),
      box(-60, -size * 1.4, line.width + 120, size * 2.8),
    );
  });

  void _lit(VerseLine line, double time) {
    final (at, half, on) = line._light.at(time);
    if (on <= .003) return _put(line._shaped);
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
