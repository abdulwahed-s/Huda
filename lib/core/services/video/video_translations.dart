import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/cache/quran_content_store.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/data/api/translation_services.dart';
import 'package:huda/data/models/tafsir_model.dart';
import 'package:huda/data/repository/translation_repository.dart';

class VideoTranslation {
  const VideoTranslation(this.texts, {this.name, this.identifier});

  final Map<int, String> texts;

  final String? name;
  final String? identifier;

  bool covers(int first, int last) {
    for (var a = first; a <= last; a++) {
      if ((texts[a]?.trim() ?? '').isEmpty) return false;
    }
    return true;
  }
}

abstract final class VideoTranslations {
  static const listKey = 'translation_list';

  static Duration timeout = const Duration(seconds: 8);

  @visibleForTesting
  static void forget() => _fetched.clear();

  static Future<TafsirModel> Function(String id, int surah) fetch = (id, surah) =>
      TranslationRepository(
        translationServices: TranslationServices(),
      ).getSurahTranslation(id, surah);

  static final _fetched = <(int, String), VideoTranslation>{};
  static const _keep = 4;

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

  static final _brokenCode = RegExp(r'\?(2?)([45]\d\d);');
  static String _mended(Match m) =>
      '${m[1]!.isEmpty ? '' : ' '}'
      '${String.fromCharCode(2000 + int.parse(m[2]!))}';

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
