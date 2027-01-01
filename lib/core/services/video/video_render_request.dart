import 'package:flutter/foundation.dart' show immutable;
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_catalog.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_film.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';

import 'video_audio.dart';
import 'word_times.dart';

export 'video_audio.dart' show VideoAyah, VideoReciter;

/// What a video is of. The names are saved with the videos people have made;
/// [loop] was the repeated ayah, which is not made any more.
enum VideoKind { card, recitation, mushaf, loop }

/// Output size. Both are 9:16 at 30 fps (owner decision 6).
enum VideoQuality {
  /// 1080 × 1920, the default.
  full(1080, 1920),

  /// 720 × 1280: about 2× faster to paint.
  fast(720, 1280);

  const VideoQuality(this.width, this.height);
  final int width, height;
  static const fps = 30;
}

/// Whether a long recitation is cut into parts at ayah ends (owner
/// decision 8), and about how long each part is: the user picks 30, 45,
/// 60 or 90 s. Only recitation and Mushaf films split.
@immutable
class VideoSplit {
  const VideoSplit._(this.seconds);

  /// Parts of about [seconds] each (the film plans them at ayah ends).
  const VideoSplit.every(int this.seconds) : assert(seconds > 0);

  static const off = VideoSplit._(null);
  static const about60 = VideoSplit.every(60);

  /// The lengths the Options sheet offers.
  static const choices = [30, 45, 60, 90];

  /// Null when the video is one file.
  final int? seconds;

  double? get target => seconds?.toDouble();

  @override
  bool operator ==(Object other) =>
      other is VideoSplit && other.seconds == seconds;

  @override
  int get hashCode => seconds.hashCode;

  @override
  String toString() => seconds == null ? 'VideoSplit.off' : 'VideoSplit($seconds s)';
}

/// What the film builder gets once the clips are measured.
class VideoFilmInputs {
  const VideoFilmInputs({
    required this.reciter,
    required this.seconds,
    this.times = WordTimes.none,
  });

  /// The reciter actually used (after the Alafasy fallback).
  final VideoReciter reciter;

  /// Measured clip lengths by `surah:ayah`. Empty for silent films.
  final Map<String, double> seconds;

  /// When each word is recited, where that is known.
  final WordTimes times;

  double of(int surah, int ayah) => seconds['$surah:$ayah'] ?? 0;

  /// The ayah as this reciter recites it.
  SpokenAyah spoken(VideoAyah ayah) =>
      times.spoken(reciter.id, ayah, of(ayah.surah, ayah.ayah));
}

typedef VideoFilmBuilder = Film Function(VideoFilmInputs inputs);

/// A video to render: what to recite, how to build the film from the
/// measured clips, and the output settings.
///
/// Use the typed factories ([VideoRenderRequest.card], [.quran]); the plain
/// constructor is for tests and new types.
class VideoRenderRequest {
  VideoRenderRequest({
    required this.kind,
    required this.title,
    required this.build,
    this.ayat = const [],
    this.quality = VideoQuality.full,
    this.split = VideoSplit.off,
    this.reciterId,
    this.reciterName,
    this.language = 'en',
    this.nature = false,
    this.painting,
    String? fileName,
    this.recipe,
  }) : fileName = _fileName(fileName ?? title);

  /// This request with [recipe]: the plain description the UI saves with
  /// the job so a job interrupted by a closed app can be made again.
  VideoRenderRequest withRecipe(Map<String, Object?> recipe) =>
      VideoRenderRequest(
        kind: kind,
        title: title,
        build: build,
        ayat: ayat,
        quality: quality,
        split: split,
        reciterId: reciterId,
        reciterName: reciterName,
        language: language,
        nature: nature,
        painting: painting,
        fileName: fileName,
        recipe: recipe,
      );

