import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/quran/quran_display.dart';
import 'package:huda/core/services/quran_audio_progress_service.dart';
import 'package:huda/core/services/quran_radio_progress_service.dart';
import 'package:huda/core/services/quran_widget_catalog.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/home/home_dashboard_data.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/screens/khatma_page.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';
import 'package:huda/presentation/widgets/home/home_lit_hour.dart';
import 'package:huda/presentation/widgets/quran_home/quran_identity.dart';

/// Today's ayah for the Quran journey hero: one of the curated verses the
/// Quran widget uses (short enough to stand large, with translations),
/// chosen by the local day, so it stays the same all day.
abstract final class HomeTodayVerse {
  static Future<QuranWidgetCatalog>? _loading;
  static QuranWidgetCatalog? _catalog;
  static bool _failed = false;

  /// The catalog once loaded (null before, or when it could not be read).
  static QuranWidgetCatalog? get catalog => _catalog;
  static bool get failed => _failed;

  static Future<QuranWidgetCatalog> load() => _loading ??= () async {
    try {
      return _catalog = await QuranWidgetCatalog.load();
    } catch (_) {
      _failed = true;
      rethrow;
    }
  }();

  static QuranWidgetVerse? of(QuranWidgetCatalog catalog, DateTime now) {
    if (catalog.verses.isEmpty) return null;
    final day = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(2000)).inDays;
    return catalog.verses[day % catalog.verses.length];
  }
}

/// The hero's ayah: the eyebrow with its surah and number, the Uthmani
/// text large on the chrome with a soft gilt glow, then its translation and
/// source (none in Arabic). Its words appear in turn once per launch.
class HomeTodayAyah extends StatefulWidget {
  const HomeTodayAyah({
    super.key,
    required this.actions,
    required this.fallback,
    this.fontSize = 30,
  });

  final HomeActions actions;

  /// The day's ayah from the whole Qur'an, shown only if the curated set
  /// cannot be read.
  final DailyAyah? fallback;
  final double fontSize;

  @override
  State<HomeTodayAyah> createState() => _HomeTodayAyahState();
}

