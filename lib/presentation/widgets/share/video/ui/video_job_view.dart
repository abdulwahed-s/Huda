import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/notifications/notification_permissions.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/services/video/video_share.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_dialog.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:share_plus/share_plus.dart' show ShareResultStatus;

import 'huda_slate.dart';
import 'video_art.dart';
import 'video_kit.dart';
import 'video_maker.dart';
import 'video_studio.dart' show VideoFooter;
import 'video_texts.dart';

/// Whether this platform makes videos: Android, iOS, macOS and Windows
/// (owner decision 5). Linux and the web hide Video.
bool get canMakeVideos =>
    !kIsWeb && defaultTargetPlatform != TargetPlatform.linux;

/// The job ids whose view is on screen now (the pill hides for them).
final ValueNotifier<Set<String>> videoJobsOnScreen = ValueNotifier(const {});

/// Opens one job on its own (from the pill or its notification).
Future<void> showVideoJob(
  BuildContext context,
  VideoJob job, {
  VideoRenderJobs? jobs,
}) {
  return showHudaSheet<void>(
    context: context,
    title: '', // The visible header owns the changing route name.
    expand: true,
    maxDialogWidth: 760,
    builder: (_) => VideoJobView(job: job, jobs: jobs),
  );
}

/// The result plays in the platform's own player ([VideoShare.play]).
bool get videoCanPlay => canMakeVideos;

/// Where a saved video goes, in words.
String videoSavedLabel(AppLocalizations l) => switch (defaultTargetPlatform) {
  TargetPlatform.iOS => l.videoSavedPhotos,
  TargetPlatform.macOS => l.videoSavedDownloads,
  TargetPlatform.windows => l.videoSavedVideosFolder,
  _ => l.videoSavedGallery,
};

/// One video job, in the sheet that started it or on its own: the poster
/// painted in as it is made, then the result (Play, Save, Share), or why
/// it stopped and the fix on the button.
class VideoJobView extends StatefulWidget {
  const VideoJobView({
    super.key,
    required this.job,
    this.jobs,
    this.card = false,
    this.onMakeAgain,
  });
  final VideoJob job;
  final VideoRenderJobs? jobs;

  /// A card: "Back to cards" while it is made.
  final bool card;

  /// Back to the studio that made it (cancelled). Without it, Make it
  /// again starts the same video.
  final VoidCallback? onMakeAgain;

  /// The "not now" answer to the notifications ask, kept on the device.
  static const askedKey = 'video_notifications_asked_v1';

  @override
  State<VideoJobView> createState() => _VideoJobViewState();
}

enum _Save { idle, saving, saved, failed }

class _VideoJobViewState extends State<VideoJobView> {
  VideoRenderJobs get _jobs => widget.jobs ?? VideoRenderJobs.instance;
  late VideoJob _job = widget.job;
  late VideoJobArt _art = VideoJobArt.of(_job);
  VideoJobPhase? _phase;
  VideoOpenAction? _action;
  StreamSubscription<String>? _openSubscription;

