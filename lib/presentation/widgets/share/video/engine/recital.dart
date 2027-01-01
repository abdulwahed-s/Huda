import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'lettering.dart';
import 'noise.dart' show smooth;
import 'recited.dart';
import 'sketch.dart';

/// Pages that show the same ayat, and so share one meaning and one place.
class _Group {
  _Group(this.pages, this.parts, this.rows, this.below);
  final List<VersePage> pages;

  /// The meaning, with the moment each part of it begins to be recited.
  final List<(String, double)> parts;

  /// The height of its longest page, and of its longest meaning.
  final double rows, below;

  /// Where its first line begins.
  late double y;
}

typedef _Note = ({
  String text,
  double y,
  double from,
  double to,
  bool first,
  bool last,
});

/// A page as it is now: its middle, how much of it is there, and how much of a
/// line at a height.
typedef ShownPage = ({
  VersePage page,
  double y,
  double a,
  double Function(double y)? seen,
});

/// Recited ayat with their meaning, set into one room of the picture.
///
/// All of it is there at once when it fits. When it doesn't, a page turns
/// where the reciter rests. Where he goes on without a rest, or when he rests
/// isn't known, the lines rise one by one instead and the one he is on stays
/// in the middle, so that the word he says is never out of sight. A meaning
/// too long for its place comes in parts, one after another.
class Recital {
  Recital(
    this.k, {
    required this.ayat,
    required this.at,
    required this.look,
    required this.room,
    required this.column,
    required this.largest,
    required this.under,
    this.spare = 0,
    this.smallest = 44,
    this.largestMeaning = 24,
    this.translation = const [],
    this.comes = -9,
    this.leaves = 1e9,
  }) {
    _set();
  }

  final Sketch k;
  final List<SpokenAyah> ayat;

  /// Film time of the first recording's first sample.
  final double at;
  final WordInk look;

  /// Top and bottom of the calm part of the picture.
  final (double, double) room;
  final double column, largest, smallest, largestMeaning;

  /// What is kept free under the words and their meaning, and how much more
  /// when there is room for it.
  final double under, spare;

  /// The meaning of each ayah; empty to leave it out.
  final List<String> translation;

  /// When it appears and when it goes; by default it is always there.
  final double comes, leaves;

  late Verse verse;

  /// The size of the meaning.
  late double small;
  late List<_Group> _groups;

  double get _height => room.$2 - room.$1;

  /// The meaning as it is shown, part by part, and from when to when.
  @visibleForTesting
  Iterable<(String, double, double)> get meaning =>
      _notes.map((n) => (n.text, n.from, n.to));

  /// When the voice goes from one page to the next.
  @visibleForTesting
  Iterable<double> get turns => [
    for (int i = 0; i + 1 < _pages.length; i++) _turn(i),
  ];

  /// The height of the fullest page, with what is kept free under it.
  late final double tallest = _tallest(_groups);
  double _tallest(List<_Group> all) =>
      all.map((g) => g.rows + g.below).reduce(max) + under;

  /// The line under the longest page; it keeps its place while pages turn.
  late final double foot =
      _groups.map((g) => g.y + g.rows + g.below).reduce(max) + 34;

  /// Where its words stand, those of all pages together: a page is as clear
  /// before it turns as after.
  late final List<Rect> places = [
    if (verse.flows)
      box(270 - column / 2, _groups.single.y, column, _groups.single.rows)
    else
      for (final (i, page) in _pages.indexed)
        for (final (j, line) in page.lines.indexed)
          Rect.fromCenter(
            center: p(
              verse.x,
              _of[i].y +
                  _of[i].rows / 2 +
                  (j - (page.lines.length - 1) / 2) * verse.step,
            ),
            width: line.width,
            height: verse.step,
          ),
    for (final n in _notes)
      if (k.plain(n.text, small, _wide(n.text, small), height: _tight)
          case final para)
        box(
          270 - para.longestLine / 2,
          n.y + 14 + small * .67 - small * _tight / 2,
          para.longestLine,
          para.height,
        ),
    // The reference, and the reciter's name under it where it has a place.
    box(100, foot - 16, 340, spare != 0 ? 62 : 30),
  ];

  // ---------------------------------------------------------------- setting

  static const _tight = 1.32;

