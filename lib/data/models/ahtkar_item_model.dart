class AthkarItem {
  final int id;
  final String titleAr;
  final String titleEn;
  final String audioUrl;
  final String textUrlAr;
  final String textUrlEn;

  final Map<String, String> translations;

  AthkarItem({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.audioUrl,
    required this.textUrlAr,
    required this.textUrlEn,
    this.translations = const {},
  });

  String displayTitle(String languageCode) {
    if (languageCode == 'ar') return titleAr;
    final translated = translations[languageCode];
    if (translated != null && translated.isNotEmpty) return translated;
    return titleEn.trim().isEmpty ? titleAr : titleEn;
  }
}
