enum CardWorld {
  jumuah(0),

  condolence(1),

  eid(0),

  ramadan(1),

  qadr(2),

  wedding(3),

  baby(4),

  getWell(5),

  iftar(0),

  hajj(1),

  fasts(2),

  journeys(3),

  travel,

  gratitude(4),

  love(5),

  beginnings(6),

  kite,

  beds,

  room,

  door,

  litHouse,

  nightSea,

  spring,

  well,

  wheat,

  thaw,

  greatTree,

  nightRoom,

  arbour,

  arches,

  desk,

  twoDoors,

  curtain,

  linen,

  answer,

  snow,

  yard,

  hilal,

  storm,

  wheel,

  summit,

  shore,

  crossing,

  pane,

  olive,

  steps,

  mural,

  bud,

  lane;

  const CardWorld([this.slot = 0]);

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

  final bool reciteIsWording;

  final List<String> english;

  int get ayahCount => lastAyah - firstAyah + 1;
}