class _HomeTodayAyahState extends State<HomeTodayAyah>
    with SingleTickerProviderStateMixin {
  static bool _revealed = false;

  late final AnimationController _reveal;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(vsync: this, value: _revealed ? 1 : 0);
    if (HomeTodayVerse.catalog == null && !HomeTodayVerse.failed) {
      HomeTodayVerse.load().then(
        (_) => mounted ? setState(() {}) : null,
        onError: (_) => mounted ? setState(() {}) : null,
      );
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _play() {
    if (_revealed) return;
    _revealed = true;
    final tokens = context.tokens;
    final duration = tokens.motion.of(
      context,
      const Duration(milliseconds: 1400),
    );
    if (duration == Duration.zero) {
      _reveal.value = 1;
    } else {
      _reveal.animateTo(1, duration: duration, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final language = Localizations.localeOf(context).languageCode;

    final catalog = HomeTodayVerse.catalog;
    final verse = catalog == null
        ? null
        : HomeTodayVerse.of(catalog, HomeClock.now());
    final int surah;
    final int ayah;
    final String text;
    String? translation;
    String? source;
    if (verse != null) {
      surah = verse.surah;
      ayah = verse.ayah;
      text = verse.arabic;
      translation = verse.translationFor(language);
      if (translation != null) source = catalog!.sources[language]?.name;
    } else if (HomeTodayVerse.failed && widget.fallback != null) {
      surah = widget.fallback!.surahNumber;
      ayah = widget.fallback!.ayahNumber;
      text = widget.fallback!.text;
    } else {
      // The catalog is a small bundled asset: this is one frame at most.
      return SizedBox(height: widget.fontSize * 4);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _play();
    });

    final surahName = quran.getSurahNameLocalized(surah, language);
    final eyebrow = context.type.eyebrow.copyWith(color: tokens.gilt);
    final ayahStyle = context.type.ayah.copyWith(
      locale: const Locale('ar'),
      color: tokens.onChrome,
      fontSize: widget.fontSize,
      height: 1.85,
    );
    final words = quranDisplay(text, ayahStyle.fontFamily).split(' ');

    return Semantics(
      button: true,
      label: [
        l10n.todaysAyah,
        surahName,
        format.localize(l10n.ayahNumber(ayah)),
        ?translation,
      ].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('quran-daily-ayah'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.actions.openSurah(surah, ayah),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 0.7,
              colors: [
                tokens.gilt.withValues(alpha: 0.16),
                tokens.gilt.withValues(alpha: 0),
              ],
            ),
          ),
          child: AnimatedBuilder(
            animation: _reveal,
            builder: (context, _) {
              final t = _reveal.value;
              double word(int i) {
                final from = i / words.length * 0.7;
                return ((t - from) / 0.3).clamp(0.0, 1.0);
              }

              final after = ((t - 0.7) / 0.3).clamp(0.0, 1.0);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: context.capitals(l10n.todaysAyah)),
                        TextSpan(
                          text:
                              '${format.separator}$surahName'
                              '${format.separator}${format.number(ayah)}',
                          style: eyebrow.copyWith(
                            letterSpacing: 0,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: eyebrow,
                  ),
                  SizedBox(height: space.xs),
                  Text.rich(
                    TextSpan(
                      children: [
                        for (var i = 0; i < words.length; i++)
                          TextSpan(
                            text: '${words[i]} ',
                            style: TextStyle(
                              color: tokens.onChrome.withValues(
                                alpha: tokens.onChrome.a * word(i),
                              ),
                            ),
                          ),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Opacity(
                            opacity: after,
                            child: QuranAyahRosette(
                              number: ayah,
                              size: math.max(26, widget.fontSize),
                              color: tokens.gilt,
                              background: tokens.chrome,
                            ),
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: ayahStyle,
                  ),
                  if (translation != null)
                    Opacity(
                      opacity: after,
                      child: Padding(
                        padding: EdgeInsets.only(top: space.sm),
                        child: Column(
                          children: [
                            Text(
                              translation,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: tokens.onChromeMuted,
                                fontStyle: FontStyle.italic,
                                height: 1.5,
                              ),
                            ),
                            if (source != null && source.isNotEmpty) ...[
                              SizedBox(height: space.xxs),
                              Text(
                                source,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: tokens.onChromeMuted.withValues(
                                    alpha: tokens.onChromeMuted.a * 0.8,
                                  ),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The way back in, right under the ayah: reading and listening side by
/// side (stacked on narrow widths) in one gilt-edged bar, and the last radio
/// station as a quiet line under it.
class HomePickUpBar extends StatelessWidget {
  const HomePickUpBar({super.key, required this.state, required this.actions});

  final HomeDashboardView state;
  final HomeActions actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final language = Localizations.localeOf(context).languageCode;

    final summary = state.lastRead;
    final Widget reading;
    if (summary != null) {
      final surah = summary['surahNumber'] as int;
      final ayah = summary['ayahNumber'] as int? ?? 1;
      reading = _Half(
        key: const ValueKey('home-continue-reading'),
        tool: HomeQuranTool.quran,
        eyebrow: l10n.homeQuranReading,
        title:
            '${quran.getSurahNameLocalized(surah, language)}'
            '${format.separator}${format.number(ayah)}',
        meta: _pageAndJuz(context, surah, ayah),
        trailing: _Arrow(color: tokens.gilt),
        onTap: () => actions.openLastRead(summary),
      );
    } else {
      reading = _Half(
        key: const ValueKey('home-continue-reading'),
        tool: HomeQuranTool.quran,
        eyebrow: l10n.homeQuranReading,
        title: l10n.khatmaFromBeginningSubtitle,
        trailing: _Arrow(color: tokens.gilt),
        onTap: () => actions.openSurah(1, 1),
      );
    }

    final audio = state.lastAudio;
    final Widget listening;
    if (audio != null) {
      final surah = _audioSurah(audio);
      final at = _clock(context, audio.positionMs);
      listening = _Half(
        key: const ValueKey('home-continue-listening'),
        tool: HomeQuranTool.audio,
        eyebrow: l10n.homeQuranListening,
        title: surah == null
            ? audio.reciterName
            : '${quran.getSurahNameLocalized(surah, language)}'
                  '${format.separator}$at',
        meta: surah == null ? at : audio.reciterName,
        trailing: const _PlayDisc(),
        onTap: () => actions.openLastReciter(audio),
      );
    } else {
      listening = _Half(
        key: const ValueKey('home-continue-listening'),
        tool: HomeQuranTool.audio,
        eyebrow: l10n.homeQuranListening,
        title: l10n.homeQuranListenStart,
        trailing: const _PlayDisc(),
        onTap: actions.openAudio,
      );
    }

    final radius = BorderRadius.circular(tokens.radius.lg);
    final rule = tokens.gilt.withValues(alpha: 0.3);
    final bar = LayoutBuilder(
      builder: (context, box) {
        final across = box.maxWidth >= 520;
        return Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              color: tokens.onChrome.withValues(alpha: 0.06),
              border: Border.all(color: tokens.gilt.withValues(alpha: 0.45)),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: across
                  ? IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(child: reading),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: rule,
                            indent: space.sm,
                            endIndent: space.sm,
                          ),
                          Expanded(child: listening),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        reading,
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: rule,
                          indent: space.md,
                          endIndent: space.md,
                        ),
                        listening,
                      ],
                    ),
            ),
          ),
        );
      },
    );

    final station = state.lastStation;
    if (station == null) return bar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        bar,
        SizedBox(height: space.xxs),
        Center(
          child: _RadioLine(station: station, actions: actions),
        ),
      ],
    );
  }

  static String _pageAndJuz(BuildContext context, int surah, int ayah) {
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    try {
      return [
        l10n.pageLabel(format.number(quran.getPageNumber(surah, ayah))),
        l10n.mushafJuzHeader(format.number(quran.getJuzNumber(surah, ayah))),
      ].join(format.separator);
    } catch (_) {
      return format.localize(l10n.ayahNumber(ayah));
    }
  }

  /// The surah being heard, from the reciter's list (the saved index is
  /// the place in that list, not the surah's number).
  static int? _audioSurah(QuranAudioProgress audio) {
    try {
      final raw = audio.moshafSurahList;
      final list = raw is String
          ? raw.split(',').map((s) => int.parse(s.trim())).toList()
          : (raw as List).map((s) => int.parse('$s')).toList();
      final surah = list[audio.surahIndex];
      return surah >= 1 && surah <= 114 ? surah : null;
    } catch (_) {
      return null;
    }
  }

  static String _clock(BuildContext context, int ms) {
    final format = context.hudaFormat;
    final total = Duration(milliseconds: ms);
    final hours = total.inHours;
    final minutes = total.inMinutes % 60;
    final seconds = total.inSeconds % 60;
    final text = hours > 0
        ? '$hours:${'$minutes'.padLeft(2, '0')}:${'$seconds'.padLeft(2, '0')}'
        : '$minutes:${'$seconds'.padLeft(2, '0')}';
    return format.digits(text);
  }
}

/// What the Quran journey reads from Home's data, so the hero can be drawn
/// from the cubit's state or from fixtures alike.
class HomeDashboardView {
  const HomeDashboardView({
    this.lastRead,
    this.lastAudio,
    this.lastStation,
    required this.khatma,
  });

  final Map<String, dynamic>? lastRead;
  final QuranAudioProgress? lastAudio;
  final RadioStationProgress? lastStation;
  final KhatmaSnapshot khatma;
}

class _Half extends StatelessWidget {
  const _Half({
    super.key,
    required this.tool,
    required this.eyebrow,
    required this.title,
    this.meta,
    required this.trailing,
    required this.onTap,
  });

  final HomeQuranTool tool;
  final String eyebrow;
  final String title;
  final String? meta;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: [eyebrow, title, ?meta].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        splashColor: tokens.gilt.withValues(alpha: 0.12),
        highlightColor: tokens.gilt.withValues(alpha: 0.06),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: space.md,
              vertical: space.sm,
            ),
            child: Row(
              children: [
                HomePlate(art: homeQuranToolArt(tool), size: 40, round: true),
                SizedBox(width: space.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.capitals(eyebrow),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.eyebrow.copyWith(
                          color: tokens.gilt,
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: tokens.onChrome,
                          height: 1.25,
                        ),
                      ),
                      if (meta != null)
                        Text(
                          meta!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: tokens.onChromeMuted,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: space.xs),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.arrow_forward_rounded, size: 20, color: color);
}

class _PlayDisc extends StatelessWidget {
  const _PlayDisc();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.gilt,
        boxShadow: [
          BoxShadow(color: tokens.gilt.withValues(alpha: 0.3), blurRadius: 10),
        ],
      ),
      child: SizedBox.square(
        dimension: 34,
        child: Icon(Icons.play_arrow_rounded, size: 22, color: tokens.chrome),
      ),
    );
  }
}

class _RadioLine extends StatelessWidget {
  const _RadioLine({required this.station, required this.actions});

  final RadioStationProgress station;
  final HomeActions actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      button: true,
      label: '${l10n.continueRadio}, ${station.stationName}',
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('home-continue-radio'),
        onTap: () => actions.openLastStation(station),
        borderRadius: BorderRadius.circular(tokens.radius.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: space.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HomePlate(
                  art: homeQuranToolArt(HomeQuranTool.radio),
                  size: 26,
                  round: true,
                ),
                SizedBox(width: space.xs),
                Flexible(
                  child: Text(
                    station.stationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: tokens.onChrome,
                    ),
                  ),
                ),
                SizedBox(width: space.xs),
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.gilt,
                  ),
                  child: const SizedBox.square(dimension: 6),
                ),
                SizedBox(width: space.xxs),
                Text(
                  l10n.radioLive,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: tokens.gilt,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Khatma in the hero (owner's pick C2, 2026-12-12): an illuminated
/// band between two gilt rules, today's juzʾ as a gold numeral in a
/// double-ringed medallion, and beside it the day, today's portion, a fine
/// bar, the days left and "Read today's portion". Without a plan, or with a
/// finished one, one quiet invitation in a fine dashed frame.
class HomeKhatmaBand extends StatelessWidget {
  const HomeKhatmaBand({
    super.key,
    required this.khatma,
    required this.actions,
  });

  final KhatmaSnapshot khatma;
  final HomeActions actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final language = Localizations.localeOf(context).languageCode;
    final active =
        khatma.isActive &&
        !khatma.isCompleted &&
        khatma.totalDays > 0 &&
        khatma.startSurah != null &&
        khatma.startAyah != null;
    if (!active) {
      final done = khatma.isActive && khatma.isCompleted;
      return _Invitation(
        done: done,
        title: done ? l10n.khatmaCompletedMsg : l10n.khatmaStartNew,
        meta: done ? l10n.khatmaStartNew : l10n.khatmaChoosePace,
      );
    }

    final days = khatma.totalDays;
    final day = khatma.currentDay.clamp(0, days - 1);
    final left = math.max(0, days - khatma.currentDay);
    final startSurah = khatma.startSurah!;
    final startAyah = khatma.startAyah!;
    int juz;
    try {
      juz = quran.getJuzNumber(startSurah, startAyah);
    } catch (_) {
      juz = 1;
    }
    String place(int surah, int ayah) =>
        '${quran.getSurahNameLocalized(surah, language)}'
        ' ${format.number(ayah)}';
    final from = place(startSurah, startAyah);
    final to = khatma.endSurah != null && khatma.endAyah != null
        ? place(khatma.endSurah!, khatma.endAyah!)
        : null;
    // Read aloud as words; drawn with a gilt arrow between the two places.
    final portion = [
      format.localize(
        l10n.khatmaFromSurah(
          quran.getSurahNameLocalized(startSurah, language),
          startAyah,
        ),
      ),
      if (khatma.endSurah != null && khatma.endAyah != null)
        format.localize(
          l10n.khatmaToSurah(
            quran.getSurahNameLocalized(khatma.endSurah!, language),
            khatma.endAyah!,
          ),
        ),
    ].join(', ');
    final dayOf = format.localize(l10n.khatmaDayOf(day + 1, days));
    final eyebrow = context.type.eyebrow.copyWith(
      color: tokens.gilt,
      fontSize: 11,
    );
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: tokens.onChromeMuted,
      fontSize: 12.5,
    );

    final medallion = _JuzMedallion(
      juz: format.number(juz),
      label: l10n.khatmaStatJuz(1),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.capitals(
            '${l10n.khatmaLegendKhatma}${format.separator}$dayOf',
          ),
          style: eyebrow,
        ),
        SizedBox(height: space.xxs),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: from),
              if (to != null) ...[
                const TextSpan(text: ' '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 17,
                    color: tokens.gilt,
                  ),
                ),
                TextSpan(text: ' $to'),
              ],
            ],
          ),
          style: theme.textTheme.titleMedium?.copyWith(
            color: tokens.onChrome,
            height: 1.25,
          ),
        ),
        SizedBox(height: space.sm),
        _FineBar(progress: khatma.progress),
        SizedBox(height: space.xs),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: space.sm,
          runSpacing: space.xxs,
          children: [
            Text(format.localize(l10n.homeKhatmaDaysLeft(left)), style: muted),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.homeKhatmaReadToday,
                  style: muted?.copyWith(
                    color: tokens.gilt,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: space.xxs),
                Icon(Icons.arrow_forward_rounded, size: 15, color: tokens.gilt),
              ],
            ),
          ],
        ),
      ],
    );

    return Semantics(
      button: true,
      label: [
        l10n.khatmaLegendKhatma,
        dayOf,
        portion,
        format.percent(khatma.progress),
        format.localize(l10n.homeKhatmaDaysLeft(left)),
        l10n.homeKhatmaReadToday,
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('quran-khatma-region'),
        onTap: () => actions.openSurah(startSurah, startAyah),
        borderRadius: BorderRadius.circular(tokens.radius.md),
        splashColor: tokens.gilt.withValues(alpha: 0.1),
        highlightColor: tokens.gilt.withValues(alpha: 0.05),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _GiltRule(),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: space.xxs,
                vertical: space.md,
              ),
              child: Row(
                children: [
                  medallion,
                  SizedBox(width: space.md),
                  Expanded(child: words),
                ],
              ),
            ),
            const _GiltRule(),
          ],
        ),
      ),
    );
  }
}

