import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/quran/quran_display.dart';

/// Ibrahim 14:24, the ayah the tree stands for: a good word is like a good
/// tree.
abstract final class TreeVerse {
  static const surah = 14, ayah = 24;

  static String get arabic => quranDisplay(quran.getVerse(surah, ayah), hafsFamily);

  /// Its meaning with the edition's name, word for word from the editions
  /// Home's ayah uses, so it is there offline (alquran.cloud, 14:24). The
  /// Turkish is Diyanet Vakfı's: Diyanet İşleri joins this ayah with the
  /// next one. Arabic has none.
  static (String text, String edition)? meaning(String language) => _meanings[language];

  static const _meanings = {
    // en.sahih
    'en': ('Have you not considered how Allah presents an example, [making] a good word like a good tree, whose root is firmly fixed and its branches [high] in the sky?', 'Saheeh International'),
    // tr.vakfi
    'tr': ('Görmedin mi Allah nasıl bir misal getirdi: Güzel bir sözü, kökü (yerde) sabit, dalları gökte olan güzel bir ağaca (benzetti).', 'Diyanet Vakfı'),
    // fr.hamidullah
    'fr': ("N'as-tu pas vu comment Allah propose en parabole une bonne parole pareille à un bel arbre dont la racine est ferme et la ramure s'élançant dans le ciel?", 'Muhammad Hamidullah'),
    // de.bubenheim
    'de': ('Siehst du nicht, wie Allah ein Gleichnis von einem guten Wort geprägt hat? (Es ist) wie ein guter Baum, dessen Wurzeln fest sitzen und dessen Zweige in den Himmel (reichen).', 'Bubenheim & Elyas'),
    // es.cortes
    'es': ('¿No has visto cómo ha propuesto Alá como símil una buena palabra, semejante a un árbol bueno, de raíz firme y copa que se eleva en el aire,', 'Julio Cortes'),
    // ur.jalandhry
    'ur': ('کیا تم نے نہیں دیکھا کہ خدا نے پاک بات کی کیسی مثال بیان فرمائی ہے (وہ ایسی ہے) جیسے پاکیزہ درخت جس کی جڑ مضبوط (یعنی زمین کو پکڑے ہوئے) ہو اور شاخیں آسمان میں', 'Fateh Muhammad Jalandhry'),
    // ru.kuliev
    'ru': ('Разве ты не видишь, как Аллах приводит притчи? Прекрасное слово подобно прекрасному дереву, корни которого прочны, а ветви восходят к небу.', 'Elmir Kuliev'),
    // ms.basmeih
    'ms': ('Tidakkah engkau melihat (wahai Muhammad) bagaimana Allah mengemukakan satu perbandingan, iaitu: kalimah yang baik adalah sebagai sebatang pohon yang baik, yang pangkalnya (akar tunjangnya) tetap teguh, dan cabang pucuknya menjulang ke langit.', 'Abdullah Muhammad Basmeih'),
    // bn.bengali
    'bn': ('তুমি কি লক্ষ্য কর না, আল্লাহ তা’আলা কেমন উপমা বর্ণনা করেছেনঃ পবিত্র বাক্য হলো পবিত্র বৃক্ষের মত। তার শিকড় মজবুত এবং শাখা আকাশে উত্থিত।', 'Muhiuddin Khan'),
  };
}
