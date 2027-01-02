import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_art.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_job_view.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_maker.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_texts.dart';

import 'light_item.dart';
import 'light_routes.dart';
import 'light_source.dart';
import 'ready_videos.dart';

/// Videos being made, or whose result waits to be seen. Notification taps
/// open their video too, and the render jobs get their notification words
/// in the reader's language.
class VideoLight extends LightSource {
  VideoLight({VideoRenderJobs? jobs}) : _given = jobs {
    _jobs.jobs.addListener(_jobsChanged);
    videoJobsOnScreen.addListener(_screenChanged);
    LightRoutes.observer.overlayOnTop.addListener(_sheetChanged);
    _opens = _jobs.openRequests.listen((id) => unawaited(_open(id)));
    _jobsChanged();
  }

  final VideoRenderJobs? _given;
  VideoRenderJobs get _jobs => _given ?? VideoRenderJobs.instance;
  late final StreamSubscription<String> _opens;
  GlobalKey<NavigatorState>? _navigator;

  /// Results that were opened or waved away: no light.
  static final _done = <String>{};
  final _listening = <VideoJob>{};

  /// A new try is the same flower.
  final _first = <String, String>{};

  @override
  void speak(LightWords words) {
    super.speak(words);
    _jobs.texts = AppVideoJobTexts(words.l, words.digits);
  }

  @override
  void start(GlobalKey<NavigatorState> navigator) {
    _navigator = navigator;
    final pending = _jobs.takeOpenRequest();
    if (pending != null) unawaited(_open(pending));
  }

  /// Jobs whose sheet is up, and those whose sheet is on its way down.
  final _sheeted = <String>{}, _left = <String>{};

  /// Its own view shows it, so the light needn't.
  bool _viewed(String id) =>
      videoJobsOnScreen.value.contains(id) && !_left.contains(id);

  void _screenChanged() {
    final now = videoJobsOnScreen.value;
    _left.retainAll(now);
    _sheeted.retainAll(now);
    if (LightRoutes.observer.overlayOnTop.value) _sheeted.addAll(now);
    changed();
  }

  /// The view goes away only after its sheet has slid out; the light takes
  /// over as it starts to.
  void _sheetChanged() {
    if (LightRoutes.observer.overlayOnTop.value) return;
    _left.addAll(_sheeted);
    changed();
  }

  void _jobsChanged() {
    final present = _jobs.jobs.value.toSet();
    for (final j in _listening.difference(present)) {
      j.state.removeListener(changed);
      _listening.remove(j);
    }
    for (final j in present) {
      if (_listening.add(j)) j.state.addListener(changed);
    }
    changed();
  }

  /// A notification tap, or Open: the video's own sheet.
  Future<void> _open(String id) async {
    await _jobs.restore();
    final job = _jobs.job(id);
    final context = _navigator?.currentState?.overlay?.context;
    if (job == null || context == null || !context.mounted) return;
    if (videoJobsOnScreen.value.contains(job.id)) return;
    if (job.value.phase.finished) _done.add(job.id);
    await showVideoJob(context, job, jobs: _given);
    if (job.value.phase.finished) _done.add(job.id);
    changed();
  }

  /// Finished and not yet looked at, the newest first. Only results of this
  /// launch: restored ones wait in their notification, never as a light on a
  /// fresh start. A render Huda was closed during has no notification, so it
  /// is offered once.
  Iterable<VideoJob> _unseen(VideoJobPhase phase) =>
      _jobs.jobs.value.reversed.where(
        (j) =>
            j.value.phase == phase &&
            !_done.contains(j.id) &&
            !_viewed(j.id) &&
            (j.request != null || j.interruptedThisLaunch),
      );

  /// Being made or waiting for it, in their turn.
  List<VideoJob> get _live {
    final running = _jobs.current;
    return [
      ?running,
      for (final j in _jobs.jobs.value)
        if (j != running &&
            j.value.phase == VideoJobPhase.queued &&
            j.request != null)
          j,
    ].where((j) => !_viewed(j.id)).toList();
  }

  /// The one being made, else one that failed, else the newest result.
  VideoJob? get _subject =>
      _live.firstOrNull ??
      _unseen(VideoJobPhase.failed).firstOrNull ??
      _unseen(VideoJobPhase.done).firstOrNull;

  /// One opens at once; several are a list to choose from.
  void _openReady() {
    final ready = _unseen(VideoJobPhase.done).toList();
    if (ready.length == 1) {
      unawaited(_open(ready.single.id));
      return;
    }
    final context = _navigator?.currentState?.overlay?.context;
    if (ready.isEmpty || context == null) return;
    unawaited(showReadyVideos(context, ready, open: _open));
  }

