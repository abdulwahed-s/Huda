import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../engine/film.dart';
import '../engine/ink.dart';
import '../engine/sketch.dart';
import 'card_world.dart';

/// The recited passage of a card film.
class CardReading {
  CardReading({
    required this.surah,
    required this.firstAyah,
    required this.arabic,
    required this.clips,
    required this.reference,
    this.translation,
  }) : assert(arabic.length == clips.length && arabic.isNotEmpty);
  final int surah, firstAyah;

  /// One entry per ayah, without the end mark.
  final List<String> arabic;

  /// The measured length of each ayah's recording, seconds.
  final List<double> clips;

  /// The Latin reference line, for example `Al-Ahzab · 56`.
  final String reference;

  /// The passage in the reader's language; null hides it (Arabic UI).
  final String? translation;

  int get lastAyah => firstAyah + arabic.length - 1;
  double get span => clips.fold(0.0, (a, b) => a + b);
  List<String> get marked => [
    for (final (i, text) in arabic.indexed) markedAyah(text, firstAyah + i),
  ];
}

/// Typesetting kept from the approved films: exact line breaks for exact
/// strings, and the measured layout of a card's own ayah.
class CardHints {
  const CardHints({
    this.breaks = const {},
    this.verse,
    this.letter,
  });
  final Map<String, List<String>> breaks;
  final VerseHint? verse;

  /// The message's approved density, where it was chosen by eye.
  final LetterDensity? letter;
}

/// How tightly the message is set: a long message gets smaller type
/// ([short]) or more paper and a smaller miniature ([deep]).
enum LetterDensity { normal, short, deep }

/// The ayah chapter's setting from an approved film: per ayah either the
/// word count of each line ([words]) or the number of balanced lines
/// ([rows]); the first line's centre, the line step, the largest type size
/// and the reference rule.
class VerseHint {
  const VerseHint({
    this.words,
    this.rows,
    required this.y,
    required this.step,
    required this.size,
    this.refY,
  });
  final List<List<int>>? words;
  final List<int>? rows;
  final double y, step, size;
  final double? refY;
}

/// Everything a card film shows. Strings arrive already localised.
class CardFilmSpec {
  const CardFilmSpec({
    required this.world,
    required this.cardId,
    required this.title,
    required this.wording,
    required this.source,
    this.wordingIsQuran = false,
    this.meaning,
    this.signature,
    this.to,
    this.reading,
    this.reciteIsWording = false,
    this.closingFrame = true,
    this.rtl = false,
    this.paintingClock,
    this.hints = const CardHints(),
  });
  final CardWorld world;
  final String cardId;

  /// Card title, wording (Arabic), attribution and meaning in the reader's
  /// language. [meaning] is null for Arabic.
  final String title, wording, source;
  final bool wordingIsQuran;
  final String? meaning;

  /// The whole signature line, for example `From Mariam`; null hides it.
  final String? signature;

  /// The dedication on the opening's tag; null uses the world's.
  final String? to;

  /// The recited ayah chapter; null makes the silent film.
  final CardReading? reading;

  /// Rule 10: the wording is the recited ayah, written once as the message.
  final bool reciteIsWording;

  /// Ends on the pressed Huda mark. Off ends after the signature.
  final bool closingFrame;

  /// The reader's language is written right to left (ar, ur).
  final bool rtl;

  /// The world's slow light clock. Defaults to the film's own length (or,
  /// for a single-page reading, the length the paged film would have had).
  final double? paintingClock;
  final CardHints hints;

  bool get recited => reading != null;
}

/// Measured beats of a card film, in seconds from the first frame.
class CardTiming {
  CardTiming._({
    required this.base,
    required this.audio,
    required this.span,
    required this.turn,
    required this.flip,
    required this.message,
    required this.signature,
    required this.duration,
    required this.painting,
    required this.single,
  });

