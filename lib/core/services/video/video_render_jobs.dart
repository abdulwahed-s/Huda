import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'film_sounds.dart';
import 'video_audio.dart';
import 'video_background.dart';
import 'video_credits.dart';
import 'video_encoder.dart';
import 'video_eta.dart';
import 'video_render_request.dart';
import 'video_render_state.dart';
import 'video_surface.dart';
import 'word_times.dart';

export 'video_render_request.dart';
export 'video_render_state.dart';
export 'video_background.dart' show VideoOpenAction;
export 'video_surface.dart';

/// The words the platform shows for a job (notifications). English
/// defaults; phase 4 passes the reader's language by subclassing or with
/// [VideoRenderJobs.texts].
///
/// The system surfaces (Android's progress notification, the iOS Live
/// Activity, the Dock and menu-bar popover, the Windows taskbar and toast)
/// use the [VideoSurfaceTexts] members below.
class VideoJobTexts implements VideoSurfaceTexts {
  const VideoJobTexts();

  // ---- System surfaces (spec M3.2 `n*`). TODO-l10n (phase 4d): every
  // string below needs ARB keys; the English here is the fallback.

  /// The surfaces' headline while making.
  @override
  String get makingTitle => 'Making your video';

  /// The paused surfaces' one line.
  @override
  String get pausedOpen => 'Open Huda to continue';

  @override
  String get waiting => 'Waiting for the video before it';

  @override
  String get preparing => 'Preparing the recitation';

  /// Before the first measured estimate (never a number).
  @override
  String get estimating => 'Estimating time…';

  /// Between parts of one line. Arabic-script languages use two spaces
  /// (no `·` before Arabic-Indic digits).
  @override
  String get separator => ' · ';

  /// Every frame is in and the file is being completed.
  @override
  String get finishing => 'Finishing the video…';

  /// "1 min left".
  @override
  String timeLeft(Duration d) => '${_duration(d)} left';

  /// The status-bar chip: "1 min".
  @override
  String chip(Duration d) => _duration(d);

  @override
  String percent(double progress) =>
      '${(progress.clamp(0.0, 1.0) * 100).floor()}%';

  /// Only when the user split the video: "Part 2 of 3".
  @override
  String partOf(int part, int parts) => 'Part $part of $parts';

  /// A split video's files: "3 parts".
  @override
  String parts(int count) => '$count parts';

  String get share => 'Share';
  String get save => 'Save';

  /// Windows' done toast: shows the video in File Explorer.
  String get openFolder => 'Open folder';

  /// The done notification's line under "Your video is ready": the subject,
  /// and the parts only when split.
  String doneLine(String title, int parts) =>
      parts > 1 ? '$title$separator${this.parts(parts)}' : title;

  @override
  VideoSurfaceLabels get labels => VideoSurfaceLabels(
    cancel: cancel,
    share: share,
    save: save,
    openFolder: openFolder,
    channel: channel,
  );

  // ---- Phase 3's notification words.

  /// The Android notification channel's name.
  String get channel => 'Video';
  String get cancel => 'Cancel';

  /// Ongoing notification title.
  String making(String title) => 'Making your video: $title';

  /// Ongoing notification text.
  String progress(VideoJobState s) {
    switch (s.phase) {
      case VideoJobPhase.queued:
        return 'Waiting for the video before it';
      case VideoJobPhase.preparingAudio:
        return s.clipsTotal == 0
            ? 'Preparing'
            : 'Preparing the recitation ${s.clipsReady}/${s.clipsTotal}';
      case VideoJobPhase.paused:
        return s.pause == VideoPauseReason.backgroundLimit
            ? 'Paused. Open Huda to continue'
            : 'Paused while Huda is in the background. Open Huda to continue';
      default:
        if (s.finishing) return finishing;
        final parts = s.parts > 1 ? 'Part ${s.part + 1} of ${s.parts} · ' : '';
        final percent = '${(s.progress * 100).floor()}%';
        final eta = s.eta == null ? 'estimating…' : '${_duration(s.eta!)} left';
        return '$parts$percent · $eta';
    }
  }

  @override
  String get doneTitle => 'Your video is ready';
  String doneBody(String title, int parts) =>
      parts > 1 ? '$title: $parts parts. Tap to share' : '$title. Tap to share';

  @override
  String get failedTitle => "Your video wasn't finished";
  String failedBody(String title, VideoJobFailure failure) =>
      failure == VideoJobFailure.offline
      ? '$title: no connection for the recitation. Tap to try again'
      : '$title. Tap to see why';

  @override
  String get pausedTitle => 'Video paused';
  String pausedBody(String title) => '$title will continue when you open Huda';

  static String _duration(Duration d) {
    if (d.inSeconds < 60) return '${max(1, d.inSeconds)} s';
    final minutes = (d.inSeconds / 60).ceil();
    return '$minutes min';
  }
}

/// The app's foreground state, as the render loop needs it.
class VideoLifecycle {
  VideoLifecycle();

  /// Huda is the app in front ([AppLifecycleState.resumed] or inactive).
  final ValueNotifier<bool> foreground = ValueNotifier(true);

  /// Inactive can still permit GPU work, but a result requires focus before
  /// it can be marked as seen on screen.
  final ValueNotifier<bool> resumed = ValueNotifier(true);

  bool get visible => resumed.value && foreground.value;

  bool _bound = false;
  AppLifecycleListener? _listener;

  /// Follows [WidgetsBinding]'s lifecycle. Tests drive [foreground]
  /// directly instead.
  void bind() {
    if (_bound) return;
    _bound = true;
    void update(AppLifecycleState? state) {
      if (state == null || state == AppLifecycleState.resumed) {
        foreground.value = true;
        resumed.value = true;
      } else {
        resumed.value = false;
        foreground.value = state == AppLifecycleState.inactive;
      }
    }

    update(WidgetsBinding.instance.lifecycleState);
    _listener = AppLifecycleListener(onStateChange: update);
  }

  void dispose() => _listener?.dispose();
}

/// One render job. [state] changes as it runs; listen to it for the UI.
class VideoJob {
  VideoJob._({
    required this.id,
    required this.kind,
    required this.title,
    required this._quality,
    required this.createdAt,
    this.request,
    VideoJobState state = const VideoJobState.queued(),
  }) : _state = ValueNotifier(state);

  final String id;
  final VideoKind kind;
  final String title;

  /// What was asked for, or [VideoQuality.fast] once this device's encoder
  /// turned the full size down.
  VideoQuality get quality => _quality;
  VideoQuality _quality;
  final DateTime createdAt;

  /// Null for jobs restored from an earlier launch.
  final VideoRenderRequest? request;

  /// What to make, as plain JSON ([VideoRenderRequest.recipe]); kept in
  /// the job record, so a job restored after Huda was closed can still be
  /// made again (Retry). Null when the request had none.
  Map<String, Object?>? get recipe => request?.recipe ?? _recipe;
  Map<String, Object?>? _recipe;

  /// Measured, inclusive ayah indices within the saved passage. Available
  /// before the first render update and retained when the request is gone.
  List<FilmPart>? get partPlan => _partPlan;
  List<FilmPart>? _partPlan;

  final ValueNotifier<VideoJobState> _state;
  ValueListenable<VideoJobState> get state => _state;
  VideoJobState get value => _state.value;

  bool _cancelRequested = false;
  VoidCallback? _cancelWatch;
  bool _shared = false;
  bool get cancelRequested => _cancelRequested;

  /// This launch's restore found the job unfinished (Huda was closed while
  /// making it) and marked it interrupted. Nothing else tells the user, so
  /// the in-app pill offers it once (its Retry rebuilds from [recipe]).
  bool get interruptedThisLaunch => _interruptedThisLaunch;
  bool _interruptedThisLaunch = false;

