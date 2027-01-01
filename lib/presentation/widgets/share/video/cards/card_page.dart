import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../../../data/models/cards/card_wording.dart';
import '../engine/film.dart';
import '../engine/ink.dart';
import '../engine/lettering.dart';
import '../engine/recital.dart';
import '../engine/recited.dart';
import '../engine/sketch.dart';
import 'card_world.dart';

/// The first words of a card's film: a real greeting in Arabic and, when it
/// adds something, the same in the reader's language.
class CardGreeting {
  const CardGreeting(this.arabic, [this.here]);
  final String arabic;
  final String? here;
}

/// Everything one card's page shows, in the reader's language.
class CardWords {
  CardWords({
    required this.language,
    required this.entry,
    required this.wording,
    required this.greeting,
    required this.reference,
    this.ayat = const [],
    List<String> translation = const [],
    this.from,
    this.to,
  }) : translation = [for (final t in translation) heldTogether(_closed(t))];

  final String language;
  final CardEntry entry;
  final CardWording wording;
  final CardGreeting greeting;

  /// The recited ayat with their recordings; empty for a card without them.
  final List<SpokenAyah> ayat;

  /// `Al-Ahzab · 56`, in the reader's digits.
  final String reference;

  /// The meaning of each ayah; empty in Arabic.
  final List<String> translation;

  /// The whole lines `From Mariam` and `To Yusuf`; null leaves them out.
  final String? from, to;

  bool get arabic => language == 'ar';
  bool get rtl => arabic || language == 'ur';
  bool get isQuran => wording.kind == WordingKind.quran;

  /// Who said the words, and to whom or when; it stands over their source.
  String? get about => wording.about[language] ?? wording.about['en'];
  String get source =>
      wording.attribution(language).split('\n').last.split(' — ').first;

  late final String meaning = heldTogether(
    (wording.meaning(language) ?? '')
        .replaceAll(r'\"', '"')
        .replaceAll(' / ', '\n'),
  );

  /// The message, with the line breaks of its wording; an ayah's number is set
  /// in the reading face's own marks.
  late final String message = isQuran
      ? wording.arabic
            .replaceAllMapped(
              RegExp('[\u00a0 ]([\u0660-\u0669]+)'),
              (m) => ' ﴿${m[1]}﴾',
            )
            .replaceAll(RegExp(' +'), ' ')
      : wording.arabic.replaceAll(r'\n', '\n');

  /// Some translations leave a space before a closing quotation mark, which
  /// would start a line with it, or close one that opened in an earlier ayah.
  static String _closed(String text) {
    final t = text.replaceAll(RegExp(r' " (?=[a-z])'), '" ').trimRight();
    return t.endsWith('"') && '"'.allMatches(t).length.isOdd
        ? t.substring(0, t.length - 1).trimRight()
        : t;
  }
}

/// Colours of a card's own words over one painting.
class CardInk {
  const CardInk({
    required this.ink,
    required this.second,
    required this.accent,
    this.shadow,
    this.blur = 16,
  });
  final int ink, second, accent;

  /// A soft edge that keeps the words clear of a busy picture.
  final int? shadow;
  final double blur;

  List<Shadow>? get edge => shadow == null
      ? null
      : [
          Shadow(color: color(shadow!, .62), blurRadius: blur),
          Shadow(color: color(shadow!, .45), blurRadius: blur * .35),
        ];
}

/// One page for every occasion card, whatever its painting: the greeting and
/// the name are there in the first picture, the ayah comes with a light under
/// the voice, and the message stays to the end with the sender's name.
abstract class CardPage extends FilmScene {
  CardPage(this.text, super.palette);
  final CardWords text;

  bool get arabic => text.arabic;
  bool get recited => text.ayat.isNotEmpty;

  // ------------------------------------------------- what a painting brings

  WordInk get words;
  CardInk get cover;
  CardInk get letterInk => cover;

  /// The ink of the reference at height [y], where the picture behind it needs
  /// its own; null keeps the one of the meaning.
  int? footInk(double y) => null;

  /// Top and bottom of the calm part of the picture, for the greeting, the
  /// ayah and the message.
  (double, double) get coverRoom;
  (double, double) get ayahRoom;
  (double, double) get letterRoom;

