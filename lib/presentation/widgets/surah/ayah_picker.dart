import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/quran/quran_display.dart';
import 'package:huda/core/services/video/video_translations.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_search_field.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';

/// Choose ayah: one surah's ayat as rows (the number, two lines of the
/// ayah), the chosen one lit, opened on it. A number jumps to that ayah; a
/// word filters the rows and marks the words it found. For To, the ayat
/// before From can't be chosen.
///
/// Returns the chosen ayah, or null when closed.
Future<int?> showAyahPicker(
  BuildContext context, {
  required int surah,
  required List<String> verses,
  required bool to,
  required int selected,
  int? from,
  String? fontFamily,
  Map<int, String> shown = const {},
}) {
  final l = AppLocalizations.of(context)!;
  return showHudaSheet<int>(
    context: context,
    title: to ? l.shareToAyah : l.shareFromAyah,
    expand: true,
    builder: (_) => AyahPicker(
      surah: surah,
      verses: verses,
      to: to,
      selected: selected,
      from: from,
      fontFamily: fontFamily,
      shown: shown,
      onChosen: (ayah) => Navigator.pop(context, ayah),
    ),
  );
}

class AyahPicker extends StatefulWidget {
  const AyahPicker({
    super.key,
    required this.surah,
    required this.verses,
    required this.to,
    required this.selected,
    required this.onChosen,
    this.from,
    this.fontFamily,
    this.initialQuery,
    this.meanings,
    this.shown = const {},
  });

  final int surah;

  /// The surah's ayat, in order (index 0 is ayah 1).
  final List<String> verses;

  /// Choosing To: the ayat before [from] are disabled.
  final bool to;
  final int selected;
  final int? from;
  final String? fontFamily;
  final ValueChanged<int> onChosen;

  /// For previews and tests: the search as typed.
  final String? initialQuery;

  /// The surah's translation in the app's language, by ayah: what is saved
  /// on the device (never fetched for a search), or for tests.
  final Future<Map<int, String>?>? meanings;

  /// The translation open in the reader, searched when the device holds none
  /// in the app's language.
  final Map<int, String> shown;

  @override
  State<AyahPicker> createState() => _AyahPickerState();
}

