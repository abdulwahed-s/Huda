import 'package:material_ui/material_ui.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/tafsir_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';
import '../share/share_style.dart';
import '../share/shared_text.dart';
import '../share/styles/mushaf_crop.dart';
import 'ayah_picker.dart';

/// A snapshot of the reader, including only the active local edition.
class QuranRange {
  QuranRange(
    this.surah,
    this.anchor,
    this.arabic,
    this.translations, {
    this.crops,
    this.translationName,
  });
  final int surah, anchor;
  final List<String> arabic;
  final Map<int, String> translations;
  final MushafCrops? crops;
  final String? translationName;

  static Iterable<MushafPackService> get registered sync* {
    for (final pack in MushafPack.values) {
      if (getIt.isRegistered<MushafPackService>(instanceName: pack.name)) {
        yield getIt<MushafPackService>(instanceName: pack.name);
      }
    }
  }

  static MushafCrops? installed(MushafPackService? current) {
    if (current != null) {
      return current.isReady ? MushafCrops.installed(current) : null;
    }
    // Scroll mode has no active printed edition. Use a ready pack only.
    for (final service in registered) {
      if (service.isReady) return MushafCrops.installed(service);
    }
    return null;
  }

  static Map<int, String> numbered(TafsirModel? model, int surah) {
    final chapters = model?.data?.surahs ?? const <Surahs>[];
    final chapter = chapters.where((s) => s.number == surah).firstOrNull;
    final verses = chapter?.ayahs ?? const <Ayahs>[];
    final positional = !chapters.any((s) =>
        s.ayahs?.any((v) => v.numberInSurah != null) ?? false);
    final values = <int, String>{};
    for (final (i, verse) in verses.indexed) {
      final number = positional ? i + 1 : verse.numberInSurah;
      final text = verse.text?.trim();
      if (number != null && text != null && text.isNotEmpty) {
        values[number] = text;
      }
    }
    return values;
  }

  static bool matches(TafsirModel? model, String? selected, bool loading) =>
      !loading && selected != null && selected.trim().isNotEmpty &&
      model?.data?.edition?.identifier == selected;

  factory QuranRange.reader(
    int surah,
    int anchor,
    String text, {
    List<String>? verses,
    String? translation,
    TafsirModel? edition,
    String? selectedEdition,
    bool loading = false,
    MushafCrops? crops,
  }) {
    final count = quran.getVerseCount(surah);
    // The whole surah: any From–To inside it can be shared.
    final arabic = List.generate(count, (i) {
      if (i + 1 == anchor && text.isNotEmpty) return text;
      if (verses != null && i < verses.length && verses[i].isNotEmpty) {
        return verses[i];
      }
      return quran.getVerse(surah, i + 1);
    });
    final confirmed = matches(edition, selectedEdition, loading)
        ? edition : null;
    final meanings = numbered(confirmed, surah);
    final info = confirmed?.data?.edition;
    final name = [info?.name, info?.englishName]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    // A standalone, local single-verse caller may have no edition model.
    if (edition == null && selectedEdition == null && !loading &&
        translation != null && translation.trim().isNotEmpty) {
      meanings[anchor] = translation.trim();
    }
    return QuranRange(surah, anchor, arabic, meanings,
        crops: crops, translationName: name);
  }
  bool available(int a, int b) {
    for (int i = a; i <= b; i++) {
      if (!translations.containsKey(i)) return false;
    }
    return true;
  }

