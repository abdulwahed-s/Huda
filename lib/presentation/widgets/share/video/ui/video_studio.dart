import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/video/video_reciter_choice.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:huda/presentation/widgets/share/share_names.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_look.dart';
import 'package:huda/presentation/widgets/surah/quran_range.dart';

import 'film_player.dart';
import 'huda_slate.dart';
import 'video_art.dart';
import 'video_job_view.dart';
import 'video_kit.dart';
import 'video_looks.dart';
import 'video_maker.dart';
import 'video_texts.dart';

/// The share sheet's two modes: the image studio and, beside it, the video
/// studio, switched by Image | Video in the title row. Both stay alive
/// while the sheet is open, so switching keeps every choice. A started
/// video takes the sheet in place (its progress, then the result).
class ShareModes extends StatefulWidget {
  const ShareModes({
    super.key,
    required this.title,
    required this.image,
    this.video,
    this.card = false,
    this.jobs,
  });

  final String title;

  /// The image studio.
  final Widget image;

  /// The video studio; [started] takes the sheet to the job. Null hides
  /// Video (Linux, the web, a card with no film).
  final Widget Function(BuildContext context, ValueChanged<VideoJob> started)?
  video;

  /// A card: "Back to cards" while it is made.
  final bool card;
  final VideoRenderJobs? jobs;

  @override
  State<ShareModes> createState() => _ShareModesState();
}

class _ShareModesState extends State<ShareModes> {
  bool _video = false, _studio = false;
  VideoJob? _job;

