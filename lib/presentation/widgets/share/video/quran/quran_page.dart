import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../engine/film.dart';
import '../engine/ink.dart';
import '../engine/lettering.dart';
import '../engine/recited.dart';
import '../engine/sketch.dart';
import 'passage_reading.dart';

/// A passage as its film shows it, in the reader's language.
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

  /// Names ayat of this surah in the reader's language and digits:
  /// `Al-Baqarah · 255–257`.
  final String Function(int first, int last) refer;
  late final String reference = refer(ayat.first.number, ayat.last.number);

  /// `Recited by Mishary Alafasy`; empty leaves it out.
  final String recitedBy;

  /// The meaning of each ayah; empty to leave it out.
  final List<String> translation;

  bool get rtl => language == 'ar' || language == 'ur';

  /// The ayat at places [first] to [last], as a passage of their own.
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

/// A film of recited ayat: a breath of the picture, the recordings one after
/// the other, and a moment of rest.
abstract class QuranScene extends FilmScene {
  QuranScene(this.text, super.palette);
  final QuranWords text;

  /// A breath of the picture before the voice, and after it.
  double get lead => 1.4;
  double get tail => 2.9;

  late final double clipsEnd = text.ayat.fold(lead, (at, a) => at + a.seconds);

  /// The moment for a small picture: the film's first words, with the
  /// painting as far as it has come by then.
  double get still => min(clipsEnd + 1.2, duration - .5);

  /// The reciter has finished; the recording may last a little longer.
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

  /// The whole film, 0 to 1.
  double get life => u(0, duration);

  /// How far something slow has moved at [speed]. In a long film it moves
  /// slower, so that it never goes further than [most].
  double glide(double speed, double most) => t * min(speed, most / duration);

  /// Smooth, endless wandering between -1 and 1. [k] gives each thing its
  /// own way.
  double drift(double k, [double speed = 1]) =>
      sin(t * .31 * speed + k * 7.1) * .55 +
      sin(t * .173 * speed + k * 3.7) * .3 +
      sin(t * .67 * speed + k * 1.9) * .15;

  /// [line] beside the Huda mark, with a small rule between them.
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
      shadows: edge,
    );
    final wide = para.longestLine, logoWide = z * 1.72, gap = z * .65;
    final half = (wide + gap * 2 + logoWide) / 2, way = rtl ? 1 : -1;
    mark(logo, 270 + way * (half - logoWide / 2), y + .5, logoWide, ink, .85);
    final rule = 270 + way * (half - logoWide - gap);
    this.line(rule, y - z * .37, rule, y + z * .37, ink, .8, .45);
    c.drawParagraph(
      para,
      p(270 - way * (half - wide / 2) - 220, y - para.height / 2),
    );
  }
}

/// One page for every painted Quran look: the ayat are there from the first
/// picture, as large as they fit, with a light under the voice. Their
/// reference keeps its place under them, and the reciter's name comes when he
/// has finished.
abstract class QuranPage extends QuranScene {
  QuranPage(super.text, super.palette);

  // ------------------------------------------------- what a painting brings

  WordInk get words;

  /// Top and bottom of the calm part of the picture, where the words may go.
  (double, double) get room;

  /// How far the reciter's name may go below that when a page is full.
  double get margin => 26;
  double get column => 474;
  double get largest => 70;
  double get smallest => 50;
  double get largestMeaning => 26;

  /// The ink of the lines under the words at height [y], where the picture
  /// behind them needs its own; null keeps the one of the meaning.
  int? footInk(double y) => null;

  Future<void> prepareWorld();
  void paintWorld();

  // ------------------------------------------------------------------ words

  /// Under the words: their reference, and then the reciter's name.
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

  /// [y], or lower where birds would otherwise fly behind the words.
  double under(double y) => max(y, reading.foot + 62);

  @override
  Future<void> prepare() async {
    reading.ready(0);
    await prepareWorld();
  }

  @override
  Future<void> ensure(double time) async => reading.ready(time);

  @override
  void paintScene() {
    paintWorld();
    paintWords();
  }

  /// How much of its room the fullest page so far has taken; above 1 it
  /// spills. Filled while painting, in debug mode only.
  @visibleForTesting
  double fullness = 0;

  /// All words of the page at this moment.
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

  /// The reference, signed with the Huda mark, which leads the line in either
  /// direction. At the [end] it is told who recited.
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