  /// The largest recited words, and their column.
  double get largest => 66;
  double get column => 484;

  /// The largest greeting, and the longest line of it and of a message.
  double get coverSize => 112;
  double get coverWide => 486;
  double get letterWide => 488;

  Future<void> prepareWorld();
  void paintWorld();

  /// The stages of older cards that this painting draws with.
  final _borrowed = <Sketch>[];

  /// Lets this painting draw with the pieces of an older card's stage. They
  /// are baked for the same size and released with this film.
  T borrow<T extends Sketch>(T stage) {
    _borrowed.add(stage..bakeQuality = bakeQuality);
    return stage;
  }

  /// Draws with the pieces of [old] in their own units, [zoom] times larger:
  /// their point [foot] stands in the middle of the bottom edge, [down] lower.
  void within(
    Sketch old,
    double zoom,
    Offset foot,
    double down,
    void Function() f, [
    double? time,
  ]) => group(() {
    c.translate(
      leafWidth / 2 - foot.dx * zoom,
      leafHeight - foot.dy * zoom + down,
    );
    c.scale(zoom);
    old.begin(c, time ?? t);
    f();
  });

  @override
  void disposeLayers() {
    super.disposeLayers();
    for (final old in _borrowed) {
      old.disposeLayers();
    }
  }

  /// Drawn over the picture and under the words, where a sky needs calming.
  void paintVeil() {}

  /// For grief: the message is the first picture, and the ayah stays to the
  /// end with the name under it.
  bool get messageFirst => false;

  // ------------------------------------------------------------------- time

  /// The first words stay until here.
  late final double hold = messageFirst
      ? (2.6 + max(text.meaning.length / 34, text.message.length / 24)).clamp(
          4.0,
          8.0,
        )
      : 1.95;
  double get voiceAt => hold + 1.45;
  late final double clipsEnd = text.ayat.fold(
    voiceAt,
    (at, ayah) => at + ayah.seconds,
  );

  /// The reciter has finished; the recording may last a little longer.
  late final double voiceEnd = !recited || !text.ayat.last.timed
      ? clipsEnd
      : clipsEnd - text.ayat.last.seconds + text.ayat.last.words.last.$3;

  /// The message comes (never, when it was there first).
  late final double letter = messageFirst
      ? 1e6
      : recited
      ? clipsEnd + .55
      : 2.7;

  /// Long messages stay longer.
  double get _letterTime => split
      ? _firstPage + (3.6 + text.meaning.length / 32).clamp(6.6, 14.0)
      : (4.8 + max(text.meaning.length / 44, text.message.length / 26)).clamp(
          6.6,
          14.0,
        );
  double get _firstPage => (2.6 + text.message.length / 26).clamp(5.5, 12.0);

  @override
  late final double duration = _frames(
    !messageFirst
        ? letter + _letterTime
        : recited
        ? clipsEnd + 6
        : 10.5,
  );
  static double _frames(double seconds) => (seconds * 30).ceil() / 30;

  @override
  List<FilmAudioCue> get audio {
    double at = voiceAt;
    return [
      for (final a in text.ayat)
        FilmAudioCue(
          surah: text.entry.surah,
          ayah: a.number,
          at: (at += a.seconds) - a.seconds,
          seconds: a.seconds,
        ),
    ];
  }

  /// The place is heard around the voice, never under it.
  FilmNature around(NatureSound sound) => FilmNature(sound, [
    if (recited) ...[(0, voiceAt), (voiceEnd, duration)] else (0, duration),
  ]);

  /// 0 on the first picture, 1 when the sky belongs to the words.
  double get rise => messageFirst ? 0 : e(1.4, 3.5);

  /// 1 when the message has the page: a small step back down.
  double get back =>
      recited && !messageFirst ? e(letter - .8, letter + 2.4) : 0;

  /// The whole film, 0 to 1.
  double get life => u(0, duration);

  /// Birds leave the sky to the message: 1 when they are out of sight.
  double get away => messageFirst || !recited ? 0 : u(voiceAt - 1, letter);

