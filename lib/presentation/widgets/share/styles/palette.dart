import 'package:material_ui/material_ui.dart';

import 'package:huda/l10n/app_localizations.dart';

import 'crafts/asiri.dart';
import 'crafts/core.dart' show Art;
import 'crafts/khayamiya.dart';
import 'crafts/letter.dart';
import 'crafts/paper.dart';
import 'crafts/sadu.dart';

/// The print styles, in the order they are offered: neighbours differ.
enum Design {
  sprigs(almond),
  letter(pressed, Letter()),
  garland(strung),
  tiles(mosaic),
  sadu(wool, Sadu()),
  plaster(stucco),
  paper(layers, Paper()),
  ebru(water),
  asiri(gypsum, Asiri()),
  iznik(panel),
  dome(muqarnas),
  khayamiya(cloth, Khayamiya()),
  mashrabiya(turned);

  const Design(this.moods, [this.craft]);
  final List<Palette> moods;

  /// The styles that lay out their own page (see crafts/core.dart).
  final Art? craft;

  String label(AppLocalizations l) => switch (this) {
    sprigs => l.shareAlmondBlossom,
    letter => l.sharePressedFlowers,
    garland => l.shareGarland,
    tiles => l.shareTiles,
    sadu => l.shareSadu,
    plaster => l.sharePlaster,
    paper => l.sharePaperGarden,
    ebru => l.shareEbru,
    asiri => l.shareAsiri,
    iznik => l.shareIznikGarden,
    dome => l.shareDome,
    khayamiya => l.shareKhayamiya,
    mashrabiya => l.shareMashrabiya,
  };

  /// The colour that tells [m] apart from this design's other moods.
  Color drop(Palette m) => craft != null ? m.glaze : m.mat[this == sprigs || this == ebru ? 2 : 1];
}

// Each row is a fixed print palette. Ground, edge, ink, secondary ink,
// gilt, glaze or foliage, contrast colour, petal or reflected light, highlight.
class Palette {
  const Palette(this.id, this.dark, this.values, [this.stuff = '']);
  final String id, values;

  /// The design's own materials (stone, glazes, woods), named where it paints.
  final String stuff;
  List<Color> get mat => _read(stuff);
  Color operator [](int i) => mat[i];
  final bool dark;