  void _mode(bool video) {
    if (video == _video) return;
    setState(() {
      _video = video;
      _studio |= video;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final video = widget.video;
    final large = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    final modes = video == null
        ? null
        : ShareModeSwitch(
            video: _video,
            onChanged: _mode,
            image: l.videoModeImage,
            film: l.videoModeVideo,
          );
    final job = _job;
    // A card whose wording has no film (a day's options across cards).
    final showVideo = _video && video != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: job != null,
          child: TickerMode(
            enabled: job == null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShareSheetHead(
                  title: widget.title,
                  trailing: large ? null : modes,
                  below: large ? modes : null,
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Offstage(
                        offstage: showVideo,
                        child: TickerMode(
                          enabled: !showVideo,
                          child: widget.image,
                        ),
                      ),
                      if (_studio && video != null)
                        Offstage(
                          offstage: !showVideo,
                          child: TickerMode(
                            enabled: showVideo && job == null,
                            child: video(
                              context,
                              (job) => setState(() => _job = job),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (job != null)
          VideoJobView(
            key: ValueKey(job.id),
            job: job,
            jobs: widget.jobs,
            card: widget.card,
            // Cancelled: back to the studio as it was.
            onMakeAgain: () => setState(() => _job = null),
          ),
      ],
    );
  }
}

/// What [VideoStudio] edits besides the maker: the Quran range (shared
/// with Image) and the names on a card (shared with Image).
class VideoStudio extends StatefulWidget {
  const VideoStudio({
    super.key,
    required this.subject,
    required this.onStarted,
    this.range,
    this.onRange,
    this.fontFamily,
    this.names,
    this.onShareText,
    this.onCopyText,
    this.jobs,
  });

  final VideoSubject subject;
  final ValueChanged<VideoJob> onStarted;

  /// The surah's ayat for Verses (Quran).
  final QuranRange? range;
  final void Function(int first, int last)? onRange;
  final String? fontFamily;

  /// The names as typed (cards), shared with Image.
  final ValueNotifier<(String?, String?)>? names;
  final VoidCallback? onShareText;
  final FutureOr<void> Function()? onCopyText;
  final VideoRenderJobs? jobs;

  @override
  State<VideoStudio> createState() => _VideoStudioState();
}

class _VideoStudioState extends State<VideoStudio>
    with TickerProviderStateMixin {
  VideoRenderJobs get _jobs => widget.jobs ?? VideoRenderJobs.instance;
  VideoMaker? _maker;
  VideoMaker get maker => _maker!;

  /// Ticks when anything changes, so an open tool sheet follows.
  final _changes = ValueNotifier<int>(0);
  String? _open;
  bool _starting = false;

  final _audio = StudioAudio();
  FilmPlayer? _player;
  bool _muted = false;

  /// What the stage shows, for telling a real change from a measured length.
  Object? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Image is in front, or the video is being made.
    if (!TickerMode.valuesOf(context).enabled) _stop(rebuild: false);
    final language = Localizations.localeOf(context).languageCode;
    if (_maker?.language == language) return;
    final old = _maker;
    _maker = VideoMaker(
      subject: widget.subject,
      language: language,
      jobs: _jobs,
    )..addListener(_changed);
    if (old != null) {
      maker.options = old.options;
      old
        ..removeListener(_changed)
        ..dispose();
    }
    final names = widget.names?.value;
    if (names != null) maker.setNames(names.$1, names.$2);
  }

  @override
  void initState() {
    super.initState();
    widget.names?.addListener(_namesChanged);
    _lifecycle = AppLifecycleListener(onHide: _stop);
  }

  late final AppLifecycleListener _lifecycle;

  @override
  void didUpdateWidget(VideoStudio old) {
    super.didUpdateWidget(old);
    if (old.names != widget.names) {
      old.names?.removeListener(_namesChanged);
      widget.names?.addListener(_namesChanged);
    }
    switch ((old.subject, widget.subject)) {
      case (QuranVideoSubject a, QuranVideoSubject b)
          when a.first != b.first || a.last != b.last:
        maker.setRange(b.first, b.last);
      case (CardVideoSubject a, CardVideoSubject b)
          when a.wording != b.wording || a.title != b.title:
        maker.setWording(b.wording, b.title);
      default:
    }
  }

  void _namesChanged() {
    final names = widget.names?.value;
    if (names != null && _maker != null) maker.setNames(names.$1, names.$2);
  }

  void _changed() {
    if (!mounted) return;
    // A range set by the sheet's own rebuild: an open tool sheet (another
    // route) follows after this frame.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
      return;
    }
    final shown = _stillKey(
      AppLocalizations.of(context)!,
      VideoDigits.of(context),
    );
    if (shown != _shown) _stop(rebuild: false);
    _shown = shown;
    setState(() {});
    _changes.value++;
  }

  // ---------------------------------------------------------- preview

  void _play() {
    if (_player case final player?) return player.toggle();
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    HudaHaptics.selection(context);
    final player = FilmPlayer(
      vsync: this,
      audio: _audio,
      muted: _muted,
      onEnd: _stop,
    );
    _shown = _stillKey(l, digits);
    setState(() => _player = player..addListener(_played));
    unawaited(
      player.start(
        () => maker.preview(
          l,
          digits,
          onSilent: () {
            if (mounted && _player == player) {
              showHudaToast(context, message: l.videoFailOffline);
            }
          },
        ),
        title: maker.title(l, digits),
      ),
    );
  }

  /// A film that is playing starts again, so that the choice is seen or
  /// heard.
  void _choose(VoidCallback change) {
    final player = _player;
    final playing = player != null && (player.film == null || player.playing);
    _stop();
    change();
    if (playing) _play();
  }

  void _setNature(bool on) => _choose(() => maker.setNature(on));

  void _setLook(QuranLook look) {
    if (look != maker.options.look) _choose(() => maker.pickLook(look));
  }

  void _played() {
    if (mounted) setState(() {});
  }

  void _stop({bool rebuild = true}) {
    final player = _player;
    if (player == null) return;
    _player = null;
    player
      ..removeListener(_played)
      ..stop();
    // The stage may still be painting it in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => player.dispose());
    if (rebuild && mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.names?.removeListener(_namesChanged);
    _maker
      ?..removeListener(_changed)
      ..dispose();
    _changes.dispose();
    _lifecycle.dispose();
    _player?.dispose();
    _player = null;
    _audio.dispose();
    super.dispose();
  }

  bool get _card => maker.subject is CardVideoSubject;

  // ------------------------------------------------------------- make

  Future<void> _make() async {
    if (_starting) return;
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    HudaHaptics.selection(context);
    _stop();
    setState(() => _starting = true);
    try {
      do {
        await maker.ready;
        if (!mounted) return;
      } while (maker.translationLoading);
      final job = _jobs.enqueue(maker.request(l, digits));
      VideoJobArt.remember(job, maker);
      widget.onStarted(job);
    } catch (e) {
      debugPrint('Video start: $e');
      if (mounted) showHudaToast(context, message: l.videoFailOther);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _more() async {
    final l = AppLocalizations.of(context)!;
    final choice = await showHudaSheet<int>(
      context: context,
      title: l.cardsMore,
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.onCopyText != null)
            HudaSettingsRow(
              key: const ValueKey('share_copy_text'),
              icon: Icons.copy_rounded,
              title: l.copyText,
              subtitle: l.cardsCopyTextHint,
              onTap: () => Navigator.of(sheet).pop(1),
            ),
          if (widget.onShareText != null)
            HudaSettingsRow(
              key: const ValueKey('share_text'),
              icon: Icons.notes_rounded,
              title: l.shareAsText,
              subtitle: l.cardsShareTextHint,
              onTap: () => Navigator.of(sheet).pop(2),
            ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 1) {
      await widget.onCopyText?.call();
      if (mounted) showHudaToast(context, message: l.copiedToClipboard);
    } else {
      widget.onShareText?.call();
    }
  }

  // ------------------------------------------------------------ tools

  List<VideoTool> _tools(AppLocalizations l) => [
    if (_card)
      VideoTool(
        'names',
        l.cardsNames,
        Icons.person_outline_rounded,
        on: _open == 'names',
      )
    else if ((widget.range?.count ?? 0) > 1)
      VideoTool(
        'verses',
        l.shareVerses,
        Icons.format_list_numbered_rounded,
        on: _open == 'verses',
      ),
    if (maker.options.recited)
      VideoTool(
        'reciter',
        l.videoReciter,
        Icons.record_voice_over_outlined,
        on: _open == 'reciter',
      ),
    VideoTool(
      'nature',
      l.videoNature,
      Icons.water_drop_outlined,
      on: maker.options.nature && maker.hasNature,
      semantics: l.videoNatureSounds,
      toggle: true,
      enabled: maker.hasNature,
    ),
    VideoTool(
      'options',
      l.videoOptions,
      Icons.tune_rounded,
      on: _open == 'options',
    ),
  ];

  /// Reciter is a tall picker; the others are small sheets over the studio.
  Future<void> _openTool(VideoTool tool) async {
    if (_open != null) return;
    if (tool.id == 'nature') return _setNature(!maker.options.nature);
    final tall = tool.id == 'reciter';
    _stop();
    setState(() => _open = tool.id);
    try {
      await showHudaSheet<void>(
        context: context,
        title: tool.label,
        expand: tall,
        maxDialogWidth: tall ? 640 : 560,
        builder: (sheet) => ListenableBuilder(
          listenable: _changes,
          builder: (context, _) {
            if (_maker == null || !mounted) return const SizedBox.shrink();
            final panel = _panel(context, tool.id, sheet: true);
            return tall ? _TallPanel(title: tool.label, child: panel) : panel;
          },
        ),
      );
    } finally {
      _audio.stopSample();
      if (mounted) setState(() => _open = null);
    }
  }

  Widget _panel(BuildContext context, String id, {bool sheet = false}) =>
      switch (id) {
        'verses' => _versesPanel(context),
        'reciter' => _ReciterPanel(
          maker: maker,
          audio: _audio,
          onPicked: sheet ? () => Navigator.of(context).maybePop() : null,
        ),
        'names' => ShareNames(
          allowRecipient: true,
          enabled: true,
          studio: true,
          initial: switch (maker.subject) {
            CardVideoSubject(:final from, :final to) => (from ?? '', to ?? ''),
            _ => null,
          },
          onChanged: (from, to) {
            maker.setNames(from, to);
            widget.names?.value = (from, to);
          },
        ),
        _ => _optionsPanel(context),
      };

  Widget _versesPanel(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final s = maker.subject as QuranVideoSubject;
    final range = widget.range!;
    final digits = VideoDigits.of(context);
    final parts = maker.options.split && maker.splittable
        ? maker.plan(l, digits).parts.length
        : 1;
    final translation =
        maker.translatable &&
        maker.translation != null &&
        maker.options.kind != VideoKind.mushaf;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AyahSteppers(
          data: range,
          first: s.first,
          last: s.last,
          fontFamily: widget.fontFamily,
          onChange: widget.onRange,
        ),
        if (parts > 1)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, top: 8),
            child: Text(
              digits.text(l.videoPartsCount(parts)),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (translation) ...[
          SizedBox(height: context.tokens.space.sm),
          HudaTickOption(
            key: const ValueKey('video_translation'),
            label: l.shareIncludeTranslation,
            icon: Icons.translate_rounded,
            value: maker.options.translated,
            onChanged: (v) {
              HudaHaptics.selection(context);
              maker.options = maker.options.copyWith(translated: v);
            },
          ),
        ],
      ],
    );
  }

  Widget _qualityRow(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final large = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    final o = maker.options;
    final choice = VideoSegments<VideoQuality>(
      key: const ValueKey('video_quality'),
      values: const [VideoQuality.full, VideoQuality.fast],
      labels: const ['1080p', '720p'],
      selected: o.quality,
      onChanged: maker.setQuality,
    );
    return SettingsCard([
      HudaSettingsRow(
        icon: Icons.high_quality_outlined,
        title: l.videoQuality,
        subtitle: o.quality == VideoQuality.fast ? l.videoFaster : null,
        trailing: large ? null : choice,
      ),
      if (large)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(width: double.infinity, child: choice),
        ),
    ]);
  }

  /// The Mushaf whose pages are shown, when there are more than one.
  Widget _editionRow(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final editions = [for (final m in maker.mushafs) m.pack];
    return SettingsCard([
      HudaSettingsRow(
        icon: Icons.menu_book_outlined,
        title: l.videoLookMushaf,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: SizedBox(
          width: double.infinity,
          child: VideoSegments<MushafPack>(
            key: const ValueKey('video_mushaf'),
            values: editions,
            labels: [
              for (final pack in editions)
                switch (pack) {
                  MushafPack.hafs => l.videoMushafHafs,
                  MushafPack.tajweed => l.videoMushafTajweed,
                  MushafPack.indopak => l.videoMushafIndopak,
                },
            ],
            selected: maker.mushaf!.pack,
            onChanged: maker.pickMushaf,
          ),
        ),
      ),
    ]);
  }

  Widget _optionsPanel(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final space = context.tokens.space;
    final o = maker.options;
    void split(bool v) => maker.setSplit(enabled: v);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((o.look?.mushaf ?? false) && maker.mushafs.length > 1) ...[
          _editionRow(context),
          SizedBox(height: space.md),
        ],
        _qualityRow(context),
        if (maker.splittable) ...[
          SizedBox(height: space.md),
          SettingsCard([
            HudaSettingsRow(
              icon: Icons.view_week_outlined,
              title: l.videoSplit,
              trailing: Switch(
                key: const ValueKey('video_split'),
                value: o.split,
                onChanged: split,
              ),
              onTap: () => split(!o.split),
            ),
            if (o.split)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: VideoSegments<int>(
                    key: const ValueKey('video_split_seconds'),
                    values: VideoSplit.choices,
                    labels: [
                      for (final v in VideoSplit.choices)
                        digits.text(l.videoSeconds(v)),
                    ],
                    selected: o.splitSeconds,
                    onChanged: (v) => maker.setSplit(seconds: v),
                  ),
                ),
              ),
          ], footer: o.split ? l.videoSplitHint : null),
        ],
      ],
    );
  }

  /// A card with its ayah recited, or its message alone.
  Widget _recitedChoice(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SizedBox(
      width: double.infinity,
      child: VideoSegments<bool>(
        key: const ValueKey('video_sound'),
        values: const [true, false],
        labels: [l.videoRecited, l.videoSilent],
        selected: maker.options.recited,
        onChanged: maker.setRecited,
      ),
    );
  }

  /// Wide windows: with or without the recitation (a card), the reciter and
  /// the nature sounds together.
  Widget _soundPanel(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final o = maker.options;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final nature = maker.hasNature ? _setNature : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_card) ...[
          _recitedChoice(context),
          SizedBox(height: context.tokens.space.md),
        ],
        SettingsCard([
          if (o.recited)
            HudaSettingsRow(
              key: const ValueKey('video_tool_reciter'),
              icon: Icons.record_voice_over_outlined,
              title: l.videoReciter,
              subtitle: maker.reciter.name,
              trailing: Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: () => unawaited(_reciterSheet(context)),
            ),
          HudaSettingsRow(
            icon: Icons.water_drop_outlined,
            title: l.videoNatureSounds,
            trailing: Switch(
              key: const ValueKey('video_nature'),
              value: o.nature && maker.hasNature,
              onChanged: nature,
            ),
            onTap: nature == null ? null : () => nature(!o.nature),
          ),
        ]),
      ],
    );
  }

  Future<void> _reciterSheet(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    _stop();
    await showHudaSheet<void>(
      context: context,
      title: l.videoReciter,
      expand: true,
      maxDialogWidth: 640,
      builder: (sheet) => ListenableBuilder(
        listenable: _changes,
        builder: (context, _) => _TallPanel(
          title: l.videoReciter,
          child: _ReciterPanel(
            maker: maker,
            audio: _audio,
            onPicked: () => Navigator.of(sheet).maybePop(),
          ),
        ),
      ),
    );
    _audio.stopSample();
  }

  // ------------------------------------------------------------ stage

  Object _stillKey(AppLocalizations l, VideoDigits digits) {
    final o = maker.options;
    return (
      'studio',
      maker.subject,
      (o.look, maker.mushaf?.pack),
      // Its first part has a reference of its own.
      o.split && maker.splittable ? o.splitSeconds : null,
      o.translated,
      o.recited,
      maker.translation?.identifier,
      maker.reciter.id,
      digits.system,
      l.localeName,
    );
  }

  Widget _stage(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final tokens = context.tokens;
    final plan = maker.translationLoading ? null : maker.plan(l, digits);
    final parts = plan == null || !maker.options.split || !maker.splittable
        ? 1
        : plan.parts.length;
    final Widget picture;
    if (maker.translationLoading) {
      picture = ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: Center(child: HudaLampSpinner(size: 22, color: tokens.ornament)),
      );
    } else {
      // As sharp as the film that starts on top of it.
      picture = LayoutBuilder(
        builder: (context, box) => VideoStill(
          key: const ValueKey('video_still'),
          // Where a page turns depends on when the words are recited.
          stillKey: (_stillKey(l, digits), maker.timed),
          film: () => maker.firstFilm(l, digits),
          width: (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
              .clamp(540, 900)
              .round(),
          radius: 0,
        ),
      );
    }
    final player = _player, film = player?.film;
    final playing = player?.playing ?? false;
    final total = plan == null ? null : videoClock(digits, plan.seconds);
    return FilmStage(
      onTap: total == null ? null : _play,
      tapLabel: playing ? l.pause : null,
      start: total == null
          ? null
          : film == null
          ? StagePill(
              key: const ValueKey('video_preview'),
              icon: Icons.play_arrow_rounded,
              busy: player != null,
              text: total,
              tabular: true,
              label: l.videoPreview,
              onTap: _play,
            )
          : ValueListenableBuilder(
              valueListenable: player!.time,
              builder: (context, t, _) => StagePill(
                key: const ValueKey('video_playing'),
                icon: !playing
                    ? Icons.play_arrow_rounded
                    : _muted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                text: '${videoClock(digits, t, down: true)} / $total',
                tabular: true,
                label: playing ? l.videoSound : l.videoPreview,
                toggled: playing ? !_muted : null,
                onTap: playing ? () => player.muted = _muted = !_muted : _play,
              ),
            ),
      end: [
        if (parts > 1) StagePill(text: digits.text(l.videoPartsCount(parts))),
      ],
      child: film == null
          ? picture
          : Stack(fit: StackFit.expand, children: [picture, FilmView(player!)]),
    );
  }

  Widget _makeButton(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final digits = VideoDigits.of(context);
    final plan = maker.translationLoading ? null : maker.plan(l, digits);
    final time = plan == null ? null : maker.makeTime(plan.seconds);
    final long = time != null && time > const Duration(minutes: 5)
        ? l.videoToMake(videoDuration(l, digits, time))
        : null;
    final onPressed = _starting ? null : _make;
    final icon = _starting
        ? HudaLampSpinner(size: 18, color: scheme.onPrimary)
        : const HudaSlate();
    if (long == null) {
      return FilledButton.icon(
        key: const ValueKey('video_make'),
        onPressed: onPressed,
        icon: icon,
        label: Text(l.videoStart, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }
    return FilledButton(
      key: const ValueKey('video_make'),
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.videoStart, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            long,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onPrimary.withValues(alpha: .78),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final more = widget.onShareText != null || widget.onCopyText != null;
    return VideoFooter(
      children: [
        if (more)
          IconButton.outlined(
            key: const ValueKey('share_more'),
            tooltip: l.cardsMore,
            onPressed: _more,
            icon: Icon(Icons.more_horiz_rounded, semanticLabel: l.cardsMore),
          ),
        Expanded(child: _makeButton(context)),
      ],
    );
  }

  Widget _compact(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final tools = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_card)
          Padding(
            padding: EdgeInsets.fromLTRB(space.xl, space.md, space.xl, 0),
            child: _recitedChoice(context),
          )
        else
          Padding(
            padding: EdgeInsets.only(top: space.sm),
            child: LookStrip(maker: maker, onChosen: _setLook),
          ),
        Padding(
          padding: EdgeInsets.all(space.md),
          child: ToolRow(
            tools: _tools(l),
            onTap: _starting ? null : (t) => unawaited(_openTool(t)),
          ),
        ),
      ],
    );
    final stage = Padding(
      padding: EdgeInsets.fromLTRB(space.md, space.sm, space.md, 0),
      child: _stage(context),
    );
    if (MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3) {
      // Large text: the sheet scrolls and the film keeps a readable size.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 400, child: stage),
                  tools,
                ],
              ),
            ),
          ),
          _footer(context),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: stage),
        tools,
        _footer(context),
      ],
    );
  }

  /// Wide windows: the film beside one column with everything else.
  Widget _side(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final space = context.tokens.space;
    final sections = <(String, Widget)>[
      if (_card)
        (l.cardsNames, _panel(context, 'names'))
      else ...[
        (l.videoLook, LookGrid(maker: maker, onChosen: _setLook)),
        if ((widget.range?.count ?? 0) > 1)
          (
            l.shareVerses,
            VideoDisclosure(
              key: const ValueKey('video_tool_verses'),
              icon: Icons.format_list_numbered_rounded,
              label: maker.title(l, digits),
              onTap: () => unawaited(
                _openTool(
                  VideoTool(
                    'verses',
                    l.shareVerses,
                    Icons.format_list_numbered_rounded,
                  ),
                ),
              ),
            ),
          ),
      ],
      (l.videoSound, _soundPanel(context)),
      (l.videoOptions, _optionsPanel(context)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              space.lg,
              space.xs,
              space.lg,
              space.md,
            ),
            children: [
              for (final (i, (title, child)) in sections.indexed) ...[
                if (i > 0) SizedBox(height: space.lg),
                HudaSectionHeader(title),
                child,
              ],
            ],
          ),
        ),
        _footer(context),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    return LayoutBuilder(
      builder: (context, box) {
        if (!AdaptivePanes.showsTwoPanes(
          box.maxWidth,
          context.fold,
          twoPaneMinWidth: 760,
        )) {
          return _compact(context);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 56,
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  space.lg,
                  space.xs,
                  space.sm,
                  space.lg,
                ),
                child: _stage(context),
              ),
            ),
            Expanded(flex: 44, child: _side(context)),
          ],
        );
      },
    );
  }
}