  double _wide(String text, double size) =>
      k.evenWidth(text, size, column, height: _tight);
  double _tall(String text, double size) =>
      k.plain(text, size, _wide(text, size), height: _tight).height;

  /// The meaning gets smaller before the recited words do. Only when they
  /// would still be too small, or the lines had to flow, does it come in
  /// parts.
  void _set() {
    double best = double.negativeInfinity;
    for (final (size, most) in [
      if (translation.isNotEmpty)
        for (double z = largestMeaning; z > 24; z -= 2) (z, null),
      (24.0, null),
      if (translation.isNotEmpty) ...[
        (21.0, null),
        for (int lines = 6; lines > 1; lines--) (22.0, lines),
      ],
    ]) {
      // Whole meanings, well set.
      if (most != null && best >= 400) break;
      final v = _fit(size, most), groups = _grouped(v, size, most);
      final score =
          (_tallest(groups) > _height + .01
              ? 0
              : v.size < 32
              ? 100
              : v.flows
              ? 200
              : most != null || v.size < 36
              ? 300
              : 400) +
          v.size +
          (v.flows ? _view(v) * 2 : 0) +
          _worth(size) -
          (most == null ? 0 : _haste(v, groups));
      // A change of size must be worth it.
      if (score <= best + 2) continue;
      best = score;
      verse = v;
      small = size;
      _groups = groups;
      if (score >= (size > 24 ? 400 + largest : 440)) break;
    }
    for (final g in _groups) {
      g.y = room.$1 + max(0, _height - g.rows - g.below - under - spare) / 2;
    }
  }

  /// Lines that are seen together where they flow; more than five add nothing.
  static int _view(Verse v) => min(5, v.maxLines);

  /// What a meaning of this [size] is worth, where it may be larger than on a
  /// card: the words are given up to 3 of their own size for a large one, and
  /// may not take much from an ordinary one.
  double _worth(double size) => largestMeaning <= 24
      ? 0
      : size > 24
      ? (size - 24) * .75
      : (size - 24) * 2;

  /// What it costs that a meaning changes: a little each time, and more when
  /// there is less than seven seconds for a part.
  double _haste(Verse v, List<_Group> groups) {
    final parts = groups.fold<int>(0, (n, g) => n + g.parts.length);
    return parts + 2.5 * max(0, 7 - (v.end - at) / parts);
  }

  /// Pages that have an ayah in common belong together.
  List<_Group> _grouped(Verse v, double size, int? most) {
    final out = <_Group>[], pages = <VersePage>[], here = <int>{};
    void close() {
      if (pages.isEmpty) return;
      final parts = _parts(v, here.toList()..sort(), size, most);
      out.add(
        _Group(
          [...pages],
          parts,
          min(v.maxLines, pages.map((p) => p.lines.length).reduce(max)) *
              v.step,
          parts.isEmpty
              ? 0
              : parts.map((w) => _tall(w.$1, size)).reduce(max) + 20,
        ),
      );
      pages.clear();
      here.clear();
    }

    for (final page in v.pages) {
      if (!page.ayat.any(here.contains)) close();
      pages.add(page);
      here.addAll(page.ayat);
    }
    close();
    return out;
  }

  /// The meaning of the ayat [numbers], cut where a reader would stop into
  /// parts of at most [most] lines, each with the moment it is recited.
  List<(String, double)> _parts(
    Verse v,
    List<int> numbers,
    double size,
    int? most,
  ) {
    if (translation.length != ayat.length) return const [];
    final words = <String>[], times = <double>[], stops = <double>[];
    for (final n in numbers) {
      final i = n - ayat.first.number, reached = _pace(ayat[i]);
      final all = translation[i].split(' ');
      final letters = all.fold<int>(0, (s, w) => s + w.length + 1);
      int before = 0;
      for (final (j, w) in all.indexed) {
        words.add(w);
        times.add(v.starts[i] + reached(before / letters));
        before += w.length + 1;
        stops.add(j == all.length - 1 ? 0 : _stop(w));
      }
    }
    final cuts = _cuts[(numbers.first, numbers.last, size, most)] ??= () {
      final whole = _tall(words.join(' '), size), line = size * _tight;
      if (most == null || whole <= most * line + 1) return const [0];
      final letters = words.fold<int>(0, (s, w) => s + w.length + 1);
      for (int n = (whole / line / most).ceil(); n <= words.length; n++) {
        // As full as [most] lines get, and a little less when that spills.
        for (double full = 1.04; full > .8; full -= .04) {
          final cuts = _cut(
            words,
            stops,
            n,
            full * most * letters * line / whole,
          );
          if (cuts != null &&
              cuts.indexed.every(
                (w) => _tall(_part(words, cuts, w.$1), size) <= most * line + 1,
              )) {
            return cuts;
          }
        }
      }
      return const [0];
    }();
    final out = <(String, double)>[];
    for (final (i, from) in cuts.indexed) {
      double at = i == 0 ? times.first : v.pause(times[from]);
      // Not two changes at the same rest.
      if (i > 0) at = max(at, min(times[from], out.last.$2 + _least));
      out.add((_part(words, cuts, i), at));
    }
    return out;
  }

