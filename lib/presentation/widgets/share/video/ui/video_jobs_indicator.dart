import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

import 'video_job_view.dart';
import 'video_texts.dart';

/// Keeps video jobs reachable app-wide: a small chrome pill at the start
/// of the page's bottom band while a job renders (or its result waits to
/// be seen), opening the job; notification taps open the job too. It
/// never covers a sheet, a dialog or the keyboard: it shows only over full
/// pages.
///
/// Also gives the render jobs their notification words in the reader's
/// language.
class VideoJobsIndicator extends StatefulWidget {
  const VideoJobsIndicator({
    super.key,
    required this.navigatorKey,
    required this.child,
    this.jobs,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final VideoRenderJobs? jobs;

  /// Add to the app's navigator observers: tells the pill whether a
  /// sheet or dialog is on top.
  static final observer = VideoRouteObserver();

  /// Platforms that make videos (Linux and web hide video).
  static bool get supported => canMakeVideos;

  @override
  State<VideoJobsIndicator> createState() => _VideoJobsIndicatorState();
}

/// Tracks whether the top route is a full page.
class VideoRouteObserver extends NavigatorObserver {
  final ValueNotifier<bool> overlayOnTop = ValueNotifier(false);
  final _stack = <Route<dynamic>>[];

  void _update() =>
      overlayOnTop.value = _stack.isNotEmpty && _stack.last is! PageRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) {
      _stack[i] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _update();
  }
}

class _VideoJobsIndicatorState extends State<VideoJobsIndicator> {
  VideoRenderJobs get _jobs => widget.jobs ?? VideoRenderJobs.instance;
  StreamSubscription<String>? _opens;

  /// Finished jobs whose result was opened (or dismissed): no pill.
  static final _seen = <String>{};
  final _listening = <VideoJob>{};

  @override
  void initState() {
    super.initState();
    if (!VideoJobsIndicator.supported) return;
    _jobs.jobs.addListener(_jobsChanged);
    videoJobsOnScreen.addListener(_rebuild);
    VideoJobsIndicator.observer.overlayOnTop.addListener(_rebuild);
    _opens = _jobs.openRequests.listen(_open);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = _jobs.takeOpenRequest();
      if (pending != null) _open(pending);
    });
    _jobsChanged();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = AppLocalizations.of(context);
    if (l != null && VideoJobsIndicator.supported) {
      _jobs.texts = AppVideoJobTexts(l, VideoDigits.of(context));
    }
  }

  void _rebuild() {
    if (!mounted) return;
    // A descendant job view registers and unregisters during build/dispose.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuild());
      return;
    }
    setState(() {});
  }

  void _jobsChanged() {
    final present = _jobs.jobs.value.toSet();
    for (final j in _listening.difference(present)) {
      j.state.removeListener(_rebuild);
      _listening.remove(j);
    }
    for (final j in present) {
      if (_listening.add(j)) j.state.addListener(_rebuild);
    }
    _rebuild();
  }

  /// A notification tap: show that job's sheet once the navigator is up.
  Future<void> _open(String id) async {
    await _jobs.restore();
    if (!mounted) return;
    final job = _jobs.job(id);
    final context = widget.navigatorKey.currentState?.overlay?.context;
    if (job == null || context == null || !context.mounted) return;
    if (videoJobsOnScreen.value.contains(job.id)) return;
    _seen.add(job.id);
    await showVideoJob(context, job, jobs: widget.jobs);
    _rebuild();
  }

  @override
  void dispose() {
    _opens?.cancel();
    _jobs.jobs.removeListener(_jobsChanged);
    for (final j in _listening) {
      j.state.removeListener(_rebuild);
    }
    videoJobsOnScreen.removeListener(_rebuild);
    VideoJobsIndicator.observer.overlayOnTop.removeListener(_rebuild);
    super.dispose();
  }

  /// The job the pill is about: the one rendering, else the latest
  /// finished one not yet seen.
  VideoJob? get _subject {
    final running = _jobs.current;
    if (running != null) return running;
    for (final j in _jobs.jobs.value.reversed) {
      final phase = j.value.phase;
      if (phase == VideoJobPhase.queued && j.request != null) return j;
      if (_seen.contains(j.id)) continue;
      // Only results of this launch: restored ones wait in their
      // notification, never as a pill on a fresh start. A render Huda was
      // closed during has no notification, so it is offered once.
      if (j.request == null && !j.interruptedThisLaunch) continue;
      if (phase == VideoJobPhase.done || phase == VideoJobPhase.failed) {
        return j;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!VideoJobsIndicator.supported) return widget.child;
    final job = _subject;
    final hidden =
        job == null ||
        job.value.phase == VideoJobPhase.cancelled ||
        videoJobsOnScreen.value.contains(job.id) ||
        VideoJobsIndicator.observer.overlayOnTop.value ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    // Give the navigator the remaining viewport. Keep its element in the
    // same slot when the pill disappears (including while a sheet opens).
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final media = MediaQuery.of(context);
                return MediaQuery(
                  data: hidden
                      ? media
                      : media
                            .removePadding(removeBottom: true)
                            .copyWith(size: box.biggest),
                  child: widget.child,
                );
              },
            ),
          ),
          if (!hidden)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: _Pill(
                  key: ValueKey(job.id),
                  job: job,
                  onTap: () {
                    final nav = widget.navigatorKey.currentState;
                    final ctx = nav?.overlay?.context;
                    if (ctx == null) return;
                    HudaHaptics.selection(context);
                    if (job.value.phase.finished) _seen.add(job.id);
                    unawaited(
                      showVideoJob(
                        ctx,
                        job,
                        jobs: widget.jobs,
                      ).then((_) => _rebuild()),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.job, required this.onTap});
  final VideoJob job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final digits = VideoDigits.of(context);
    final s = job.value;
    final done = s.phase == VideoJobPhase.done;
    final failed = s.phase == VideoJobPhase.failed;
    final percent = videoPercent(l, digits, s.progress);
    final label = done
        ? l.videoPillReady
        : failed
        ? l.videoPillFailed
        : s.finishing
        ? l.videoFinishing
        : l.videoPillProgress(percent);
    final semantics = done || failed || s.finishing ? label : l.videoPillMaking(percent);
    final error = Color.lerp(theme.colorScheme.error, Colors.white, .35)!;
    final Widget lead = done
        ? Icon(Icons.check_circle_rounded, size: 22, color: tokens.gilt)
        : failed
        ? Icon(Icons.error_outline_rounded, size: 22, color: error)
        : SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              value:
                  s.phase == VideoJobPhase.rendering &&
                      !s.finishing &&
                      s.progress > 0
                  ? s.progress.clamp(0.0, 1.0)
                  : null,
              strokeWidth: 2.4,
              strokeCap: StrokeCap.round,
              color: tokens.gilt,
              backgroundColor: tokens.onChrome.withValues(alpha: .16),
            ),
          );
    // Its own node: without one the label and button flag merge into the
    // app's root node, and VoiceOver reads the whole page as the pill.
    return Semantics(
      container: true,
      button: true,
      liveRegion: done || failed,
      label: semantics,
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          gradient: tokens.chromeGradient,
          shape: const StadiumBorder(),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .14),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('video_pill'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    lead,
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: tokens.onChrome,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 20,
                      color: tokens.onChromeMuted,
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
