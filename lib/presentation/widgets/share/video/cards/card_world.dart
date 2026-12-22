/// The fifteen painted card worlds, one per family of occasion cards.
enum CardWorld {
  /// M6: harbour mosque at dawn, from a presentation case.
  jumuah(CardRound.m6, 0, 'To my family'),

  /// M6: moonlit garden pool under a dark arcade.
  condolence(CardRound.m6, 1, null),

  /// M7: sunrise street through a lacquer sweet tin.
  eid(CardRound.m7, 0, 'To my family'),

  /// M7: dusk roofs through a brass lantern.
  ramadan(CardRound.m7, 1, 'To my family'),

  /// M7: the last ten nights, a lit prayer hall.
  qadr(CardRound.m7, 2, null),

  /// M7: rose pavilion and paired lamps behind embroidered silk.
  wedding(CardRound.m7, 3, 'To the newlyweds'),

  /// M7: a rose opening at dawn under a quilted cover.
  baby(CardRound.m7, 4, 'To the new parents'),

  /// M7: a spring after rain, behind a rolling blind.
  getWell(CardRound.m7, 5, null),

  /// M9: rooftop table at Maghrib; suhoor in the blue before dawn.
  iftar(CardRound.m9, 0, 'To my family'),

  /// M9: the plain at dawn from a rocky cleft.
  hajj(CardRound.m9, 1, null),

  /// M9: a moon garden through a paper volvelle.
  fasts(CardRound.m9, 2, null),

  /// M9: a winding road to a lit doorway, through a keyhole.
  journeys(CardRound.m9, 3, 'To you'),

  /// M9: an orchard in fruit from a woven basket.
  gratitude(CardRound.m9, 4, 'To you'),

  /// M9: a window at night lit by one wick.
  love(CardRound.m9, 5, null),

  /// M9: first light over a valley through a sliding gate.
  beginnings(CardRound.m9, 6, 'To you');

  const CardWorld(this.round, this.slot, this.defaultTo);

  /// The approved round the world was designed in, and its index there.
  final CardRound round;
  final int slot;

  /// The dedication on the opening's tag, when the opening has one.
  final String? defaultTo;
}

enum CardRound { m6, m7, m9 }

enum CardTone { joyful, quiet, devotional, tender }

class CardEntry {
  const CardEntry({
    required this.id,
    required this.world,
    required this.tone,
    required this.surah,
    required this.firstAyah,
    required this.lastAyah,
    required this.english,
    this.reciteIsWording = false,
  });
  final String id;
  final CardWorld world;
  final CardTone tone;
  final int surah, firstAyah, lastAyah;

  /// Rule 10: the card's wording is this ayah. A recited film recites it
  /// once and writes it as the message.
  final bool reciteIsWording;

  /// Offline English for the ayah, the fallback translation.
  final String english;

  int get ayahCount => lastAyah - firstAyah + 1;
}