  ui.Image? _picture(VideoJob job, LightWords words) {
    final maker = VideoJobArt.of(job).maker;
    return maker == null
        ? null
        : VideoStill.cached((
            'job-poster',
            maker.recipe().toString(),
            words.digits.system,
          ));
  }

  Future<void> _again(VideoJob old) async {
    final w = words;
    if (w == null) return;
    final request =
        old.request ??
        await VideoRecipes.rebuild(old.recipe, w.l, w.digits, jobs: _jobs);
    if (request == null) {
      // Its card or Mushaf is gone: the sheet says so.
      return _open(old.id);
    }
    final next = _jobs.enqueue(request);
    _first[next.id] = _first[old.id] ?? old.id;
    VideoJobArt.move(old.id, next.id);
    unawaited(_jobs.discard(old.id));
  }

  @override
  void seen() {
    final job = _subject;
    if (job != null) _jobs.failureSeen(job);
  }

  @override
  LightItem? describe(LightWords words) {
    // A result its own view has shown is not news.
    for (final id in videoJobsOnScreen.value) {
      if (_jobs.job(id)?.value.phase.finished ?? false) _done.add(id);
    }
    final job = _subject;
    if (job == null) return null;
    final l = words.l, s = job.value, id = _first[job.id] ?? job.id;
    final title = words.digits.text(job.title);
    final failed = s.phase == VideoJobPhase.failed;
    final ready = _unseen(VideoJobPhase.done).length;
    final readyLabel = ready == 0
        ? ''
        : words.digits.text(l.lightVideosReady(ready));
    final onReady = ready == 0 ? null : _openReady;
    if (s.phase == VideoJobPhase.done) {
      final what = ready > 1
          ? words.digits.text(l.lightVideoCount(ready))
          : title;
      return LightItem(
        kind: LightKind.video,
        id: id,
        state: LightState.done,
        progress: 1,
        headline: l.lightReady,
        line: what,
        spoken: '${l.videoPillReady}, $what',
        ready: ready - 1,
        onOpen: _openReady,
      );
    }
    if (failed) {
      return LightItem(
        kind: LightKind.video,
        id: id,
        state: LightState.failed,
        trying: trying,
        progress: s.progress,
        headline: trying ? null : l.stopped,
        line: trying ? l.stateRetrying : title,
        under: trying ? title : videoFailureMessage(l, s.failure),
        spoken: trying
            ? '${l.stateRetrying}, $title'
            : '${l.videoPillFailed}, $title. '
                  '${videoFailureMessage(l, s.failure)}',
        ready: ready,
        readyLabel: readyLabel,
        onReady: trying ? null : onReady,
        onRetry: trying || job.request == null && job.recipe == null
            ? null
            : () => tryAgain(() => _again(job)),
        onStop: trying
            ? null
            : () {
                _done.add(job.id);
                _jobs.failureSeen(job);
                changed();
              },
      );
    }
    final live = _live;
    final waits = live.length < 2
        ? null
        : words.digits.text(l.lightVideosWaiting(live.length - 1));
    final paused = s.phase == VideoJobPhase.paused;
    final line = paused
        ? l.videoPausedShort
        : s.finishing
        ? l.videoFinishing
        : l.lightMakingVideo;
    return LightItem(
      kind: LightKind.video,
      id: id,
      state: paused ? LightState.paused : LightState.working,
      progress: s.progress,
      line: line,
      under: [title, ?waits].join('\n'),
      spoken: [
        line,
        title,
        words.percent(s.progress),
        ?waits,
        if (ready > 0) readyLabel,
      ].join(', '),
      ready: ready,
      readyLabel: readyLabel,
      onReady: onReady,
      cargo: [
        for (final j in live)
          (id: _first[j.id] ?? j.id, picture: () => _picture(j, words)),
      ],
      onStop: () => unawaited(_jobs.cancel(job.id)),
      asksBeforeStop: true,
      stopTitle: l.videoStopTitle,
      stopBody: l.videoStopBody,
      keep: l.videoKeepMaking,
    );
  }

  @override
  void dispose() {
    _opens.cancel();
    _jobs.jobs.removeListener(_jobsChanged);
    videoJobsOnScreen.removeListener(_screenChanged);
    LightRoutes.observer.overlayOnTop.removeListener(_sheetChanged);
    for (final j in _listening) {
      j.state.removeListener(changed);
    }
    super.dispose();
  }
}
