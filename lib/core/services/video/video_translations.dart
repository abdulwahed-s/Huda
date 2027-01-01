import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/cache/quran_content_store.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/data/api/translation_services.dart';
import 'package:huda/data/models/tafsir_model.dart';
import 'package:huda/data/repository/translation_repository.dart';

/// A surah's translation, as the Quran reader gets it.
class VideoTranslation {
  const VideoTranslation(this.texts, {this.name, this.identifier});

  /// By ayah number.
  final Map<int, String> texts;

  /// The edition's name (for example `Saheeh International`).
  final String? name;
  final String? identifier;

  bool covers(int first, int last) {
    for (var a = first; a <= last; a++) {
      if ((texts[a]?.trim() ?? '').isEmpty) return false;
    }
    return true;
  }
}

/// Translations for films, from the same source as the Quran reader: the
/// reader's translation editions (alquran.cloud), read first from what the
/// reader saved on the device (`QuranContentStore`), then fetched the way
/// the reader fetches a surah it doesn't have.
///
/// Only an edition in the reader's [language] is used, so a film never
/// carries another language's text as filler. Arabic has no meaning line.
/// When nothing is available (offline, no edition in the language), the
/// caller renders the Arabic alone, which the films lay out for.
abstract final class VideoTranslations {
  /// The reader's cached list of translation editions (`TranslationCubit`).
  static const listKey = 'translation_list';

  /// How long a fetch may take before the film goes without it.
  static Duration timeout = const Duration(seconds: 8);

  @visibleForTesting
  static void forget() => _fetched.clear();

  /// Test seam: the surah fetch (identifier, surah) → the API's JSON model.
  static Future<TafsirModel> Function(String id, int surah) fetch = (id, surah) =>
      TranslationRepository(
        translationServices: TranslationServices(),
      ).getSurahTranslation(id, surah);

  /// The surahs fetched last, by surah and edition: the ayah picker searches
  /// what the film already shows, and the studio doesn't ask twice.
  static final _fetched = <(int, String), VideoTranslation>{};
  static const _keep = 4;

  /// [surah] in [language], or null. Without [online] only what is already
  /// here is used: saved by the reader or fetched since Huda opened. [prefer] (the reader's open edition)
  /// is tried first when it is in [language].
  static Future<VideoTranslation?> surah(
    int surah,
    String language, {
    String? prefer,
    bool online = true,
  }) async {
    if (language == 'ar') return null;
    final editions = _editions(language);
    final ids = [
      if (prefer != null && editions.any((e) => e.$1 == prefer)) prefer,
      for (final e in editions)
        if (e.$1 != prefer) e.$1,
    ];
    String? nameOf(String id) =>
        editions.where((e) => e.$1 == id).firstOrNull?.$2;
    // What the reader saved first: no network, no waiting.
    if (getIt.isRegistered<QuranContentStore>()) {
      final store = getIt<QuranContentStore>();
      for (final id in ids) {
        try {
          final stored = await store.readSurah(
            QuranContentKind.translation,
            id,
            surah,
          );
          if (stored == null) continue;
          final texts = numbered(TafsirModel.fromJson(stored.response), surah);
          if (texts.isNotEmpty) {
            return VideoTranslation(texts, name: nameOf(id), identifier: id);
          }
        } catch (_) {
          continue;
        }
      }
    }
    for (final id in online ? ids.take(1) : ids) {
      if (_fetched[(surah, id)] case final kept?) return kept;
    }
    if (!online || ids.isEmpty) return null;
    try {
      final model = await fetch(ids.first, surah).timeout(timeout);
      final texts = numbered(model, surah);
      if (texts.isEmpty) return null;
      if (_fetched.length >= _keep) _fetched.remove(_fetched.keys.first);
      return _fetched[(surah, ids.first)] = VideoTranslation(
        texts,
        name: nameOf(ids.first) ?? model.data?.edition?.englishName,
        identifier: ids.first,
      );
    } catch (_) {
      return null;
    }
  }

  /// Translation editions in [language] from the reader's cached list:
  /// (identifier, name).
  static List<(String, String?)> _editions(String language) {
    try {
      final raw = CacheHelper.sharedPreferences.getString(listKey);
      if (raw == null) return const [];
      final data = (jsonDecode(raw) as Map)['data'];
      if (data is! List) return const [];
      return [
        for (final e in data)
          if (e is Map &&
              e['language'] == language &&
              e['identifier'] is String &&
              (e['format'] == null || e['format'] == 'text'))
            (
              e['identifier'] as String,
              ((e['englishName'] as String?)?.trim().isNotEmpty ?? false)
                  ? e['englishName'] as String
                  : e['name'] as String?,
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The Bangla edition lost the start of some character codes before it got
  /// to the API: `সামর্থ?2470;াও` was `সামর্থ &#2470;াও`, `প্রজ্জ?482;িত` was
  /// `প্রজ্জ&#2482;িত`.
  static final _brokenCode = RegExp(r'\?(2?)([45]\d\d);');
  static String _mended(Match m) =>
      '${m[1]!.isEmpty ? '' : ' '}'
      '${String.fromCharCode(2000 + int.parse(m[2]!))}';

  /// The ayat of [surah] in [model], by number (positional when the API
  /// leaves numbers out), as the reader reads them.
  static Map<int, String> numbered(TafsirModel? model, int surah) {
    final chapters = model?.data?.surahs ?? const <Surahs>[];
    final chapter = chapters.where((s) => s.number == surah).firstOrNull ??
        (chapters.length == 1 && chapters.single.number == null
            ? chapters.single
            : null);
    final verses = chapter?.ayahs ?? const <Ayahs>[];
    final positional = !verses.any((v) => v.numberInSurah != null);
    final values = <int, String>{};
    for (final (i, verse) in verses.indexed) {
      final number = positional ? i + 1 : verse.numberInSurah;
      final text = verse.text?.trim().replaceAllMapped(_brokenCode, _mended);
      if (number != null && text != null && text.isNotEmpty) {
        values[number] = text;
      }
    }
    return values;
  }
}
