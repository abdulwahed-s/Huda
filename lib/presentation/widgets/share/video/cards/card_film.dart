import 'dart:ui' as ui;

import '../../../../../core/quran/quran.dart' as quran;
import '../../../../../data/models/cards/card_wording.dart';
import '../engine/film.dart';
import 'approved_hints.dart';
import 'card_catalog.dart';
import 'card_stage.dart';
import 'card_world.dart';
import 'm6/m6.dart';
import 'm7/m7.dart';
import 'm9/m9.dart';

export 'card_stage.dart' show CardFilmSpec, CardReading, CardHints, VerseHint;
export 'card_world.dart';

/// An occasion card as a painted film: the world's opening, the recited
/// ayah (unless silent), the message, the signature and the Huda mark.
class CardFilm extends Film {
  CardFilm(this.spec) : _stage = _stageFor(spec);

  /// Builds a card film from the app's card data.
  ///
  /// [title] is the localised card title (`cardPresentation`), [language]
  /// the UI language code. [clips] are the measured lengths of the card's
  /// ayat in the user's reciter; null makes the silent film. [translation]
  /// is the ayah in the reader's language from their translation edition;
  /// it falls back to the catalogue's English. [reference] is the formatted
  /// reference line (for example `Al-Ahzab · 56`); by default it is built
  /// from the surah's localised name with Latin digits.
  factory CardFilm.card({
    required CardWording wording,
    required String title,
    required String language,
    List<double>? clips,
    String? translation,
    String? reference,
    String? signature,
    String? to,
    bool closingFrame = true,
  }) {
    final entry = cardCatalog[wording.cardId]!;
    final reading = clips == null
        ? null
        : CardReading(
            surah: entry.surah,
            firstAyah: entry.firstAyah,
            arabic: [
              for (int a = entry.firstAyah; a <= entry.lastAyah; a++)
                quran.getVerse(entry.surah, a),
            ],
            clips: clips,
            reference: reference ?? defaultReference(entry, language),
            translation: language == 'ar'
                ? null
                : (translation?.trim().isNotEmpty ?? false)
                ? translation!.trim()
                // The approved English is never filler for another
                // language: without a translation the ayah stands alone.
                : language == 'en'
                ? entry.english
                : null,
          );
    return CardFilm(
      CardFilmSpec(
        world: entry.world,
        cardId: entry.id,
        title: title,
        wording: wording.arabic,
        wordingIsQuran: wording.kind == WordingKind.quran,
        source: wording.attribution(language),
        // Rule 10 cards (their wording is the ayah) show the ayah alone.
        meaning: entry.reciteIsWording ? null : wording.meaning(language),
        signature: signature,
        // The approved tags are English; other languages pass their own
        // or get a blank tag.
        to: to ?? (language == 'en' ? null : ''),
        reading: reading,
        reciteIsWording: entry.reciteIsWording && reading != null,
        closingFrame: closingFrame,
        rtl: language == 'ar' || language == 'ur',
        hints: approvedHints(entry.id),
      ),
    );
  }

  /// `Surah · 5` or `Surah · 5–7`, Latin digits (never a `·` before
  /// Arabic-Indic digits).
  static String defaultReference(CardEntry entry, String language) {
    final name = quran.getSurahNameLocalized(entry.surah, language);
    final range = entry.firstAyah == entry.lastAyah
        ? '${entry.firstAyah}'
        : '${entry.firstAyah}–${entry.lastAyah}';
    return '$name · $range';
  }

  final CardFilmSpec spec;
  final CardStage _stage;

  static CardStage _stageFor(CardFilmSpec spec) => switch (spec.world.round) {
    CardRound.m6 => M6Stage(spec),
    CardRound.m7 => M7Stage(spec),
    CardRound.m9 => M9Stage(spec),
  };

  CardTiming get timing => _stage.timing;

  @override
  double get duration => _stage.duration;

  @override
  List<FilmAudioCue> get audio {
    final r = spec.reading;
    if (r == null) return const [];
    double at = _stage.audio;
    return [
      for (final (i, seconds) in r.clips.indexed)
        FilmAudioCue(
          surah: r.surah,
          ayah: r.firstAyah + i,
          at: (at += seconds) - seconds,
          seconds: seconds,
        ),
    ];
  }

  bool _prepared = false;
  double _quality = -1;

  /// Bakes the world's static layers at the resolution of [width].
  @override
  Future<void> prepare({int width = 1080}) async {
    final quality = width / 1080;
    if (_prepared && quality == _quality) return;
    _stage.disposeLayers();
    _stage.bakeQuality = quality;
    await _stage.loadAssets();
    await _stage.prepare();
    _prepared = true;
    _quality = quality;
  }

  @override
  void paint(ui.Canvas canvas, ui.Size size, double t) {
    assert(_prepared, 'prepare() first');
    _stage.paintFrame(canvas, size, t, _stage.paintFilm);
  }

  @override
  void dispose() => _stage.disposeLayers();
}
