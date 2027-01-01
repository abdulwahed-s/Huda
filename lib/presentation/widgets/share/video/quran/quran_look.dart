import '../engine/film.dart';
import 'looks/above.dart';
import 'looks/desert.dart';
import 'looks/lake.dart';
import 'looks/light.dart';
import 'looks/mushaf.dart';
import 'looks/page.dart';
import 'looks/quiet.dart';
import 'looks/rain.dart';
import 'looks/rose.dart';
import 'looks/sea.dart';
import 'looks/stars.dart';
import 'looks/sunflowers.dart';
import 'mushaf_source.dart';
import 'quran_page.dart';

/// The pictures a Quran video can have. Their names are saved with the videos
/// people have made: they are never renamed or removed, and new ones go at the
/// end.
enum QuranLook {
  /// A mountain lake in the morning.
  highPass,

  /// The desert in the morning.
  caravanserai,
  sunflowers,

  /// A decorated page, by day and by night.
  iznik,
  damask,

  /// Not offered any more: these videos are made again with [rose].
  roseFountain,
  rose,
  sea,
  light,
  rain,
  stars,
  above,
  mushafPage,
  quiet;

  /// Those the maker offers, in its order.
  static const shown = [
    rose,
    sea,
    light,
    rain,
    mushafPage,
    highPass,
    caravanserai,
    sunflowers,
    stars,
    above,
    iznik,
    damask,
    quiet,
  ];

  /// It shows the printed page, and needs a Mushaf on the device.
  bool get mushaf => this == mushafPage;

  /// The sound of its place; plain paper has none.
  NatureSound? get nature => switch (this) {
    highPass => NatureSound.lake,
    caravanserai => NatureSound.plain,
    sunflowers => NatureSound.birds,
    roseFountain || rose => NatureSound.stream,
    sea => NatureSound.waves,
    light => NatureSound.leaves,
    rain => NatureSound.rain,
    stars => NatureSound.night,
    above => NatureSound.height,
    mushafPage || iznik || damask => NatureSound.page,
    quiet => null,
  };

  QuranScene page(QuranWords words, [MushafSource? mushaf]) => switch (this) {
    highPass => LakePage(words),
    caravanserai => DesertPage(words),
    sunflowers => SunflowersPage(words),
    iznik => DecoratedPage(words),
    damask => DecoratedPage(words, night: true),
    roseFountain || rose => RosePage(words),
    sea => SeaPage(words),
    light => LightPage(words),
    rain => RainPage(words),
    stars => StarsPage(words),
    above => AbovePage(words),
    mushafPage => MushafPage(words, mushaf!),
    quiet => QuietPage(words),
  };
}
