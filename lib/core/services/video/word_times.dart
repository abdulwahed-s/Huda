import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/presentation/widgets/share/video/engine/recited.dart'
    show SpokenAyah, WordTime;

import 'recitations.dart';
import 'video_audio.dart';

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
      return none;
    }
  }();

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

  final Map<String, dynamic> _reciters;

  final Map<String, Recitation> _whole;

  List<int>? _of(String reciter, VideoAyah a) =>
      ((_reciters[VideoReciter.recitation(reciter)]
                  as Map?)?['${a.surah}:${a.ayah}']
              as List<dynamic>?)
          ?.cast<int>();

  List<WordTime> _said(String reciter, VideoAyah a) {
    final said = _whole[VideoReciter.recitation(reciter)]?.words(a);
    if (said == null || said.isEmpty) return const [];
    final words = quran.getVerse(a.surah, a.ayah).split(' ').length;
    return said.last.$1 == words - 1 ? said : const [];
  }

  @visibleForTesting
  Iterable<String> get reciters => _reciters.keys;

  double? seconds(String reciter, VideoAyah ayah) {
    final v = _of(reciter, ayah);
    return v == null ? null : v.first / 100;
  }

  double? about(String reciter, VideoAyah ayah) {
    final said = _said(reciter, ayah);
    return said.isEmpty ? null : said.last.$3 + .6;
  }

  static const _basmalaFirst = {'ar.parhizgar', 'ar.ahmedajamy'};
  static bool _afterBasmala(String reciter, VideoAyah a) =>
      a.ayah == 1 &&
      a.surah != 1 &&
      a.surah != 9 &&
      _basmalaFirst.contains(VideoReciter.recitation(reciter));

  List<WordTime> words(String reciter, VideoAyah ayah, double seconds) {
    final v = _of(reciter, ayah);
    if (v == null) {
      final said = _said(reciter, ayah);
      if (said.isEmpty || _afterBasmala(reciter, ayah)) return const [];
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

  SpokenAyah spoken(String reciter, VideoAyah ayah, double seconds) =>
      SpokenAyah(
        ayah.ayah,
        quran.getVerse(ayah.surah, ayah.ayah),
        seconds,
        words(reciter, ayah, seconds),
      );
}