  /// How much lower than [y] birds fly once the sky has risen, so that they
  /// pass under the words and not behind them.
  double under(double y) => max(0, _low + 18 - y) * rise;
  late final double _low = [
    for (final words in standing.skip(1))
      if (!recited || words.from < letter)
        for (final place in words.places) place.bottom,
  ].fold(0, max);

  // -------------------------------------------------------- setting the words

  /// Under the words: their reference, and the name when they stay.
  double get _footRoom => messageFirst ? 110 : 46;

  late final Recital recital = Recital(
    this,
    ayat: text.ayat,
    at: voiceAt,
    look: words,
    room: ayahRoom,
    column: column,
    largest: largest,
    under: _footRoom,
    translation: text.translation,
    comes: hold + .6,
    leaves: letter - .45,
  );
  Verse get verse => recital.verse;

  @override
  Future<void> prepare() async {
    if (recited) recital;
    if (!messageFirst) split;
    for (final old in _borrowed) {
      old
        ..bakeQuality = bakeQuality
        ..t = 0;
    }
    await prepareWorld();
    standing;
    t = 0;
  }

  @override
  late final List<Standing> standing = () {
    // Read from pages that nobody sees.
    List<Rect> at(double time) {
      final sheet = PictureRecorder(), out = told = <Rect>[];
      begin(Canvas(sheet), time);
      paintWords();
      told = null;
      sheet.endRecording().dispose();
      return out;
    }

    const always = 1e9;
    final stays = messageFirst && !recited, turn = letter + _firstPage;
    return <Standing>[
      (places: at(0), from: -9, to: stays ? always : hold),
      if (recited)
        (places: recital.places, from: recital.comes, to: recital.leaves),
      if (messageFirst && recited)
        (places: at(duration - .1), from: clipsEnd + .3, to: always),
      if (!messageFirst)
        (places: at(letter + 1.6), from: letter, to: split ? turn : always),
      if (split) (places: at(turn + 1.6), from: turn + .4, to: always),
    ];
  }();

  // ---------------------------------------------------------------- painting

  /// How much of its room each group of words has taken so far; above 1 it
  /// spills. Filled while painting, in debug mode only.
  @visibleForTesting
  final fullness = <String, double>{};
  bool _took(String what, double height, (double, double) room) {
    final v = height / (room.$2 - room.$1);
    fullness[what] = max(fullness[what] ?? 0, v);
    return true;
  }

  /// The message as it is set, line by line.
  @visibleForTesting
  String get shownMessage => _setting(meaning: !split).lines!.lines.join(' ');

  @override
  void paintScene() {
    paintWorld();
    paintVeil();
    paintWords();
  }

  /// All words of the page at this moment.
  void paintWords() {
    if (messageFirst) {
      _letter(recited ? 1 - e(hold, hold + .6) : 1);
      if (recited) _ayah();
      return;
    }
    _cover();
    if (recited) _ayah();
    _letter(e(letter, letter + .6));
  }

  static final _kasra = RegExp('[\u0650\u064d]');

