import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/text_utils.dart';
import 'package:huda/data/models/reciter_model.dart';
import 'package:huda/l10n/app_localizations.dart';

/// The transmissions (riwayat) mp3quran has recitations of, in the order
/// their chips are shown. [types] are its `moshaf_type` numbers: the ways
/// (turuq) of one transmission count as that transmission.
enum Riwaya {
  hafs([1], 'حفص', 'Hafs', {'ru': 'Хафс', 'ur': 'حفص', 'bn': 'হাফস'}),
  warsh([2, 10, 18], 'ورش', 'Warsh', {
    'tr': 'Verş',
    'de': 'Warsch',
    'ms': 'Warsy',
    'ru': 'Варш',
    'ur': 'ورش',
    'bn': 'ওয়ারশ',
  }),
  qalun([5, 8], 'قالون', 'Qalun', {
    'tr': 'Kâlûn',
    'fr': 'Qaloun',
    'ru': 'Калун',
    'ur': 'قالون',
    'bn': 'কালুন',
  }),
  duriKisai([12], 'الدوري عن الكسائي', "Ad-Duri (Al-Kisa'i)", {
    'tr': 'Dûrî (Kisâî)',
    'fr': "Ad-Douri (Al-Kissa'i)",
    'ru': 'ад-Дури (аль-Кисаи)',
    'ur': 'الدوری (الکسائی)',
    'bn': 'আদ-দুরি (আল-কিসাঈ)',
  }),
  duriAbuAmr([13], 'الدوري عن أبي عمرو', 'Ad-Duri (Abu Amr)', {
    'tr': 'Dûrî (Ebû Amr)',
    'fr': 'Ad-Douri (Abou Amr)',
    'ru': 'ад-Дури (Абу Амр)',
    'ur': 'الدوری (ابو عمرو)',
    'bn': 'আদ-দুরি (আবু আমর)',
  }),
  shubah([15], 'شعبة', "Shu'bah", {
    'tr': "Şu'be",
    'fr': "Chou'ba",
    'de': "Schu'ba",
    'ms': "Syu'bah",
    'ru': "Шу'ба",
    'ur': 'شعبہ',
    'bn': 'শু‘বাহ',
  }),
  khalaf([3], 'خلف', 'Khalaf', {
    'tr': 'Halef',
    'de': 'Chalaf',
    'ru': 'Халаф',
    'ur': 'خلف',
    'bn': 'খালাফ',
  }),
  bazzi([4, 11], 'البزي', 'Al-Bazzi', {
    'tr': 'Bezzî',
    'ru': 'аль-Баззи',
    'ur': 'البزی',
    'bn': 'আল-বাযযি',
  }),
  qunbul([6, 11], 'قنبل', 'Qunbul', {
    'tr': 'Kunbül',
    'fr': 'Qounboul',
    'ru': 'Кунбуль',
    'ur': 'قنبل',
    'bn': 'কুনবুল',
  }),
  susi([7], 'السوسي', 'As-Susi', {
    'tr': 'Sûsî',
    'fr': 'As-Soussi',
    'ru': 'ас-Суси',
    'ur': 'السوسی',
    'bn': 'আস-সুসি',
  }),
  yaqub([9], 'يعقوب', "Ya'qub", {
    'tr': 'Yakub',
    'fr': 'Yaʿqoub',
    'ru': 'Якуб',
    'ur': 'یعقوب',
    'bn': 'ইয়াকুব',
  }),
  ibnDhakwan([16], 'ابن ذكوان', 'Ibn Dhakwan', {
    'tr': 'İbn Zekvân',
    'ms': 'Ibn Zakwan',
    'ru': 'Ибн Закван',
    'ur': 'ابن ذکوان',
    'bn': 'ইবনে যাকওয়ান',
  }),
  hisham([19], 'هشام', 'Hisham', {
    'tr': 'Hişâm',
    'fr': 'Hicham',
    'de': 'Hischam',
    'ms': 'Hisyam',
    'ru': 'Хишам',
    'ur': 'ہشام',
    'bn': 'হিশাম',
  }),
  ibnJammaz([20], 'ابن جماز', 'Ibn Jammaz', {
    'tr': 'İbn Cemmâz',
    'de': 'Ibn Dschammaz',
    'ru': 'Ибн Джаммаз',
    'ur': 'ابن جماز',
    'bn': 'ইবনে জাম্মায',
  });

  const Riwaya(this.types, this.arabic, this.latin, this._names);

  final List<int> types;
  final String arabic;
  final String latin;
  final Map<String, String> _names;

  String label(String languageCode) =>
      languageCode == 'ar' ? arabic : _names[languageCode] ?? latin;

  bool holds(Moshaf moshaf) => types.contains(_typeOf(moshaf));

  /// A reciter's moshaf carries the type and the style in one number: 21 is
  /// type 2, style 1 and 181 is type 18, style 1. Only 120 breaks the rule:
  /// it is type 1, style 20.
  static int? _typeOf(Moshaf moshaf) {
    final code = int.tryParse('${moshaf.moshafType}');
    if (code == null) return null;
    return code == 120 ? 1 : code ~/ 10;
  }
}

/// The transmissions [reciters] have at least one recitation of.
List<Riwaya> riwayatOf(List<Reciter> reciters) => [
  for (final riwaya in Riwaya.values)
    if (reciters.any((r) => r.moshaf.any(riwaya.holds))) riwaya,
];

/// [reciters] with only the recitations that match. A search matches the
/// reciter's name (all their recitations stay) or a recitation's own name,
/// so "warsh" and "ورش" find the Warsh recitations in any language.
List<Reciter> filterReciters(
  List<Reciter> reciters, {
  Riwaya? riwaya,
  String query = '',
  String languageCode = 'en',
}) {
  bool named(Moshaf moshaf) => TextUtils.searchMatches(query, [
    moshaf.name?.toString(),
    for (final r in Riwaya.values)
      if (r.holds(moshaf)) ...[r.arabic, r.latin, r.label(languageCode)],
  ]);

  final shown = <Reciter>[];
  for (final reciter in reciters) {
    final byName = TextUtils.searchMatches(query, [reciter.name?.toString()]);
    final moshaf = [
      for (final m in reciter.moshaf)
        if ((riwaya == null || riwaya.holds(m)) && (byName || named(m))) m,
    ];
    if (moshaf.isEmpty) continue;
    shown.add(
      moshaf.length == reciter.moshaf.length
          ? reciter
          : Reciter(
              id: reciter.id,
              name: reciter.name,
              letter: reciter.letter,
              moshaf: moshaf,
            ),
    );
  }
  return shown;
}

/// One row of chips: every transmission, or a single one.
class RiwayaChips extends StatelessWidget {
  const RiwayaChips({
    super.key,
    required this.riwayat,
    required this.selected,
    required this.onSelected,
  });

  final List<Riwaya> riwayat;
  final Riwaya? selected;
  final ValueChanged<Riwaya?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final language = Localizations.localeOf(context).languageCode;
    final space = context.tokens.space;
    return SingleChildScrollView(
      key: const PageStorageKey('riwaya-chips'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final riwaya in [null, ...riwayat]) ...[
            if (riwaya != null) SizedBox(width: space.xs),
            ChoiceChip(
              key: ValueKey('riwaya-${riwaya?.name ?? 'all'}'),
              label: Text(riwaya?.label(language) ?? l10n.all),
              selected: selected == riwaya,
              showCheckmark: false,
              onSelected: (_) => onSelected(riwaya),
            ),
          ],
        ],
      ),
    );
  }
}