  QuranShareContent content(
    BuildContext context,
    int a,
    int b, {
    required bool translated,
    required String font,
    String? tafsir,
  }) {
    final f = context.hudaFormat;
    final l = AppLocalizations.of(context)!;
    final title = QuranSurahRef.number(
      surah,
      Localizations.localeOf(context).languageCode,
    ).title;
    final single = a == b;
    final include = translated && available(a, b);
    final ref = single
        ? '$title · ${f.localize(l.ayahNumber(a))}'
        : '$title \u2066${f.number(a)}–${f.number(b)}\u2069';
    return QuranShareContent(
      surah: surah,
      ayah: a,
      endAyah: b,
      reference: ref,
      translationName: include ? translationName : null,
      crops: crops,
      fontFamily: font,
      texts: [
        for (int i = a; i <= b; i++)
          ShareText(ShareTextKind.ayah, arabic[i - 1]),
        if (include)
          for (int i = a; i <= b; i++)
            ShareText(
              ShareTextKind.translation,
              single
                  ? translations[i]!
                  : '${f.number(i)}\u2002${translations[i]}',
            ),
        if (single && a == anchor && tafsir != null) ShareText(ShareTextKind.tafsir, tafsir),
      ],
    );
  }

  static String sharedText(QuranShareContent c, AppLocalizations l) {
    final verses = c.texts.where((t) => t.kind == ShareTextKind.ayah);
    final translations = c.texts.where((t) => t.kind == ShareTextKind.translation);
    return [
      [
        for (final (i, t) in verses.indexed)
          sharedAyah(t.text, number: c.range ? c.ayah + i : null),
      ].join('\n'),
      if (translations.isNotEmpty)
        [
          for (final t in translations) t.text,
          if (c.translationName case final name?) '${l.translation} · $name',
        ].join('\n'),
      for (final t in c.texts)
        if (t.kind == ShareTextKind.tafsir) '${l.tafsirLabel}\n${t.text}',
      '— ${c.reference}',
      l.shareDownload,
    ].join('\n\n');
  }

  /// The ayat in this surah.
  int get count => arabic.length;

  /// The reader's ayah: where the range starts and where Reset returns.
  AyahRange get initial => AyahRange(surah, anchor, anchor, count);

  /// Whether [a]–[b] is a range of this surah (From ≤ To, both inside).
  bool allows(int a, int b) => a >= 1 && a <= b && b <= count;
}

/// A From–To range of ayat inside one surah, up to the whole surah. Shared
/// by the image share and the video maker, so both keep the same rules:
/// both ends inside the surah and From never after To.
@immutable
class AyahRange {
  /// [first] and [last] are clamped into `1..count` and ordered.
  factory AyahRange(int surah, int first, int last, int count) {
    assert(count >= 1);
    final a = first.clamp(1, count), b = last.clamp(1, count);
    return AyahRange._(surah, a <= b ? a : b, a <= b ? b : a, count);
  }
  const AyahRange._(this.surah, this.first, this.last, this.count);

  /// The whole surah.
  factory AyahRange.whole(int surah, int count) =>
      AyahRange(surah, 1, count, count);

  final int surah, first, last;

  /// The ayat in the surah.
  final int count;

  /// The ayat in the range.
  int get length => last - first + 1;
  bool get single => first == last;
  bool get whole => first == 1 && last == count;

  /// From moved by [delta]: never below 1 nor past To.
  bool canStepFirst(int delta) {
    final a = first + delta;
    return a >= 1 && a <= last;
  }

  /// To moved by [delta]: never before From nor past the surah's end.
  bool canStepLast(int delta) {
    final b = last + delta;
    return b >= first && b <= count;
  }

  AyahRange stepFirst(int delta) => withFirst(first + delta);
  AyahRange stepLast(int delta) => withLast(last + delta);

  /// From set to [ayah]; a From after To takes To along with it.
  AyahRange withFirst(int ayah) {
    final a = ayah.clamp(1, count);
    return AyahRange._(surah, a, last < a ? a : last, count);
  }

  /// To set to [ayah], never before From.
  AyahRange withLast(int ayah) =>
      AyahRange._(surah, first, ayah.clamp(first, count), count);

  @override
  bool operator ==(Object other) =>
      other is AyahRange &&
      other.surah == surah &&
      other.first == first &&
      other.last == last &&
      other.count == count;

  @override
  int get hashCode => Object.hash(surah, first, last, count);

