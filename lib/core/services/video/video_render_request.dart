import 'package:flutter/foundation.dart' show immutable;
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_catalog.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_film.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';

import 'video_audio.dart';
import 'word_times.dart';

export 'video_audio.dart' show VideoAyah, VideoReciter;

enum VideoKind { card, recitation, mushaf, loop }

enum VideoQuality {
  full(1080, 1920),

  fast(720, 1280);

  const VideoQuality(this.width, this.height);
  final int width, height;
  static const fps = 30;
}

@immutable
class VideoSplit {
  const VideoSplit._(this.seconds);

  const VideoSplit.every(int this.seconds) : assert(seconds > 0);

  static const off = VideoSplit._(null);
  static const about60 = VideoSplit.every(60);

  static const choices = [30, 45, 60, 90];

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

class VideoFilmInputs {
  const VideoFilmInputs({
    required this.reciter,
    required this.seconds,
    this.times = WordTimes.none,
  });

  final VideoReciter reciter;

  final Map<String, double> seconds;

  final WordTimes times;

  double of(int surah, int ayah) => seconds['$surah:$ayah'] ?? 0;

  SpokenAyah spoken(VideoAyah ayah) =>
      times.spoken(reciter.id, ayah, of(ayah.surah, ayah.ayah));
}

typedef VideoFilmBuilder = Film Function(VideoFilmInputs inputs);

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

  final String title;

  final List<VideoAyah> ayat;

  final VideoFilmBuilder build;

  final VideoQuality quality;
  final VideoSplit split;

  final String? reciterId, reciterName;

  final String language;

  final bool nature;

  final String? painting;

  final String fileName;

  final Map<String, Object?>? recipe;

  bool get silent => ayat.isEmpty;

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
