import '../../../../../core/quran/quran.dart' as quran;
import '../engine/ink.dart' show arabicNumber;

/// One ayah of a Quran film.
class QuranVerse {
  const QuranVerse({
    required this.ayah,
    required this.arabic,
    required this.seconds,
    this.translation,
  });
  final int ayah;

  /// Uthmani text (`quran_text.dart`), without the end mark.
  final String arabic;

  /// The ayah in the reader's language, or null (Arabic UI, or none).
  final String? translation;

  /// The measured length of the ayah's recording. Silent loops use their
  /// own clock and ignore it.
  final double seconds;
}

/// A consecutive run of ayat of one surah: one ayah up to a whole surah.
class QuranPassage {
  QuranPassage({required this.surah, required this.title, required this.verses})
    : assert(verses.isNotEmpty);
  final int surah;

  /// The surah's name as shown (for example `Al-Baqarah`).
  final String title;
  final List<QuranVerse> verses;

  /// Ayat [first]–[last] of [surah] from the bundled Uthmani text, with
  /// the reader's [translations] (by ayah; missing ones are left out) and
  /// each ayah's recording length in [seconds] (by ayah; 0 when silent).
  factory QuranPassage.of(
    int surah,
    int first,
    int last, {
    String language = 'en',
    Map<int, String> translations = const {},
    Map<int, double> seconds = const {},
  }) => QuranPassage(
    surah: surah,
    title: quran.getSurahNameLocalized(surah, language),
    verses: [
      for (int a = first; a <= last; a++)
        QuranVerse(
          ayah: a,
          arabic: quran.getVerse(surah, a),
          translation: language == 'ar' ? null : translations[a],
          seconds: seconds[a] ?? 0,
        ),
    ],
  );

  int get first => verses.first.ayah;
  int get last => verses.last.ayah;

  QuranPassage slice(int from, int to) => QuranPassage(
    surah: surah,
    title: title,
    verses: verses.sublist(from, to + 1),
  );
}

/// The film's own words, in the reader's language. Subclass for l10n; the
/// defaults are the approved English. Never put `·` before Arabic-Indic
/// digits: localised digits should use a plain space separator.
class QuranFilmLabels {
  const QuranFilmLabels({
    this.reciter = 'Mishary Alafasy',
    this.surahNames = const {},
    this.language = 'en',
  });

  /// Arabic gets Arabic defaults (Arabic-Indic digits, no `·`); every other
  /// language gets English until the app's strings are passed in.
  final String language;
  bool get _ar => language == 'ar';
  String _n(int n) => _ar ? arabicNumber(n) : '$n';

  /// The reciter's display name for the closing frame.
  final String reciter;

  /// Surah names for the Mushaf banners, by number.
  final Map<int, String> surahNames;

  String surahName(int surah) =>
      surahNames[surah] ?? quran.getSurahNameLocalized(surah, language);

  String get recitedBy => _ar ? 'بصوت القارئ' : 'Recited by';

  /// `Ayah 255` or `Ayat 1–4`.
  String range(int first, int last) => first == last
      ? (_ar ? 'الآية ${_n(first)}' : 'Ayah $first')
      : (_ar ? 'الآيات ${_n(first)}–${_n(last)}' : 'Ayat $first–$last');

  /// `Al-Baqarah · 255` or `Al-Ikhlas · 1–4`; Arabic separates with a
  /// space, never a `·` before Arabic-Indic digits.
  String reference(String title, int first, [int? last]) {
    final span = last == null || last == first
        ? _n(first)
        : '${_n(first)}–${_n(last)}';
    return _ar ? '$title $span' : '$title · $span';
  }

  /// The printed page's number band.
  String page(int page) => _ar ? 'صفحة ${_n(page)}' : 'Page $page';

  /// `Part 2 of 3`, under the range on a split film's closing frame.
  String part(int index, int count) => _ar
      ? 'الجزء ${_n(index + 1)} من ${_n(count)}'
      : 'Part ${index + 1} of $count';
}
