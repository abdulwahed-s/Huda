import 'dart:math' hide e;

import '../engine/recital.dart';
import '../engine/recited.dart';
import '../engine/sketch.dart';

class _Leaf {
  _Leaf(this.first, this.last, this.at, this.from, this.until);

  final int first, last;

  final double at, from, until;
  double comes = -9, leaves = 1e9;
}

class PassageReading {
  PassageReading(
    this.k, {
    required this.ayat,
    required double at,
    required this.look,
    required this.room,
    required this.column,
    required this.largest,
    required double smallest,
    required this.largestMeaning,
    required this.under,
    required this.spare,
    this.translation = const [],
  }) : smallest = translation.isEmpty ? smallest : min(smallest, 45) {
    double time = at;
    final starts = [for (final a in ayat) (time += a.seconds) - a.seconds];
    _leaves = [
      for (final (first, last) in groups(ayat))
        _Leaf(
          first,
          last,
          starts[first],
          starts[first] + (ayat[first].timed ? ayat[first].words.first.$2 : .1),
          starts[last] +
              (ayat[last].timed
                  ? ayat[last].words.last.$3
                  : ayat[last].seconds - .35),
        ),
    ];
    for (int i = 1; i < _leaves.length; i++) {
      final before = _leaves[i - 1], next = _leaves[i];
      before.leaves =
          next.from - (next.from - before.until + .25).clamp(.55, 1.02);
      next.comes = before.leaves + .3;
    }
  }

  final Sketch k;
  final List<SpokenAyah> ayat;
  final WordInk look;
  final (double, double) room;
  final double column, largest, largestMeaning, under, spare;

  final double smallest;
  final List<String> translation;
  late final List<_Leaf> _leaves;

  static const _whole = 64, _page = 20;

  static List<(int, int)> groups(List<SpokenAyah> ayat) {
    final words = [for (final a in ayat) a.text.split(' ').length];
    final n = ayat.length;
    if (n == 1 || words.reduce((a, b) => a + b) <= _whole) return [(0, n - 1)];
    final cost = List.filled(n + 1, double.infinity)..[n] = 0;
    final next = List.filled(n, n);
    for (int i = n - 1; i >= 0; i--) {
      int sum = 0;
      for (int j = i; j < n; j++) {
        sum += words[j];
        if (j > i && sum > _page * 1.2) break;
        final off = sum >= _page ? 0.0 : (_page - sum) / _page;
        final all = cost[j + 1] + off * off + .02;
        if (all < cost[i]) {
          cost[i] = all;
          next[i] = j + 1;
        }
      }
    }
    return [for (int i = 0; i < n; i = next[i]) (i, next[i] - 1)];
  }

  final _set = <int, Recital>{};

  Recital _recital(int i) => _set[i] ??= () {
    final leaf = _leaves[i], alone = _leaves.length == 1;
    return Recital(
      alone ? k : Sketch(_plain, sharing: k),
      ayat: ayat.sublist(leaf.first, leaf.last + 1),
      at: leaf.at,
      look: look,
      room: room,
      column: column,
      largest: alone ? largest : min(largest, smallest + 9),
      smallest: smallest,
      largestMeaning: largestMeaning,
      under: under,
      spare: spare,
      translation: translation.isEmpty
          ? const []
          : translation.sublist(leaf.first, leaf.last + 1),
      comes: leaf.comes,
      leaves: leaf.leaves,
    );
  }();

  double get firstWords => min(_leaves.first.leaves, _recital(0).firstWords);

  static const _plain = FilmPalette(
    gold: 0,
    gleam: 0,
    ink: 0,
    accent: 0,
    sheet: [0],
    night: false,
  );

  void ready(double time) {
    for (final (i, leaf) in _leaves.indexed) {
      if (time > leaf.leaves + 2 || time < leaf.comes - 8) {
        _set.remove(i);
      } else if (time > leaf.comes - 3) {
        _recital(i);
      }
    }
  }

  List<Recital> at(double time) => [
    for (final (i, leaf) in _leaves.indexed)
      if (time >= leaf.comes - .1 && time <= leaf.leaves + .7) _recital(i),
  ];

  Iterable<Standing> get standing => [
    for (final MapEntry(key: i, value: r) in _set.entries)
      (places: r.places, from: _leaves[i].comes, to: _leaves[i].leaves),
  ];

  double get tallest => _tallest;
  double _tallest = 0;

  double get foot => _leaves.length == 1
      ? _recital(0).foot
      : room.$2 - under - max(0, spare) + 34;

  double lineAt(double time) {
    final i = _leaves.lastIndexWhere((leaf) => leaf.at <= time);
    return _recital(max(0, i)).lineAt(time);
  }

  void paint() {
    for (final r in at(k.t)) {
      _tallest = max(_tallest, r.tallest);
      if (!identical(r.k, k)) r.k.begin(k.c, k.t);
      r.paint();
    }
  }
}