  factory CardTiming.of(CardFilmSpec spec) {
    final w = spec.world;
    final base = switch (w) {
      CardWorld.condolence ||
      CardWorld.qadr ||
      CardWorld.getWell ||
      CardWorld.hajj ||
      CardWorld.fasts ||
      CardWorld.love => 10.0,
      _ => 9.0,
    };
    final hold = w == CardWorld.condolence ? 1.75 : 1.55;
    final flip = switch (w) {
      CardWorld.jumuah => 2.0,
      CardWorld.condolence => 2.4,
      _ => 2.2,
    };
    final tail = switch (w.round) {
      CardRound.m6 => w == CardWorld.jumuah ? 14.9 : 15.1,
      CardRound.m7 => 15.3,
      CardRound.m9 => 15.0,
    };
    double up(double x) => (x - 1e-9).ceilToDouble();
    double tenth(double x) => (x * 10).round() / 10;
    final span = spec.reading?.span ?? 0;
    final paged = tenth(base + span + hold);
    final pagedLength = up(paged + flip + .1 + tail);
    final single = spec.recited && spec.reciteIsWording;
    if (!spec.recited) {
      final d = spec.closingFrame ? base + 15 : base + 14.4;
      return CardTiming._(
        base: base,
        audio: base,
        span: 0,
        turn: double.infinity,
        flip: flip,
        message: base,
        signature: base + 10.53,
        duration: d,
        painting: spec.paintingClock ?? d,
        single: false,
      );
    }
    if (single) {
      final audio = base + 1.5;
      final signature = audio + span + .4;
      final d = spec.closingFrame
          ? (base + span + 6.5).roundToDouble()
          : up(signature + 3.85);
      return CardTiming._(
        base: base,
        audio: audio,
        span: span,
        turn: double.infinity,
        flip: flip,
        message: base,
        signature: signature,
        duration: d,
        painting: spec.paintingClock ?? max(d, pagedLength),
        single: true,
      );
    }
    final message = paged + flip + .1;
    final d = spec.closingFrame ? pagedLength : up(message + 14.4);
    return CardTiming._(
      base: base,
      audio: base,
      span: span,
      turn: paged,
      flip: flip,
      message: message,
      signature: message + 10.53,
      duration: d,
      painting: spec.paintingClock ?? d,
      single: false,
    );
  }

  /// The opening ends and the writing (or the message) begins.
  final double base;

  /// The first recorded ayah starts.
  final double audio;
  final double span;

  /// The lower leaf starts turning, and how long it takes.
  final double turn, flip;

  /// The message's title starts.
  final double message;

  /// The signature starts.
  final double signature;
  final double duration;

  /// Clock for the world's slow light changes.
  final double painting;

  /// Rule 10: one page, the ayah is the message.
  final bool single;
}

/// One resolved setting of lines.
class TextSetting {
  const TextSetting(this.rows, this.y, this.step, this.size);
  final List<List<String>> rows;
  final double y, step, size;
  int get count => rows.fold(0, (a, r) => a + r.length);
}

/// The shared card choreography: the ayah written while it is recited,
/// the lower leaf turning, the message, the signature and the mark. Each
/// round's folio and worlds extend this stage.
abstract class CardStage extends FilmStage {
  CardStage(this.spec, FilmPalette palette)
    : timing = CardTiming.of(spec),
      super(palette);

  final CardFilmSpec spec;
  final CardTiming timing;

  CardWorld get cardWorld => spec.world;
  CardRound get round => cardWorld.round;

  /// The world's index within its round (the mocks' `id`).
  int get id => cardWorld.slot;

  double get base => timing.base;
  double get audio => timing.audio;
  double get turn => timing.turn;
  double get flip => timing.flip;
  double get message => timing.message;
  double get span => timing.span;
  double get duration => timing.duration;
  double get painting => timing.painting;
  bool get silent => !spec.recited;
  bool get single => timing.single;
  List<double> get clips => spec.reading?.clips ?? const [];
  String get to => spec.to ?? cardWorld.defaultTo ?? '';

  Future<void> prepare();
  void paintFilm();

  /// The small flower that grows from the signature, in the world's plant.
  void signatureFlower(double f);