  /// A small poster PNG of this video (its representative frame), painted
  /// when the first part starts; the system surfaces show it.
  String? get cover => _cover;
  String? _cover;

  /// Frames per part when split (the surfaces' segmented bar).
  List<int>? _partFrames;

  /// Pictures the writer has taken for the part in hand. [VideoJobState.frame]
  /// is what is shown, a little behind.
  int _written = 0;

  /// The bar's share taken by preparing the recitation.
  double _base = 0;

  Map<String, Object?> _toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'quality': quality.name,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'shared': _shared,
    if (_cover != null) 'cover': _cover,
    if (recipe != null) 'recipe': recipe,
    if (_partPlan case final plan?)
      'partPlan': [
        for (final p in plan)
          {'first': p.first, 'last': p.last, 'duration': p.duration},
      ],
    'state': value.toJson(),
  };

  static List<FilmPart>? _readPlan(Object? data) {
    if (data is! List || data.isEmpty) return null;
    final plan = <FilmPart>[];
    var next = 0;
    for (final entry in data) {
      if (entry case {
        'first': int first,
        'last': int last,
        'duration': num d,
      } when first == next && last >= first && d.isFinite && d > 0) {
        plan.add(
          FilmPart(
            index: plan.length,
            count: data.length,
            first: first,
            last: last,
            duration: d.toDouble(),
          ),
        );
        next = last + 1;
      } else {
        return null;
      }
    }
    return List.unmodifiable(plan);
  }

  static VideoJob? _fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, Object?>();
    final id = map['id'];
    if (id is! String) return null;
    return VideoJob._(
        id: id,
        kind: VideoKind.values.firstWhere(
          (k) => k.name == map['kind'],
          orElse: () => VideoKind.recitation,
        ),
        title: map['title'] as String? ?? '',
        quality: VideoQuality.values.firstWhere(
          (q) => q.name == map['quality'],
          orElse: () => VideoQuality.full,
        ),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['createdAt'] as num?)?.toInt() ?? 0,
        ),
        state: VideoJobState.fromJson(
          (map['state'] as Map?)?.cast<String, Object?>() ?? const {},
        ),
      )
      .._shared = map['shared'] == true
      .._cover = map['cover'] as String?
      .._partPlan = _readPlan(map['partPlan'])
      .._recipe = (map['recipe'] as Map?)?.cast<String, Object?>();
  }

  @override
  String toString() => 'VideoJob($id ${kind.name} "$title" $value)';
}

/// Where jobs keep their records and files.
class VideoJobPaths {
  const VideoJobPaths({
    required this.records,
    required this.cache,
    this.documents,
  });

  /// Small JSON files that must survive a kill: `jobs.json`, `rates.json`.
  final Directory records;

  /// Outputs (`out/<job>/…mp4`) and the recitation download cache.
  final Directory cache;

  /// The reader's downloads (reused offline), if any.
  final Directory? documents;

  static Future<VideoJobPaths> platform() async {
    final support = await getApplicationSupportDirectory();
    final cache = await getApplicationCacheDirectory();
    Directory? documents;
    try {
      documents = await getApplicationDocumentsDirectory();
    } catch (_) {}
    return VideoJobPaths(
      records: Directory(p.join(support.path, 'huda_video')),
      cache: Directory(p.join(cache.path, 'huda_video')),
      documents: documents,
    );
  }
}

class _Stalled implements Exception {
  const _Stalled(this.what);
  final String what;
  @override
  String toString() => 'No progress from the encoder in $what';
}

/// Whether a lost writer may go on. iOS takes it away when Huda leaves the
/// front, as often as the user leaves, so trips aren't counted. Without a
/// trip only an `interrupted` writer resumes, and only a few times unless
/// new frames were kept in between.
class _WriterRecovery {
  _WriterRecovery(this.events, {this.kept = 0, this.idle = 0});
  final int events, kept, idle;
  static const _limit = 3;

  bool allows(VideoEncoderException e, int events) =>
      events != this.events ||
      (e.error == VideoEncoderError.interrupted && idle < _limit);

  _WriterRecovery resumed(int kept, int events) => _WriterRecovery(
    events,
    kept: kept,
    idle: events != this.events || kept > this.kept ? 0 : idle + 1,
  );
}

class _CancelledSignal implements Exception {
  const _CancelledSignal();
}

class _JobFailure implements Exception {
  const _JobFailure(this.failure, [this.message]);
  final VideoJobFailure failure;
  final String? message;
  @override
  String toString() => '${failure.name}: $message';
}

/// Turns film requests into MP4 files in the background (owner decision 8).
///
/// - One job renders at a time; the rest queue. (Mushaf films must never
///   render concurrently, and a phone has one GPU and one encoder.)
/// - Each job: resolve the reciter → find/download and measure the clips
///   → build the film → render each part (split at ayah ends when asked)
///   → done, with the files in the app cache.
/// - Progress, a measured ETA and the result are on [jobs] and each
///   [VideoJob.state]; the platform shows an ongoing notification (Android)
///   and a done notification (Android, iOS, macOS, Windows).
/// - Cancel works at any point and deletes partial files.
/// - Encoder calls have a watchdog ([encoderTimeout] without progress →
///   `encoderStalled`, session cancelled, files deleted). The watchdog
///   counts only time Huda could run (suspension doesn't count).
/// - Jobs killed with the app are reported as `interrupted` on the next
///   launch ([restore]); never as done.
/// - Outputs older than [keepFor], or shared and seen again on a later
///   launch, are deleted by [restore].
class VideoRenderJobs {
  VideoRenderJobs({
    Future<VideoJobPaths> Function()? paths,
    VideoEncoder? encoder,
    VideoBackground? background,
    VideoLifecycle? lifecycle,
    this._audio,
    bool? pausesInBackground,
    this.encoderTimeout = const Duration(seconds: 60),
    this.renderTimeout = const Duration(seconds: 120),
    this.stallAfter = const Duration(seconds: 6),
    this.keepFor = const Duration(days: 1),
    this.notifyInForeground = true,
    this.texts = const VideoJobTexts(),
    VideoSurfaceThrottle? surfaceThrottle,
  }) : _paths = paths ?? VideoJobPaths.platform,
       _throttle =
           surfaceThrottle ??
           VideoSurfaceThrottle.forPlatform(defaultTargetPlatform),
       _encoder = encoder ?? VideoEncoder.platform,
       _background = background ?? VideoBackground(),
       lifecycle = lifecycle ?? VideoLifecycle(),
       pausesInBackground =
           pausesInBackground ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  static VideoRenderJobs? _instance;
  static VideoRenderJobs get instance => _instance ??= VideoRenderJobs();
  @visibleForTesting
  static set instance(VideoRenderJobs value) => _instance = value;

  final Future<VideoJobPaths> Function() _paths;
  final VideoEncoder _encoder;
  final VideoBackground _background;
  final VideoAudioSource Function(VideoJobPaths paths)? _audio;
  final VideoLifecycle lifecycle;

  /// iOS: no GPU in the background, so frames stop being started while Huda
  /// isn't in front, and resume when it returns.
  final bool pausesInBackground;

  /// Encoder calls (open, a frame, finish) without progress for this long
  /// fail the job with `encoderStalled`. `open` gets an extra 0.5 s per
  /// clip (Windows validates every clip there).
  final Duration encoderTimeout;

  /// A frame that doesn't paint for this long while Huda is in front fails
  /// the job with `render`.
  final Duration renderTimeout;

  /// Android readback deadline after leaving the foreground. Only pause
  /// if the probe and repeat readback also fail.
  final Duration stallAfter;

  final Duration keepFor;

  /// Post the done notification also when Huda is in front.
  bool notifyInForeground;

  /// The notification words; set by phase 4 from the reader's language.
  VideoJobTexts texts;

