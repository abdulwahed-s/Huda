import 'package:flutter/material.dart';

import 'package:huda/l10n/app_localizations.dart';

enum Design {
  sprigs(lantern),
  garland(lantern),
  tiles(andalusian),
  plaster(andalusian),
  ebru(marble),
  iznik(flowers),
  dome(vault),
  mashrabiya(wood);

  const Design(this.moods);
  final List<Palette> moods;
  String label(AppLocalizations l) => switch (this) {
    Design.sprigs => l.shareSprigs,
    Design.garland => l.shareGarland,
    Design.tiles => l.shareTiles,
    Design.plaster => l.sharePlaster,
    Design.ebru => l.shareEbru,
    Design.iznik => l.shareIznik,
    Design.dome => l.shareDome,
    Design.mashrabiya => l.shareMashrabiya,
  };
}

// Each row is a fixed print palette. Ground, edge, ink, secondary ink,
// gilt, glaze or foliage, contrast colour, petal or reflected light, highlight.
class Palette {
  const Palette(this.id, this.dark, this.values);
  final String id, values;
  final bool dark;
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
    _ => throw StateError(id),
  };

  List<Color> get colors => _cache.putIfAbsent(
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

class _WoodPalette extends Palette {
  const _WoodPalette(super.id, super.dark, super.values);

  @override
  Color get quiet => dark ? super.quiet : Color.lerp(super.quiet, ink, .72)!;
  @override
  Color get brass => dark ? gold : Color.lerp(gold, ink, .74)!;
}

const wood = [
  _WoodPalette(
    'honey',
    false,
    'fff0ca e39b53 462109 6b391f b97817 9f531d 502008 de9340 fffdd4',
  ),
  _WoodPalette(
    'rose-dusk',
    false,
    'ffe1cf dd827f 46212e 6a3544 b47a1e 953a39 4e1829 f69079 ffe0db',
  ),
  _WoodPalette(
    'night',
    true,
    '33253b 181228 fff2db ebd8d9 f4c172 854422 321725 e67737 ffce87',
  ),
];

const vault = [
  Palette(
    'rose-light',
    false,
    'fff3e8 f2c1bb 481e31 783843 c18043 de847e a84445 f8ac84 fffdeb',
  ),
  Palette(
    'lapis',
    true,
    '112e62 070f35 fff5df d1e2fd f5c678 247c9d 082053 f9895e fff3bf',
  ),
  Palette(
    'violet',
    true,
    '3d2359 1e123e fff6e2 e4d6ef f7ce86 935581 2c143d fa755a fff1cc',
  ),
];
const leaf = [
  Palette(
    'parchment',
    false,
    'fffaed e7d9bd 192b28 4b534b b78529 55735c 233b33 be7041 fffefa',
  ),
  Palette(
    'ink',
    true,
    '142926 081715 fff5e4 d0d5c9 f4c573 8eb299 15352c e99167 ffffce',
  ),
];
const lantern = [
  Palette(
    'midnight',
    true,
    '10243e 04132a fff4de d0dde1 f8d18a 60afa5 096a70 f89d78 ffffca',
  ),
  Palette(
    'dawn',
    false,
    'fff4df f2b6a3 432630 654046 bd8027 6a9582 624058 d96363 ffffee',
  ),
  Palette(
    'dusk',
    true,
    '392040 1c1336 fff4e4 f3d8df fcd094 b689a5 943e54 f88ea9 fff1cc',
  ),
  Palette(
    'jasmine',
    false,
    'fff9de 99ccc0 112f34 315552 b47719 338b79 0e5f66 e4ac44 fffff2',
  ),
];
const andalusian = [
  Palette(
    'alabaster',
    false,
    'fffae9 ebcd9f 0e3742 345153 b58436 158584 123e58 bbd5bd fffde9',
  ),
  Palette(
    'alhambra',
    true,
    '14434a 062231 fff5e0 c7e1dc e2b867 2b9994 072032 8fcfbc fff4cf',
  ),
  Palette(
    'terracotta',
    false,
    'fff0d5 e29971 472229 673831 bb7726 c65833 703041 f1ad73 fff7e3',
  ),
];
const marble = [
  Palette(
    'rose',
    false,
    'fff4e6 efc8bc 492234 693846 b5772c ab3f52 6f233a e98476 fffce5',
  ),
  Palette(
    'peacock',
    true,
    '113c51 0c1e38 fff6df bddedc ebc46b 53c4b8 072442 71bfb8 fff6d4',
  ),
  Palette(
    'turquoise',
    false,
    'fffbea c5e2d0 123948 245b5b b38733 087e84 0f475d 44b1aa ffffea',
  ),
  Palette(
    'saffron',
    false,
    'fff2d4 f3bf69 542412 72452d c4841a bc4519 8b3d21 f89728 fffced',
  ),
];
const flowers = [
  Palette(
    'porcelain',
    false,
    'fffef6 bcdde1 092e65 294a75 b68124 009d9b 144798 e44634 fffff8',
  ),
  Palette(
    'cobalt',
    true,
    '123a80 071b4e fffbe6 d0e8fd f5cb72 26c4c0 82bbf6 ff664b fffff6',
  ),
  Palette(
    'celadon',
    false,
    'e2f6e9 77bfbb 073851 195367 b18223 008d91 005296 db422a fffff8',
  ),
];