  // Type faces: Arabic-script UI text is set upright in Amiri regular.
  bool _arabicScript(String s) => RegExp(r'[\u0600-\u06ff]').hasMatch(s);
  String face(String text, String latin) =>
      _arabicScript(text) ? FilmFonts.regular : latin;
  bool rtlText(String text) => _arabicScript(text);

  /// Hinted or balanced lines.
  List<String> breakLines(
    String text,
    String font,
    bool rtl,
    double size,
    int maxRows,
  ) => spec.hints.breaks[text] ?? fit(text, font, rtl, size, maxRows);

  // ---------------------------------------------------------------- verse

  /// Rule 10: the one-page film writes its title at 479 and its ayah
  /// alone, so the ayah has the paper from here down to its reference
  /// ([singleRefY]), centred between them. Hints measured for a page shared
  /// with a meaning don't apply.
  static const singleVerseTop = 545.0, singleRefY = 772.0;

  /// The ayah chapter's setting, measured once.
  TextSetting get verseSetting => memo(#verseSetting, () {
    final ayat = spec.reading!.marked;
    final hint = single ? null : spec.hints.verse;
    final counts = hint?.words, lines = hint?.rows;
    if (hint != null && counts != null && counts.length == ayat.length) {
      final rows = <List<String>>[];
      for (int i = 0; i < ayat.length; i++) {
        final words = ayat[i].split(' ');
        if (counts[i].fold(0, (a, b) => a + b) != words.length) break;
        int at = 0;
        rows.add([
          for (final n in counts[i]) words.sublist(at, at += n).join(' '),
        ]);
      }
      if (rows.length == ayat.length) {
        return TextSetting(rows, hint.y, hint.step, hint.size);
      }
    }
    if (hint != null && lines != null && lines.length == ayat.length) {
      return TextSetting(
        [
          for (int i = 0; i < ayat.length; i++)
            wrap(ayat[i], lines[i], FilmFonts.hafs, true),
        ],
        hint.y,
        hint.step,
        hint.size,
      );
    }
    return _generalVerse(ayat);
  });

  /// The ref divider under the ayah.
  double get refY => single
      ? singleRefY
      : spec.hints.verse?.refY ??
      switch (round) {
        CardRound.m6 => night ? 719 : 726,
        CardRound.m7 => deepVerse ? 727 : 719,
        CardRound.m9 => deepVerse ? 715 : 708,
      };

  /// A long reading starts higher, keeps the miniature small and turns a
  /// taller leaf.
  bool get deepVerse => !silent && verseSetting.y < 470;

  TextSetting _generalVerse(List<String> ayat) {
    final center = single
        ? 636.0
        : switch (round) {
      CardRound.m6 => 570.0,
      CardRound.m7 => 586.0,
      CardRound.m9 => 578.0,
    };
    const sizes = [42.0, 40.0, 36.0, 33.0, 30.0, 28.0, 25.0, 22.0, 20.0];
    final top = single
        ? singleVerseTop
        : round == CardRound.m9
        ? 440.0
        : 445.0;
    for (final size in sizes) {
      if (round != CardRound.m9 && size > 39) continue;
      final rows = [
        for (final a in ayat) breakLines(a, FilmFonts.hafs, true, size, 12),
      ];
      final n = rows.fold(0, (a, r) => a + r.length);
      final step =
          size *
          (n <= 3
              ? 2.0
              : n <= 4
              ? 1.87
              : 1.66);
      var y = center - step * (n - 1) / 2;
      final bottom = single ? 732.0 : 690.0;
      if (y < top) y = top;
      if (y + step * (n - 1) <= bottom || size == sizes.last) {
        return TextSetting(rows, y, step, size);
      }
    }
    throw StateError('unreachable');
  }

  void verse() {
    final r = spec.reading!;
    final a = u(audio, audio + span);
    final v = verseSetting;
    double start = audio;
    double y = v.y;
    double sz = v.size;
    for (final row in v.rows.expand((x) => x)) {
      sz = min(
        sz,
        425 * sz / typeset(row, sz, FilmFonts.hafs, true, ink).longestLine,
      );
    }
    for (int n = 0; n < v.rows.length; n++) {
      final end = start + clips[n];
      lines(
        v.rows[n],
        y,
        v.step,
        sz,
        FilmFonts.hafs,
        ink,
        u(start, end),
        rtl: true,
        verseSeconds: single ? clips[n] : null,
      );
      start = end;
      y += v.step * v.rows[n].length;
    }
    final m6 = round == CardRound.m6;
    divider(
      r.reference,
      refY,
      m6 ? e(.07, .16, a) : e(.05, .136, a),
      legacy: m6,
    );
    // Rule 10: the ayah is the message and stands alone.
    final text = single ? null : r.translation;
    if (text == null || text.isEmpty) return;
    final rtl = rtlText(text);
    final font = face(text, FilmFonts.regular);
    final t = _translationSetting(text, font, rtl);
    lines(
      t.rows.single,
      t.y,
      t.step,
      t.size,
      font,
      ink,
      m6 ? u(.17, .85, a) : u(.14, .89, a),
      rtl: rtl,
    );
  }

  TextSetting _translationSetting(String text, String font, bool rtl) =>
      memo(#translationSetting, () {
        final hinted = spec.hints.breaks[text];
        // (size, step, first line under the reference, rows, measured at).
        final steps = switch (round) {
          CardRound.m6 => [
            (
              night ? 23.0 : 21.0,
              night ? 37.0 : 31.0,
              night ? 76.0 : 53.0,
              4,
              night ? 23.0 : 21.0,
            ),
            (19.0, 27.0, 50.0, 6, 19.0),
          ],
          CardRound.m7 =>
            deepVerse
                ? [(18.5, 26.0, 38.0, 6, 18.5), (17.0, 23.0, 36.0, 7, 17.0)]
                : [
                    (22.0, 32.0, 59.0, 3, 22.0),
                    (20.0, 32.0, 46.0, 4, 20.0),
                    (18.5, 26.0, 46.0, 6, 18.5),
                  ],
          CardRound.m9 => [
            if (!deepVerse) (24.0, 34.0, 55.0, 4, 23.0),
            (19.0, 27.0, 41.0, 6, 18.8),
            (17.0, 23.0, 38.0, 8, 17.0),
          ],
        };
        for (final (i, (size, step, dy, rows, at)) in steps.indexed) {
          final last = i == steps.length - 1;
          final lines = hinted ?? fit(text, font, rtl, at, last ? rows : 99);
          if (lines.length <= rows || last) {
            return TextSetting([lines], refY + dy, step, size);
          }
        }
        throw StateError('unreachable');
      });

  // --------------------------------------------------------------- letter

  /// A long message gives more paper to the writing: the title moves up
  /// and the miniature is drawn smaller.
  bool get deepLetter => _letter.deep;

  ({
    List<String> arabic,
    List<String> meaning,
    bool deep,
    bool short,
    String face,
  })
  get _letter => memo(#letter, () {
    final hafs = spec.wordingIsQuran;
    final arabicFace = hafs ? FilmFonts.hafs : FilmFonts.regular;
    final meaningText = spec.meaning ?? '';
    final mFont = face(meaningText, FilmFonts.regular);
    final mRtl = rtlText(meaningText);
    List<String> arabic(double size, int rows) =>
        spec.hints.breaks[spec.wording] ??
        (spec.wording.contains('   ')
            ? spec.wording.split('   ')
            : fit(spec.wording, arabicFace, true, size, rows));
    List<String> meaning(double size, int rows) => meaningText.isEmpty
        ? const []
        : breakLines(meaningText, mFont, mRtl, size, rows);
    final ar = arabic(35, 3);
    final needs = rowsFor(spec.wording, arabicFace, true, 35);
    final plain = meaning(22, 99);
    final hinted = spec.hints.letter;
    if (hinted == LetterDensity.normal ||
        hinted == null && needs <= 3 && plain.length <= 4) {
      return (
        arabic: ar,
        meaning: plain,
        deep: false,
        short: false,
        face: arabicFace,
      );
    }
    final small = meaning(19.5, 99);
    if (hinted == LetterDensity.short ||
        hinted == null && needs <= 3 && small.length <= 5) {
      return (
        arabic: ar,
        meaning: small,
        deep: false,
        short: true,
        face: arabicFace,
      );
    }
    return (
      arabic: arabic(25, 5),
      meaning: meaning(19.5, 6),
      deep: true,
      short: false,
      face: arabicFace,
    );
  });

  void letter() {
    final m = t - message;
    final l = _letter;
    final words = l.arabic, meaning = l.meaning;
    final n = words.length;
    final deep = l.deep, short = l.short;
    final title = spec.title;
    final titleRtl = rtlText(title);
    final titleFace = face(title, FilmFonts.italic);
    final mRtl = rtlText(spec.meaning ?? '');
    final mFont = face(spec.meaning ?? '', FilmFonts.regular);
    // The approved settings of the first two rounds, where they apply.
    final legacy = !deep && !short && n <= 3 && meaning.length <= 3;
    if (round == CardRound.m6 && legacy && n >= 2) {
      write(
        title,
        270,
        484,
        33,
        360,
        titleFace,
        accent,
        e(0, 1.42, m),
        rtl: titleRtl,
      );
      lines(
        words,
        n == 2 ? 570 : 548,
        n == 2 ? 66 : 55,
        n == 2 ? 34 : 30,
        l.face,
        ink,
        u(1.38, 6.1, m),
        rtl: true,
      );
      divider(spec.source, 709, e(6.12, 7.1, m), legacy: true);
      lines(meaning, 752, 29, 21, mFont, ink, u(7.13, 10.42, m), rtl: mRtl);
    } else if (round == CardRound.m7 && legacy) {
      write(
        title,
        270,
        484,
        35,
        380,
        titleFace,
        accent,
        e(0, 1.42, m),
        rtl: titleRtl,
      );
      lines(
        words,
        n == 1
            ? 599
            : n == 2
            ? 565
            : 550,
        n == 3 ? 54 : 67,
        n == 1
            ? 41
            : n == 2
            ? 35
            : 30,
        l.face,
        ink,
        u(1.38, 6.1, m),
        rtl: true,
      );
      divider(spec.source, n == 1 ? 690 : 707, e(6.12, 7.1, m));
      lines(
        meaning,
        meaning.length == 3 ? 749 : 760,
        32,
        22,
        mFont,
        ink,
        u(7.13, 10.42, m),
        rtl: mRtl,
      );
    } else {
      final dy = deep
          ? 656.0
          : short
          ? 663.0
          : meaning.length >= 4
          ? 684.0
          : 701.0;
      final titleY = deep ? 392.0 : 479.0;
      write(
        title,
        270,
        titleY,
        35,
        414,
        titleFace,
        accent,
        e(0, 1.42, m),
        rtl: titleRtl,
      );
      final step = deep
          ? 43.0
          : n == 3
          ? (short ? 44.0 : 50.0)
          : n > 3
          ? 43.0
          : 63.0;
      final size = deep
          ? 25.0
          : n == 1
          ? 41.0
          : n == 3
          ? (short ? 27.0 : 30.0)
          : 35.0;
      lines(
        words,
        (titleY + dy + 10 - step * (n - 1)) / 2,
        step,
        size,
        l.face,
        ink,
        u(1.38, 6.1, m),
        rtl: true,
      );
      divider(spec.source, dy, e(6.12, 7.1, m));
      final gap = deep || short ? 25.0 : 30.0;
      lines(
        meaning,
        (dy + 854 - gap * (meaning.length - 1)) / 2,
        gap,
        deep || short ? 19.5 : 22,
        mFont,
        ink,
        u(7.13, 10.42, m),
        rtl: mRtl,
      );
    }
    signature(m - 10.53);
  }

  /// `From <name>`, the flower, then the pressed Huda mark.
  void signature(double elapsed) {
    final name = spec.signature;
    if (name != null && name.isNotEmpty) {
      write(
        name,
        259,
        862,
        25,
        220,
        face(name, FilmFonts.italic),
        accent,
        e(0, 1.92, elapsed),
        rtl: rtlText(name),
      );
    }
    // The flower follows the end of the name; it was drawn for
    // `From Mariam`. Without a name it sits alone on the centre line.
    double width(String text) => min(
      220.0,
      typeset(
        text,
        25,
        face(text, FilmFonts.italic),
        rtlText(text),
        accent,
      ).longestLine,
    );
    final shift = name == null || name.isEmpty
        ? -75.0
        : min(70.0, (width(name) - width('From Mariam')) / 2);
    if (shift == 0) {
      signatureFlower(e(.37, 2.35, elapsed));
    } else {
      place(shift, 0, 1, 0, () {
        signatureFlower(e(.37, 2.35, elapsed));
      });
    }
    if (!spec.closingFrame) return;
    double z = e(1.79, 3.11, elapsed);
    if (z > 0) {
      place(270, 911, z + .06 * sin(z * pi), 0, () {
        c.drawImageRect(
          logo,
          box(0, 0, 160, 160),
          box(-26, -26, 52, 52),
          Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = ColorFilter.mode(
              color(night ? gleam : 0x30665f),
              BlendMode.srcIn,
            ),
        );
        for (int j = 0; j < 2; j++) {
          place(0, 0, j == 0 ? 1 : -1, 0, () {
            line(36, 0, 74, 0, gold, .61);
            dot(80, 0, 1.7, gold);
          }, 1);
        }
      });
    }
  }

  /// The fold's colours across its width.
  List<int> get foldColors => night
      ? [sheet[2], sheet[0], blend(sheet[0], gleam, .24), sheet[0], sheet[2]]
      : [sheet[2], sheet[1], sheet[0], sheet[1], sheet[2]];

  void manuscript() {
    if (t < base) return;
    if (single) {
      final title = spec.title;
      write(
        title,
        270,
        479,
        35,
        414,
        face(title, FilmFonts.italic),
        accent,
        e(base, base + 1.42),
        rtl: rtlText(title),
      );
      verse();
      signature(t - timing.signature);
      return;
    }
    if (!silent && t < turn) {
      verse();
      return;
    }
    if (t >= message) {
      letter();
      return;
    }
    if (!silent && t < turn + flip) {
      final deep = deepVerse;
      final top = deep ? 416.0 : 449.0;
      final f = e(turn, turn + flip);
      final x = 29 + 482 * f, curl = sin(pi * f);
      final shear = .115 * curl;
      final start = x + 240 * shear;
      final reveal = Path()
        ..moveTo(start, top)
        ..lineTo(511, top)
        ..lineTo(511, 932)
        ..lineTo(x - 242 * shear, 932)
        ..close();
      mask(reveal, verse);
      if (curl > .0001) {
        group(() {
          c.translate(start, deep ? 419 : 453);
          c.skew(-shear, 0);
          c.scale(curl, deep ? 1.07 : 1);
          const fold =
              'M -1 0 Q 46 -7 98 17 C 67 177 56 300 76 455 Q 38 483 -1 476 Z';
          shade(d(fold), 11, 3, 10, .35);
          path(fold, grad(-1, 0, 95, 0, foldColors));
          path(fold, gold, .79);
          mask(d(fold), () {
            const arc =
                'M 7 0 L 7 480 M 12 0 L 12 480 M 51 0 C 70 158 41 305 56 476';
            path(arc, gold, .69, .82);
            for (int i = 0; i < 10; i++) {
              place(32, 25 + 47.0 * i, .93, 0, () {
                path(
                  'M 0 -26 C -7 -11 -24 -15 0 26 C 24 -15 7 -11 0 -26',
                  gold,
                  1,
                  .76,
                );
                path(
                  'M 0 -12 Q -9 -2 0 10 Q 9 -2 0 -12 M 0 -5 L 0 6',
                  gold,
                  .94,
                );
                dot(0, 14, 1.51, gold);
              });
            }
            path('M 90 16 C 58 177 49 300 69 455', gleam, 1);
          });
        });
      }
    }
  }
}