  /// Limits system-surface updates (see [VideoSurfaceThrottle]).
  final VideoSurfaceThrottle _throttle;

  /// Jobs whose progress a system surface shows (so their end is sent too).
  final _surfaced = <String>{};
  VideoSurface? _heldSurface;
  Timer? _surfaceTimer;

  /// iOS 26: a continued-processing task with background GPU is running,
  /// so frames go on while Huda is in the background (the system shows its
  /// own progress; the Live Activity steps aside).
  bool _continuing = false;

  /// Actions tapped on a surface (Share, Save, Open folder), by job.
  final _openActions = <String, VideoOpenAction>{};

  final ValueNotifier<List<VideoJob>> _jobs = ValueNotifier(const []);

  /// Every job of this launch plus restored ones, oldest first.
  ValueListenable<List<VideoJob>> get jobs => _jobs;

  final _opens = StreamController<String>.broadcast();

  /// Job ids whose notification was tapped: phase 4 shows the result.
  Stream<String> get openRequests => _opens.stream;

  /// The tapped job not yet shown (a tap that launched Huda arrives before
  /// any listener); [takeOpenRequest] clears it.
  String? _pendingOpen;
  String? takeOpenRequest() {
    final id = _pendingOpen;
    _pendingOpen = null;
    return id;
  }

  VideoJobPaths? _resolvedPaths;
  Future<VideoJobPaths>? _pathsFuture;
  Future<VideoJobPaths> get _dirs async =>
      _resolvedPaths ??= await (_pathsFuture ??= _paths());

  bool _restored = false;
  Future<void>? _restoring;
  bool _pumping = false;
  bool _serviceOn = false;
  bool _backgroundLimited = false;
  Map<String, Object?> _rates = {};

  VideoJob? get current {
    for (final j in _jobs.value) {
      if (j.value.phase == VideoJobPhase.preparingAudio ||
          j.value.phase == VideoJobPhase.rendering ||
          j.value.phase == VideoJobPhase.paused) {
        return j;
      }
    }
    return null;
  }

  VideoJob? job(String id) {
    for (final j in _jobs.value) {
      if (j.id == id) return j;
    }
    return null;
  }

  VideoPauseReason get _pauseReason => _backgroundLimited && !pausesInBackground
      ? VideoPauseReason.backgroundLimit
      : VideoPauseReason.background;

  /// Huda left or came back to the front while a job runs.
  ///
  /// Leaving (iOS, or Android after its service allowance): announce the
  /// pause right away, inside an iOS background-task grace period, because
  /// the frame in hand won't finish until Huda is back (Flutter stops GPU
  /// work in the background) and iOS suspends the app within seconds.
  /// Returning: remove the pause notice and, on Android, start the service
  /// again (only allowed in front).
  int _lifecycleEpoch = 0;

  void _onResumedChanged() {
    _lifecycleEpoch++;
    if (!lifecycle.resumed.value) _notifyUnseenFailures();
  }

  void _onForegroundChanged() {
    _lifecycleEpoch++;
    if (!lifecycle.foreground.value) _notifyUnseenFailures();
    final j = current;
    if (j == null || j._cancelRequested) return;
    if (!lifecycle.foreground.value) {
      if ((pausesInBackground && !_continuing) || _backgroundLimited) {
        unawaited(_announcePause(j));
      }
    } else {
      if (_finishing && j.value.phase == VideoJobPhase.paused) {
        // Nothing left to paint: the file is still being completed.
        _set(
          j,
          j.value.copyWith(
            phase: VideoJobPhase.rendering,
            finishing: true,
            clearPause: true,
          ),
        );
      }
      if (_pauseNoticeShown) {
        _pauseNoticeShown = false;
        unawaited(_background.dismiss(VideoBackground.resultId(j.id)));
      }
      if (_backgroundLimited && !_serviceOn) unawaited(_beginService());
    }
  }

  final _unseenFailures = <String>{};
  final _postingFailures = <String>{};
  final _postedFailures = <String>{};

  /// Called after the failed view has painted on the current route.
  void failureSeen(VideoJob job) {
    if (!lifecycle.visible || job.value.phase != VideoJobPhase.failed) return;
    _unseenFailures.remove(job.id);
    if (_postedFailures.remove(job.id)) {
      unawaited(_background.dismiss(VideoBackground.resultId(job.id)));
    }
  }

  void _notifyUnseenFailures() {
    if (lifecycle.visible) return;
    for (final id in _unseenFailures.toList()) {
      final failed = job(id);
      if (failed != null && _postingFailures.add(id)) {
        unawaited(_postFailure(failed));
      }
    }
  }

  Future<void> _postFailure(VideoJob job) async {
    final id = job.id;
    try {
      final posted = await _background.notify(
        id: VideoBackground.resultId(id),
        title: texts.failedTitle,
        body: texts.failedBody(job.title, job.value.failure!),
        payload: VideoBackground.payload(id),
        channelName: texts.channel,
      );
      if (posted) {
        if (_unseenFailures.remove(id)) {
          _postedFailures.add(id);
        } else {
          await _background.dismiss(VideoBackground.resultId(id));
        }
      }
    } finally {
      _postingFailures.remove(id);
    }
  }

  bool _pauseNoticeShown = false;

  Future<void> _announcePause(VideoJob j) async {
    _backgroundEvents++;
    await _background.backgroundTask(begin: true);
    try {
      if (current != j || lifecycle.foreground.value || _continuing) return;
      _set(
        j,
        j.value.copyWith(phase: VideoJobPhase.paused, pause: _pauseReason),
        notify: true,
      );
      await _save();
      if (lifecycle.foreground.value) return;
      // iOS: the Live Activity already says "Video paused · Open Huda to
      // continue" (never two progress UIs for one job).
      if (await _background.liveActivity(j.id)) return;
      if (current != j || lifecycle.foreground.value) return;
      _pauseNoticeShown = await _background.notify(
        id: VideoBackground.resultId(j.id),
        title: texts.pausedTitle,
        body: texts.pausedBody(j.title),
        payload: VideoBackground.payload(j.id),
        channelName: texts.channel,
      );
    } finally {
      await _background.backgroundTask(begin: false);
    }
  }

  void _wire() {
    lifecycle.bind();
    lifecycle.foreground.addListener(_onForegroundChanged);
    lifecycle.resumed.addListener(_onResumedChanged);
    _background
      ..onCancelRequested = (id) {
        final j = id.isEmpty ? current : job(id);
        if (j != null) unawaited(cancel(j.id));
      }
      ..onTimeout = (id) {
        // Android stopped the service (its time allowance). In front it may
        // start again; in the background frames wait (see [_gate]).
        _backgroundLimited = true;
        _serviceOn = false;
        _gateChanged.add(null);
        if (id.isNotEmpty && lifecycle.foreground.value && current != null) {
          unawaited(_beginService());
        }
      }
      ..onExpiring = () {}
      ..onOpen = (id, action) {
        if (id.isNotEmpty) openFromNotification(id, action: action);
      }
      ..onContinued = (running) {
        _continuing = running;
        _gateChanged.add(null);
        // The system's task ended while Huda is away: pause as usual.
        final j = current;
        if (!running && j != null && !lifecycle.foreground.value) {
          unawaited(_announcePause(j));
        }
      }
      ..listen();
  }

  /// Loads earlier jobs, reports unfinished ones as interrupted and cleans
  /// up old files. Call once at launch (enqueue also calls it).
  Future<void> restore() => _restoring ??= _restore();

  static bool _credited = false;