  /// How long a part of a meaning stays at least, when he takes that long.
  static const _least = 3.0;

  /// When the voice comes to a share of an ayah, in its recording: a meaning
  /// goes along with the words, also where he rests or says some again.
  static double Function(double share) _pace(SpokenAyah a) {
    if (!a.timed) return (share) => mix(.1, a.seconds - .4, share);
    final words = a.text.split(' ');
    final all = words.fold<int>(0, (n, w) => n + w.length);
    final said = <int, (double, double)>{};
    for (final (word, from, to) in a.words) {
      said[word] ??= (from, to);
    }
    return (share) {
      double left = share * all;
      for (final (i, w) in words.indexed) {
        if (left < w.length) {
          return mix(said[i]!.$1, said[i]!.$2, left / w.length);
        }
        left -= w.length;
      }
      return a.words.last.$3;
    };
  }

  final _cuts = <(int, int, double, int?), List<int>>{};
  static String _part(List<String> words, List<int> cuts, int i) => words
      .sublist(cuts[i], i + 1 < cuts.length ? cuts[i + 1] : null)
      .join(' ');

  /// What it costs to stop after [word].
  static double _stop(String word) {
    final end = word.replaceFirst(RegExp('["\'”’)\\]»]+\$'), '');
    if (end.isEmpty) return 1.6;
    return switch (end[end.length - 1]) {
      '.' || '!' || '?' || '\u06d4' || '\u0964' || '\u061f' => .1,
      ';' || ':' || '\u061b' => .25,
      ',' || '\u060c' || '–' || '—' || '-' => .45,
      _ => 1.6,
    };
  }

  /// Where [n] parts begin that are about as long as each other, have no more
  /// than [most] letters and end where the text does.
  static List<int>? _cut(
    List<String> words,
    List<double> stops,
    int n,
    double most,
  ) {
    final m = words.length;
    final sum = List.filled(m + 1, 0);
    for (int i = 0; i < m; i++) {
      sum[i + 1] = sum[i] + words[i].length + 1;
    }
    List<double> cost = [
      for (int i = 0; i <= m; i++) i == m ? 0 : double.infinity,
    ];
    final next = <List<int>>[];
    for (int part = 0; part < n; part++) {
      final now = List.filled(m + 1, double.infinity), to = List.filled(m, m);
      for (int i = 0; i < m; i++) {
        for (int j = i + 1; j <= m && sum[j] - sum[i] <= most; j++) {
          final share = (sum[j] - sum[i]) * n / sum[m] - 1;
          final v = cost[j] + share * share * 1.4 + stops[j - 1];
          if (v < now[i]) {
            now[i] = v;
            to[i] = j;
          }
        }
      }
      cost = now;
      next.add(to);
    }
    if (cost.first.isInfinite) return null;
    final out = [0];
    for (int part = n - 1; part > 0; part--) {
      out.add(next[part][out.last]);
    }
    return out;
  }

