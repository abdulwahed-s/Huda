import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/quran/quran_display.dart';

abstract final class TreeVerse {
  static const surah = 14, ayah = 24;

  static String get arabic => quranDisplay(quran.getVerse(surah, ayah), hafsFamily);

  static (String text, String edition)? meaning(String language) => _meanings[language];

  static const _meanings = {
    'en': ('Have you not considered how Allah presents an example, [making] a good word like a good tree, whose root is firmly fixed and its branches [high] in the sky?', 'Saheeh International'),
    'tr': ('Görmedin mi Allah nasıl bir misal getirdi: Güzel bir sözü, kökü (yerde) sabit, dalları gökte olan güzel bir ağaca (benzetti).', 'Diyanet Vakfı'),
    'fr': ("N'as-tu pas vu comment Allah propose en parabole une bonne parole pareille à un bel arbre dont la racine est ferme et la ramure s'élançant dans le ciel?", 'Muhammad Hamidullah'),
    'de': ('Siehst du nicht, wie Allah ein Gleichnis von einem guten Wort geprägt hat? (Es ist) wie ein guter Baum, dessen Wurzeln fest sitzen und dessen Zweige in den Himmel (reichen).', 'Bubenheim & Elyas'),
    'es': ('¿No has visto cómo ha propuesto Alá como símil una buena palabra, semejante a un árbol bueno, de raíz firme y copa que se eleva en el aire,', 'Julio Cortes'),
    'ur': ('کیا تم نے نہیں دیکھا کہ خدا نے پاک بات کی کیسی مثال بیان فرمائی ہے (وہ ایسی ہے) جیسے پاکیزہ درخت جس کی جڑ مضبوط (یعنی زمین کو پکڑے ہوئے) ہو اور شاخیں آسمان میں', 'Fateh Muhammad Jalandhry'),
    'ru': ('Разве ты не видишь, как Аллах приводит притчи? Прекрасное слово подобно прекрасному дереву, корни которого прочны, а ветви восходят к небу.', 'Elmir Kuliev'),
    'ms': ('Tidakkah engkau melihat (wahai Muhammad) bagaimana Allah mengemukakan satu perbandingan, iaitu: kalimah yang baik adalah sebagai sebatang pohon yang baik, yang pangkalnya (akar tunjangnya) tetap teguh, dan cabang pucuknya menjulang ke langit.', 'Abdullah Muhammad Basmeih'),
    'bn': ('তুমি কি লক্ষ্য কর না, আল্লাহ তা’আলা কেমন উপমা বর্ণনা করেছেনঃ পবিত্র বাক্য হলো পবিত্র বৃক্ষের মত। তার শিকড় মজবুত এবং শাখা আকাশে উত্থিত।', 'Muhiuddin Khan'),
  };
}
