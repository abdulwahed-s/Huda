import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:huda/presentation/widgets/design/huda_beat.dart' show letFramesPass;

import '../engine/film.dart';
import '../engine/ink.dart';
import '../engine/lettering.dart';
import '../engine/recited.dart';
import '../engine/sketch.dart';
import 'passage_reading.dart';

class QuranWords {
  QuranWords({
    required this.language,
    required this.surah,
    required this.ayat,
    required this.refer,
    required this.recitedBy,
    List<String> translation = const [],
  }) : translation = [for (final t in translation) heldTogether(t)];

  final String language;
  final int surah;
  final List<SpokenAyah> ayat;

  final String Function(int first, int last) refer;
  late final String reference = refer(ayat.first.number, ayat.last.number);

  final String recitedBy;

  final List<String> translation;

  bool get rtl => language == 'ar' || language == 'ur';

  QuranWords part(int first, int last) => QuranWords(
    language: language,
    surah: surah,
    ayat: ayat.sublist(first, last + 1),
    refer: refer,
    recitedBy: recitedBy,
    translation: translation.isEmpty
        ? const []
        : translation.sublist(first, last + 1),
  );
}

abstract class QuranScene extends FilmScene {
  QuranScene(this.text, super.palette);
  final QuranWords text;

  double get lead => 1.4;
  double get tail => 2.9;

  late final double clipsEnd = text.ayat.fold(lead, (at, a) => at + a.seconds);

  double get still => min(clipsEnd + 1.2, duration - .5);

  late final double voiceEnd = !text.ayat.last.timed
      ? clipsEnd
      : clipsEnd - text.ayat.last.seconds + text.ayat.last.words.last.$3;

  @override
  late final double duration = ((clipsEnd + tail) * 30).ceil() / 30;

  @override
  List<FilmAudioCue> get audio {
    double at = lead;
    return [
      for (final a in text.ayat)
        FilmAudioCue(
          surah: text.surah,
          ayah: a.number,
          at: (at += a.seconds) - a.seconds,
          seconds: a.seconds,
        ),
    ];
  }

  double get life => u(0, duration);

  double glide(double speed, double most) => t * min(speed, most / duration);

  double drift(double k, [double speed = 1]) =>
      sin(t * .31 * speed + k * 7.1) * .55 +
      sin(t * .173 * speed + k * 3.7) * .3 +
      sin(t * .67 * speed + k * 1.9) * .15;

  void signedLine(
    String line,
    double y,
    double z,
    int ink, {
    required bool rtl,
    List<Shadow>? edge,
  }) {
    final para = plain(
      line,
      z,
      440,
      colour: ink,
      a: .92,
      face: FilmFonts.bold,
      height: 1.2,
      spacing: .2,
    );
    final wide = para.longestLine, logoWide = z * 1.72, gap = z * .65;
    final half = (wide + gap * 2 + logoWide) / 2, way = rtl ? 1 : -1;
    mark(logo, 270 + way * (half - logoWide / 2), y + .5, logoWide, ink, .85);
    final rule = 270 + way * (half - logoWide - gap);
    this.line(rule, y - z * .37, rule, y + z * .37, ink, .8, .45);
    shaded(
      line,
      z,
      440,
      p(270 - way * (half - wide / 2), y - para.height / 2),
      colour: ink,
      a: .92,
      face: FilmFonts.bold,
      height: 1.2,
      spacing: .2,
      shadows: edge,
    );
  }
}

abstract class QuranPage extends QuranScene {
  QuranPage(super.text, super.palette);

  WordInk get words;

  (double, double) get room;

  double get margin => 26;
  double get column => 474;
  double get largest => 70;
  double get smallest => 50;
  double get largestMeaning => 26;

  int? footInk(double y) => null;

  Future<void> prepareWorld();
  void paintWorld();

  static const _reference = 44.0, _name = 26.0;

  late final PassageReading reading = PassageReading(
    this,
    ayat: text.ayat,
    at: lead,
    look: words,
    room: room,
    column: column,
    largest: largest,
    smallest: smallest,
    largestMeaning: largestMeaning,
    under: _reference + _name - margin,
    spare: margin,
    translation: text.translation,
  );

  @override
  double get still => min(super.still, reading.firstWords);

  @override
  Iterable<Standing> get standing => reading.standing;

  double under(double y) => max(y, reading.foot + 62);

  @override
  Future<void> prepare() async {
    reading.ready(0);
    await letFramesPass();
    await prepareWorld();
  }

  @override
  Future<void> ensure(double time) async => reading.ready(time);

  @override
  void paintScene() {
    paintWorld();
    paintWords();
  }

  @visibleForTesting
  double fullness = 0;

  void paintWords() {
    reading.paint();
    assert(() {
      fullness = max(fullness, reading.tallest / (room.$2 - room.$1));
      return true;
    }());
    _foot(reading.foot, e(clipsEnd + .15, clipsEnd + .95));
  }

  List<Shadow>? _edge(int ink) => words.shadow > 0 && ink > 0x808080
      ? [
          Shadow(
            color: color(words.shadowColor, .6),
            blurRadius: words.shadow * .7,
          ),
        ]
      : null;

  void _foot(double y, double end) {
    final arabic = arabicScript(text.reference);
    final z = arabic ? 21.0 : 19.0, ink = footInk(y) ?? words.second;
    signedLine(text.reference, y, z, ink, rtl: text.rtl, edge: _edge(ink));
    if (end <= 0 || text.recitedBy.isEmpty) return;
    final under = footInk(y + 32) ?? words.second;
    say(
      text.recitedBy,
      270,
      y + 32 + (1 - end) * 5,
      oneLine(text.recitedBy, z, column),
      520,
      colour: under,
      a: end * .92,
      height: 1.2,
      shadows: _edge(under),
    );
  }
}