  /// The largest words that fit and still break where a reader would. Turns
  /// the page only when it must, and then where the reciter rests.
  Verse _fit(double size, int? most) {
    Verse make(double z, double step, int lines, {bool flows = false}) => Verse(
      k,
      ayat: ayat,
      at: at,
      size: z,
      look: look,
      measure: column,
      step: step,
      maxLines: lines,
      flows: flows,
    );
    bool fits(Verse v) => _tallest(_grouped(v, size, most)) <= _height;
    Verse? best;
    double score = double.negativeInfinity;
    void weigh(Verse v, double value) {
      if (value > score) {
        score = value;
        best = v;
      }
    }

    void onePage(double from, double to) {
      for (double z = from; z >= to; z -= 1) {
        final v = make(z, z * 1.78, 9);
        // A little smaller is better than a line that breaks badly.
        if (v.pages.length == 1 && fits(v)) weigh(v, z * .06 - v.ease);
      }
    }

    onePage(largest, smallest);
    if (best != null) return best!;
    final several = ayat.length > 1;
    if (several) {
      // Two or three calm pages of whole ayat, each with their own meaning.
      for (double z = min(largest, smallest + 14); z >= smallest; z -= 1) {
        for (int lines = 5; lines >= 1; lines--) {
          final v = make(z, z * 1.78, lines);
          if (v.pages.isEmpty || v.breaks || !v.calm || !fits(v)) continue;
          weigh(
            v,
            z * .06 -
                v.ease / v.pages.length -
                v.turn * .5 -
                v.pages.length * .4,
          );
        }
      }
      if (best != null) return best!;
    }
    final meant = translation.isNotEmpty;
    final timed = ayat.every((a) => a.timed);
    if (timed) {
      for (double z = min(largest, smallest + 12); z >= smallest; z -= 2) {
        for (int lines = 7; lines >= (meant ? 2 : 3); lines--) {
          final v = make(z, z * (lines > 5 ? 1.72 : 1.78), lines);
          if (v.pages.isEmpty || !v.calm || !fits(v)) continue;
          // Room for full pages, so that they come out about as long.
          final below = _grouped(v, size, most).first.below;
          if (meant && !several && lines * v.step + below + under > _height) {
            continue;
          }
          final n = v.pages.fold<int>(0, (a, p) => a + p.lines.length);
          weigh(
            v,
            z * (meant && !several ? .12 : .07) -
                v.turn -
                v.ease / n * 2 -
                (meant && !several ? v.pages.length * .5 : 0),
          );
        }
      }
      if (best != null) return best!;
    }
    // He never rests where a page would have to turn, or it isn't known where
    // he does: letters a little smaller, all on one page, are easier to follow.
    onePage(smallest - 1, timed ? smallest - 8 : min(smallest - 1, 36));
    if (best != null) return best!;
    for (double z = min(largest, smallest + 4); z >= smallest - 4; z -= 1) {
      for (int lines = 6; lines >= 3; lines--) {
        final v = make(z, z * 1.78, lines, flows: true);
        if (!fits(v)) continue;
        weigh(v, z * .1 + _view(v) * .6 - v.ease / v.pages[0].lines.length * 2);
        break;
      }
    }
    return best ?? make(smallest - 4, (smallest - 4) * 1.78, 3, flows: true);
  }

  // ------------------------------------------------------------------- time

  late final List<VersePage> _pages = verse.pages;
  late final List<_Group> _of = [
    for (final g in _groups)
      for (final _ in g.pages) g,
  ];

  /// The voice goes from page [i] to the next.
  double _turn(int i) => (_pages[i].until + _pages[i + 1].from) / 2;

  /// How long before the first word of a page the one before it leaves: a calm
  /// second where the reciter rests that long, and otherwise not before he has
  /// all but finished it.
  double _leaving(int i) =>
      (_pages[i + 1].from - _pages[i].until + .25).clamp(.55, 1.02);

  double _from(int i) => i == 0 ? comes : _pages[i].from - _leaving(i - 1) + .3;
  double _to(int i) =>
      i == _pages.length - 1 ? leaves : _pages[i + 1].from - _leaving(i);

  /// When the flowing column moves, and by how many lines: one each time the
  /// voice goes on to the next line, so that the one it is on stays in the
  /// middle. It sinks when he goes back to a line that is out of sight.
  late final List<(double, int)> _moves = () {
    final view = verse.maxLines, over = (view - 1) ~/ 2;
    final most = max(0, _pages.single.lines.length - view);
    final out = <(double, int)>[];
    int up = 0;
    for (final (from, line) in verse.course) {
      if (line >= up && line <= up + over) continue;
      final to = (line - over).clamp(0, most);
      if (to != up) out.add((from - (to < up ? .9 : .65), to - up));
      up = to;
    }
    return out;
  }();

  /// How many lines the flowing column has risen at [time].
  double _risen(double time) => _moves.fold(
    0,
    (up, move) => up + move.$2 * s(clamp((time - move.$1) / 1.25)),
  );