  bool _ask = false, _back = false, _retrying = false, _sharing = false;
  Timer? _backTimer;
  _Save _save = _Save.idle;
  int _saved = 0;
  VideoSaveResult? _saveResult;
  List<double>? _seconds;
  final _shareKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _watch(_job);
    _jobs.lifecycle.resumed.addListener(_checkFailureSeen);
    _openSubscription = _jobs.openRequests.listen((id) {
      if (!mounted || id != _job.id) return;
      _action = _jobs.takeOpenAction(id);
      if (_action != null) _arrived();
    });
    _phase = _job.value.phase;
    // A notification's Share or Save button opened this: do it here, where
    // its progress and outcome show.
    _action = _jobs.takeOpenAction(_job.id);
    if (!_phase!.finished) unawaited(_checkAsk());
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived());
  }

  @override
  void didUpdateWidget(VideoJobView old) {
    super.didUpdateWidget(old);
    if (identical(old.job, widget.job)) return;
    _unwatch(_job);
    _job = widget.job;
    _art = VideoJobArt.of(_job);
    _phase = _job.value.phase;
    _save = _Save.idle;
    _saved = 0;
    _saveResult = null;
    _seconds = null;
    _ask = false;
    _watch(_job);
    _action = _jobs.takeOpenAction(_job.id);
    if (!_phase!.finished) unawaited(_checkAsk());
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived());
  }

  void _watch(VideoJob job) {
    videoJobsOnScreen.value = {...videoJobsOnScreen.value, job.id};
    job.state.addListener(_changed);
    _art.addListener(_artChanged);
  }

  void _unwatch(VideoJob job) {
    job.state.removeListener(_changed);
    _art.removeListener(_artChanged);
    _art.releaseIfUnused();
    videoJobsOnScreen.value = {...videoJobsOnScreen.value}..remove(job.id);
  }

  void _artChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _checkAsk() async {
    try {
      if (CacheHelper.sharedPreferences.getBool(VideoJobView.askedKey) ==
          true) {
        return;
      }
    } catch (_) {
      return;
    }
    final state = await NotificationPermissions.state();
    if (mounted && state == NotificationPermissionState.promptable) {
      setState(() => _ask = true);
    }
  }

  Future<void> _answerAsk(bool allow) async {
    HudaHaptics.selection(context);
    setState(() => _ask = false);
    try {
      await CacheHelper.sharedPreferences.setBool(VideoJobView.askedKey, true);
    } catch (_) {}
    if (allow) await NotificationPermissions.request();
  }

  void _changed() {
    if (!mounted) return;
    final phase = _job.value.phase;
    if (phase != _phase) {
      if (_phase == VideoJobPhase.paused && !phase.finished) {
        // Back from the background: say so once, briefly.
        _back = true;
        _backTimer?.cancel();
        _backTimer = Timer(const Duration(seconds: 8), () {
          if (mounted) setState(() => _back = false);
        });
      }
      if (phase == VideoJobPhase.done) {
        HudaHaptics.light(context);
        _ask = false;
        _arrived();
      }
      _phase = phase;
    }
    setState(() {});
  }

  void _checkFailureSeen() {
    if (_job.value.phase != VideoJobPhase.failed || !_jobs.lifecycle.visible) {
      return;
    }
    final failed = _job;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          identical(_job, failed) &&
          (ModalRoute.isCurrentOf(context) ?? true) &&
          TickerMode.valuesOf(context).enabled) {
        _jobs.failureSeen(failed);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Done: measure the parts and run a notification's action.
  void _arrived() {
    if (!mounted || _job.value.phase != VideoJobPhase.done) return;
    final outputs = _job.value.outputs;
    if (_seconds == null) {
      unawaited(
        Future.wait(outputs.map(mp4Seconds)).then((s) {
          if (!mounted || s.any((v) => v == null)) return;
          setState(() => _seconds = s.cast<double>());
        }),
      );
    }
    final action = _action;
    _action = null;
    switch (action) {
      case VideoOpenAction.share:
        unawaited(_share());
      case VideoOpenAction.save:
        unawaited(_saveAll());
      default:
    }
  }

  @override
  void dispose() {
    _backTimer?.cancel();
    _openSubscription?.cancel();
    _jobs.lifecycle.resumed.removeListener(_checkFailureSeen);
    _unwatch(_job);
    super.dispose();
  }

  // ------------------------------------------------------------ actions

  Future<void> _stop() async {
    final l = AppLocalizations.of(context)!;
    HudaHaptics.selection(context);
    final stop = await showHudaDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l.videoStopTitle),
        content: Text(l.videoStopBody),
        actions: [
          TextButton(
            key: const ValueKey('video_stop_confirm'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialog).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.videoStop),
          ),
          FilledButton(
            key: const ValueKey('video_keep_making'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.videoKeepMaking),
          ),
        ],
      ),
    );
    if (stop == true) await _jobs.cancel(_job.id);
  }

  /// The same video again: the request kept in this launch, else the one
  /// rebuilt from its recipe; [quality] for Try 720p.
  Future<void> _again({VideoQuality? quality}) async {
    if (_retrying) return;
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    HudaHaptics.selection(context);
    setState(() => _retrying = true);
    try {
      final request = quality == null && _job.request != null
          ? _job.request
          : await VideoRecipes.rebuild(
              _job.recipe,
              l,
              digits,
              quality: quality,
              jobs: _jobs,
            );
      if (!mounted) return;
      if (request == null) {
        setState(() => _retrying = false);
        return;
      }
      final old = _job;
      final next = _jobs.enqueue(request);
      VideoJobArt.move(old.id, next.id);
      _unwatch(old);
      unawaited(_jobs.discard(old.id));
      setState(() {
        _job = next;
        _art = VideoJobArt.of(next);
        _phase = next.value.phase;
        _save = _Save.idle;
        _saved = 0;
        _saveResult = null;
        _seconds = null;
        _retrying = false;
      });
      _watch(next);
    } catch (e) {
      debugPrint('Video retry: $e');
      if (mounted) setState(() => _retrying = false);
    }
  }

  bool get _canAgain => _job.request != null || _job.recipe != null;

  Rect _origin() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    final size = MediaQuery.sizeOf(context);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: 1,
      height: 1,
    );
  }

  Future<void> _share() async {
    if (_sharing) return;
    HudaHaptics.selection(context);
    setState(() => _sharing = true);
    try {
      final result = await VideoShare.share(
        _job.value.outputs,
        subject: _job.title,
        origin: _origin(),
      );
      if (result.status == ShareResultStatus.success) {
        unawaited(_jobs.markShared(_job.id));
      }
    } catch (e) {
      debugPrint('Video share: $e');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// Saves the parts not saved yet, one at a time; each counts only once
  /// the platform confirms it.
  Future<void> _saveAll() async {
    if (_save == _Save.saving) return;
    HudaHaptics.selection(context);
    final outputs = _job.value.outputs;
    setState(() {
      _save = _Save.saving;
      _saveResult = null;
    });
    var result = VideoSaveResult.saved;
    for (var i = _saved; i < outputs.length; i++) {
      result = await VideoShare.save(
        [outputs[i]],
        name: outputs.length == 1
            ? _job.title
            : '${_job.title} ${i + 1}-${outputs.length}',
      );
      if (result != VideoSaveResult.saved) break;
      if (mounted) setState(() => _saved = i + 1);
    }
    if (!mounted) return;
    setState(() {
      _saveResult = result;
      _save = result == VideoSaveResult.saved ? _Save.saved : _Save.failed;
    });
    if (result == VideoSaveResult.saved) HudaHaptics.light(context);
  }

  Future<void> _play(int part) async {
    final outputs = _job.value.outputs;
    if (part >= outputs.length) return;
    HudaHaptics.selection(context);
    // The film has the recitation: nothing else recites under it.
    if (getIt.isRegistered<AudioCoordinator>()) {
      final audio = getIt<AudioCoordinator>();
      audio.requestAudio(AudioCoordinator.video);
      audio.release(AudioCoordinator.video);
    }
    if (await VideoShare.play(outputs[part]) || !mounted) return;
    showHudaToast(
      context,
      kind: HudaToastKind.failed,
      message: AppLocalizations.of(context)!.videoPlayFailed,
    );
  }

  void _close() => Navigator.of(context).maybePop();

  // -------------------------------------------------------------- parts

  ui.Image? _posterOf(int part) {
    final parts = _art.parts;
    if (parts != null && part < parts.length) return parts[part];
    return part == 0 ? _art.poster : null;
  }

  double? _secondsOf(int part) {
    final plan = _job.partPlan;
    if (plan != null && part < plan.length) return plan[part].duration;
    final s = _seconds ?? _art.partSeconds;
    return s != null && part < s.length ? s[part] : null;
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final s = _job.value;
    if (s.phase == VideoJobPhase.failed &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      _checkFailureSeen();
    }
    _art.ensure(l, digits, _job);
    final (title, stage, body, footer, below) = switch (s.phase) {
      VideoJobPhase.done => _done(context, l, digits, s),
      VideoJobPhase.failed => _failed(context, l, s),
      VideoJobPhase.cancelled => _cancelled(context, l),
      _ => _making(context, l, digits, s),
    };
    return _JobFrame(
      title: title,
      stage: stage,
      below: below,
      body: body,
      footer: footer,
    );
  }

  _Parts _making(
    BuildContext context,
    AppLocalizations l,
    VideoDigits digits,
    VideoJobState s,
  ) {
    final split = s.parts > 1;
    final paint = split
        ? (s.frames > 0 ? s.frame / s.frames : 0.0)
        : s.progress;
    final (status, eta) = switch (s.phase) {
      VideoJobPhase.queued => (l.videoQueued, ''),
      VideoJobPhase.preparingAudio => (l.videoPreparingAudio, ''),
      VideoJobPhase.paused => (l.videoPausedShort, ''),
      _ when s.finishing => (l.videoFinishing, ''),
      _ => (
        split
            ? l.videoPartOf(digits.n(s.part + 1), digits.n(s.parts))
            : videoPercent(l, digits, s.progress),
        s.eta == null
            ? l.videoEstimating
            : l.videoTimeLeft(videoDuration(l, digits, s.eta!)),
      ),
    };
    final ios = _jobs.pausesInBackground;
    final ipad = MediaQuery.sizeOf(context).shortestSide >= 600;
    final wide = _wide(context);
    return (
      l.videoMaking,
      PaintedReveal(
        key: const ValueKey('video_reveal'),
        image: _posterOf(s.part),
        progress: paint,
      ),
      [
        if (_back)
          _Hint(l.videoIosBack, icon: Icons.play_circle_outline_rounded),
        _Progress(
          status: status,
          eta: eta,
          value: s.phase == VideoJobPhase.queued || s.finishing
              ? null
              : s.progress,
        ),
        if (_ask) _AskCard(onAnswer: (allow) => unawaited(_answerAsk(allow))),
        if (ios && !_back)
          _Hint(
            l.videoIosPauses(ipad ? 'iPad' : 'iPhone'),
            icon: ipad ? Icons.tablet_mac_rounded : Icons.phone_iphone_rounded,
          ),
        if (wide && split)
          _PartsProgress(
            rows: [
              for (var i = 0; i < s.parts; i++)
                (
                  _posterOf(i),
                  l.videoPart(digits.n(i + 1)),
                  _secondsOf(i),
                  i < s.part
                      ? 1.0
                      : i == s.part
                      ? paint
                      : 0.0,
                ),
            ],
          ),
      ],
      [
        OutlinedButton(
          key: const ValueKey('video_cancel'),
          onPressed: _stop,
          child: Text(l.cancel),
        ),
        FilledButton.icon(
          key: const ValueKey('video_keep_reading'),
          onPressed: _close,
          icon: Icon(
            widget.card ? Icons.style_outlined : Icons.menu_book_outlined,
          ),
          label: Text(widget.card ? l.videoBackToCards : l.videoKeepReading),
        ),
      ],
      null,
    );
  }

  _Parts _done(
    BuildContext context,
    AppLocalizations l,
    VideoDigits digits,
    VideoJobState s,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final n = s.outputs.length;
    final first = _secondsOf(0);
    final Widget saveButton = switch (_save) {
      _Save.saving => OutlinedButton.icon(
        key: const ValueKey('video_save'),
        onPressed: null,
        icon: HudaLampSpinner(size: 18, color: scheme.onSurfaceVariant),
        label: Text(
          n > 1 ? digits.text(l.videoSaving(_saved + 1, n)) : l.videoSavingOne,
        ),
      ),
      _Save.saved => OutlinedButton.icon(
        key: const ValueKey('video_save'),
        onPressed: null,
        icon: Icon(Icons.check_rounded, color: tokens.ornament),
        label: Text(videoSavedLabel(l)),
      ),
      _ => OutlinedButton.icon(
        key: const ValueKey('video_save'),
        onPressed: _saveAll,
        icon: const Icon(Icons.download_rounded),
        label: Text(l.save),
      ),
    };
    String? failure;
    if (_save == _Save.failed) {
      final why = switch (_saveResult) {
        VideoSaveResult.denied => l.videoSaveDenied,
        VideoSaveResult.unavailable => l.videoSaveUnavailable,
        VideoSaveResult.unconfirmed => l.videoSaveNoAnswer,
        _ => l.videoSaveFailed,
      };
      failure = _saved > 0
          ? '${digits.text(l.videoSavePartial(_saved, n))} $why'
          : why;
    }
    final retry =
        _saveResult != VideoSaveResult.unavailable &&
        _saveResult != VideoSaveResult.denied;
    return (
      l.videoReady,
      FilmStage(
        start: videoCanPlay
            ? StagePill(
                key: const ValueKey('video_play'),
                icon: Icons.play_arrow_rounded,
                text: l.videoPlay,
                onTap: () => unawaited(_play(0)),
              )
            : null,
        end: [
          // With parts, the strip gives each its time.
          if (first != null && n == 1)
            StagePill(text: videoClock(digits, first), tabular: true),
        ],
        // The whole poster plays; the pill says so (and names it for
        // screen readers).
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: videoCanPlay ? () => unawaited(_play(0)) : null,
          child: _Poster(image: _posterOf(0)),
        ),
      ),
      [
        if (failure != null)
          HudaStatusBanner(
            key: const ValueKey('video_save_failed'),
            status: HudaStatus.failed,
            message: failure,
            onRetry: retry ? _saveAll : null,
          )
        else if (_save == _Save.idle)
          Text(
            l.videoKeptDay,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
      ],
      [
        saveButton,
        FilledButton.icon(
          key: _shareKey,
          onPressed: _sharing || _save == _Save.saving ? null : _share,
          icon: _sharing
              ? HudaLampSpinner(size: 18, color: scheme.onPrimary)
              : const Icon(Icons.send_rounded),
          label: Text(n > 1 ? digits.text(l.videoShareParts(n)) : l.share),
        ),
      ],
      n > 1
          ? _PartsStrip(
              parts: [
                for (var i = 0; i < n; i++)
                  (
                    _posterOf(i),
                    l.videoPart(digits.n(i + 1)),
                    _secondsOf(i) == null
                        ? null
                        : videoClock(digits, _secondsOf(i)!),
                  ),
              ],
              onTap: videoCanPlay ? (i) => unawaited(_play(i)) : null,
            )
          : null,
    );
  }

  _Parts _failed(BuildContext context, AppLocalizations l, VideoJobState s) {
    final f = s.failure;
    final lighter =
        (f == VideoJobFailure.storage || f == VideoJobFailure.encoderStalled) &&
        _job.quality == VideoQuality.full &&
        _job.recipe != null;
    final retry =
        _canAgain &&
        f != VideoJobFailure.unsupported &&
        f != VideoJobFailure.encoderUnavailable;
    return (
      l.videoNotMade,
      PaintedReveal(image: _posterOf(0), progress: 0, dim: true),
      [
        HudaStatusBanner(
          status: HudaStatus.failed,
          message: videoFailureMessage(l, f),
        ),
      ],
      [
        lighter
            ? OutlinedButton(
                key: const ValueKey('video_try_720'),
                onPressed: _retrying
                    ? null
                    : () => unawaited(_again(quality: VideoQuality.fast)),
                child: Text(l.videoTry720('720p')),
              )
            : OutlinedButton(
                key: const ValueKey('video_close'),
                onPressed: _close,
                child: Text(l.close),
              ),
        if (retry)
          FilledButton.icon(
            key: const ValueKey('video_retry'),
            onPressed: _retrying ? null : () => unawaited(_again()),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l.retry),
          ),
      ],
      null,
    );
  }

  _Parts _cancelled(BuildContext context, AppLocalizations l) {
    final theme = Theme.of(context);
    final again = widget.onMakeAgain ?? (_canAgain ? () => _again() : null);
    return (
      l.videoCancelled,
      PaintedReveal(image: _posterOf(0), progress: 0, dim: true),
      [
        Text(
          l.videoCancelledBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      [
        OutlinedButton(
          key: const ValueKey('video_close'),
          onPressed: _close,
          child: Text(l.close),
        ),
        if (again != null)
          FilledButton.icon(
            key: const ValueKey('video_make_again'),
            onPressed: _retrying
                ? null
                : () {
                    HudaHaptics.selection(context);
                    again();
                  },
            icon: const HudaSlate(),
            label: Text(l.videoMakeAgain),
          ),
      ],
      null,
    );
  }

  bool _wide(BuildContext context) => AdaptivePanes.showsTwoPanes(
    MediaQuery.sizeOf(context).width,
    context.fold,
    twoPaneMinWidth: 760,
  );
}

/// (title, stage, body, footer, under the stage)
typedef _Parts = (String, Widget, List<Widget>, List<Widget>, Widget?);

/// The job's layout: its head, the film as large as the room allows, the
/// lines under it and the pinned bar. Wide windows put the lines beside
/// the film.
class _JobFrame extends StatelessWidget {
  const _JobFrame({
    required this.title,
    required this.stage,
    required this.body,
    required this.footer,
    this.below,
  });
  final String title;
  final Widget stage;
  final List<Widget> body;
  final List<Widget> footer;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final head = ShareSheetHead(title: title, namesRoute: true);
    Widget lines() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, b) in body.indexed) ...[
          if (i > 0) SizedBox(height: space.md),
          b,
        ],
      ],
    );
    final bar = ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .4,
      ),
      child: SingleChildScrollView(
        child: VideoFooter(
          children: [
            Expanded(
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceEvenly,
                overflowAlignment: OverflowBarAlignment.center,
                spacing: space.sm,
                overflowSpacing: space.xs,
                children: footer,
              ),
            ),
          ],
        ),
      ),
    );
    final film = FilmStage(child: stage);
    final staged = stage is FilmStage ? stage : film;
    return LayoutBuilder(
      builder: (context, box) {
        if (AdaptivePanes.showsTwoPanes(
          box.maxWidth,
          context.fold,
          twoPaneMinWidth: 760,
        )) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              Expanded(
                child: Row(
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
                        child: Column(
                          children: [
                            Expanded(child: staged),
                            if (below != null)
                              Padding(
                                padding: EdgeInsets.only(top: space.md),
                                child: below,
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 44,
                      child: Column(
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
                              children: [lines()],
                            ),
                          ),
                          bar,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        final rest = [
          if (below != null)
            Padding(
              padding: EdgeInsets.only(top: space.md),
              child: below,
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              space.lg,
              space.md,
              space.lg,
              space.md,
            ),
            child: lines(),
          ),
        ];
        final framed = Padding(
          padding: EdgeInsets.fromLTRB(space.md, space.sm, space.md, 0),
          child: staged,
        );
        if (MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 400, child: framed),
                      ...rest,
                    ],
                  ),
                ),
              ),
              bar,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
            Expanded(child: framed),
            ...rest,
            bar,
          ],
        );
      },
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.image});
  final ui.Image? image;

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    if (image == null) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
      );
    }
    return RawImage(image: image, fit: BoxFit.cover);
  }
}