  /// [c], taken towards the ink as far as it must go to be read easily on
  /// this ground.
  Color clear(Color c) {
    double on(Color v) {
      final a = v.computeLuminance();
      double r(Color g) {
        final b = g.computeLuminance();
        return (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
      }
      return r(base) < r(edge) ? r(base) : r(edge);
    }
    var out = c;
    for (var i = 1; i <= 10 && on(out) < 5.2; i++) {
      out = Color.lerp(c, ink, i / 10)!;
    }
    return out;
  }

  String label(AppLocalizations l) => switch (id) {
    'midnight' => l.shareMidnight,
    'dawn' => l.shareDawn,
    'dusk' => l.shareDusk,
    'jasmine' => l.shareJasmine,
    'alabaster' => l.shareAlabaster,
    'alhambra' => l.shareAlhambra,
    'terracotta' => l.shareTerracotta,
    'rose' => l.shareRose,
    'peacock' => l.sharePeacock,
    'turquoise' => l.shareTurquoise,
    'saffron' => l.shareSaffron,
    'porcelain' => l.sharePorcelain,
    'cobalt' => l.shareCobalt,
    'celadon' => l.shareCeladon,
    'rose-light' => l.shareRoseLight,
    'lapis' => l.shareLapis,
    'violet' => l.shareViolet,
    'parchment' => l.shareParchment,
    'ink' => l.shareInk,
    'honey' => l.shareHoney,
    'rose-dusk' => l.shareRoseDusk,
    'night' => l.shareNight,
    'moonlit' => l.shareMoonlit,
    'spring' => l.shareSpringSky,
    'pomegranate' => l.sharePomegranate,
    'amber' => l.shareAmberEvening,
    'sea' => l.shareSeaBlue,
    'apricot' => l.shareApricot,
    'fez' => l.shareFezBlue,
    'marrakesh' => l.shareMarrakesh,
    'olive' => l.shareOlive,
    'charcoal' => l.shareCharcoal,
    'rosestone' => l.shareRoseStone,
    'basalt' => l.shareBasalt,
    'night-stone' => l.shareNightStone,
    'pistachio' => l.sharePistachio,
    'plum' => l.sharePlum,
    'sage' => l.shareSage,
    'indigo' => l.shareIndigo,
    'bole' => l.shareTomatoRed,
    'lavender' => l.shareLavender,
    'emerald' => l.shareEmerald,
    'cream' => l.shareCream,
    'ivory' => l.shareIvory,
    'pearl' => l.sharePearl,
    'garden' => l.shareGardenLight,
    'moon' => l.shareMoonlight,
    'lamplight' => l.shareLamplight,
    'gypsum' => l.shareGypsum,
    'sky' => l.shareSkyBlue,
    'ochre' => l.shareOchre,
    'fresh-mint' => l.shareFreshMint,
    'wall-rose' => l.shareWallRose,
    'deep-green' => l.shareDeepGreen,
    'clay' => l.shareRedClay,
    'madder' => l.shareMadder,
    'camel' => l.shareCamel,
    'black-tent' => l.shareBlackTent,
    'cotton' => l.shareCotton,
    'tent-red' => l.shareTentRed,
    'nile' => l.shareNileIndigo,
    'canvas' => l.shareCanvas,
    'rose-cotton' => l.shareRoseCotton,
    'palm' => l.sharePalmGreen,
    'poppy' => l.sharePoppy,
    'black-seed' => l.shareBlackSeed,
    'chamomile' => l.shareChamomile,
    'night-letter' => l.shareNightLetter,
    'damask-rose' => l.shareDamaskRose,
    'mimosa' => l.shareMimosa,
    'nisreen' => l.shareWildRose,
    'spring-green' => l.shareSpringGreen,
    'lilac' => l.shareLilacEvening,
    'coral' => l.shareCoral,
    'blue-night' => l.shareBlueNight,
    'sunflower' => l.shareSunflower,
    'white-mint' => l.shareWhiteMint,
    _ => throw StateError(id),
  };

  List<Color> get colors => _read(values);
  static List<Color> _read(String values) => _cache.putIfAbsent(
    values,
    () => values
        .split(' ')
        .map((s) => Color(0xff000000 | int.parse(s, radix: 16)))
        .toList(),
  );
  static final _cache = <String, List<Color>>{};
  Color get base => colors[0];
  Color get edge => colors[1];
  Color get ink => colors[2];
  Color get quiet => colors[3];
  Color get gold => colors[4];
  Color get glaze => colors[5];
  Color get deep => colors[6];
  Color get blush => colors[7];
  Color get light => colors[8];
  Color get amberWash => const Color(0xffde830b);
  Color get brass => dark ? gold : Color.lerp(gold, ink, .44)!;
}

enum LatticePattern {
  honeycomb, basra, quatrefoil, sahrawi;

