import '../engine/film.dart';
import '../engine/sketch.dart';
import 'card_world.dart';

class CardFilmSpec {
  const CardFilmSpec({
    required this.world,
    required this.cardId,
    required this.title,
    required this.wording,
    required this.source,
  });

  const CardFilmSpec.pieces(this.world, this.cardId)
    : title = '',
      wording = 'ا',
      source = '';
  final CardWorld world;
  final String cardId;
  final String title, wording, source;
}

abstract class CardStage extends FilmStage {
  CardStage(this.spec, FilmPalette palette) : super(palette);

  final CardFilmSpec spec;

  int get id => spec.world.slot;
}