class _AyahPickerState extends State<AyahPicker> {
  late var _search = AyahSearch(widget.verses);
  late final _query = TextEditingController(text: widget.initialQuery);
  late AyahSearchResult _result = _search.find(_query.text);
  ScrollController? _scroll;
  double? _extent;

  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    final language = Localizations.localeOf(context).languageCode;
    unawaited(_loadMeanings(language));
  }

  Future<void> _loadMeanings(String language) async {
    Map<int, String>? meanings;
    try {
      meanings =
          await (widget.meanings ??
              VideoTranslations.surah(
                widget.surah,
                language,
                online: false,
              ).then((t) => t?.texts));
    } catch (_) {
      // The Arabic and the numbers still search.
    }
    if (meanings == null || meanings.isEmpty) meanings = widget.shown;
    if (!mounted || meanings.isEmpty) return;
    _search = AyahSearch(widget.verses, meanings: meanings);
    if (!_result.all) setState(() => _result = _search.find(_query.text));
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  void _changed(String value) {
    final result = _search.find(value);
    setState(() => _result = result);
    // A search starts at its first row; clearing it returns to the
    // chosen ayah.
    final scroll = _scroll, extent = _extent;
    if (scroll == null || !scroll.hasClients || extent == null) return;
    scroll.jumpTo(result.all ? _start(extent, _viewport) : 0);
  }

  double _viewport = 0;

  double _start(double extent, double viewport) {
    var top = widget.selected - 2;
    final from = widget.from;
    if (widget.to && from != null && widget.selected - from <= 3) {
      top = math.min(top, from - 3);
    }
    final max = math.max(0.0, widget.verses.length * extent - viewport);
    return (top * extent).clamp(0.0, max);
  }

  bool _disabled(int ayah) =>
      widget.to && widget.from != null && ayah < widget.from!;

  /// Opens on the chosen ayah with one row of context above it; in To,
  /// with From in view when it is close.
  ScrollController _controller(double extent, double viewport) {
    _viewport = viewport;
    final existing = _scroll;
    if (existing != null && _extent == extent) return existing;
    final keep = existing != null && existing.hasClients
        ? existing.offset
        : null;
    // The list still holds the old one until it rebuilds.
    if (existing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => existing.dispose());
    }
    _extent = extent;
    final start = _result.all ? _start(extent, viewport) : 0.0;
    return _scroll = ScrollController(initialScrollOffset: keep ?? start);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final space = tokens.space;
    final language = Localizations.localeOf(context).languageCode;
    final name = QuranSurahRef.number(widget.surah, language).title;
    final quran = TextStyle(
      fontFamily: widget.fontFamily,
      fontSize: 21,
      height: 1.75,
      color: scheme.onSurface,
    );
    final scaler = MediaQuery.textScalerOf(context);
    // Every row is two lines of the ayah beside the number circle, so the
    // list can jump straight to any of 286 rows.
    final line = scaler.scale(quran.fontSize!) * quran.height!;
    final extent = (2 * line + 16).ceilToDouble();
    final dialog = ModalRoute.of(context) is DialogRoute;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            space.xl,
            dialog ? space.md : 0,
            space.xs,
            space.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        widget.to ? l.shareToAyah : l.shareFromAyah,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    Text(
                      name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
                icon: Icon(
                  Icons.close_rounded,
                  semanticLabel: MaterialLocalizations.of(
                    context,
                  ).closeButtonTooltip,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(space.md, space.xs, space.md, space.sm),
          child: HudaSearchField(
            key: const ValueKey('ayah_picker_search'),
            controller: _query,
            onChanged: _changed,
            hintText: l.shareAyahSearchHint,
          ),
        ),
        Expanded(
          child: _result.ayat.isEmpty
              ? Align(
                  alignment: const Alignment(0, -0.6),
                  child: Padding(
                    padding: EdgeInsets.all(space.lg),
                    child: Text(
                      l.noResultsFound,
                      key: const ValueKey('ayah_picker_empty'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, box) => ListView.builder(
                    key: const ValueKey('ayah_picker_list'),
                    controller: _controller(extent, box.maxHeight),
                    itemExtent: extent,
                    padding: EdgeInsets.fromLTRB(
                      space.sm,
                      0,
                      space.sm,
                      space.md + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: _result.ayat.length,
                    itemBuilder: (context, i) {
                      final ayah = _result.ayat[i];
                      return _AyahRow(
                        key: ValueKey('ayah_row_$ayah'),
                        ayah: ayah,
                        text: widget.verses[ayah - 1],
                        marks: _result.words[ayah],
                        meaning: _result.meanings[ayah],
                        style: quran,
                        selected: ayah == widget.selected,
                        disabled: _disabled(ayah),
                        onTap: () {
                          HudaHaptics.selection(context);
                          widget.onChosen(ayah);
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _AyahRow extends StatelessWidget {
  const _AyahRow({
    super.key,
    required this.ayah,
    required this.text,
    required this.marks,
    required this.meaning,
    required this.style,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final int ayah;
  final String text;
  final Set<int>? marks;

  /// The translation and its words the search found, when it found any
  /// there and none in the Arabic.
  final (String, Set<int>)? meaning;
  final TextStyle style;
  final bool selected, disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final f = context.hudaFormat;
    final dark = theme.brightness == Brightness.dark;
    final ink = disabled
        ? scheme.onSurfaceVariant.withValues(alpha: .4)
        : scheme.onSurface;
    final radius = BorderRadius.circular(tokens.radius.lg);
    // A word search shows the words around the first match.
    TextSpan marked(String text, Set<int>? found) {
      final words = text.split(' ');
      final from = found == null || found.isEmpty
          ? 0
          : math.max(0, found.reduce(math.min) - 1);
      return TextSpan(
        children: [
          if (from > 0) const TextSpan(text: '… '),
          for (var i = from; i < words.length; i++)
            TextSpan(
              text: i == words.length - 1 ? words[i] : '${words[i]} ',
              style: found != null && found.contains(i)
                  ? TextStyle(color: tokens.ornament)
                  : null,
            ),
        ],
      );
    }

    final arabic = Text.rich(
      marked(quranDisplay(text, style.fontFamily), marks),
      maxLines: meaning == null ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      style: style.copyWith(color: ink),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        enabled: !disabled,
        child: Material(
          color: selected
              ? Color.alphaBlend(
                  tokens.gilt.withValues(alpha: dark ? .12 : .16),
                  scheme.surface,
                )
              : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: disabled ? null : onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 12, 4),
              child: Row(
                children: [
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? tokens.ornament
                            : scheme.surfaceContainerHigh.withValues(
                                alpha: disabled ? .5 : 1,
                              ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          f.number(ayah),
                          style: f.style(
                            theme.textTheme.labelLarge!.copyWith(
                              color: selected
                                  ? (dark ? scheme.surface : Colors.white)
                                  : ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: switch (meaning) {
                      null => arabic,
                      // Found in the translation: one line of each, in the
                      // same two-line row.
                      (final translation, final found) => Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          arabic,
                          Text.rich(
                            marked(translation, found),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: disabled ? ink : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    },
                  ),
                  SizedBox(
                    width: 28,
                    child: selected
                        ? Icon(Icons.check_rounded, color: tokens.ornament)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a search of the picker shows.
@immutable
class AyahSearchResult {
  const AyahSearchResult(
    this.ayat, {
    this.words = const {},
    this.meanings = const {},
    this.all = false,
  });

  /// The rows, in order.
  final List<int> ayat;

  /// For a word search: per ayah, the indices of the words (split on
  /// spaces) the search found.
  final Map<int, Set<int>> words;

  /// The ayat found only in their translation: it, and the indices of the
  /// words found there.
  final Map<int, (String, Set<int>)> meanings;

  /// No search: every ayah.
  final bool all;
}

/// Finds ayat by number or by a word, ignoring harakat, Quranic marks,
/// tatweel and the forms of alif, ya and ta marbuta, so a plainly typed
/// word finds the Uthmani text. With [meanings] (the translation by ayah) a
/// word finds the ayat there too, ignoring case and accents.
class AyahSearch {
  AyahSearch(this.verses, {this.meanings = const {}});

  final List<String> verses;
  final Map<int, String> meanings;

  static final _marks = RegExp(
    '[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640\u08D3-\u08FF]',
  );

  static const _digits = {
    0x0660: 0x30, 0x06F0: 0x30, 0x09E6: 0x30, // Arabic, Persian, Bengali
  };

  /// Western digits for the Arabic-Indic, Persian and Bengali ones.
  static String westernDigits(String value) {
    final out = StringBuffer();
    for (final rune in value.runes) {
      var mapped = rune;
      for (final MapEntry(key: zero, value: ascii) in _digits.entries) {
        if (rune >= zero && rune <= zero + 9) mapped = ascii + rune - zero;
      }
      out.writeCharCode(mapped);
    }
    return out.toString();
  }

  /// One word reduced to its letters. The small (dagger) alif is dropped,
  /// or kept as itself with [keepDagger] (the index keeps it, so a typed
  /// word may spell it as a full alif or leave it out).
  @visibleForTesting
  static String fold(String value, {bool keepDagger = false}) {
    var v = keepDagger ? value : value.replaceAll(_dagger, '');
    v = v.replaceAll(_marks, '');
    return v
        .replaceAll(RegExp('[ٱأإآٲٳ]'), 'ا')
        .replaceAll(RegExp('[ىیئ]'), 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ة', 'ه')
        .replaceAll('ک', 'ك')
        .toLowerCase();
  }

  static const _dagger = '\u0670';

  /// Per ayah: its folded words joined by single spaces, and where each
  /// word starts.
  late final List<(String, List<int>)> _texts = [
    for (final verse in verses)
      _join(verse, (word) => fold(word, keepDagger: true)),
  ];
  late final Map<int, (String, List<int>)> _meaningTexts = {
    for (final MapEntry(key: ayah, value: text) in meanings.entries)
      if (ayah >= 1 && ayah <= verses.length) ayah: _join(text, foldMeaning),
  };

  static (String, List<int>) _join(
    String verse,
    String Function(String word) fold,
  ) {
    final starts = <int>[];
    final joined = StringBuffer();
    for (final (j, word) in verse.split(' ').indexed) {
      if (j > 0) joined.write(' ');
      starts.add(joined.length);
      joined.write(fold(word));
    }
    return (joined.toString(), starts);
  }

  static const _plain = {
    'a': 'àáâãäåāă', 'c': 'çćč', 'd': 'ḍďđ', 'e': 'èéêëēęě', //
    'g': 'ğġ', 'h': 'ḥħ', 'i': 'ìíîïīıİ', 'n': 'ñńň',
    'o': 'òóôõöōø', 's': 'şṣśš', 't': 'ṭţť', 'u': 'ùúûüū',
    'y': 'ýÿ', 'z': 'ẓżźž', 'е': 'ё', "'": '’‘ʼʿʾ`',
  };
  static final _accents = {
    for (final MapEntry(key: plain, value: accented) in _plain.entries)
      for (final c in accented.split('')) c: plain,
  };

  /// One translated word for searching: lower case, without accents (and
  /// for Urdu, folded like the Arabic).
  @visibleForTesting
  static String foldMeaning(String value) => [
    for (final c in fold(value.replaceAll('İ', 'i')).split('')) _accents[c] ?? c,
  ].join();

  /// The words of [text] that [matches] touch.
  static Set<int> _wordsAt(
    Iterable<Match> matches,
    int length,
    List<int> starts,
  ) => {
    for (final m in matches)
      for (var j = 0; j < starts.length; j++)
        if (starts[j] < m.end &&
            (j + 1 < starts.length ? starts[j + 1] - 1 : length) > m.start)
          j,
  };

  AyahSearchResult find(String query) {
    final count = verses.length;
    final typed = westernDigits(query.trim());
    if (typed.isEmpty) {
      return AyahSearchResult([for (var a = 1; a <= count; a++) a], all: true);
    }
    final number = int.tryParse(typed);
    if (number != null) {
      return AyahSearchResult(number >= 1 && number <= count ? [number] : []);
    }
    final needle = fold(typed).replaceAll(RegExp(r'\s+'), ' ');
    if (needle.trim().isEmpty) return const AyahSearchResult([]);
    // A small alif in the text matches a typed alif or nothing.
    final pattern = RegExp(
      [
        for (final c in needle.split(''))
          c == 'ا' ? '(?:ا|$_dagger)' : RegExp.escape(c),
      ].join('$_dagger?'),
    );
    // One letter is in every translated ayah: a meaning needs two.
    final meant = foldMeaning(typed).replaceAll(RegExp(r'\s+'), ' ');
    final ayat = <int>[];
    final words = <int, Set<int>>{};
    final inMeaning = <int, (String, Set<int>)>{};
    for (final (i, (text, starts)) in _texts.indexed) {
      final ayah = i + 1;
      final found = _wordsAt(pattern.allMatches(text), text.length, starts);
      if (found.isNotEmpty) {
        ayat.add(ayah);
        words[ayah] = found;
        continue;
      }
      final meaning = _meaningTexts[ayah];
      if (meaning == null || meant.length < 2) continue;
      final hits = _wordsAt(
        meant.allMatches(meaning.$1),
        meaning.$1.length,
        meaning.$2,
      );
      if (hits.isEmpty) continue;
      ayat.add(ayah);
      inMeaning[ayah] = (meanings[ayah]!, hits);
    }
    return AyahSearchResult(ayat, words: words, meanings: inMeaning);
  }
}
