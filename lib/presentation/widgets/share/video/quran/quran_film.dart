import '../engine/film.dart';
import 'mushaf_source.dart';
import 'quran_look.dart';
import 'quran_page.dart';

export '../engine/recited.dart' show SpokenAyah, WordTime;
export 'mushaf_source.dart';
export 'quran_look.dart';
export 'quran_page.dart' show QuranWords;

/// Ayat recited in one of the looks: one ayah, up to a whole surah.
class QuranFilm extends SceneFilm implements SplittableFilm {
  QuranFilm(this.look, this.words, {this.mushaf})
    : super(look.page(words, mushaf));

  final QuranLook look;
  final QuranWords words;

  /// The printed pages, for the look that shows them.
  final MushafSource? mushaf;

  QuranScene get page => scene as QuranScene;

  /// The place is heard around the voice, never under it.
  @override
  FilmNature? get nature => switch (look.nature) {
    final sound? => FilmNature(sound, [
      (0, page.lead),
      (page.voiceEnd, duration),
    ]),
    null => null,
  };

  @override
  List<double> get ayahEnds => [for (final a in audio) a.end];

  @override
  List<FilmPart> planParts({double target = 60}) => planFilmParts(
    [for (final a in words.ayat) a.seconds],
    target: target,
    overhead: (_) => page.lead + page.tail,
  );

  /// Each part is a film of its own ayat, with their own reference.
  @override
  QuranFilm part(FilmPart part) =>
      QuranFilm(look, words.part(part.first, part.last), mushaf: mushaf);
}
