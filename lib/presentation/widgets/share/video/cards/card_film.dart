import '../../../../../core/quran/quran.dart' as quran;
import '../../../../../data/models/cards/card_wording.dart';
import '../engine/film.dart';
import '../engine/recited.dart';
import 'card_catalog.dart';
import 'card_page.dart';
import 'card_world.dart';
import 'scenes/answer.dart';
import 'scenes/arbour.dart';
import 'scenes/arches.dart';
import 'scenes/baby.dart';
import 'scenes/beds.dart';
import 'scenes/beginning.dart';
import 'scenes/bud.dart';
import 'scenes/condolence.dart';
import 'scenes/crossing.dart';
import 'scenes/curtain.dart';
import 'scenes/desk.dart';
import 'scenes/door.dart';
import 'scenes/eid_adha.dart';
import 'scenes/eid_fitr.dart';
import 'scenes/fasts.dart';
import 'scenes/friday.dart';
import 'scenes/get_well.dart';
import 'scenes/great_tree.dart';
import 'scenes/hajj.dart';
import 'scenes/hilal.dart';
import 'scenes/home.dart';
import 'scenes/iftar.dart';
import 'scenes/kite.dart';
import 'scenes/lane.dart';
import 'scenes/last_nights.dart';
import 'scenes/linen.dart';
import 'scenes/lit_house.dart';
import 'scenes/love.dart';
import 'scenes/mural.dart';
import 'scenes/night_room.dart';
import 'scenes/night_sea.dart';
import 'scenes/olive.dart';
import 'scenes/pane.dart';
import 'scenes/ramadan.dart';
import 'scenes/room.dart';
import 'scenes/shore.dart';
import 'scenes/snow.dart';
import 'scenes/spring.dart';
import 'scenes/steps.dart';
import 'scenes/storm.dart';
import 'scenes/summit.dart';
import 'scenes/thanks.dart';
import 'scenes/thaw.dart';
import 'scenes/travel.dart';
import 'scenes/two_doors.dart';
import 'scenes/wedding.dart';
import 'scenes/well.dart';
import 'scenes/wheat.dart';
import 'scenes/wheel.dart';
import 'scenes/yard.dart';

export 'card_page.dart' show CardGreeting;
export 'card_world.dart';

/// An occasion card as a film: a painting for its occasion, its ayah recited
/// unless it is made without, and its message.
abstract final class CardFilm {
  /// The film of a card, from the app's card data.
  ///
  /// [title] is the localised card title (`cardPresentation`) and [greeting]
  /// its first words, [language] the UI language code. [clips] are the
  /// measured lengths of the card's ayat in the user's reciter, null for a
  /// card without a recitation, and [times] their words as they are recited
  /// (an empty list where that isn't known). [translation] holds the
  /// ayat in the reader's language, one by one; it falls back to the
  /// catalogue's English. [reference] is the formatted reference line (for
  /// example `Al-Ahzab · 56`); by default it is built from the surah's
  /// localised name with Latin digits.
  static SceneFilm card({
    required CardWording wording,
    required String title,
    required String language,
    CardGreeting? greeting,
    List<double>? clips,
    List<List<WordTime>> times = const [],
    List<String>? translation,
    String? reference,
    String? signature,
    String? to,
  }) {
    final entry = cardCatalog[wording.cardId]!;
    final arabic = [
      for (int a = entry.firstAyah; a <= entry.lastAyah; a++)
        quran.getVerse(entry.surah, a),
    ];
    // The approved English is never filler for another language: without a
    // translation the ayah stands alone.
    final meaning = language == 'ar'
        ? const <String>[]
        : translation != null && translation.length == arabic.length
        ? [for (final t in translation) t.trim()]
        : language == 'en'
        ? entry.english
        : const <String>[];
    return SceneFilm(
      _pageOf(
        CardWords(
          language: language,
          entry: entry,
          wording: wording,
          greeting: greeting ?? CardGreeting(title),
          reference: reference ?? defaultReference(entry, language),
          ayat: [
            for (final (i, seconds) in (clips ?? const <double>[]).indexed)
              SpokenAyah(
                entry.firstAyah + i,
                arabic[i],
                seconds,
                times.elementAtOrNull(i) ?? const [],
              ),
          ],
          translation: meaning,
          from: signature,
          to: to,
        ),
      ),
    );
  }

  static CardPage _pageOf(CardWords words) => switch (words.entry.world) {
    CardWorld.jumuah => FridayPage(words),
    CardWorld.ramadan => RamadanPage(words),
    CardWorld.qadr => LastNightsPage(words),
    CardWorld.iftar => IftarPage(words),
    CardWorld.eid when words.entry.id == '12' => EidAdhaPage(words),
    CardWorld.eid => EidFitrPage(words),
    CardWorld.hajj => HajjPage(words),
    CardWorld.fasts => FastsPage(words),
    CardWorld.wedding => WeddingPage(words),
    CardWorld.baby => BabyPage(words),
    CardWorld.getWell => GetWellPage(words),
    CardWorld.condolence => CondolencePage(words),
    CardWorld.journeys => HomePage(words),
    CardWorld.travel => TravelPage(words),
    CardWorld.gratitude => ThanksPage(words),
    CardWorld.love => LovePage(words),
    CardWorld.beginnings => BeginningPage(words),
    CardWorld.kite => KitePage(words),
    CardWorld.beds => BedsPage(words),
    CardWorld.room => RoomPage(words),
    CardWorld.door => DoorPage(words),
    CardWorld.litHouse => LitHousePage(words),
    CardWorld.nightSea => NightSeaPage(words),
    CardWorld.spring => SpringPage(words),
    CardWorld.well => WellPage(words),
    CardWorld.wheat => WheatPage(words),
    CardWorld.thaw => ThawPage(words),
    CardWorld.greatTree => GreatTreePage(words),
    CardWorld.nightRoom => NightRoomPage(words),
    CardWorld.arbour => ArbourPage(words),
    CardWorld.arches => ArchesPage(words),
    CardWorld.desk => DeskPage(words),
    CardWorld.twoDoors => TwoDoorsPage(words),
    CardWorld.curtain => CurtainPage(words),
    CardWorld.linen => LinenPage(words),
    CardWorld.answer => AnswerPage(words),
    CardWorld.snow => SnowPage(words),
    CardWorld.yard => YardPage(words),
    CardWorld.hilal => HilalPage(words),
    CardWorld.storm => StormPage(words),
    CardWorld.wheel => WheelPage(words),
    CardWorld.summit => SummitPage(words),
    CardWorld.shore => ShorePage(words),
    CardWorld.crossing => CrossingPage(words),
    CardWorld.pane => PanePage(words),
    CardWorld.olive => OlivePage(words),
    CardWorld.steps => StepsPage(words),
    CardWorld.mural => MuralPage(words),
    CardWorld.bud => BudPage(words),
    CardWorld.lane => LanePage(words),
  };

  /// `Surah · 5` or `Surah · 5–7`, Latin digits (never a `·` before
  /// Arabic-Indic digits).
  static String defaultReference(CardEntry entry, String language) {
    final name = quran.getSurahNameLocalized(entry.surah, language);
    final range = entry.firstAyah == entry.lastAyah
        ? '${entry.firstAyah}'
        : '${entry.firstAyah}–${entry.lastAyah}';
    return '$name · $range';
  }
}