  @override
  String toString() => 'AyahRange($surah:$first-$last of $count)';
}

/// From and To, each with − and +; a tap on the number opens Choose ayah.
/// Any range inside the surah, up to the whole surah. Reset returns to
/// the reader's ayah.
class AyahSteppers extends StatelessWidget {
  const AyahSteppers({
    super.key,
    required this.data,
    required this.first,
    required this.last,
    required this.onChange,
    this.notice,
    this.fontFamily,
  });
  final QuranRange data;
  final int first, last;
  final String? notice;

  /// The Quran font of the picker's rows (the reader's).
  final String? fontFamily;
  final void Function(int, int)? onChange;

  @override
  Widget build(BuildContext context) {
    if (data.count <= 1) return const SizedBox.shrink();
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context);
    final f = context.hudaFormat;
    final range = AyahRange(data.surah, first, last, data.count);
    final changed = range != data.initial;
    void select(AyahRange next) {
      if (next == range) return;
      HudaHaptics.selection(context);
      onChange?.call(next.first, next.last);
    }

    Future<void> choose(bool start) async {
      final picked = await showAyahPicker(
        context,
        surah: data.surah,
        verses: data.arabic,
        to: !start,
        selected: start ? first : last,
        from: first,
        fontFamily: fontFamily,
        shown: data.translations,
      );
      if (picked == null || !context.mounted) return;
      select(start ? range.withFirst(picked) : range.withLast(picked));
    }

    Widget step(bool start) {
      final label = start ? l.shareFrom : l.shareTo;
      final n = start ? first : last;
      Widget button(int delta) {
        final allowed = start
            ? range.canStepFirst(delta)
            : range.canStepLast(delta);
        final name = switch ((start, delta < 0)) {
          (true, true) => l.shareStartDecrease(f.number(n)),
          (true, false) => l.shareStartIncrease(f.number(n)),
          (false, true) => l.shareEndDecrease(f.number(n)),
          (false, false) => l.shareEndIncrease(f.number(n)),
        };
        return IconButton(
          key: ValueKey('quran_${start ? "from" : "to"}$delta'),
          onPressed: allowed && onChange != null
              ? () => select(
                  start ? range.stepFirst(delta) : range.stepLast(delta),
                )
              : null,
          tooltip: name,
          color: t.ornament,
          // Desktop screen readers don't read tooltips; label the icon too.
          icon: Icon(
            delta < 0 ? Icons.remove_rounded : Icons.add_rounded,
            size: 20,
            semanticLabel: name,
          ),
        );
      }

      return Material(
        color: theme.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: t.radius.control,
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            button(-1),
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                enabled: onChange != null,
                label: '$label ${f.number(n)}',
                hint: l.shareChooseAyah,
                excludeSemantics: true,
                onTap: onChange == null ? null : () => choose(start),
                child: InkWell(
                  key: ValueKey('quran_${start ? "from" : "to"}_pick'),
                  borderRadius: t.radius.control,
                  onTap: onChange == null ? null : () => choose(start),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          f.number(n),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            button(1),
          ],
        ),
      );
    }

    final message = notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Text(l.shareAyat, style: theme.textTheme.titleMedium)),
            if (changed)
              TextButton(
                onPressed: onChange == null ? null : () => select(data.initial),
                child: Text(l.reset, style: TextStyle(color: t.ornament)),
              ),
          ],
        ),
        SizedBox(height: t.space.xxs),
        LayoutBuilder(
          builder: (context, box) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            if (box.maxWidth < 220 + 120 * scale) {
              return Column(
                children: [
                  step(true),
                  SizedBox(height: t.space.xs),
                  step(false),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: step(true)),
                SizedBox(width: t.space.xs),
                Expanded(child: step(false)),
              ],
            );
          },
        ),
        if (message != null)
          Padding(
            padding: EdgeInsets.only(top: t.space.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(f.localize(message), style: theme.textTheme.bodySmall),
            ),
          ),
      ],
    );
  }
}