  /// An occasion card film. [recited] false makes the film without its ayah
  /// (no download). [title] is the localised card title; the rest are as in
  /// [CardFilm.card].
  factory VideoRenderRequest.card({
    required CardWording wording,
    required String title,
    required String language,
    CardGreeting? greeting,
    bool recited = true,
    bool nature = false,
    List<String>? translation,
    String? reference,
    String? signature,
    String? to,
    VideoQuality quality = VideoQuality.full,
    String? reciterId,
    String? reciterName,
    String? fileName,
  }) {
    final entry = cardCatalog[wording.cardId];
    if (entry == null) {
      throw ArgumentError.value(wording.cardId, 'wording', 'No card film');
    }
    final ayat = recited
        ? <VideoAyah>[
            for (var a = entry.firstAyah; a <= entry.lastAyah; a++)
              (surah: entry.surah, ayah: a),
          ]
        : const <VideoAyah>[];
    return VideoRenderRequest(
      kind: VideoKind.card,
      title: title,
      ayat: ayat,
      quality: quality,
      reciterId: reciterId,
      reciterName: reciterName,
      language: language,
      nature: nature,
      painting: wording.cardId,
      fileName: fileName,
      build: (inputs) => CardFilm.card(
        wording: wording,
        title: title,
        greeting: greeting,
        language: language,
        clips: recited
            ? [for (final a in ayat) inputs.of(a.surah, a.ayah)]
            : null,
        times: [for (final a in ayat) inputs.spoken(a).words],
        translation: translation,
        reference: reference,
        signature: signature,
        to: to,
      ),
    );
  }

  /// Ayat [first]–[last] of [surah] in [look]. [translations] are the
  /// reader's, by ayah; without all of them the ayat stand alone. [refer]
  /// names a range of them and [recitedBy] the reciter. The look of the
  /// printed page needs [mushaf], from `MushafSource.installed`.
  factory VideoRenderRequest.quran({
    required QuranLook look,
    required int surah,
    required int first,
    required int last,
    required String title,
    required String Function(int first, int last) refer,
    required String Function(String reciter) recitedBy,
    MushafSource? mushaf,
    String language = 'en',
    Map<int, String> translations = const {},
    bool nature = false,
    VideoQuality quality = VideoQuality.full,
    VideoSplit split = VideoSplit.off,
    String? reciterId,
    String? reciterName,
    String? fileName,
  }) {
    final ayat = [for (var a = first; a <= last; a++) (surah: surah, ayah: a)];
    return VideoRenderRequest(
      kind: look.mushaf ? VideoKind.mushaf : VideoKind.recitation,
      title: title,
      ayat: ayat,
      quality: quality,
      split: split,
      reciterId: reciterId,
      reciterName: reciterName,
      language: language,
      nature: nature,
      painting: look.name,
      fileName: fileName,
      build: (inputs) => QuranFilm(
        look,
        QuranWords(
          language: language,
          surah: surah,
          ayat: [for (final a in ayat) inputs.spoken(a)],
          refer: refer,
          recitedBy: recitedBy(inputs.reciter.name),
          translation: ayat.every((a) => translations.containsKey(a.ayah))
              ? [for (final a in ayat) translations[a.ayah]!]
              : const [],
        ),
        mushaf: mushaf,
      ),
    );
  }

  final VideoKind kind;

  /// Shown in the progress and done notifications (for example
  /// `Al-Baqarah 255–257` or the card title).
  final String title;

  /// Ayat to recite, in order. Empty for silent films.
  final List<VideoAyah> ayat;

  /// Builds the film once clips are measured. Called on the main isolate.
  final VideoFilmBuilder build;

  final VideoQuality quality;
  final VideoSplit split;

  /// The user's chosen reciter (edition id and display name), resolved
  /// with [VideoReciter.resolve] (Alafasy when it has no per-ayah audio).
  final String? reciterId, reciterName;

  /// The UI language (Alafasy's name script on fallback).
  final String language;

  /// The sound of the film's place is heard where no one recites.
  final bool nature;

  /// Which painting it is, for telling how long it takes: some take several
  /// times as long as others.
  final String? painting;

  /// Output file base name, without extension; parts add ` (1 of 3)`.
  final String fileName;

  /// JSON-safe description of what to make (see [withRecipe]); kept with
  /// the job record. Null for requests made without one (tests).
  final Map<String, Object?>? recipe;

  bool get silent => ayat.isEmpty;

  /// Only recitation and Mushaf films split, and only when asked.
  bool get splits =>
      split != VideoSplit.off &&
      (kind == VideoKind.recitation || kind == VideoKind.mushaf);

  static String _fileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final name = cleaned.isEmpty ? 'Huda video' : cleaned;
    return name.length > 80 ? name.substring(0, 80).trim() : name;
  }
}
