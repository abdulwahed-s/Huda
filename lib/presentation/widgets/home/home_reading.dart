import 'package:material_ui/material_ui.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';

List<Widget> homeQuranToolTiles(BuildContext context, HomeActions actions) {
  final l10n = AppLocalizations.of(context)!;
  final tools = [
    (HomeQuranTool.quran, l10n.quran, actions.openQuran),
    (HomeQuranTool.audio, l10n.quranAudio, actions.openAudio),
    (HomeQuranTool.radio, l10n.quranRadio, actions.openRadio),
    (HomeQuranTool.bookmarks, l10n.bookmarks, actions.openBookmarks),
  ];
  return [
    for (var i = 0; i < tools.length; i++)
      HomeToolTile(
        key: ValueKey('home-quran-${tools[i].$1.name}'),
        title: tools[i].$2,
        plate: HomePlate(
          art: homeQuranToolArt(tools[i].$1),
          index: i,
          round: true,
        ),
        medallion: true,
        onTap: tools[i].$3,
      ),
  ];
}