  /// Until when the words it begins with are all there.
  double get firstWords => verse.flows
      ? _pages.single.lines[(verse.maxLines - 1) ~/ 2 + 1].from - .65
      : _to(0);

  late final List<_Note> _notes = () {
    final out = <_Note>[];
    int page = 0;
    for (final g in _groups) {
      final last = page + g.pages.length - 1;
      for (final (i, (text, at)) in g.parts.indexed) {
        out.add((
          text: text,
          y: g.y + g.rows,
          from: i == 0 ? _from(page) : at - .25,
          to: i == g.parts.length - 1 ? _to(last) : g.parts[i + 1].$2 - .55,
          first: page == 0 && i == 0,
          last: last == _pages.length - 1 && i == g.parts.length - 1,
        ));
      }
      page = last + 1;
    }
    return out;
  }();

  // --------------------------------------------------------------- painting

  /// How much of something is there that comes and goes, and how far it still
  /// is from its place.
  (double, double) _presence(
    double from,
    double to, {
    required bool first,
    required bool last,
    double delay = 0,
    double over = .55,
  }) {
    final gone = 1 - k.e(to, to + (last ? .55 : .42));
    return (
      k.e(from + delay, from + delay + over) * gone,
      (1 - k.e(from + .1, from + .85)) * (first ? 14 : 9) - (1 - gone) * 11,
    );
  }

  /// The middle of the line whose turn it is at [time].
  double lineAt(double time) {
    final now = verse.course.lastIndexWhere((c) => c.$1 <= time);
    int line = verse.course[max(0, now)].$2;
    if (verse.flows) {
      return _groups.single.y + (line + .5 - _risen(time)) * verse.step;
    }
    int i = 0;
    while (line >= _pages[i].lines.length) {
      line -= _pages[i++].lines.length;
    }
    return _of[i].y +
        _of[i].rows / 2 +
        (line - (_pages[i].lines.length - 1) / 2) * verse.step;
  }

  /// The same for what stands under the words all the while.
  (double, double) get stand =>
      _presence(comes, leaves, first: true, last: true, delay: .45, over: .6);

  void paint() {
    for (final now in shown) {
      k.veil(
        _leaf,
        now.a,
        () => verse.paint(now.page, now.y, k.t, seen: now.seen),
      );
    }
    final edge = look.shadow > 0
        ? [
            Shadow(
              color: color(look.shadowColor, .6),
              blurRadius: look.shadow * .7,
            ),
          ]
        : null;
    for (final n in _notes) {
      final (a, away) = _presence(
        n.from,
        n.to,
        first: n.first,
        last: n.last,
        delay: n.first ? .45 : .1,
        over: .6,
      );
      if (a <= 0) continue;
      k.say(
        n.text,
        270,
        n.y + 14 + small * .67 + away,
        small,
        _wide(n.text, small),
        colour: look.second,
        a: a,
        height: _tight,
        shadows: edge,
      );
    }
  }

  static final _leaf = box(0, 0, leafWidth, leafHeight);

  /// The pages that are there at this moment.
  @visibleForTesting
  Iterable<ShownPage> get shown => verse.flows ? _flowing : _turning;

  Iterable<ShownPage> get _turning sync* {
    for (final (i, page) in _pages.indexed) {
      final (a, away) = _presence(
        _from(i),
        _to(i),
        first: i == 0,
        last: i == _pages.length - 1,
      );
      if (a <= 0) continue;
      yield (
        page: page,
        y: _of[i].y + _of[i].rows / 2 + away,
        a: a,
        seen: null,
      );
    }
  }

  /// One long column that rises behind its window. A line comes and goes at
  /// the window's edges, before it reaches what is above or below.
  Iterable<ShownPage> get _flowing sync* {
    final (a, away) = _presence(comes, leaves, first: true, last: true);
    if (a <= 0) return;
    final step = verse.step, page = _pages.single, g = _groups.single;
    final from = g.y + away, to = from + g.rows;
    yield (
      page: page,
      y: from + (page.lines.length / 2 - _risen(k.t)) * step,
      a: a,
      seen: (y) =>
          smooth(from + .18 * step, from + .5 * step, y) *
          (1 - smooth(to - .5 * step, to - .18 * step, y)),
    );
  }
}
