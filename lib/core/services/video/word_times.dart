import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/presentation/widgets/share/video/engine/recited.dart'
    show SpokenAyah, WordTime;

import 'recitations.dart';
import 'video_audio.dart';

/// When each word of an ayah is recited, by reciter.
///
/// `assets/json/card_recitations.json` holds the ayat of the occasion cards
/// (built and checked against every recording by
/// `local/tools/video/timings/`); every other ayah comes from [Recitations].
/// Times: quran-align by Collin Fair and QuranLab, CC BY 4.0.
class WordTimes {
  const WordTimes._(this._reciters, [this._whole = const {}]);

  factory WordTimes.read(String json) => WordTimes._(
    (jsonDecode(json) as Map)['reciters'] as Map<String, dynamic>,
  );

  static const none = WordTimes._({});
  static const asset = 'assets/json/card_recitations.json';
  static Future<WordTimes>? _loaded;

  static Future<WordTimes> load() => _loaded ??= () async {
    try {
      return WordTimes.read(await rootBundle.loadString(asset, cache: false));
    } catch (_) {
      // The whole ayah is lit instead of its words.
      return none;
    }
  }();

  /// With the whole recitation of [reciter] when one of [ayat] isn't a
  /// card's. Never throws: an ayah without its times is lit as a whole.
  static Future<WordTimes> of(String reciter, Iterable<VideoAyah> ayat) async {
    final cards = await load();
    if (ayat.every((a) => cards._of(reciter, a) != null)) return cards;
    final id = VideoReciter.recitation(reciter);
    final whole = await Recitations.of(id);
    return whole == null ? cards : cards.withWhole(id, whole);
  }

  @visibleForTesting
  WordTimes withWhole(String id, Recitation whole) =>
      WordTimes._(_reciters, {id: whole});

  /// Reciter → `surah:ayah` → hundredths of a second: the recording's
  /// length, then for each word the pause before it and its own length. `-n`
  /// says that the reciter first goes back to word n.
  final Map<String, dynamic> _reciters;

  /// Whole recitations, by reciter.
  final Map<String, Recitation> _whole;

  List<int>? _of(String reciter, VideoAyah a) =>
      // `ar.alafasy-2` is the same recitation at another bitrate.
      ((_reciters[VideoReciter.recitation(reciter)]
                  as Map?)?['${a.surah}:${a.ayah}']
              as List<dynamic>?)
          ?.cast<int>();

  /// From a whole recitation, which wasn't compared with the recording.
  List<WordTime> _said(String reciter, VideoAyah a) {
    final said = _whole[VideoReciter.recitation(reciter)]?.words(a);
    if (said == null || said.isEmpty) return const [];
    final words = quran.getVerse(a.surah, a.ayah).split(' ').length;
    return said.last.$1 == words - 1 ? said : const [];
  }

  @visibleForTesting
  Iterable<String> get reciters => _reciters.keys;

  /// The length of the recording, known without downloading it.
  double? seconds(String reciter, VideoAyah ayah) {
    final v = _of(reciter, ayah);
    return v == null ? null : v.first / 100;
  }

  /// About how long the recording is, for as long as it isn't here.
  double? about(String reciter, VideoAyah ayah) {
    final said = _said(reciter, ayah);
    return said.isEmpty ? null : said.last.$3 + .6;
  }

  /// They begin a surah with the basmala, inside the recording of its first
  /// ayah, and the whole recitations take it for the ayah's own words. The
  /// cards' first ayat are measured without it.
  static const _basmalaFirst = {'ar.parhizgar', 'ar.ahmedajamy'};
  static bool _afterBasmala(String reciter, VideoAyah a) =>
      a.ayah == 1 &&
      a.surah != 1 &&
      a.surah != 9 &&
      _basmalaFirst.contains(VideoReciter.recitation(reciter));

  /// The words of the ayah as they are recited. Empty when their times aren't
  /// known, or when a recording of [seconds] isn't the one they belong to.
  List<WordTime> words(String reciter, VideoAyah ayah, double seconds) {
    final v = _of(reciter, ayah);
    if (v == null) {
      final said = _said(reciter, ayah);
      if (said.isEmpty || _afterBasmala(reciter, ayah)) return const [];
      // After the last word a recording goes on for a moment.
      final rest = seconds - said.last.$3;
      if (rest < -.15 || rest > 8) return const [];
      return [
        for (final (word, from, to) in said) (word, from, min(to, seconds)),
      ];
    }
    if ((seconds - v.first / 100).abs() > .12) return const [];
    final out = <WordTime>[];
    int at = 0, word = 0;
    for (int i = 1; i < v.length; i += 2) {
      if (v[i] < 0) word = -v[i++] - 1;
      final from = at + v[i];
      at = from + v[i + 1];
      out.add((word++, from / 100, at / 100));
    }
    return out;
  }

  /// The ayah as it is recited in a recording of [seconds].
  SpokenAyah spoken(String reciter, VideoAyah ayah, double seconds) =>
      SpokenAyah(
        ayah.ayah,
        quran.getVerse(ayah.surah, ayah.ayah),
        seconds,
        words(reciter, ayah, seconds),
      );
}
