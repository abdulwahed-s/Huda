import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/class/dio_errors.dart';
import 'package:huda/data/api/athkar_services.dart';
import 'package:huda/data/models/ahtkar_item_model.dart';
import 'package:huda/data/models/athkar_detail_model.dart';

class AthkarRepository {
  final AthkarService service;

  AthkarRepository(this.service);

  Future<List<AthkarItem>> getAthkarList() async {
    try {
      final arData = await service.getArabicAthkar();
      final enData = await service.getEnglishAthkar();
      final titles = await _translatedTitles();

      final arList = List<Map<String, dynamic>>.from(arData["العربية"]);
      final enList = List<Map<String, dynamic>>.from(enData["English"]);

      final items = arList.map((arItem) {
        final matchingEn = enList.firstWhere(
          (enItem) => enItem["ID"] == arItem["ID"],
          orElse: () => {},
        );

        return AthkarItem(
          id: arItem["ID"],
          titleAr: arItem["TITLE"],
          titleEn: matchingEn["TITLE"] ?? '',
          audioUrl: arItem["AUDIO_URL"],
          textUrlAr: arItem["TEXT"],
          textUrlEn: matchingEn["TEXT"] ?? '',
          translations: titles['${arItem["ID"]}'] ?? const {},
        );
      });

      return [
        for (final item in items)
          if (item.id == _morningEveningChapterId) ...[
            _splitChapter(item, morningChapterId),
            _splitChapter(item, eveningChapterId),
          ] else
            item,
      ];
    } on DioException catch (e) {
      throw Exception(getDioErrorMessage(e));
    }
  }

  /// hisnmuslim.com serves morning and evening adhkar as one chapter,
  /// written for the morning with «وإذا أمسى قال» notes. The app lists it
  /// as two chapters under these ids. The bundled split follows the
  /// chapter's own notes.
  static const morningChapterId = 271;
  static const eveningChapterId = 272;
  static const _morningEveningChapterId = 27;

  static const _splitTitles = {
    morningChapterId: {
      'ar': 'أذكار الصباح',
      'en': 'Words of remembrance for the morning',
      'tr': 'Sabah zikirleri',
      'fr': 'Évocations du matin',
      'es': 'Recuerdos de la mañana',
      'de': 'Gedenken am Morgen',
      'ru': 'Утренние поминания',
      'ur': 'صبح کے اذکار',
      'ms': 'Zikir pagi',
      'bn': 'সকালের জিকির',
    },
    eveningChapterId: {
      'ar': 'أذكار المساء',
      'en': 'Words of remembrance for the evening',
      'tr': 'Akşam zikirleri',
      'fr': 'Évocations du soir',
      'es': 'Recuerdos de la tarde',
      'de': 'Gedenken am Abend',
      'ru': 'Вечерние поминания',
      'ur': 'شام کے اذکار',
      'ms': 'Zikir petang',
      'bn': 'সন্ধ্যার জিকির',
    },
  };

  /// The morning or evening chapter, for pages opened without the list
  /// (reminder taps).
  static AthkarItem splitChapter(int id) {
    final titles = _splitTitles[id]!;
    return AthkarItem(
      id: id,
      titleAr: titles['ar']!,
      titleEn: titles['en']!,
      audioUrl: '',
      textUrlAr: '',
      textUrlEn: '',
      translations: titles,
    );
  }

  static AthkarItem _splitChapter(AthkarItem source, int id) {
    final chapter = splitChapter(id);
    return AthkarItem(
      id: id,
      titleAr: chapter.titleAr,
      titleEn: chapter.titleEn,
      audioUrl: source.audioUrl,
      textUrlAr: source.textUrlAr,
      textUrlEn: source.textUrlEn,
      translations: chapter.translations,
    );
  }

  static Map<String, dynamic>? _split;

  static Future<Map<String, dynamic>> _morningEveningSplit() async => _split ??=
      jsonDecode(
            await rootBundle.loadString(
              'assets/json/athkar_morning_evening.json',
            ),
          )
          as Map<String, dynamic>;

  /// The morning or evening half of the combined chapter. Variant adhkar
  /// take the matching wording. Evening variants drop their audio, which
  /// recites the morning wording.
  static Future<List<AthkarDetailModel>> _morningOrEvening(
    List<AthkarDetailModel> combined, {
    required bool evening,
  }) async {
    final split = await _morningEveningSplit();
    final skip = {
      for (final id in split[evening ? 'morningOnly' : 'eveningOnly'] as List)
        id as int,
    };
    final variants = split[evening ? 'evening' : 'morning'] as Map;
    return [
      for (final dhikr in combined)
        if (!skip.contains(dhikr.id))
          switch (variants['${dhikr.id}']) {
            final Map variant => AthkarDetailModel(
              id: dhikr.id,
              arabicText: variant['ar'] as String,
              translatedText: variant['en'] as String,
              repeat: dhikr.repeat,
              audio: evening ? null : dhikr.audio,
            ),
            _ => dhikr,
          },
    ];
  }

  static Map<String, Map<String, String>>? _titles;

  /// Bundled chapter titles for app languages other than Arabic and English.
  static Future<Map<String, Map<String, String>>> _translatedTitles() async {
    final cached = _titles;
    if (cached != null) return cached;
    final raw =
        jsonDecode(await rootBundle.loadString('assets/json/athkar_titles.json'))
            as Map<String, dynamic>;
    return _titles = raw.map(
      (id, names) =>
          MapEntry(id, Map<String, String>.from(names as Map<String, dynamic>)),
    );
  }

  Future<AthkarCategory> getAthkarDetail(String id) async {
    final half = int.tryParse(id);
    if (half == morningChapterId || half == eveningChapterId) {
      final combined = await getAthkarDetail('$_morningEveningChapterId');
      return AthkarCategory(
        title: combined.title,
        details: await _morningOrEvening(
          combined.details,
          evening: half == eveningChapterId,
        ),
      );
    }
    try {
      final response = await service.getAthkarDetail(id);

      final entry = response.entries.first;

      final String title = entry.key;
      final List<dynamic> values = entry.value;

      final details =
          values.map((item) => AthkarDetailModel.fromJson(item)).toList();

      return AthkarCategory(title: title, details: details);
    } on DioException catch (e) {
      throw Exception(getDioErrorMessage(e));
    }
  }
}