  void _cover() {
    final off = e(hold, hold + .55);
    if (off >= 1) return;
    final k = cover, a = 1 - off, edge = k.edge, here = text.greeting.here;
    final (top, bottom) = coverRoom;
    final name = arabic ? 30.0 : 26.0, to = text.to == null ? 0.0 : name * 1.7;
    final from = text.from == null
        ? 0.0
        : name * 1.2 + (here == null ? 26 : 20);
    // The marks of large letters rise above their line, and a kasra hangs
    // below it.
    final marks = to == 0 ? 0.0 : .16,
        below = _kasra.hasMatch(text.greeting.arabic) ? .15 : 0.0;
    final big = memo(
      #cover,
      () => settle(
        text.greeting.arabic,
        FilmFonts.bold,
        coverWide,
        largest: coverSize,
        smallest: 46,
        room: bottom - top - (here == null ? 90 : 130) - to,
        height: (s) => s.size * (s.lines.length * 1.34 + marks + below),
        most: 2,
      ),
    );
    final step = big.size * 1.34;
    double z = 42;
    while (here != null &&
        plain(here, z, 900, face: FilmFonts.bold, height: 1.2).longestLine >
            coverWide - 6) {
      z -= 1;
    }
    final sub = here == null ? 0.0 : z * 1.2 + 22;
    final rows = big.lines.length * step + big.size * (marks + below);
    assert(_took('cover', to + rows + sub + from, coverRoom));
    double y = top + (bottom - top - to - rows - sub - from) / 2;
    group(() {
      c.translate(0, -26 * off);
      void small(String line, double y) => say(
        line,
        270,
        y,
        oneLine(line, name, 496),
        520,
        colour: k.second,
        a: a,
        height: 1.2,
        shadows: edge,
      );
      if (text.to case final line?) small(line, y + name * .6);
      y += to + big.size * marks;
      for (final (i, line) in big.lines.indexed) {
        say(
          line,
          270,
          y + step * (i + .5),
          big.size,
          540,
          colour: k.ink,
          a: a,
          face: FilmFonts.bold,
          height: 1.5,
          shadows: edge,
        );
      }
      y += big.lines.length * step + big.size * below;
      if (here != null) {
        say(
          here,
          270,
          y + 22 + z * .6,
          z,
          520,
          colour: k.accent,
          a: a,
          face: FilmFonts.bold,
          height: 1.2,
          spacing: .4,
          shadows: edge,
        );
      }
      y += sub;
      if (text.from case final line?) small(line, y + from - name * .6);
    });
  }

  void _ayah() {
    assert(_took('ayah', recital.tallest, ayahRoom));
    recital.paint();
    final (a, away) = recital.stand;
    _reference(recital.foot + away, a);
    if (messageFirst && text.from != null) {
      final by = e(clipsEnd + .3, clipsEnd + 1.3);
      _signature(recital.foot + 58 + (1 - by) * 6, arabic ? 36 : 32, by);
    }
  }

  /// The reference, signed with the Huda mark, which leads the line in
  /// either direction.
  void _reference(double y, double a) {
    if (a <= 0) return;
    final z = arabic ? 21.0 : 19.0, own = footInk(y), ink = own ?? words.second;
    final edge = words.shadow > 0 && own == null
        ? [
            Shadow(
              color: color(words.shadowColor, .6),
              blurRadius: words.shadow * .7,
            ),
          ]
        : null;
    veil(box(0, y - 40, leafWidth, 80), a, () {
      final para = plain(
        text.reference,
        z,
        420,
        colour: ink,
        a: .94,
        face: FilmFonts.bold,
        height: 1.2,
        spacing: .2,
        shadows: edge,
      );
      final wide = para.longestLine, logoWide = z * 1.7, gap = z * .62;
      final half = (wide + gap * 2 + logoWide) / 2, way = text.rtl ? 1 : -1;
      mark(logo, 270 + way * (half - logoWide / 2), y + .5, logoWide, ink, .85);
      final rule = 270 + way * (half - logoWide - gap);
      line(rule, y - z * .37, rule, y + z * .37, ink, .8, .45);
      c.drawParagraph(
        para,
        p(270 - way * (half - wide / 2) - 210, y - para.height / 2),
      );
    });
  }

  void _signature(double y, double size, double a) {
    final face = text.rtl ? FilmFonts.regular : FilmFonts.italic;
    say(
      text.from!,
      270,
      y,
      oneLine(text.from!, size, 492, face: face),
      520,
      colour: letterInk.ink,
      a: a,
      face: face,
      height: 1.2,
      shadows: letterInk.edge,
    );
  }

  // ------------------------------------------------------------- the message

  static const _lead = 1.87;
  String get _face => text.isQuran ? FilmFonts.hafs : FilmFonts.bold;

  double _meant(double z) => text.meaning.isEmpty
      ? 0
      : plain(
              text.meaning,
              z,
              evenWidth(text.meaning, z, 478, height: 1.36),
              height: 1.36,
            ).height +
            16;
  double get _meantSize => text.meaning.length > 190 ? 22 : 25;

  /// The source, the name and the mark under a message.
  double get _signRoom => (text.from == null ? 96 : 148) + _aboutRoom;
  double get _aboutRoom => text.about == null ? 0 : 25;