  Future<void> _restore() async {
    if (_restored) return;
    if (!_credited) LicenseRegistry.addLicense(videoCredits);
    _credited = true;
    _wire();
    final dirs = await _dirs;
    final records = <VideoJob>[];
    try {
      final file = File(p.join(dirs.records.path, 'jobs.json'));
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is List) {
          for (final item in decoded) {
            final j = VideoJob._fromJson(item);
            if (j != null) records.add(j);
          }
        }
      }
    } catch (e) {
      debugPrint('Video jobs: records unreadable: $e');
    }
    try {
      final file = File(p.join(dirs.records.path, 'rates.json'));
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) _rates = decoded.cast<String, Object?>();
      }
    } catch (_) {}

    final now = DateTime.now();
    final kept = <VideoJob>[];
    for (final j in records) {
      final s = j.value;
      if (!s.phase.finished) {
        // Killed with the app: honest, never done.
        await _deleteOutputs(j.id);
        await _background.dismissSurface(j.id);
        await _background.dismiss(VideoBackground.resultId(j.id));
        j._state.value = s.copyWith(
          phase: VideoJobPhase.failed,
          failure: VideoJobFailure.interrupted,
          outputs: const [],
        );
        j._interruptedThisLaunch = true;
        kept.add(j);
        continue;
      }
      final old = now.difference(j.createdAt) > keepFor;
      if (s.phase == VideoJobPhase.done) {
        final present = await Future.wait(
          s.outputs.map((o) => File(o).exists()),
        );
        if (old || j._shared || present.contains(false)) {
          await _deleteOutputs(j.id);
          await _background.dismissSurface(j.id);
          await _background.dismiss(VideoBackground.resultId(j.id));
          continue;
        }
        kept.add(j);
      } else {
        // A crash between persisting cancellation and closing a writer
        // may have left the partial movie behind.
        await _deleteOutputs(j.id);
        if (!old) kept.add(j);
      }
    }
    // Folders no record knows (a crash between creating and recording).
    final out = Directory(p.join(dirs.cache.path, 'out'));
    if (await out.exists()) {
      final known = {for (final j in kept) j.id};
      await for (final e in out.list()) {
        if (e is Directory && !known.contains(p.basename(e.path))) {
          try {
            await e.delete(recursive: true);
          } catch (_) {}
        }
      }
    }
    _jobs.value = [...kept, ..._jobs.value];
    _restored = true;
    await _save();
    // Finish eviction before a job can reuse a clip or start a download.
    try {
      await _audioSource(dirs).trim();
    } on FileSystemException catch (e) {
      debugPrint('Video jobs: cache trim skipped: $e');
    }
  }

  VideoAudioSource _audioSource(VideoJobPaths dirs) =>
      _audio?.call(dirs) ??
      VideoAudioSource(cache: dirs.cache, documents: dirs.documents);

  final _audioTimings = <(String, VideoAyah), double>{};
  final _timingsChanged = ValueNotifier(0);

  Listenable get timingsChanged => _timingsChanged;

  double? knownAyahSeconds(String reciter, VideoAyah ayah) =>
      _audioTimings[(reciter, ayah)];

  /// The recordings of [ayat], for the studio's preview: from the same places
  /// as a render, which then finds them here.
  Future<List<VideoAudioClip>> recordings(
    String reciter,
    List<VideoAyah> ayat,
  ) async {
    final clips = await _audioSource(
      _resolvedPaths ?? await _paths(),
    ).prepare(reciter, ayat);
    var changed = false;
    for (final clip in clips) {
      final key = (reciter, clip.ayah);
      changed |= _audioTimings[key] != clip.seconds;
      _audioTimings[key] = clip.seconds;
    }
    if (changed) _timingsChanged.value++;
    return clips;
  }

  /// Counts the previews, so that one never writes into a file which the last
  /// may still be playing.
  int _heard = 0;

  /// Everything [film] lets hear, in order: its ayat by [reciter] and, with
  /// [nature], the sound of its place.
  Future<List<VideoClip>> sound(
    Film film,
    String reciter, {
    required bool nature,
  }) async {
    final cues = film.audio;
    final clips = cues.isEmpty
        ? const <VideoAudioClip>[]
        : await recordings(reciter, [
            for (final c in cues) (surah: c.surah, ayah: c.ayah),
          ]);
    final dirs = _resolvedPaths ?? await _paths();
    return [
      for (final (i, cue) in cues.indexed) VideoClip(clips[i].path, cue.at),
      if (nature)
        ...await FilmSounds.write(
          film,
          await Directory(
            p.join(dirs.cache.path, 'preview'),
          ).create(recursive: true),
          'nature${_heard++ % 3}',
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  /// Looks up saved recordings in small batches. A changed studio selection
  /// cancels the scan without downloading anything.
  Future<void> readCachedTimings(
    String reciter,
    List<VideoAyah> ayat, {
    required bool Function() cancelled,
  }) async {
    if (cancelled()) return;
    // A studio can open before the job service has restored its paths. This
    // optional lookup must not seed the render service with a failed future.
    final source = _audioSource(_resolvedPaths ?? await _paths());
    var changed = false;
    for (var i = 0; i < ayat.length && !cancelled(); i += 4) {
      await Future.wait([
        for (final ayah in ayat.skip(i).take(4))
          if (_audioTimings[(reciter, ayah)] == null)
            source.cachedSeconds(reciter, ayah).then((seconds) {
              final key = (reciter, ayah);
              if (seconds != null && !_audioTimings.containsKey(key)) {
                _audioTimings[key] = seconds;
                changed = true;
              }
            }),
      ]);
      if (changed) {
        changed = false;
        _timingsChanged.value++;
      }
    }
  }

  /// Queues [request]. Call while Huda is in front (Android only lets a
  /// foreground service start then). Returns at once; follow
  /// [VideoJob.state].
  VideoJob enqueue(VideoRenderRequest request) {
    final now = DateTime.now();
    final id =
        'v${now.millisecondsSinceEpoch.toRadixString(36)}'
        '${Random().nextInt(1 << 20).toRadixString(36)}';
    final j = VideoJob._(
      id: id,
      kind: request.kind,
      title: request.title,
      quality: request.quality,
      createdAt: now,
      request: request,
    );
    _jobs.value = [..._jobs.value, j];
    unawaited(_start());
    return j;
  }

  Future<void> _start() async {
    await restore();
    await _save();
    unawaited(_pump());
  }

  Future<void> _beginService() async {
    final j = current ?? _nextQueued();
    if (j == null) return;
    _serviceOn = await _background.begin(
      job: j.id,
      title: texts.making(j.title),
      // Its turn has come: there is no video before it to wait for.
      text: texts.progress(
        j.value.phase == VideoJobPhase.queued
            ? j.value.copyWith(phase: VideoJobPhase.preparingAudio)
            : j.value,
      ),
      progress: null,
      cancelLabel: texts.cancel,
      channelName: texts.channel,
    );
    _backgroundLimited = !_serviceOn;
  }

  VideoJob? _nextQueued() {
    for (final j in _jobs.value) {
      if (j.value.phase == VideoJobPhase.queued && j.request != null) return j;
    }
    return null;
  }

  /// Cancels [id] wherever it is. Partial files are deleted; a queued job
  /// never starts.
  Future<void> cancel(String id) async {
    final j = job(id);
    if (j == null || j.value.phase.finished) return;
    j._cancelRequested = true;
    j._cancelWatch?.call();
    final wasRunning = j.value.phase != VideoJobPhase.queued;
    _set(j, j.value.copyWith(phase: VideoJobPhase.cancelled, clearEta: true));
    _gateChanged.add(null);
    if (!wasRunning) {
      await _save();
      await _deleteOutputs(id);
    }
  }

  /// Forgets [id] and deletes its files (after the result was shared and
  /// dismissed). A running job is cancelled first.
  Future<void> discard(String id) async {
    await cancel(id);
    final j = job(id);
    if (j == null) return;
    if (!j.value.phase.finished || j == current) {
      // The loop removes the files as it unwinds.
      return;
    }
    _unseenFailures.remove(id);
    _postedFailures.remove(id);
    _jobs.value = [
      for (final x in _jobs.value)
        if (x.id != id) x,
    ];
    await _deleteOutputs(id);
    await _background.dismiss(VideoBackground.resultId(id));
    await _background.dismissSurface(id);
    await _save();
  }

  /// The result of [id] was shared: its files go at the next launch.
  Future<void> markShared(String id) async {
    job(id)?._shared = true;
    await _save();
    // The ready Live Activity / popover row has done its work.
    await _background.dismissSurface(id);
  }

  /// A tapped video notification or surface (from `NotificationTaps`, the
  /// Live Activity, the menu-bar popover). [action] is the button tapped:
  /// Share and Save open the result to do it there (honest status in the
  /// app); Open folder (Windows) shows the file in File Explorer.
  void openFromNotification(String id, {VideoOpenAction? action}) {
    if (action == VideoOpenAction.folder) {
      if (!_restored) {
        // The tap started Huda: the files are known once the jobs are back.
        unawaited(
          restore().then((_) => openFromNotification(id, action: action)),
        );
        return;
      }
      final outputs = job(id)?.value.outputs ?? const <String>[];
      if (outputs.isNotEmpty) {
        unawaited(_background.showInFolder(outputs.first));
        return;
      }
    }
    if (action != null && action != VideoOpenAction.open) {
      _openActions[id] = action;
    }
    _pendingOpen = id;
    _opens.add(id);
  }

  /// The button that opened [id] (Share, Save), once; null for a plain tap.
  /// The result UI reads it when it handles [openRequests].
  VideoOpenAction? takeOpenAction(String id) => _openActions.remove(id);

  /// A time estimate before starting, from earlier jobs on this device:
  /// [seconds] of film at [quality], or null when this device hasn't
  /// rendered this kind yet. A [painting] it has made before counts first.
  Duration? estimate(
    VideoKind kind,
    VideoQuality quality,
    double seconds, {
    String? painting,
  }) {
    final rate = _rate(kind, quality, painting);
    if (rate == null) return null;
    final frames = (seconds * VideoQuality.fps).ceil();
    return Duration(
      milliseconds: (frames * rate.$1 + (rate.$2 ?? 1500)).round(),
    );
  }

  static List<String> _rateKeys(
    VideoKind kind,
    VideoQuality quality,
    String? painting,
  ) => [
    if (painting != null) '${kind.name}.$painting/${quality.name}',
    '${kind.name}/${quality.name}',
  ];

  /// Milliseconds for a picture, and for what each file takes besides.
  (double, double?)? _rate(
    VideoKind kind,
    VideoQuality quality,
    String? painting,
  ) {
    for (final key in _rateKeys(kind, quality, painting)) {
      final entry = _rates[key];
      if (entry is! Map) continue;
      final ms = (entry['ms'] as num?)?.toDouble();
      if (ms == null || !(ms > 0)) continue;
      return (ms, (entry['overhead'] as num?)?.toDouble());
    }
    return null;
  }

  // ---------------------------------------------------------------- loop

  final _gateChanged = StreamController<void>.broadcast();

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (true) {
        final j = _nextQueued();
        if (j == null) break;
        if (!_serviceOn) {
          if (lifecycle.foreground.value) {
            await _beginService();
          } else {
            _backgroundLimited = true;
          }
        }
        await _run(j);
      }
    } finally {
      _pumping = false;
      if (_serviceOn) {
        _serviceOn = false;
        await _background.end(current?.id ?? '');
      }
    }
  }

  void _set(VideoJob j, VideoJobState s, {bool notify = false}) {
    if (j._cancelRequested && s.phase != VideoJobPhase.cancelled) return;
    j._state.value = s;
    _publish(j);
  }

  /// Shows [j]'s state on the system surfaces (the progress notification,
  /// Live Activity, Dock, popover, taskbar), throttled per platform: stage
  /// and word changes go at once, progress alone at most every
  /// [VideoSurfaceThrottle.gap].
  void _publish(VideoJob j) {
    final surface = VideoSurface.of(
      job: j.id,
      title: j.title,
      state: j.value,
      texts: texts,
      partFrames: j._partFrames,
      preparingShare: j._base,
      cover: j._cover,
    );
    // A queued job cancelled before it ever showed: nothing to take down.
    if (!surface.stage.active && !_surfaced.contains(j.id)) return;
    final now = DateTime.now();
    switch (_throttle.decide(surface, now)) {
      case VideoSurfaceSend.now:
        _sendSurface(surface, now);
      case VideoSurfaceSend.later:
        _heldSurface = surface;
        _holdSurface(now);
      case VideoSurfaceSend.drop:
        break;
    }
  }

  /// Sends the held surface once the throttle's gap is over. Something sent
  /// at once meanwhile (a new part, the cover) starts the gap again.
  void _holdSurface(DateTime now) {
    _surfaceTimer ??= Timer(_throttle.wait(now), () {
      _surfaceTimer = null;
      final held = _heldSurface;
      if (held == null || !_surfaced.contains(held.job)) {
        _heldSurface = null;
        return;
      }
      final at = DateTime.now();
      if (_throttle.wait(at) > Duration.zero) return _holdSurface(at);
      _heldSurface = null;
      _sendSurface(held, at);
    });
  }

  void _sendSurface(VideoSurface surface, DateTime now) {
    if (_heldSurface?.job == surface.job) _heldSurface = null;
    _throttle.sent(surface, now);
    if (surface.stage.active) {
      _surfaced.add(surface.job);
    } else {
      _surfaced.remove(surface.job);
    }
    unawaited(_background.surface(surface));
  }

  Future<void> _run(VideoJob j) async {
    final request = j.request!;
    final dirs = await _dirs;
    final outDir = Directory(p.join(dirs.cache.path, 'out', j.id));
    final films = <Film>[];
    VideoSession? session;
    try {
      if (!await _watch(j, _encoder.isSupported(), encoderTimeout, 'support')) {
        throw const _JobFailure(VideoJobFailure.unsupported);
      }
      if (j._cancelRequested) throw const _CancelledSignal();
      await outDir.create(recursive: true);

      // 1. The recitation.
      final reciter = VideoReciter.resolve(
        request.reciterId,
        name: request.reciterName,
        language: request.language,
      );
      _set(
        j,
        j.value.copyWith(
          phase: VideoJobPhase.preparingAudio,
          clipsTotal: request.ayat.length,
          reciterId: request.silent ? null : reciter.id,
          reciterName: request.silent ? null : reciter.name,
        ),
        notify: true,
      );
      await _save();
      var clips = const <VideoAudioClip>[];
      final times = WordTimes.of(reciter.id, request.ayat);
      if (!request.silent) {
        try {
          clips = await _audioSource(dirs).prepare(
            reciter.id,
            request.ayat,
            progress: (ready, total) => _set(
              j,
              j.value.copyWith(
                clipsReady: ready,
                progress: .05 * ready / max(1, total),
              ),
            ),
            cancelled: () => j._cancelRequested,
          );
        } on VideoAudioException catch (e) {
          throw _JobFailure(e.failure, e.message);
        }
      }
      if (j._cancelRequested) throw const _CancelledSignal();
      if (clips.isNotEmpty) {
        for (final clip in clips) {
          _audioTimings[(reciter.id, clip.ayah)] = clip.seconds;
        }
        _timingsChanged.value++;
      }
      final paths = {for (final c in clips) c.id: c.path};
      final inputs = VideoFilmInputs(
        reciter: reciter,
        seconds: {for (final c in clips) c.id: c.seconds},
        times: await times,
      );

      // 2. The film and its parts.
      final film = request.build(inputs);
      final List<Film> parts;
      final target = request.split.target;
      if (request.splits && target != null && film is SplittableFilm) {
        final plan = film.planParts(target: target);
        j._partPlan = List.unmodifiable(plan);
        parts = plan.length > 1
            ? [for (final part in plan) film.part(part)]
            : [film];
      } else {
        parts = [film];
      }
      final width = j.quality.width, height = j.quality.height;
      const fps = VideoQuality.fps;
      final counts = [
        for (final f in parts)
          FilmFrames(f, width: width, height: height, fps: fps).count,
      ];
      final total = counts.fold<int>(0, (a, b) => a + b);
      RenderEta newEta() {
        final prior = _rate(request.kind, j.quality, request.painting);
        return RenderEta(prior: prior?.$1, priorOverhead: prior?.$2);
      }

      var eta = newEta();
      final base = request.silent ? 0.0 : .05;
      j._partFrames = counts.length > 1 ? List.unmodifiable(counts) : null;
      j._base = base;
      final outputs = <String>[];
      var before = 0;

      for (var index = 0; index < parts.length; index++) {
        final part = parts[index];
        final name = parts.length == 1
            ? '${request.fileName}.mp4'
            : '${request.fileName} ${index + 1}-${parts.length}.mp4';
        final output = p.join(outDir.path, name);
        while (true) {
          final backgroundAtStart = _backgroundEvents;
          try {
            session = null;
            await _renderPart(
              j,
              part,
              films,
              output: output,
              index: index,
              parts: parts.length,
              frames: counts[index],
              before: before,
              total: total,
              base: base,
              paths: paths,
              eta: eta,
              remainingFrames: () =>
                  counts.skip(index + 1).fold<int>(0, (a, b) => a + b),
              remainingParts: parts.length - index - 1,
              onSession: (s) => session = s,
            );
            session = null;
            break;
          } on VideoEncoderException catch (e) {
            // The writer was lost for good (one that can't resume, or whose
            // kept frames are gone): restart this part from its first frame
            // (frames are pure in t). Every trip away can cost the writer,
            // so there is no count cap: a restart needs a new background
            // event, which rules out a loop.
            final interrupted = _backgroundEvents != backgroundAtStart;
            if (interrupted && !j._cancelRequested) {
              await _abort(session);
              debugPrint('Video jobs: part ${index + 1} restarts after $e');
              eta.rewarm();
              continue;
            }
            // The encoder can't write the full size: the same video in 720p
            // is better than none. Only before any part is done, so that
            // all parts have one size.
            if (outputs.isEmpty &&
                !j._cancelRequested &&
                _tooLarge(j, e)) {
              await _abort(session);
              debugPrint('Video jobs: ${j.id} goes on in 720p after $e');
              j._quality = VideoQuality.fast;
              eta = newEta();
              continue;
            }
            rethrow;
          }
        }
        if (j._cancelRequested) throw const _CancelledSignal();
        outputs.add(output);
        before += counts[index];
        _set(j, j.value.copyWith(outputs: List.unmodifiable(outputs)));
        await _save();
      }

      // 3. Done.
      if (j._cancelRequested) throw const _CancelledSignal();
      _storeRate(request, j.quality, eta);
      _set(
        j,
        j.value.copyWith(
          phase: VideoJobPhase.done,
          progress: 1,
          eta: Duration.zero,
          clearPause: true,
          outputs: List.unmodifiable(outputs),
        ),
        notify: true,
      );
      await _save();
      // iOS: the Live Activity turns into "Your video is ready" with Share;
      // a banner on top would say it twice.
      if ((notifyInForeground || !lifecycle.foreground.value) &&
          !await _background.liveActivity(j.id)) {
        await _background.notify(
          id: VideoBackground.resultId(j.id),
          title: texts.doneTitle,
          body: texts.doneLine(j.title, outputs.length),
          payload: VideoBackground.payload(j.id),
          channelName: texts.channel,
          cover: j._cover,
          actions: [
            (texts.share, VideoOpenAction.share),
            if (VideoBackground.savesFromNotification)
              (texts.save, VideoOpenAction.save),
            if (VideoBackground.opensFolderFromNotification)
              (texts.openFolder, VideoOpenAction.folder),
          ],
        );
      }
    } on _CancelledSignal {
      await _abort(session);
      await _deleteDir(outDir);
      _set(
        j,
        j.value.copyWith(phase: VideoJobPhase.cancelled, outputs: const []),
      );
    } catch (e, stack) {
      await _abort(session);
      await _deleteDir(outDir);
      if (j._cancelRequested) {
        _set(
          j,
          j.value.copyWith(phase: VideoJobPhase.cancelled, outputs: const []),
        );
      } else {
        final (failure, message) = _classify(e);
        if (failure == VideoJobFailure.unknown ||
            failure == VideoJobFailure.render) {
          debugPrint('Video jobs: ${j.id} failed: $e\n$stack');
        }
        _set(
          j,
          j.value.copyWith(
            phase: VideoJobPhase.failed,
            failure: failure,
            message: message,
            outputs: const [],
            clearEta: true,
            clearPause: true,
          ),
          notify: true,
        );
        _unseenFailures.add(j.id);
        _notifyUnseenFailures();
      }
    } finally {
      _finishing = false;
      for (final f in films) {
        try {
          f.dispose();
        } catch (_) {}
      }
      await _save();
    }
  }

  /// Whether [e] says that this device's encoder can't make [j] at its size,
  /// and a smaller one is left to try. Some encoders accept a size and then
  /// fail on the first pictures.
  static bool _tooLarge(VideoJob j, VideoEncoderException e) =>
      j.quality != VideoQuality.fast &&
      switch (e.error) {
        VideoEncoderError.unsupported ||
        VideoEncoderError.encoderUnavailable => true,
        VideoEncoderError.codec => j._written < VideoQuality.fps,
        _ => false,
      };

  (VideoJobFailure, String?) _classify(Object e) => switch (e) {
    _JobFailure(:final failure, :final message) => (failure, message),
    _Stalled() => (VideoJobFailure.encoderStalled, '$e'),
    VideoEncoderException(:final error, :final message) => (
      switch (error) {
        VideoEncoderError.unsupported => VideoJobFailure.unsupported,
        VideoEncoderError.encoderUnavailable =>
          VideoJobFailure.encoderUnavailable,
        VideoEncoderError.audioUnreadable => VideoJobFailure.audioUnreadable,
        VideoEncoderError.io => VideoJobFailure.storage,
        VideoEncoderError.codec ||
        VideoEncoderError.interrupted ||
        VideoEncoderError.closed => VideoJobFailure.codec,
        VideoEncoderError.invalidArgument => VideoJobFailure.unknown,
      },
      '${error.name}: $message',
    ),
    FileSystemException() => (VideoJobFailure.storage, '$e'),
    _ => (VideoJobFailure.unknown, '$e'),
  };

  Future<void> _abort(VideoSession? session) async {
    if (session == null) return;
    try {
      // A hung driver may never answer: don't wait on it forever.
      await session.cancel().timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  int _backgroundEvents = 0;

  /// The last part has every frame and its file is being completed.
  bool _finishing = false;

  Future<void> _renderPart(
    VideoJob j,
    Film film,
    List<Film> films, {
    required String output,
    required int index,
    required int parts,
    required int frames,
    required int before,
    required int total,
    required double base,
    required Map<String, String> paths,
    required RenderEta eta,
    required int Function() remainingFrames,
    required int remainingParts,
    required void Function(VideoSession) onSession,
  }) async {
    final request = j.request!;
    final width = j.quality.width, height = j.quality.height;
    double progressAt(int done) =>
        base + (1 - base) * (before + done) / max(1, total);
    Duration? etaFor(int done) => eta.remaining(
      frames: frames - done + remainingFrames(),
      parts: remainingParts + (done == 0 ? 1 : 0),
    );

    j._written = 0;
    // Opening: prepare (bake) + encoder open. Windows validates every clip
    // in open, which can take seconds for a whole surah: keep it visible.
    _set(
      j,
      j.value.copyWith(
        phase: VideoJobPhase.rendering,
        part: index,
        parts: parts,
        frame: 0,
        frames: frames,
        opening: true,
        finishing: false,
        progress: progressAt(0),
        eta: etaFor(0),
        clearEta: etaFor(0) == null,
        clearPause: true,
      ),
      notify: true,
    );
    await _save();
    if (!films.contains(film)) films.add(film);
    if (j._cancelRequested) throw const _CancelledSignal();
    await _gate(j);
    if (j._cancelRequested) throw const _CancelledSignal();
    final setupEpoch = _lifecycleEpoch;
    final opened = Stopwatch()..start();
    final preparing = film.prepare(width: width);
    try {
      await _watch(
        j,
        preparing,
        renderTimeout,
        'prepare',
        onlyForeground: true,
        stalled: (e) => _JobFailure(VideoJobFailure.render, '$e'),
      );
    } on Object {
      // Preparation can still be baking layers after a cancel or timeout.
      films.remove(film);
      preparing.whenComplete(film.dispose).ignore();
      rethrow;
    }
    if (j._cancelRequested) throw const _CancelledSignal();
    if (j._cover == null) {
      j._cover = await _paintCover(j, film, p.dirname(output));
      if (j._cover != null) _publish(j);
    }
    final clips = <VideoClip>[];
    for (final cue in film.audio) {
      final path = paths[cue.id];
      if (path == null) {
        throw _JobFailure(VideoJobFailure.audioUnreadable, 'No clip ${cue.id}');
      }
      clips.add(VideoClip(path, cue.at));
    }
    final nature = request.nature
        ? await FilmSounds.write(
            film,
            Directory(p.dirname(output)),
            'nature-$index',
          )
        : const <VideoClip>[];
    clips.addAll(nature);
    final outFile = File(output);
    if (await outFile.exists()) await outFile.delete();
    if (j._cancelRequested) throw const _CancelledSignal();
    final session = await _watch(
      j,
      _encoder.open(
        outputPath: output,
        width: width,
        height: height,
        fps: VideoQuality.fps,
        duration: film.duration,
        clips: clips,
      ),
      encoderTimeout + Duration(milliseconds: 500 * clips.length),
      'open',
      onLate: (s) => unawaited(_abort(s)),
    );
    onSession(session);
    final overhead = opened.elapsedMicroseconds / 1000;
    final steadySetup = setupEpoch == _lifecycleEpoch;

    final renderer = FilmFrames(
      film,
      width: width,
      height: height,
      fps: VideoQuality.fps,
    );
    eta.rewarm();
    // Frames go to the writer in order. When iOS takes the writer away, the
    // session says how many it kept and painting goes on from there.
    var next = 0;
    var shown = 0;
    var recovery = _WriterRecovery(_backgroundEvents);
    while (true) {
      try {
        await _paintFrames(
          j,
          session,
          renderer,
          from: next,
          to: frames,
          eta: eta,
          onFrame: (done) {
            // A resume may repeat a second of frames: never show less.
            shown = max(shown, done);
            final left = etaFor(done);
            _set(
              j,
              j.value.copyWith(
                phase: VideoJobPhase.rendering,
                opening: false,
                frame: shown,
                progress: progressAt(shown),
                eta: left,
                clearEta: left == null,
                clearPause: true,
              ),
            );
          },
        );
        next = frames;
        final finishEpoch = _lifecycleEpoch;
        final finishing = Stopwatch()..start();
        if (j._cancelRequested) throw const _CancelledSignal();
        if (remainingParts == 0) {
          _finishing = true;
          _set(j, j.value.copyWith(finishing: true, clearEta: true));
        }
        await _watch(
          j,
          session.finish(),
          // Joining and the sound take longer for a longer film.
          encoderTimeout * 2 +
              Duration(milliseconds: (film.duration * 100).round()),
          'finish',
        );
        debugPrint(
          'Video jobs: part ${index + 1} finished in '
          '${finishing.elapsedMilliseconds} ms',
        );
        if (steadySetup && finishEpoch == _lifecycleEpoch) {
          eta.partOverhead(overhead + finishing.elapsedMicroseconds / 1000);
        }
        for (final clip in nature) {
          File(clip.path).delete().ignore();
        }
        break;
      } on VideoEncoderException catch (e) {
        if (session is! ResumableVideoSession ||
            j._cancelRequested ||
            !recovery.allows(e, _backgroundEvents)) {
          rethrow;
        }
        next = await _watch(j, session.resume(), encoderTimeout, 'resume');
        recovery = recovery.resumed(next, _backgroundEvents);
        _finishing = false;
        debugPrint('Video jobs: goes on from frame $next of $frames after $e');
        eta.rewarm();
        if (await _gate(j) && j._cancelRequested) {
          throw const _CancelledSignal();
        }
        _set(j, j.value.copyWith(finishing: false));
      }
    }
    film.dispose();
    films.remove(film);
  }

  /// Paints frames [from] to [to] (not included) into [session].
  Future<void> _paintFrames(
    VideoJob j,
    VideoSession session,
    FilmFrames renderer, {
    required int from,
    required int to,
    required RenderEta eta,
    required void Function(int done) onFrame,
  }) async {
    var lastState = Stopwatch()..start();
    for (var i = from; i < to; i++) {
      if (j._cancelRequested) throw const _CancelledSignal();
      final epoch = _lifecycleEpoch;
      final elapsed = Stopwatch()..start();
      final waited = await _gate(j);
      if (j._cancelRequested) throw const _CancelledSignal();
      await _polite();
      final (rgba, stalled) = await _frame(j, renderer, i);
      if (j._cancelRequested) throw const _CancelledSignal();
      await _watch(j, session.addFrame(rgba), encoderTimeout, 'frame $i');
      j._written = i + 1;
      eta.frame(
        elapsed.elapsedMicroseconds / 1000,
        interrupted: waited || stalled || epoch != _lifecycleEpoch,
      );
      if (i == from || i == to - 1 || lastState.elapsedMilliseconds >= 200) {
        lastState = Stopwatch()..start();
        onFrame(i + 1);
      }
    }
  }

  /// Waits while frames must not start (iOS background, or Android after
  /// its service allowance ran out while in the background). Returns
  /// whether it waited.
  Future<bool> _gate(VideoJob j, {bool requireForeground = false}) async {
    bool closed() =>
        !lifecycle.foreground.value &&
        (requireForeground ||
            (pausesInBackground && !_continuing) ||
            _backgroundLimited);
    if (!closed()) return false;
    // The pause was announced when Huda left the front
    // ([_onForegroundChanged]); here the loop just waits.
    if (j.value.phase != VideoJobPhase.paused) {
      _set(
        j,
        j.value.copyWith(phase: VideoJobPhase.paused, pause: _pauseReason),
        notify: true,
      );
    }
    final resumed = Completer<void>();
    void check() {
      if ((!closed() || j._cancelRequested) && !resumed.isCompleted) {
        resumed.complete();
      }
    }

    lifecycle.foreground.addListener(check);
    final sub = _gateChanged.stream.listen((_) => check());
    try {
      check();
      await resumed.future;
    } finally {
      lifecycle.foreground.removeListener(check);
      await sub.cancel();
    }
    if (j._cancelRequested) return true;
    _set(
      j,
      j.value.copyWith(phase: VideoJobPhase.rendering, clearPause: true),
      notify: true,
    );
    return true;
  }

  /// While Huda is in front with frames to draw, starts the next snapshot
  /// right after a UI frame so the raster thread serves the reader first.
  Future<void> _polite() async {
    if (lifecycle.foreground.value) {
      try {
        final scheduler = SchedulerBinding.instance;
        if (scheduler.hasScheduledFrame) {
          await scheduler.endOfFrame.timeout(
            const Duration(milliseconds: 100),
            onTimeout: () {},
          );
          return;
        }
      } catch (_) {
        // No binding (pure Dart tests).
      }
    }
    await Future<void>.delayed(Duration.zero);
  }

  // Keep the encoder outside recovery. A late attempt can only dispose
  // its own picture/image, never deliver another frame to the writer.
  @visibleForTesting
  Future<Uint8List> readFrame(FilmFrames frames, int index) =>
      frames.readPrepared(frames.time(index));

  Future<void> _nudge() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xff000000), ui.BlendMode.src);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(1, 1);
      try {
        await image.toByteData();
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  Future<(Uint8List, bool)> _frame(VideoJob j, FilmFrames r, int i) async {
    await _watch(
      j,
      r.film.ensure(r.time(i)),
      renderTimeout,
      'load $i',
      onlyForeground: true,
      stalled: (e) => _JobFailure(VideoJobFailure.render, '$e'),
    );
    final android = defaultTargetPlatform == TargetPlatform.android;
    var retried = false;
    var paused = false;
    while (true) {
      if (j._cancelRequested) throw const _CancelledSignal();
      try {
        final rgba = await _watch(
          j,
          readFrame(r, i),
          renderTimeout,
          'paint $i',
          onlyForeground: true,
          backgroundLimit: android ? stallAfter : null,
          stalled: (e) => _JobFailure(VideoJobFailure.render, '$e'),
        );
        return (rgba, retried || paused);
      } catch (e) {
        if (e is _CancelledSignal || e is _JobFailure) rethrow;
        if (paused || (lifecycle.foreground.value && e is! _Stalled)) {
          throw _JobFailure(VideoJobFailure.render, '$e');
        }
        if (android && !retried && !_backgroundLimited) {
          retried = true;
          // Wake the GLES reactor. The probe itself can lose its callback.
          await _nudge()
              .timeout(const Duration(seconds: 1))
              .catchError((Object _) {});
          await _gate(j);
          continue;
        }
        paused = true;
        if (!lifecycle.foreground.value) {
          _backgroundEvents++;
          await _gate(j, requireForeground: true);
        }
      }
    }
  }

  /// Awaits [future], failing with [_Stalled] once it has made no progress
  /// for [limit]. Time counts in ticks of at most 2 s, so a suspended app
  /// (iOS) doesn't look stalled when it wakes. With [onlyForeground], time
  /// counts only while Huda is in front.
  Future<T> _watch<T>(
    VideoJob job,
    Future<T> future,
    Duration limit,
    String what, {
    bool onlyForeground = false,
    Duration? backgroundLimit,
    Object Function(_Stalled)? stalled,
    void Function(T value)? onLate,
  }) {
    final done = Completer<T>();
    // Remember even a brief trip Home within a single timer tick.
    var recovering = false;
    void armRecovery() {
      if (!lifecycle.foreground.value) recovering = true;
    }

    if (backgroundLimit != null) {
      lifecycle.foreground.addListener(armRecovery);
      armRecovery();
    }
    var away = Duration.zero;
    var counted = Duration.zero;
    var tick = DateTime.now();
    late Timer timer;
    timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final now = DateTime.now();
      var delta = now.difference(tick);
      tick = now;
      if (delta > const Duration(seconds: 2)) {
        delta = const Duration(seconds: 2);
      }
      if (recovering) {
        away += delta;
        if (backgroundLimit != null &&
            away >= backgroundLimit &&
            !done.isCompleted) {
          timer.cancel();
          done.completeError(_Stalled(what));
        }
        return;
      }
      if (onlyForeground && !lifecycle.foreground.value) return;
      counted += delta;
      if (counted >= limit && !done.isCompleted) {
        timer.cancel();
        final e = _Stalled(what);
        done.completeError(stalled?.call(e) ?? e);
      }
    });
    // There is only one watched operation per running job. Wake the
    // queue even if a native call or background raster never replies.
    void cancelWatch() {
      if (done.isCompleted) return;
      timer.cancel();
      done.completeError(const _CancelledSignal());
    }

    job._cancelWatch = cancelWatch;
    if (job._cancelRequested) cancelWatch();
    future.then(
      (v) {
        timer.cancel();
        if (done.isCompleted) {
          onLate?.call(v);
        } else {
          done.complete(v);
        }
      },
      onError: (Object e, StackTrace s) {
        timer.cancel();
        if (!done.isCompleted) done.completeError(e, s);
      },
    );
    return done.future.whenComplete(() {
      if (backgroundLimit != null) {
        lifecycle.foreground.removeListener(armRecovery);
      }
      job._cancelWatch = null;
    });
  }

  /// Paints [film]'s cover (its representative moment, [filmCoverTime]) as
  /// a 216 × 384 PNG in [folder]. Null when painting fails: the surfaces
  /// then go without a picture.
  Future<String?> _paintCover(VideoJob job, Film film, String folder) async {
    try {
      final frames = FilmFrames(film, width: coverWidth, height: coverHeight);
      final image = await _watch(
        job,
        frames.picture(filmCoverTime(film)),
        const Duration(seconds: 10),
        'cover',
        onlyForeground: true,
        onLate: (image) => image.dispose(),
      );
      try {
        final png = await _watch(
          job,
          image.toByteData(format: ui.ImageByteFormat.png),
          const Duration(seconds: 10),
          'cover PNG',
          onlyForeground: true,
        );
        if (png == null) return null;
        final file = File(p.join(folder, 'cover.png'));
        await file.writeAsBytes(
          png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          flush: true,
        );
        return file.path;
      } finally {
        image.dispose();
      }
    } catch (e) {
      if (e is _CancelledSignal) rethrow;
      debugPrint('Video jobs: no cover: $e');
      return null;
    }
  }

  /// The cover's size: 9:16, enough for the largest surface (the Live
  /// Activity's 50 × 89 pt poster at 3×, the Windows toast).
  static const coverWidth = 216, coverHeight = 384;

  void _storeRate(
    VideoRenderRequest request,
    VideoQuality quality,
    RenderEta eta,
  ) {
    final ms = eta.learned;
    if (ms == null) return;
    for (final key in _rateKeys(request.kind, quality, request.painting)) {
      _rates[key] = {
        'ms': double.parse(ms.toStringAsFixed(2)),
        if (eta.overhead != null)
          'overhead': double.parse(eta.overhead!.toStringAsFixed(0)),
        'at': DateTime.now().millisecondsSinceEpoch,
      };
    }
    unawaited(_writeJson('rates.json', _rates));
  }

  // --------------------------------------------------------- persistence

  Future<void> _save() async {
    if (!_restored) return;
    await _writeJson('jobs.json', [for (final j in _jobs.value) j._toJson()]);
  }

  Future<void> _saving = Future.value();

  Future<void> _writeJson(String name, Object value) =>
      _saving = _saving.then((_) async {
        try {
          final dirs = await _dirs;
          await dirs.records.create(recursive: true);
          final file = File(p.join(dirs.records.path, name));
          final temp = File('${file.path}.tmp');
          await temp.writeAsString(jsonEncode(value), flush: true);
          await temp.rename(file.path);
        } catch (e) {
          debugPrint('Video jobs: could not save $name: $e');
        }
      });

  Future<void> _deleteOutputs(String id) async {
    final dirs = await _dirs;
    await _deleteDir(Directory(p.join(dirs.cache.path, 'out', id)));
  }

  static Future<void> _deleteDir(Directory d) async {
    try {
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }

  /// For tests and harnesses: the outputs root (`<cache>/out/<job>/`).
  @visibleForTesting
  String? get debugCacheDir => _resolvedPaths?.cache.path;

  /// For tests: waits until no job is queued or running.
  @visibleForTesting
  Future<void> idle() async {
    await restore();
    while (_pumping || _nextQueued() != null) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await _saving;
  }
}