/// Where the job is (the % or the part) and the time left, then the bar.
class _Progress extends StatelessWidget {
  const _Progress({required this.status, required this.eta, this.value});
  final String status, eta;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final dark = theme.brightness == Brightness.dark;
    const tab = [FontFeature.tabularFigures()];
    return Semantics(
      liveRegion: true,
      label: eta.isEmpty ? status : '$status, $eta',
      excludeSemantics: true,
      child: Column(
        key: const ValueKey('video_progress'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 12,
            children: [
              Flexible(
                child: Text(
                  status,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFeatures: tab,
                  ),
                ),
              ),
              if (eta.isNotEmpty)
                Flexible(
                  child: Text(
                    eta,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: tab,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 5,
              color: dark ? tokens.gilt : scheme.primary,
              backgroundColor: scheme.outlineVariant.withValues(alpha: .6),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet line with an icon (the iOS pause, back from the background).
class _Hint extends StatelessWidget {
  const _Hint(this.text, {required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.tokens.ornament),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// The notifications ask, the first time, under the bar: it never blocks
/// the video.
class _AskCard extends StatelessWidget {
  const _AskCard({required this.onAnswer});
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    return Container(
      key: const ValueKey('video_ask'),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: .05),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(tokens.radius.lg),
        border: Border.all(color: tokens.ornament.withValues(alpha: .35)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.notifications_none_rounded, color: tokens.ornament),
              const SizedBox(width: 12),
              Expanded(
                child: Text(l.videoAskTitle, style: theme.textTheme.titleSmall),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                key: const ValueKey('video_ask_not_now'),
                onPressed: () => onAnswer(false),
                child: Text(l.videoNotNow),
              ),
              TextButton(
                key: const ValueKey('video_ask_allow'),
                onPressed: () => onAnswer(true),
                child: Text(l.videoAllow),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A split video's parts, each with its length; a tap plays one.
class _PartsStrip extends StatelessWidget {
  const _PartsStrip({required this.parts, this.onTap});
  final List<(ui.Image?, String, String?)> parts;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    const height = 84.0;
    return SingleChildScrollView(
      key: const ValueKey('video_parts'),
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: tokens.space.md),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, (image, name, length)) in parts.indexed) ...[
            if (i > 0) SizedBox(width: tokens.space.md),
            Semantics(
              button: onTap == null ? null : true,
              label: onTap == null
                  ? null
                  : length == null
                  ? '$name, ${AppLocalizations.of(context)!.play}'
                  : AppLocalizations.of(context)!.videoPartPlay(name, length),
              onTap: onTap == null ? null : () => onTap!(i),
              excludeSemantics: onTap != null,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onTap == null ? null : () => onTap!(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: height,
                      width: height * 9 / 16,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: _Poster(image: image),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onTap != null) ...[
                          Icon(
                            Icons.play_circle_outline_rounded,
                            size: 15,
                            color: tokens.ornament,
                          ),
                          const SizedBox(width: 3),
                        ],
                        Text(name, style: theme.textTheme.labelMedium),
                      ],
                    ),
                    if (length != null)
                      Text(
                        length,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Wide windows: each part of a split video, made, in progress or waiting.
class _PartsProgress extends StatelessWidget {
  const _PartsProgress({required this.rows});
  final List<(ui.Image?, String, double?, double)> rows;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final dark = theme.brightness == Brightness.dark;
    const tab = [FontFeature.tabularFigures()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HudaSectionHeader(l.videoParts),
        for (final (image, name, seconds, p) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Opacity(
                  opacity: p == 0 ? .45 : 1,
                  child: SizedBox(
                    width: 30,
                    height: 53,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: _Poster(image: image),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seconds == null
                            ? name
                            : '$name${videoSeparator(l, digits)}'
                                  '${videoClock(digits, seconds)}',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontFeatures: tab,
                        ),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: p,
                          minHeight: 3,
                          color: dark ? tokens.gilt : scheme.primary,
                          backgroundColor: scheme.outlineVariant.withValues(
                            alpha: .5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (p >= 1)
                  Icon(Icons.check_rounded, size: 18, color: tokens.ornament)
                else if (p > 0)
                  Text(
                    videoPercent(l, digits, p),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: tab,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