  LineSetting _message(double largest, double smallest, double below) => settle(
    text.message,
    _face,
    letterWide,
    largest: largest,
    smallest: smallest,
    room: letterRoom.$2 - letterRoom.$1,
    height: (s) => s.lines.length * s.size * _lead + below,
    weight: .068,
  );

  /// A long hadith takes two pages: its own words, then their meaning with
  /// the sender's name. Nothing is shortened and nothing gets too small.
  late final bool split =
      !messageFirst &&
      text.meaning.isNotEmpty &&
      () {
        final below = _meant(_meantSize) + _signRoom;
        final set = _message(88, 35, below);
        return set.lines.length * set.size * _lead + below >
            letterRoom.$2 - letterRoom.$1;
      }();

  void _letter(double a) {
    if (a <= 0) return;
    if (!split) {
      return _note(a, sign: messageFirst ? a : e(letter + .5, letter + 1.1));
    }
    final turn = letter + _firstPage;
    _note(a * (1 - e(turn, turn + .5)), meaning: false);
    _note(
      e(turn + .4, turn + 1),
      message: false,
      sign: e(turn + .9, turn + 1.5),
    );
  }

  /// How one page of the message is set: its lines, the size of the meaning
  /// and the height that takes, and the room under both.
  ({LineSetting? lines, double small, double below, double foot}) _setting({
    bool message = true,
    bool meaning = true,
  }) => memo(('note', message, meaning), () {
    final foot = meaning ? _signRoom : 40 + _aboutRoom;
    double small = _meantSize;
    if (!message) {
      // Alone on its page, the meaning can be larger.
      small = 32;
      while (small > 22 &&
          _meant(small) + foot > letterRoom.$2 - letterRoom.$1) {
        small -= 1;
      }
    }
    final below = meaning ? _meant(small) : 0.0;
    return (
      lines: message ? _message(arabic ? 92 : 88, 30, below + foot) : null,
      small: small,
      below: below,
      foot: foot,
    );
  });

  /// One page of the message: its words, their meaning, or both.
  void _note(
    double a, {
    bool message = true,
    bool meaning = true,
    double sign = 0,
  }) {
    if (a <= 0) return;
    final k = letterInk, edge = k.edge;
    final (top, bottom) = letterRoom;
    final (lines: set, :small, :below, :foot) = _setting(
      message: message,
      meaning: meaning,
    );
    final step = (set?.size ?? 0) * _lead;
    final rows = step * (set?.lines.length ?? 0);
    assert(_took('message', rows + below + foot, letterRoom));
    double y = top + (bottom - top - rows - below - foot) / 2;
    group(() {
      c.translate(
        0,
        messageFirst
            ? -20 * (1 - a)
            : message
            ? (1 - e(letter, letter + .8)) * 14
            : 0,
      );
      for (final (i, line) in (set?.lines ?? const <String>[]).indexed) {
        say(
          line,
          270,
          y + step * (i + .5),
          set!.size,
          560,
          colour: k.ink,
          a: a,
          face: _face,
          height: 1.5,
          shadows: edge,
        );
      }
      y += rows + 12;
      if (below > 0) {
        say(
          text.meaning,
          270,
          y + small * .68,
          small,
          evenWidth(text.meaning, small, 478, height: 1.36),
          colour: k.second,
          a: a,
          height: 1.36,
          shadows: edge,
        );
        y += below;
      }
      final z = arabic ? 19.0 : 17.0;
      void credit(String line, double y, int colour, String face) => say(
        line,
        270,
        y,
        oneLine(line, z, 470, face: face),
        520,
        colour: colour,
        a: a,
        face: face,
        height: 1.2,
        shadows: edge,
      );
      if (text.about case final line?) {
        credit(line, y + 12, k.second, FilmFonts.regular);
      }
      credit(text.source, y + 12 + _aboutRoom, k.accent, FilmFonts.bold);
      if (!meaning) return;
      if (text.from != null) {
        _signature(y + 66 + _aboutRoom, arabic ? 40 : 35, sign);
      }
      mark(logo, 270, y + _signRoom - 30, 36, k.second, .85 * sign);
    });
  }
}
