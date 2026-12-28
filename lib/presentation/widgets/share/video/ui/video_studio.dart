import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import 'package:huda/presentation/widgets/share/video/engine/film.dart'
    hide FilmStage;
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';
import 'package:huda/presentation/widgets/surah/quran_range.dart';

import 'video_art.dart';
import 'video_job_view.dart';
import 'video_kit.dart';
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

class _VideoStudioState extends State<VideoStudio> {
  VideoRenderJobs get _jobs => widget.jobs ?? VideoRenderJobs.instance;
  VideoMaker? _maker;
  VideoMaker get maker => _maker!;

  /// Ticks when anything changes, so an open tool sheet follows.
  final _changes = ValueNotifier<int>(0);
  String? _open;
  bool _playing = false, _starting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
  }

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
    setState(() => _playing = false);
    _changes.value++;
  }

  @override
  void dispose() {
    widget.names?.removeListener(_namesChanged);
    _maker
      ?..removeListener(_changed)
      ..dispose();
    _changes.dispose();
    super.dispose();
  }

  bool get _card => maker.subject is CardVideoSubject;

  /// Painting the same Mushaf pages as a running Mushaf job waits for it.
  bool get _blocked =>
      maker.options.kind == VideoKind.mushaf &&
      _jobs.current?.kind == VideoKind.mushaf;

  // ------------------------------------------------------------- make

  Future<void> _make() async {
    if (_starting) return;
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    HudaHaptics.selection(context);
    setState(() {
      _starting = true;
      _playing = false;
    });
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
    if (_card) ...[
      VideoTool(
        'names',
        l.cardsNames,
        Icons.person_outline_rounded,
        on: _open == 'names',
      ),
      VideoTool(
        'sound',
        l.videoSound,
        maker.options.recited
            ? Icons.volume_up_outlined
            : Icons.volume_off_outlined,
        on: _open == 'sound',
      ),
    ] else ...[
      VideoTool(
        'look',
        l.videoLook,
        Icons.palette_outlined,
        on: _open == 'look',
      ),
      if ((widget.range?.count ?? 0) > 1)
        VideoTool(
          'verses',
          l.shareVerses,
          Icons.format_list_numbered_rounded,
          on: _open == 'verses',
        ),
      VideoTool(
        'reciter',
        l.videoReciter,
        Icons.record_voice_over_outlined,
        on: _open == 'reciter',
      ),
    ],
    VideoTool(
      'options',
      l.videoOptions,
      Icons.tune_rounded,
      on: _open == 'options',
    ),
  ];

  /// Look and Reciter are tall pickers; the others are small sheets over
  /// the studio.
  Future<void> _openTool(VideoTool tool) async {
    if (_open != null) return;
    final tall = tool.id == 'look' || tool.id == 'reciter';
    setState(() {
      _open = tool.id;
      _playing = false;
    });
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
      if (mounted) setState(() => _open = null);
    }
  }

  Widget _panel(BuildContext context, String id, {bool sheet = false}) =>
      switch (id) {
        'look' => _LookPanel(maker: maker, blocked: _blocked),
        'verses' => _versesPanel(context),
        'reciter' => _ReciterPanel(
          maker: maker,
          onPicked: sheet ? () => Navigator.of(context).maybePop() : null,
        ),
        'sound' => _soundPanel(context),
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

  Widget _closingRow(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final o = maker.options;
    void toggle(bool v) => maker.options = o.copyWith(closingFrame: v);
    return SettingsCard([
      HudaSettingsRow(
        icon: Icons.auto_awesome_outlined,
        title: l.videoClosingFrame,
        trailing: Switch(
          key: const ValueKey('video_closing'),
          value: o.closingFrame,
          onChanged: toggle,
        ),
        onTap: () => toggle(!o.closingFrame),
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
        _qualityRow(context),
        if (!_card && maker.splittable) ...[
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
        if (maker.closes) ...[
          SizedBox(height: space.md),
          _closingRow(context),
        ],
      ],
    );
  }

  Widget _soundPanel(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final o = maker.options;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          child: VideoSegments<bool>(
            key: const ValueKey('video_sound'),
            values: const [true, false],
            labels: [l.videoRecited, l.videoSilent],
            selected: o.recited,
            onChanged: (v) => maker.options = o.copyWith(recited: v),
          ),
        ),
        if (o.recited) ...[
          SizedBox(height: context.tokens.space.md),
          SettingsCard([
            HudaSettingsRow(
              key: const ValueKey('video_reciter_row'),
              icon: Icons.record_voice_over_rounded,
              title: l.videoReciter,
              subtitle: maker.reciter.name,
              trailing: Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onTap: () => unawaited(_reciterSheet(context)),
            ),
          ]),
        ],
      ],
    );
  }

  Future<void> _reciterSheet(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return showHudaSheet<void>(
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
            onPicked: () => Navigator.of(sheet).maybePop(),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ stage

  Object _stillKey(AppLocalizations l, VideoDigits digits) {
    final o = maker.options;
    return (
      'studio',
      maker.subject,
      o.kind,
      (o.look, maker.mushaf?.pack),
      o.translated,
      o.recited,
      o.closingFrame,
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
    final blocked = _blocked;
    final Widget picture;
    if (maker.translationLoading) {
      picture = ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: Center(child: HudaLampSpinner(size: 22, color: tokens.ornament)),
      );
    } else if (_playing && !blocked) {
      picture = _LiveFilm(
        key: ValueKey(_stillKey(l, digits)),
        film: () => maker.film(l, digits, preview: true),
        onEnd: () {
          if (mounted) setState(() => _playing = false);
        },
      );
    } else {
      picture = VideoStill(
        key: const ValueKey('video_still'),
        stillKey: _stillKey(l, digits),
        film: () => maker.film(l, digits, preview: true),
        blocked: blocked,
        radius: 0,
      );
    }
    return FilmStage(
      start: blocked || maker.translationLoading
          ? null
          : StagePill(
              key: const ValueKey('video_preview'),
              icon: _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              text: _playing ? l.stop : l.videoPreview,
              onTap: () {
                HudaHaptics.selection(context);
                setState(() => _playing = !_playing);
              },
            ),
      end: [
        if (parts > 1) StagePill(text: digits.text(l.videoPartsCount(parts))),
        if (plan != null)
          StagePill(text: videoClock(digits, plan.seconds), tabular: true),
      ],
      child: picture,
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
        : const Icon(Icons.movie_creation_outlined);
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
    final tools = Padding(
      padding: EdgeInsets.fromLTRB(space.md, space.md, space.md, space.md),
      child: ToolRow(
        tools: _tools(l),
        onTap: _starting ? null : (t) => unawaited(_openTool(t)),
      ),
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

  /// Wide windows: the film beside one column (Verses and Reciter as rows
  /// that open their sheets, Look and Options in place).
  Widget _side(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final space = context.tokens.space;
    final sections = <(String, Widget)>[
      if (_card) ...[
        (l.cardsNames, _panel(context, 'names')),
        (l.videoSound, _soundPanel(context)),
      ] else ...[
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
        (
          l.videoReciter,
          VideoDisclosure(
            key: const ValueKey('video_tool_reciter'),
            icon: Icons.record_voice_over_outlined,
            label: maker.reciter.name,
            onTap: () => unawaited(_reciterSheet(context)),
          ),
        ),
        (l.videoLook, _LookPanel(maker: maker, blocked: _blocked, maxTile: 96)),
      ],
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

// ---------------------------------------------------------------- look

/// Look: every painted world at once, grouped by the kind of film. The
/// kind follows the look picked; a kind that can't be made for this
/// selection stays in place, quieted, and says why in a few words.
class _LookPanel extends StatelessWidget {
  const _LookPanel({
    required this.maker,
    required this.blocked,
    this.maxTile = 120,
  });
  final VideoMaker maker;
  final bool blocked;
  final double maxTile;

  static const _grey = ColorFilter.matrix([
    .33, .59, .11, 0, 0, //
    .33, .59, .11, 0, 0,
    .33, .59, .11, 0, 0,
    0, 0, 0, .5, 0,
  ]);

  String _kindName(AppLocalizations l, VideoKind kind) => switch (kind) {
    VideoKind.mushaf => l.videoTypeMushaf,
    VideoKind.loop => l.videoTypeLoop,
    _ => l.videoTypeRecitation,
  };

  String _reason(AppLocalizations l, VideoUnavailable r) => switch (r) {
    VideoUnavailable.needsMushaf => l.videoNeedsMushaf,
    VideoUnavailable.singleAyah => l.videoForOneAyah,
    VideoUnavailable.tooLong => l.videoTooLongToLoop,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? tokens.gilt : scheme.primary;
    final s = maker.subject as QuranVideoSubject;

    Object key(QuranLook look) => (
      'look',
      (look, look.mushaf ? maker.mushaf?.pack : null),
      s.surah,
      s.first,
      maker.options.translated,
      maker.translation?.identifier,
      digits.system,
      l.localeName,
    );

    return LayoutBuilder(
      builder: (context, box) {
        final gap = tokens.space.sm;
        final tile = math.min(maxTile, (box.maxWidth - gap * 2) / 3);

        Widget tileOf(QuranLook look) {
          final selected = maker.options.look == look;
          final name = videoLookName(l, look);
          void choose() {
            HudaHaptics.selection(context);
            maker.pickLook(look);
          }

          return SizedBox(
            width: tile,
            child: Semantics(
              // No `button` flag: desktop engines rank it above checked
              // state, so macOS read a plain button with no selection.
              container: true,
              selected: selected,
              checked: selected,
              inMutuallyExclusiveGroup: true,
              onTap: choose,
              label: name,
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('video_look_${look.name}'),
                borderRadius: BorderRadius.circular(9),
                onTap: choose,
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: selected ? accent : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: VideoStill(
                            stillKey: key(look),
                            film: () => maker.lookFilm(l, digits, look),
                            blocked: blocked && look.mushaf,
                            width: 200,
                            radius: 5,
                          ),
                        ),
                        if (selected)
                          PositionedDirectional(
                            top: 9,
                            end: 9,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: scheme.surface,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: dark ? tokens.chrome : scheme.onPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: selected ? accent : scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        Widget head(VideoKind kind, {bool quiet = false}) => Padding(
          padding: EdgeInsets.only(bottom: tokens.space.sm),
          child: Text(
            _kindName(l, kind),
            style: theme.textTheme.titleMedium?.copyWith(
              color: quiet ? scheme.onSurfaceVariant : scheme.onSurface,
            ),
          ),
        );

        Widget unavailable(VideoKind kind, VideoUnavailable reason) {
          // Mushaf pages can't be painted without the pack; the loop shows
          // its world quieted when the first ayah can be set.
          final thumbs =
              kind == VideoKind.loop &&
                  reason == VideoUnavailable.singleAyah &&
                  ayahLoopFits(s.surah, s.first)
              ? maker.looks(kind)
              : const <QuranLook>[];
          return Column(
            key: ValueKey('video_kind_off_${kind.name}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              head(kind, quiet: true),
              Row(
                children: [
                  for (final look in thumbs) ...[
                    SizedBox(
                      width: 36,
                      child: ColorFiltered(
                        colorFilter: _grey,
                        child: VideoStill(
                          stillKey: key(look),
                          film: () => maker.lookFilm(l, digits, look),
                          width: 120,
                          radius: 4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: tokens.ornament,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _reason(l, reason),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
          );
        }

        // The Mushaf film's edition, when more than one is on the device.
        final editions = [for (final m in maker.mushafs) m.pack];
        Widget edition() => Padding(
          padding: EdgeInsets.only(bottom: tokens.space.sm),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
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
              onChanged: (pack) {
                HudaHaptics.selection(context);
                maker.pickMushaf(pack);
              },
            ),
          ),
        );

        final kinds = maker.kinds;
        final open = [
          for (final k in kinds)
            if (maker.reason(k) == null) k,
        ];
        final closed = [
          for (final k in kinds)
            if (maker.reason(k) != null) k,
        ];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, kind) in open.indexed) ...[
              if (i > 0) SizedBox(height: tokens.space.lg),
              head(kind),
              if (kind == VideoKind.mushaf && editions.length > 1) edition(),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [for (final look in maker.looks(kind)) tileOf(look)],
              ),
            ],
            for (final kind in closed) ...[
              SizedBox(height: tokens.space.md),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: .6),
              ),
              SizedBox(height: tokens.space.md),
              unavailable(kind, maker.reason(kind)!),
            ],
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ reciters

/// The reciters a video can use (Arabic editions with ayah-by-ayah audio),
/// in the reader's order and names; the chosen one first when the reader's
/// list isn't on this device yet.
List<(String, String)> videoReciters(String language, VideoReciter chosen) {
  final out = <(String, String)>[];
  try {
    final raw = CacheHelper.sharedPreferences.getString(
      VideoReciterChoice.readersKey,
    );
    final data = raw == null ? null : (jsonDecode(raw) as Map)['data'];
    if (data is List) {
      for (final e in data) {
        final id = e is Map ? e['identifier'] : null;
        if (id is! String || !VideoReciter.hasPerAyahAudio(id)) continue;
        if (out.any((r) => r.$1 == id)) continue;
        final name = id == chosen.id
            ? chosen.name
            : VideoReciter.resolve(
                id,
                language: language,
                name: VideoReciterChoice.nameOf(id, language),
              ).name;
        out.add((id, name));
      }
    }
  } catch (_) {}
  if (!out.any((r) => r.$1 == chosen.id)) {
    out.insert(0, (chosen.id, chosen.name));
  }
  if (!out.any((r) => r.$1 == VideoReciter.alafasyId)) {
    final alafasy = VideoReciter.resolve(null, language: language);
    out.add((alafasy.id, alafasy.name));
  }
  return out;
}

/// Reciter: the reader's own list style (outlined rows, a voice icon, the
/// name, a check on the chosen one).
class _ReciterPanel extends StatelessWidget {
  const _ReciterPanel({required this.maker, this.onPicked});
  final VideoMaker maker;
  final VoidCallback? onPicked;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final space = tokens.space;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reciters = videoReciters(maker.language, maker.reciter);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (id, name)) in reciters.indexed) ...[
          if (i > 0) SizedBox(height: space.xs),
          Semantics(
            button: true,
            selected: id == maker.reciter.id,
            child: Material(
              color: id == maker.reciter.id
                  ? scheme.primary.withValues(alpha: 0.08)
                  : scheme.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: tokens.radius.control,
                side: BorderSide(
                  color: id == maker.reciter.id
                      ? scheme.primary
                      : scheme.outlineVariant,
                  width: id == maker.reciter.id
                      ? tokens.stroke.fine
                      : tokens.stroke.hairline,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('video_reciter_$id'),
                onTap: () {
                  HudaHaptics.selection(context);
                  maker.pickReciter(id);
                  onPicked?.call();
                },
                child: Padding(
                  padding: EdgeInsets.all(space.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.record_voice_over_rounded,
                        color: id == maker.reciter.id
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      SizedBox(width: space.sm),
                      Expanded(
                        child: Text(name, style: theme.textTheme.labelLarge),
                      ),
                      if (id == maker.reciter.id)
                        Icon(Icons.check_rounded, color: scheme.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------- preview

/// The film playing silently on the stage (its first ayat), once through.
class _LiveFilm extends StatefulWidget {
  const _LiveFilm({super.key, required this.film, required this.onEnd});
  final Film Function() film;
  final VoidCallback onEnd;

  @override
  State<_LiveFilm> createState() => _LiveFilmState();
}

class _LiveFilmState extends State<_LiveFilm>
    with SingleTickerProviderStateMixin {
  late final Film _film = widget.film();
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  bool _ready = false, _ensuring = false, _disposed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      await _film.prepare(width: 540);
      if (_disposed) return;
      await _film.ensure(0);
      if (_disposed) return;
      setState(() => _ready = true);
      unawaited(_ticker.start());
    } catch (e) {
      debugPrint('Video preview: $e');
      if (!_disposed) {
        _film.dispose();
        widget.onEnd();
      }
    } finally {
      if (_disposed) _film.dispose();
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    if (t >= _film.duration) {
      _ticker.stop();
      widget.onEnd();
      return;
    }
    if (_ensuring) return;
    _ensuring = true;
    _film
        .ensure(t)
        .then(
          (_) {
            if (!_disposed) _time.value = t;
          },
          onError: (Object _) {
            if (!_disposed) {
              _ticker.stop();
              widget.onEnd();
            }
          },
        )
        .whenComplete(() {
          _ensuring = false;
          if (_disposed) _film.dispose();
        });
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    _time.dispose();
    // A pending prepare/ensure owns the layers until its last await.
    if (_ready && !_ensuring) _film.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: Center(
          child: HudaLampSpinner(size: 22, color: context.tokens.ornament),
        ),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        painter: _FilmPainter(_film, _time),
        size: Size.infinite,
      ),
    );
  }
}

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.film, this.time) : super(repaint: time);
  final Film film;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    film.paint(canvas, size, time.value);
  }

  @override
  bool shouldRepaint(_FilmPainter old) => old.film != film;
}