  String label(AppLocalizations l) => switch (this) {
    honeycomb => l.shareHoneycomb,
    basra => l.shareBasraBays,
    quatrefoil => l.shareQuatrefoil,
    sahrawi => l.shareSahrawi,
  };
}

/// The crafts' accent ink is chosen for reading as it is.
class _Craft extends Palette {
  const _Craft(super.id, super.dark, super.values, super.stuff);
  @override
  Color get brass => gold;
}

// Every palette: ground, edge, ink, quiet ink, gilt, glaze, contrast, petal,
// highlight; then the design's own materials, named where they are painted.

/// bark, petal heart, petal, petal tip, leaf, young leaf, anthers, sky disc
const almond = [
  Palette('midnight', true, '11294a 081a35 fff4de d3dfee f6d38f 60afa5 096a70 f89d78 ffffca', '3a2430 d8607a f6b9bb fff0e6 3f6b58 8db98a ffd27a ffe9bd'),
  Palette('dawn', false, 'fff4e6 ffd3bd 47212e 6b3a48 9a3f3a 6a9582 624058 d96363 ffffee', '6b4238 e0506e ffb3ba fff3ec 5f8a5a a6c47c e8a22e fff6d8'),
  Palette('dusk', true, '3d2047 24133a fff4e4 f3d8e3 fcd094 b689a5 943e54 f88ea9 fff1cc', '2c1626 c23a72 f58fb4 ffdbe2 4f6a5e 9ab88c ffcf70 ffc9a0'),
  Palette('jasmine', false, 'fbfae0 cfead6 12382f 31574c 7a5a12 338b79 0e5f66 e4ac44 fffff2', '5b5236 e6bf4e fffbe8 ffffff 3f8a55 8fc56c e59a1c fffbd6'),
  Palette('moonlit', true, '17383f 0a2229 f7faf0 d0e4e2 e8d39a 7fb9b4 0c4a52 c9dfe0 f6ffff', '2b2f33 7fa3b5 dfeaf0 ffffff 3f7a70 8fc0a4 f0cf78 eef6f4'),
  Palette('spring', false, 'eef8fd b5dcf0 14304f 3a556f 9a3560 4b9db5 1d5f86 f0a5b8 ffffff', '5a4640 e2688c ffd0dc ffffff 4f9a58 a3cf74 eda92f fffdf0'),
  Palette('pomegranate', true, '4a1420 2b0913 fff1e2 f4d3cc f7c987 c96a5a 7a1c2c ff9d80 ffe9c9', '260d12 b01e2a f0553f ffb296 4c6b45 9fb873 ffd98a f9b58a'),
];

/// brass shade, brass, brass shine, three glasses, water, far light
const strung = [
  Palette('midnight', true, '0e2244 081531 fff4de d3dfee f8d18a 60afa5 096a70 f89d78 ffffca', '4a2a12 c98a2e ffe6a0 d2452e f2a11f 1f8f9e 0d2350 3a4c86'),
  Palette('dawn', false, 'fff3e2 ffd3c0 47212e 6b3a48 a14f2a 6a9582 b8707a d96363 ffffee', '6b2f1e c9703c ffd9a8 e0605a f6b04a 3f9d98 e7b7ae ffb8a0'),
  Palette('dusk', true, '3a1f48 201437 fff4e4 f3d8e3 fcd094 b689a5 943e54 f88ea9 fff1cc', '4c2414 cf8a38 ffe3a6 e8457a ffb347 5b7fd0 32204f c85a6e'),
  Palette('jasmine', false, 'fbfae2 c6e6d2 12382f 31574c 7a5010 338b79 0e5f66 e4ac44 fffff2', '46503a 9fa77a f8fadc 2f9e6e f3c04a 2b8fa8 9ccfc0 fbe3a0'),
  Palette('amber', true, '45230f 27110a fff1d6 f5d6b0 ffcb70 d98b3a 7a3a14 ff9d5a ffe9b4', '3a1a0c b9702a ffdf9a e8842a ffc24a c2452c 33180d b4602a'),
  Palette('sea', true, '0b3f4a 06262f f2fbf2 c5e4e2 f4cf86 2ba0a0 0a5560 ff9f80 effff4', '39393a 9aa3a2 f4fbf4 ff7e54 ffc65a 38c0b4 0a3a46 3fa09a'),
  Palette('apricot', false, 'fff1d8 ffcd98 4d2413 71422c 9a4214 d98a3a b8552a f08050 fffbe8', '5c3014 b4742a ffe9b0 d9502e f7a82c 7a8f3a f3c394 ff9f62'),
];

/// strap, five glazes, the darkest glaze, grout
const mosaic = [
  Palette('alabaster', false, 'fffaee f0e4c8 0e3742 345153 85601c 158584 123e58 bbd5bd fffdf2', 'fbf5e2 158a88 1f4f96 dc9a2c 6db9a4 b5482c 0f2a3c 6b6250'),
  Palette('alhambra', true, '0f4a4c 07282f fff5e0 c9e4de eec981 2b9994 072032 8fcfbc fff4cf', 'f3ead0 2ea79c 1b5a9c e3a83a 7ccab4 c65a34 081f2c 2e3a38'),
  Palette('terracotta', false, 'fff1dc f0c49e 47200f 6c3c26 9c481c c65833 703041 f1ad73 fff9ea', 'fff3de c4532c e59a3a 2f7f86 f0c98a 7c2f34 3f1a1e 7a5a44'),
  Palette('fez', false, 'f7fafb d3e2ee 10305e 3b5478 7a5a1c 2b62b0 123a7c 9cc3e4 ffffff', 'ffffff 1f56a8 3f86cf 7fb7e2 c9def0 0f8a96 0c2450 7586a0'),
  Palette('marrakesh', false, 'f9d9c8 e8ad96 4a1a16 6e3029 84301c b8573e 6a2a2c f2b79c fff0e4', 'fdf0dc 0f7f74 b23a26 e8a436 2f5aa0 7fb89a 2a1c22 8a5848'),
  Palette('olive', true, '39431f 212911 f9f6de dbe0b8 ecc96a 8a9a3a 2a3312 c9d08a fdffd8', 'f4eed2 7f9a2e 2f6b4a e6b23a c2cf7a a8502a 171e10 3a3f28'),
  Palette('charcoal', true, '25282d 141619 f7f5ee d2d2cc e8c982 8a8f94 0d0f12 bfc3c4 ffffff', 'f6f4ec 5d656d 9ba4aa d8b25a d9dcda 3b7f86 0a0b0d 34373b'),
];

/// stone, second stone, ground behind the carving, shade, shine
const stucco = [
  Palette('alabaster', false, 'fffaee f4e8d2 1d3a3c 43585a 85601c 158584 123e58 bbd5bd fffdf4', 'f3e6cc e6cba0 b99463 6b4a2c fffdf2'),
  Palette('alhambra', true, '123d42 0b2c33 fff5e0 cfe5df edc877 2b9994 072032 8fcfbc fff4cf', 'd9bd86 2f7f7c 123f46 0a1f28 fff0c9'),
  Palette('terracotta', false, 'fff3df f8dfc0 4a2219 6b3b2b a04c1c c65833 703041 f1ad73 fff9ea', 'f6dfba c4583a 8f4a30 5c2318 fff6e0'),
  Palette('rosestone', false, 'fff2ee f6d8d2 4c2030 70404c 96404c c9737c 6a2f42 f3b8b4 fffaf6', 'f3cfc6 d98f8c a85f66 612c3a fff3ec'),
  Palette('pistachio', false, 'f9fbea dfe8c8 24391f 485c3e 6a5a14 6f9a5a 2f5a3a cfe0a8 fffff2', 'e6ebcc a9c08a 6d8a5c 33472c fcffe8'),
  Palette('basalt', true, '2a2c31 191b1f fbf4e6 d8d5cd e9c98c 8c8f94 101114 c8c4ba fff8e8', '6a6c70 b9a078 2b2d31 0c0d10 e6e0d2'),
  Palette('night-stone', true, '16264f 0b1535 fff6e2 d0daf0 f2cd86 5a7fc4 0a1230 a9bfe8 fff5d8', '6f86b8 2c4480 121d44 070c22 dfe8fb'),
];

/// the water, then the colours in the order they are thrown
const water = [
  Palette('rose', false, 'fff8ee f6d9cd 492234 693846 963f30 ab3f52 6f233a e98476 fffce5', 'fbe6d2 8f2743 d9566a f3a48f 5b2a4a fff3e2 d6a04a'),
  Palette('peacock', true, '0e3346 0a2438 fff6df c9e4ee ebc46b 53c4b8 072442 71bfb8 fff6d4', '0a2740 0d6f78 123a6b 1fa39a 0a1a34 d8efe2 e8b85c'),
  Palette('turquoise', false, 'fbfcf0 d8ecdf 123948 245b5b 76551a 087e84 0f475d 44b1aa ffffea', 'e6f3e4 0c6f7c 35a9a8 8fd3c4 1a3f66 fbf6e0 c99a3e'),
  Palette('saffron', false, 'fff6e0 fbdfa8 542412 72452d 8f4a16 bc4519 8b3d21 f89728 fffced', 'fdf0cc b5432a ee9a26 f9c65a 6a2c30 fffaea 3b7f7b'),
  Palette('plum', true, '381a3c 220e28 fff3ea ead2e2 f3cb8a c06aa0 1c0a22 e79ac0 ffe9e4', '2a1030 7a2a6a b84a86 4a2a7a 1b0a24 f6d5dc e0a850'),
  Palette('sage', false, 'fafaf0 dfe5d3 2b3a30 4d5b4c 73551e 6e8f74 3c5544 c3cfae ffffff', 'eef0e0 5f8268 9db892 cfd8b8 3a4f48 fffdf2 c98f5a'),
  Palette('indigo', true, '1a2358 0f1538 f8f5ff d3d9f4 f0cd88 5a74d8 0b1030 9fb2f0 f4f2ff', '131a46 2c3f9e 5474d0 1d2a70 0b1030 eef0fb d8b060'),
];

/// line, tomato red, cobalt, turquoise, green, white, joint
const panel = [
  Palette('porcelain', false, 'fefef8 d8ebee 0d2c5e 2f4b74 8a3a22 009d9b 144798 e44634 fffff8', '12285a d8391f 1f52b0 2fb0b8 2f8a5c ffffff 5f86a8'),
  Palette('cobalt', true, '143c86 0a2258 fffbe6 d0e4fb f9d27c 26c4c0 82bbf6 ff664b fffff6', '081a48 ef5a3c 5f9be8 3cc6c8 4fb884 ffffff 0a1f55'),
  Palette('celadon', false, 'e9f7ee b2dcd4 073851 23566a 8a3420 008d91 005296 db422a fffff8', '0c3a4a cf3f24 1a5fa8 1f9aa0 3a8a5a ffffff 4f9a96'),
  Palette('bole', true, '7c2318 541109 fff6e6 fbd9c8 ffd489 2fb0b8 3a0d08 ff9c78 fff3e0', '2c0a08 ff7d54 2a5cb4 42b8bc 5fa56c fff8ec 4a100a'),
  Palette('lavender', false, 'eeedfb c4c3ea 262459 3c3c6c 7f2f52 6f74c4 34348a d06a8a ffffff', '26235c c83a5a 4a50b8 7fa6dc 4f8f78 ffffff 8a88c4'),
  Palette('emerald', true, '0c4a3c 052b24 fbfbe6 c8e6d6 f3cf80 3fbf9a 04251e ff8a68 f6ffe8', '032019 f0603c 3a7fd0 5fd0b8 7cc26a ffffff 04352b'),
  Palette('cream', false, 'fff6e0 f2dfb4 3c2a18 5f4a34 8c3a18 5a8a86 2a4a6a d0502c fffdf0', '3a2416 c4442a 2a5a94 4a9a9a 5f8a4a fffdf4 b09a6a'),
];

/// cell in light, half light, shade, rib, glow, sky
const muqarnas = [
  Palette('rose-light', false, 'fff4ee f6cfc8 481e31 72404a 963a40 de847e a84445 f8ac84 fffdeb', 'fff0e6 f3b3a8 b3586a ffe2c0 fff3d8 bfe3f2'),
  Palette('lapis', true, '10295e 070f35 fff5df d1e2fd f5c678 247c9d 082053 f9895e fff3bf', '8fc4ef 2f68b4 0d2560 f0c674 ffe9ac fff2c8'),
  Palette('violet', true, '3b2058 1e123e fff6e2 e4d6ef f7ce86 935581 2c143d fa755a fff1cc', 'f0b6d8 8d4a9c 351a58 f5c982 ffdcae ffeccc'),
  Palette('ivory', false, 'fffbf0 efe1c6 33291c 5a4c38 85581a b89048 6a4a22 e4c890 ffffff', 'fffaec e6cfa2 a07c4c fff6dc fff4d2 a9d8ec'),
  Palette('emerald', true, '08392f 031f19 fbfae4 c9e6d8 f7d892 2f9d7c 03241c 8fd8b8 f4ffdc', 'a8e4c0 2f8a6c 0a3a30 ecc873 fff0b4 fff6cf'),
  Palette('pearl', false, 'f3f8fc cfdeea 1a3148 455a70 7c5a24 6f9cc0 2f5478 b8cfe2 ffffff', 'ffffff c3d5e6 7c97b4 f7f3e2 ffffff 8fc8ee'),
  Palette('amber', true, '4a2410 2a1208 fff2d8 f4d7b4 ffcf7a d98b3a 260f06 ff9d5a ffe9b4', 'ffd28a c8742c 5a2610 ffdf9c ffe09a fff0c4'),
];

/// wood in light, wood, wood in shade, behind (near the sun), behind (far),
/// the light on the wall
const turned = [
  Palette('honey', false, 'f9e2b8 eec283 462109 6b391f 7c3c10 9f531d 502008 de9340 fffdd4', 'e0a058 a05c26 43200e fff2c0 ffb95a fff6d2'),
  Palette('rose-dusk', false, 'fbdccb f0b19c 401c28 5a2836 822a35 953a39 4e1829 f69079 ffe0db', 'd08a6a 8a4434 3c1620 ffe4c0 f58a7a fff0dc'),
  Palette('night', true, '2b2236 171023 fff2db ebd8d9 f4c172 854422 321725 e67737 ffce87', 'c07a40 6b3a20 1a0c10 ffd98a e87a34 ffb45e'),
  Palette('garden', false, 'eaf0d2 c6d8a0 223a1c 394c2b 6a4a14 6f9a4a 2a4a24 a9c878 fbffe4', 'c89a5a 7c5226 33220f f6fbc0 8fc060 fdffdc'),
  Palette('sea', false, 'dfeef2 aacfdc 10344a 2b4a5e 7a4a1c 3f8fae 154a66 8fc6da f4ffff', 'b8845a 6f4a30 2a1c18 f2fdff 6fb8d8 ffffff'),
  Palette('moon', true, '1a2a4a 0d1830 f4f6ff cddaf0 e9d29a 5a7ab8 0a1228 9fb8e6 eaf2ff', '7c86a4 3a4260 0a0e1c eaf3ff 5f86c8 a9c8f8'),
  Palette('lamplight', true, '4a2614 2a130a fff0d8 f3d3b4 ffcb78 c8702c 220d06 ff9a52 ffe2a4', 'c87a3a 74401c 1e0c06 ffe6a0 f08a30 ffc070'),
];

/// 0 wall, 1 line, 2 red, 3 yellow, 4 blue, 5 green, 6 orange, 7 chalk
const List<Palette> gypsum = [
  _Craft('gypsum', false, 'faf4e6 faf4e6 2b1d1a 57433b 9a2417 d2301f 2b1d1a d2301f ffffff', 'faf4e6 1f1a1c d2301f f4b61f 1f63b4 23895a ee7622 fffaf0'),
  _Craft('sky', false, 'aedcf0 aedcf0 10294a 324a66 8f2318 d93a2b 10294a d93a2b ffffff', 'aedcf0 14233f d93a2b f9c637 1b5fae 1f8767 f0813a fffaf0'),
  _Craft('indigo', true, '1c3069 1c3069 fff6e2 d9e2f4 ffd982 e5492f fff6e2 e5492f ffffff', '1c3069 0e1735 e5492f fac53a 58b4e2 35a37a f58a35 fff6e2'),
  _Craft('ochre', false, 'f3c567 f3c567 3a1c10 5f3a22 8a1f16 c22c1e 3a1c10 c22c1e ffffff', 'f3c567 2a1712 c22c1e ffe08a 1d5a92 1f7a55 e5641f fff4d8'),
  _Craft('fresh-mint', false, 'c4e8d2 c4e8d2 10362e 33564d 9c2a1e dc4030 10362e dc4030 ffffff', 'c4e8d2 15302b dc4030 f8c23a 24699f 178062 f08238 fffaf0'),
  _Craft('wall-rose', false, 'f8cfc9 f8cfc9 43172a 6b3c4c 9a1f38 ce2b43 43172a ce2b43 ffffff', 'f8cfc9 34162a ce2b43 f9bf45 2f61a8 2a8a6c ef7a3c fff7ee'),
  _Craft('deep-green', true, '0b4236 0b4236 fff6e0 d8e9da ffdc80 ea5133 fff6e0 ea5133 ffffff', '0b4236 07241f ea5133 fbc740 5fb9dc 58b67a f48c38 fff6e0'),
  _Craft('clay', true, '782413 782413 fff3de ffe6d4 ffe08c f0583a fff3de f0583a ffffff', '782413 2c100c f0583a fac548 4ba3d2 3f9d70 f59340 fff3de'),
];

/// 0 field, 1 field shade, 2 red, 3 black, 4 white, 5 orange, 6 second, 7 sand behind
const List<Palette> wool = [
  _Craft('madder', true, '8a1f22 8a1f22 fff5e2 f6e0c8 ffce7a f3e6cd fff5e2 f3e6cd ffffff', '8a1f22 741619 8a1f22 221815 f3e6cd e08a2e 2f5a4a d9b98a'),
  _Craft('camel', false, 'ecd2a8 ecd2a8 2a160c 41291a 6b1a08 faf0dc 2a160c faf0dc ffffff', 'ecd2a8 e0c08f 9c2a22 2a1a14 faf0dc d9772b 2f5a63 f0dcb8'),
  _Craft('black-tent', true, '27201d 27201d fdf1dc e2d6c4 f5b95c f1e4cc fdf1dc f1e4cc ffffff', '27201d 1d1715 a8261f 0f0b0a f1e4cc e0862c 7b8f4a c79a63'),
  _Craft('indigo', true, '223a63 223a63 fff4e0 dbe2ee ffd07a f3e6cd fff4e0 f3e6cd ffffff', '223a63 1a2d4f b23a2c 131722 f3e6cd e5973a 3f7a86 cfc0a6'),
  _Craft('olive', true, '3f4f25 3f4f25 fdf3dc f0edd4 ffd27a f3e8cb fdf3dc f3e8cb ffffff', '3f4f25 34421d a8321f 1c1d12 f3e8cb e79a34 7a2f24 d9c79a'),
  _Craft('cotton', false, 'f2e8d6 f2e8d6 26160f 41302a 7a150d fffaf0 26160f fffaf0 ffffff', 'f2e8d6 e6d9c2 b02a24 241a18 fffaf0 dc7f2a 2a5f78 c9a87a'),
];

/// 0 field, 1 dark cloth, 2 flower, 3 second flower, 4 third, 5 leaf, 6 cream, 7 yellow
const List<Palette> cloth = [
  _Craft('tent-red', true, '8c1a22 8c1a22 fff6e4 ffecda ffe09a 2a9a97 fff6e4 2a9a97 ffffff', '8c1a22 1b2b55 f6e6c6 2a9a97 233f86 2f7a57 f8ecd3 f0b13a'),
  _Craft('nile', true, '1c3164 1c3164 fff6e3 dfe6f6 ffd079 3bb0ab fff6e3 3bb0ab ffffff', '1c3164 101c3f e04a3c 3bb0ab f08a4b 4a9a72 f8ecd3 f4bd48'),
  _Craft('canvas', false, 'f6ead0 f6ead0 23264d 3f3a55 9a2a22 1f918f 23264d 1f918f ffffff', 'f6ead0 1d2f63 c8322c 1f918f e58a2b 2f7a57 fff8e8 f0b13a'),
  _Craft('turquoise', true, '094f54 094f54 fff8e6 ddf3ee ffe6a6 e0553c fff8e6 e0553c ffffff', '094f54 0d2f45 f6e6c6 e0553c c8322c 7fc08a f8ecd3 f4bd48'),
  _Craft('saffron', false, 'f3b440 f3b440 341019 4d2320 74101a fff0d0 341019 fff0d0 ffffff', 'f3b440 7a1626 c22a30 fff0d0 1c5f78 1f6b4e fff3da ffdf8a'),
  _Craft('rose-cotton', false, 'f6c3bf f6c3bf 3d1021 572a38 861632 2d8f8a 3d1021 2d8f8a ffffff', 'f6c3bf 64203c c72c4b 2d8f8a f4a23a 39805e fff4e6 f6bd52'),
  _Craft('palm', true, '15492f 15492f fff6de dcebd6 ffe08c f6e6c6 fff6de f6e6c6 ffffff', '15492f 0c2c22 f3a93c f6e6c6 d9432f 86bb62 f8ecd3 f6c04a'),
  _Craft('plum', true, '4d1f4e 4d1f4e fff3e4 f0dceb ffd184 4db0a6 fff3e4 4db0a6 ffffff', '4d1f4e 260f2e f08a5a 4db0a6 f6d9b0 5f9c74 f8ecd3 f4bd48'),
];

/// 0 table, 1 paper, 2 paper shade, 3 petal, 4 petal deep, 5 heart, 6 leaf, 7 wax ; flower is by index
const List<Palette> pressed = [
  _Craft('poppy', false, 'faf1de faf1de 33261c 5a4a3c 99301c f2583a 33261c f2583a ffffff', '5b7066 faf1de dcc6a0 f2583a b3201c 231520 6d8a4e a8342c'),
  _Craft('black-seed', false, 'e6eff3 e6eff3 14304c 3a546b 1c5687 7fb4ec 14304c 7fb4ec ffffff', '86684a e6eff3 b7cdd8 7fb4ec 2f62b4 1f2f5c 5f8a62 2c5b86'),
  _Craft('chamomile', true, '234130 234130 fffaec e8f0e2 ffe09a ffffff fffaec ffffff ffffff', '8f7552 234130 172c20 ffffff e6ecdc f4b42a 86ad72 c9922a'),
  _Craft('night-letter', true, '1d3247 1d3247 fff6e2 dbe2e6 f6d390 ffffff fff6e2 ffffff ffffff', '8b7a63 1d3247 122233 ffffff e3dccb f0c65c 7fb497 b98a35'),
  _Craft('damask-rose', false, 'fbe4e0 fbe4e0 40192a 67414f 952048 f08cae 40192a f08cae ffffff', '6c7f86 fbe4e0 e6b9b6 f08cae c63a72 e9a93a 5f8a62 9c2348'),
  _Craft('lavender', false, 'eee8f6 eee8f6 2c2148 524870 5c2f8c a58ae0 2c2148 a58ae0 ffffff', '6d7a5c eee8f6 ccbfe0 a58ae0 6a45b4 f1c04f 6f8f6a 65409a'),
  _Craft('mimosa', false, 'd5e3e6 d5e3e6 1f2b34 3c4850 684000 ffd23c 1f2b34 ffd23c ffffff', '8a5d3c d5e3e6 a9c0c8 ffd23c e09a12 fff0a0 5f8f72 c9801c'),
  _Craft('nisreen', true, '702b1d 702b1d fff6e8 fae6d8 ffe2ae fff7ea fff6e8 fff7ea ffffff', '4a5a4c 702b1d 521e14 fff7ea f0cfb4 f4b83a a9b97c d8a24a'),
];

/// 0 far sheet, 1-4 sheets toward us, 5 flower, 6 flower two, 7 light
const List<Palette> layers = [
  _Craft('spring-green', false, 'cfe3c2 cfe3c2 173b34 3b574f 8f3a1f 3f9180 173b34 3f9180 ffffff', 'f6f3de cfe3c2 8fc4a2 3f9180 134f4b e8674b f5b94c ffffff'),
  _Craft('lilac', true, '6a4590 6a4590 fff6ee eadff2 ffd9a0 3a2459 fff6ee 3a2459 ffffff', '3e2560 6a4590 8f63b0 3a2459 24143d f58ba0 ffc36b 8a63b8'),
  _Craft('coral', false, 'ffd3bd ffd3bd 4a1f26 5f383c 962a25 dd6455 4a1f26 dd6455 ffffff', 'fff1e4 ffd3bd f9a68d dd6455 832032 fff3df f6bc4f ffffff'),
  _Craft('blue-night', true, '24488c 24488c fff7e6 d8e4f6 ffdc92 0f2353 fff7e6 0f2353 ffffff', '142c64 24488c 3a6db4 0f2353 081433 f9c556 f2f0e6 3a6cc0'),
  _Craft('sea', false, 'b6e2df b6e2df 0c3344 33525f 9a2f1f 2587a0 0c3344 2587a0 ffffff', 'e8f6f3 b6e2df 6cc0c4 2587a0 0f4a6e ff7a59 ffd05e ffffff'),
  _Craft('sunflower', false, 'ffe08c ffe08c 3d220c 604221 96310f ec8b2a 3d220c ec8b2a ffffff', 'fff3cb ffe08c fbbf45 ec8b2a 7f3209 d93a2b fff6dc ffffff'),
  _Craft('pomegranate', true, 'a12a44 a12a44 fff1e4 f8d9d6 ffd48e 570d22 fff1e4 570d22 ffffff', '68112a a12a44 cb4a5c 570d22 340613 ffb24f ffe6d2 c03a56'),
  _Craft('white-mint', false, 'eaf3ee eaf3ee 1b3b3a 44605d 84421a 9ccbbd 1b3b3a 9ccbbd ffffff', 'ffffff eaf3ee cfe5dc 9ccbbd 1a4b45 f29a7e f3c766 ffffff'),
];
