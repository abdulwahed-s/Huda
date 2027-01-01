import 'wordings.dart';

enum WordingKind { quran, hadith, athar, custom }

enum Review { quran, hadeethEnc, draft }

class CardMeaning {
  const CardMeaning(this.text, this.review);
  final String text;
  final Review review;
}

class CardWording {
  const CardWording({
    required this.id,
    required this.arabic,
    required this.sourceLineAr,
    required this.sourceLineEn,
    required this.kind,
    required this.meanings,
    this.grading = '',
    this.quotedPartOf = false,
    this.pendingTranslation = false,
    this.supporting,
    this.about = const {},
  });

  final String id, arabic, sourceLineAr, sourceLineEn, grading;
  final WordingKind kind;
  final Map<String, CardMeaning> meanings;
  final bool quotedPartOf, pendingTranslation;
  final CardWording? supporting;

  /// Who said the words, and of whom or when, where they cannot be
  /// understood without it. It stands over the source, never in the words.
  final Map<String, String> about;

  String get cardId => id.substring(0, 2);
  String get passage => quotedPartOf ? '«$arabic»' : arabic;
  String attribution(String language) {
    final source = _source(language);
    final line = about.isEmpty ? null : about[language] ?? about['en'];
    return line == null ? source : '$line\n$source';
  }

  String _source(String language) => switch ((language, sourceLineEn)) {
    ('ar', _) => sourceLineAr,
    ('ur', 'al-Bukhari and Muslim') => 'صحیح بخاری اور صحیح مسلم',
    ('bn', 'al-Bukhari and Muslim') => 'সহিহ বুখারি ও সহিহ মুসলিম',
    ('ur', 'At-Tawbah 9:36') => 'سورۃ التوبہ 9:36',
    ('bn', 'At-Tawbah 9:36') => 'সুরা আত-তাওবা 9:36',
    _ => sourceLineEn,
  };
  String? meaning(String language) =>
      language == 'ar' ? null : meanings[language]?.text;

  static List<CardWording> available(String cardId) => [
    for (final entry in cardWordings)
      if (entry.cardId == cardId && !entry.pendingTranslation) entry,
  ];
}