/// A gilt rule that fades in from both ends to a small five-petal rosette.
class _GiltRule extends StatelessWidget {
  const _GiltRule();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final gilt = tokens.gilt.withValues(alpha: 0.6);
    Widget line(AlignmentGeometry from) => Expanded(
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: from,
            end: from == AlignmentDirectional.centerStart
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            colors: [gilt.withValues(alpha: 0), gilt],
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Row(
        children: [
          line(AlignmentDirectional.centerStart),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.space.xs),
            child: HomeRosette(color: tokens.gilt, size: 12),
          ),
          line(AlignmentDirectional.centerEnd),
        ],
      ),
    );
  }
}

class _JuzMedallion extends StatelessWidget {
  const _JuzMedallion({required this.juz, required this.label});

  final String juz;
  final String label;

  static const double size = 78;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: SizedBox.square(
        dimension: size + 10,
        child: CustomPaint(
          painter: _MedallionPainter(gilt: tokens.gilt, chrome: tokens.chrome),
          child: Center(
            child: SizedBox.square(
              dimension: size * 0.72,
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      juz,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: tokens.gilt,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                    Text(
                      context.capitals(label),
                      style: context.type.eyebrow.copyWith(
                        color: tokens.onChromeMuted,
                        fontSize: 10,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  const _MedallionPainter({required this.gilt, required this.chrome});

  final Color gilt;
  final Color chrome;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = _JuzMedallion.size / 2;
    final face = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r + 6,
      Paint()
        ..shader = RadialGradient(
          colors: [gilt.withValues(alpha: 0.28), gilt.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r + 6)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.3),
          colors: [
            Color.lerp(chrome, gilt, 0.22)!,
            chrome.withValues(alpha: 0.6),
          ],
        ).createShader(face),
    );
    canvas.drawCircle(
      c,
      r + 2,
      Paint()
        ..color = gilt.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = gilt.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      c,
      r + 4,
      Paint()
        ..color = gilt.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_MedallionPainter old) =>
      old.gilt != gilt || old.chrome != chrome;
}

class _FineBar extends StatelessWidget {
  const _FineBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ExcludeSemantics(
      child: Container(
        height: 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          color: tokens.onChrome.withValues(alpha: 0.14),
        ),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: progress.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: tokens.gilt,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _Invitation extends StatelessWidget {
  const _Invitation({
    required this.done,
    required this.title,
    required this.meta,
  });

  final bool done;
  final String title;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final radius = tokens.radius.lg;
    return Semantics(
      button: true,
      label: '$title, $meta',
      excludeSemantics: true,
      child: CustomPaint(
        painter: _DashedFrame(
          color: tokens.gilt.withValues(alpha: 0.45),
          radius: radius,
        ),
        child: InkWell(
          key: const ValueKey('quran-khatma-region'),
          onTap: () => showKhatmaSheet(context),
          borderRadius: BorderRadius.circular(radius),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: space.md,
              vertical: space.sm,
            ),
            child: Row(
              children: [
                CustomPaint(
                  size: const Size.square(34),
                  painter: _HizbStarPainter(
                    color: tokens.gilt,
                    fill: done ? tokens.gilt.withValues(alpha: 0.3) : null,
                  ),
                ),
                SizedBox(width: space.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: tokens.onChrome,
                        ),
                      ),
                      Text(
                        meta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.onChromeMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: space.xs),
                Icon(
                  done ? Icons.arrow_forward_rounded : Icons.add_rounded,
                  color: tokens.gilt,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedFrame extends CustomPainter {
  const _DashedFrame({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedFrame old) =>
      old.color != color || old.radius != radius;
}

/// The ۞ mark that opens a hizb in the mushaf: two squares turned to an
/// eight-pointed star around a small circle.
class _HizbStarPainter extends CustomPainter {
  const _HizbStarPainter({required this.color, this.fill});

  final Color color;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.42;
    final star = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final d = i.isEven ? r : r * 0.78;
      final p = c + Offset(math.cos(a), math.sin(a)) * d;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    if (fill != null) canvas.drawPath(star, Paint()..color = fill!);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(star, line);
    canvas.drawCircle(c, r * 0.34, line);
  }

  @override
  bool shouldRepaint(_HizbStarPainter old) =>
      old.color != color || old.fill != fill;
}
