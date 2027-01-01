/// The paintings of the occasion cards: one for each family of the first
/// cards, and one for each card from 44 on.
enum CardWorld {
  /// Harbour mosque at dawn.
  jumuah(0),

  /// Moonlit garden pool under a dark arcade.
  condolence(1),

  /// Sunrise over a festive street.
  eid(0),

  /// Dusk roofs and a brass lantern.
  ramadan(1),

  /// The last ten nights, a lit prayer hall.
  qadr(2),

  /// Rose pavilion and paired lamps.
  wedding(3),

  /// A rose opening at dawn.
  baby(4),

  /// A spring after rain.
  getWell(5),

  /// Rooftop table at Maghrib; suhoor in the blue before dawn.
  iftar(0),

  /// The plain at dawn from a rocky cleft.
  hajj(1),

  /// A moon garden.
  fasts(2),

  /// Someone comes home: a lit doorway at the end of the road.
  journeys(3),

  /// The road into the mountains.
  travel,

  /// An orchard in fruit.
  gratitude(4),

  /// A window at night lit by one wick.
  love(5),

  /// First light over a valley.
  beginnings(6),

  /// A kite over the hills and a small one that follows it.
  kite,

  /// Garden beds that the water reaches one after the other.
  beds,

  /// A quiet mosque with coloured light on its rug.
  room,

  /// An old carved door that opens onto a garden.
  door,

  /// One lit house at night and the road to a far town.
  litHouse,

  /// A dark sea that calms under the rising moon.
  nightSea,

  /// Cracked land, and a spring that turns it green.
  spring,

  /// A well in the shade of a tree, from noon to evening.
  well,

  /// Ripe wheat in the wind.
  wheat,

  /// Ice that floats away and an almond branch in flower.
  thaw,

  /// A great tree with new flowers in its shade.
  greatTree,

  /// A night lamp that turns slow stars over a child's wall.
  nightRoom,

  /// A seat for two under roses.
  arbour,

  /// A garden wall with three gates, the middle one the highest.
  arches,

  /// A writing desk and the first letters.
  desk,

  /// Two doors side by side and a covered plate.
  twoDoors,

  /// A white curtain in the morning, roses at the window.
  curtain,

  /// Two roses stitched on one branch.
  linen,

  /// The valley of "I love you for Allah's sake", from the other house.
  answer,

  /// Snow outside, tea and a warm blanket inside.
  snow,

  /// Rain in a courtyard.
  yard,

  /// The thin crescent beside a palm.
  hilal,

  /// A storm far away that moves off.
  storm,

  /// A water wheel that keeps turning.
  wheel,

  /// A cold mountain and the way through it.
  summit,

  /// Waves that smooth the marks in the sand.
  shore,

  /// A road that parts at an old tree, and the mist lifts.
  crossing,

  /// Rain on a window while it slowly gets light.
  pane,

  /// An old olive tree with a young one at its root.
  olive,

  /// Stone steps through flowers, up to the clouds and the sun.
  steps,

  /// A house painted for the pilgrim who comes home.
  mural,

  /// The last old leaf falls and a flower opens in its place.
  bud,

  /// Two windows across a small street, one lamp and its answer.
  lane;

  const CardWorld([this.slot = 0]);

  /// Which of its stage's older pictures this painting draws with.
  final int slot;
}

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

  /// Offline English of each ayah, the fallback translation.
  final List<String> english;

  int get ayahCount => lastAyah - firstAyah + 1;
}