/// The pinned bar under a video view (as the image studio's).
class VideoFooter extends StatelessWidget {
  const VideoFooter({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final space = tokens.space;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant,
            width: tokens.stroke.hairline,
          ),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          space.md,
          space.sm,
          space.md,
          space.sm + MediaQuery.paddingOf(context).bottom,
        ),
        child: Row(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) SizedBox(width: space.xs),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// A tall picker's body: its head (with the dialog's close), then the
/// scrolling content.
class _TallPanel extends StatelessWidget {
  const _TallPanel({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShareSheetHead(title: title),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              space.xl,
              space.sm,
              space.xl,
              space.xl + MediaQuery.paddingOf(context).bottom,
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ reciters

/// The reciters a video can use (Arabic editions with ayah-by-ayah audio),
/// each recitation once, in the reader's order and names. Until the reader
/// has loaded its list, the ones Huda knows by itself.
List<(String, String)> videoReciters(String language, VideoReciter chosen) {
  final out = <(String, String)>[];
  void add(String id) {
    final same = VideoReciter.recitation(id);
    if (out.any((r) => VideoReciter.recitation(r.$1) == same)) return;
    final reciter = same == VideoReciter.recitation(chosen.id)
        ? chosen
        : VideoReciter.resolve(
            id,
            language: language,
            name: VideoReciterChoice.nameOf(id, language),
          );
    out.add((reciter.id, reciter.name));
  }

  try {
    final raw = CacheHelper.sharedPreferences.getString(
      VideoReciterChoice.readersKey,
    );
    final data = raw == null ? null : (jsonDecode(raw) as Map)['data'];
    if (data is List) {
      for (final e in data) {
        final id = e is Map ? e['identifier'] : null;
        if (id is String && VideoReciter.hasPerAyahAudio(id)) add(id);
      }
    }
  } catch (_) {}
  if (out.isEmpty) VideoReciter.known.keys.forEach(add);
  if (!out.any((r) => r.$1 == chosen.id)) {
    out.insert(0, (chosen.id, chosen.name));
  }
  add(VideoReciter.alafasyId);
  return out;
}

/// Reciter: the reader's own list style (outlined rows, a check on the chosen
/// one). Each can be heard reciting the video's first ayah before it is
/// chosen.
class _ReciterPanel extends StatelessWidget {
  const _ReciterPanel({
    required this.maker,
    required this.audio,
    this.onPicked,
  });
  final VideoMaker maker;
  final StudioAudio audio;
  final VoidCallback? onPicked;

  Future<void> _hear(BuildContext context, String id, String name) async {
    HudaHaptics.selection(context);
    final message = AppLocalizations.of(context)!.videoFailOffline;
    final heard = await audio.toggleSample(
      id,
      () => maker.sample(id),
      title: name,
    );
    if (!heard && context.mounted) showHudaToast(context, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reciters = videoReciters(maker.language, maker.reciter);

    Widget row(String id, String name) {
      final chosen = id == maker.reciter.id, heard = audio.sample == id;
      final button = heard
          ? IconButton.filled(
              key: ValueKey('video_hear_$id'),
              tooltip: l.stop,
              onPressed: () => unawaited(_hear(context, id, name)),
              icon: audio.sampleLoading
                  ? HudaLampSpinner(size: 18, color: scheme.onPrimary)
                  : const Icon(Icons.stop_rounded),
            )
          : IconButton.filledTonal(
              key: ValueKey('video_hear_$id'),
              tooltip: l.play,
              onPressed: () => unawaited(_hear(context, id, name)),
              icon: const Icon(Icons.play_arrow_rounded),
            );
      return Material(
        color: chosen
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: tokens.radius.control,
          side: BorderSide(
            color: chosen ? scheme.primary : scheme.outlineVariant,
            width: chosen ? tokens.stroke.fine : tokens.stroke.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                space.xs,
                space.xs,
                0,
                space.xs,
              ),
              child: button,
            ),
            Expanded(
              child: Semantics(
                button: true,
                selected: chosen,
                child: InkWell(
                  key: ValueKey('video_reciter_$id'),
                  onTap: () {
                    HudaHaptics.selection(context);
                    maker.pickReciter(id);
                    onPicked?.call();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: space.sm,
                        vertical: space.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: theme.textTheme.labelLarge),
                                if (heard) ...[
                                  const SizedBox(height: 6),
                                  ExcludeSemantics(
                                    child: LinearProgressIndicator(
                                      value: audio.progress,
                                      minHeight: 3,
                                      borderRadius: BorderRadius.circular(2),
                                      backgroundColor: scheme.outlineVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (chosen) ...[
                            SizedBox(width: space.sm),
                            Icon(Icons.check_rounded, color: scheme.primary),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, (id, name)) in reciters.indexed) ...[
            if (i > 0) SizedBox(height: space.xs),
            row(id, name),
          ],
        ],
      ),
    );
  }
}
