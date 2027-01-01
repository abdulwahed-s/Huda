import '../engine/film.dart';
import '../engine/sketch.dart';
import 'card_world.dart';

/// Which world is painted, and for which of its cards.
class CardFilmSpec {
  const CardFilmSpec({
    required this.world,
    required this.cardId,
    required this.title,
    required this.wording,
    required this.source,
  });

  /// Only the pieces of a world's picture, for another painting to draw with.
  const CardFilmSpec.pieces(this.world, this.cardId)
    : title = '',
      wording = 'ا',
      source = '';
  final CardWorld world;
  final String cardId;
  final String title, wording, source;
}

/// The pieces of a world's picture. The card paintings and Home's days are
/// put together from them: a change here shows in both.
abstract class CardStage extends FilmStage {
  CardStage(this.spec, FilmPalette palette) : super(palette);

  final CardFilmSpec spec;

  /// The world's index within its round.
  int get id => spec.world.slot;
}
