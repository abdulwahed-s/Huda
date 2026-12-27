import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:huda/presentation/widgets/share/video/cards/card_film.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';

import 'video_render_state.dart';

/// Where a job is, as the system surfaces show it (notifications, the Live
/// Activity, the Dock, the menu-bar popover, the taskbar).
enum VideoSurfaceStage {
  /// Queued behind another video.
  waiting,

  /// Fetching and measuring the recitation.
  preparing,

  /// Painting and encoding frames.
  making,

  /// Frames stopped until Huda is in front again.
  paused,

  done,
  failed,
  cancelled;

  /// Still showing progress.
  bool get active => index <= paused.index;
}

/// The words the surfaces carry besides the job's own (passed once per
/// update; native code has no strings of its own).
@immutable
class VideoSurfaceLabels {
  const VideoSurfaceLabels({
    required this.cancel,
    required this.share,
    required this.save,
    required this.openFolder,
    required this.channel,
  });
  final String cancel, share, save, openFolder, channel;

  Map<String, Object?> toMap() => {
    'cancel': cancel,
    'share': share,
    'save': save,
    'openFolder': openFolder,
    'channel': channel,
  };

  @override
  bool operator ==(Object other) =>
      other is VideoSurfaceLabels &&
      other.cancel == cancel &&
      other.share == share &&
      other.save == save &&
      other.openFolder == openFolder &&
      other.channel == channel;

  @override
  int get hashCode => Object.hash(cancel, share, save, openFolder, channel);
}

/// One job as every system surface draws it (approved spec M3.2, the `n*`
/// shots): the cover, a headline ("Making your video"), the subject
/// ("Al-Baqarah 255–257"), one status ("1 min left"), and a bar that is
/// segmented only when the video is split. Built from the job state by
/// [VideoSurface.of]; sent to the platform by `VideoBackground.surface`.
@immutable
class VideoSurface {
  const VideoSurface({
    required this.job,
    required this.stage,
    required this.headline,
    required this.subject,
    required this.status,
    required this.line,
    required this.chip,
    required this.percent,
    required this.progress,
    required this.segments,
    required this.part,
    required this.eta,
    required this.cover,
    required this.outputs,
    required this.labels,
  });

  final String job;
  final VideoSurfaceStage stage;

  /// "Making your video", "Video paused", "Your video is ready".
  final String headline;

  /// The video's title: the passage or the card.
  final String subject;

  /// One line: "1 min left", "Part 2 of 3 · 1 min left", "Open Huda to
  /// continue". Empty when the stage says it all.
  final String status;

  /// [subject] and [status] on one line, for surfaces with a single text
  /// line (the classic Android notification, the iOS system task):
  /// "Al-Baqarah 255–257 · 1 min left".
  final String line;

  /// The shortest form, for the Android status-bar chip: "1 min" or "62%".
  final String chip;

  /// Compact Dynamic Island text, even when the Android chip shows time.
  final String percent;

  /// 0–1, or null while it can't be measured (waiting, preparing).
  final double? progress;

  /// The bar's segments as fractions of the whole (summing to 1). One
  /// segment unless the video is split, then one per part.
  final List<double> segments;

  /// The part being made (0-based).
  final int part;

  final Duration? eta;

  /// A small poster PNG (the film's representative frame), or null.
  final String? cover;

  /// Files made (for the done state).
  final int outputs;

  final VideoSurfaceLabels labels;

  bool get split => segments.length > 1;

  /// Builds the surface for [state] of job [job] titled [title].
  ///
  /// [segments] are the parts' frame counts (null or one entry when not
  /// split); [preparingShare] is the share of the bar the recitation takes
  /// before the first frame (the render loop's `base`).
  factory VideoSurface.of({
    required String job,
    required String title,
    required VideoJobState state,
    required VideoSurfaceTexts texts,
    List<int>? partFrames,
    double preparingShare = 0,
    String? cover,
  }) {
    final stage = switch (state.phase) {
      VideoJobPhase.queued => VideoSurfaceStage.waiting,
      VideoJobPhase.preparingAudio => VideoSurfaceStage.preparing,
      VideoJobPhase.rendering => VideoSurfaceStage.making,
      VideoJobPhase.paused => VideoSurfaceStage.paused,
      VideoJobPhase.done => VideoSurfaceStage.done,
      VideoJobPhase.failed => VideoSurfaceStage.failed,
      VideoJobPhase.cancelled => VideoSurfaceStage.cancelled,
    };
    final segments = surfaceSegments(partFrames, preparingShare);
    final split = segments.length > 1;
    final sep = texts.separator;
    final eta = state.eta;
    final String headline, status, chip;
    // 100% only once the file is there.
    final percent = texts.percent(
      stage.active ? min(state.progress, .99) : state.progress,
    );
    double? progress = state.progress.clamp(0.0, 1.0);
    switch (stage) {
      case VideoSurfaceStage.waiting:
        headline = texts.makingTitle;
        status = texts.waiting;
        chip = texts.percent(0);
        progress = null;
      case VideoSurfaceStage.preparing:
        headline = texts.makingTitle;
        status = texts.preparing;
        chip = percent;
        progress = null;
      case VideoSurfaceStage.making:
        headline = texts.makingTitle;
        final time = state.finishing
            ? texts.finishing
            : eta == null
            ? texts.estimating
            : texts.timeLeft(eta);
        status = split && !state.finishing
            ? '${texts.partOf(state.part + 1, state.parts)}$sep$time'
            : time;
        chip = eta == null ? percent : texts.chip(eta);
      case VideoSurfaceStage.paused:
        headline = texts.pausedTitle;
        status = texts.pausedOpen;
        chip = percent;
      case VideoSurfaceStage.done:
        headline = texts.doneTitle;
        status = state.outputs.length > 1
            ? texts.parts(state.outputs.length)
            : '';
        chip = '';
        progress = 1;
      case VideoSurfaceStage.failed:
        headline = texts.failedTitle;
        status = '';
        chip = '';
        progress = null;
      case VideoSurfaceStage.cancelled:
        headline = '';
        status = '';
        chip = '';
        progress = null;
    }
    return VideoSurface(
      job: job,
      stage: stage,
      headline: headline,
      subject: title,
      status: status,
      line: status.isEmpty ? title : '$title$sep$status',
      chip: chip,
      percent: percent,
      progress: progress,
      segments: segments,
      part: state.part,
      eta: stage == VideoSurfaceStage.making ? eta : null,
      cover: cover,
      outputs: state.outputs.length,
      labels: texts.labels,
    );
  }

  /// Everything a surface draws, for the platform channel.
  Map<String, Object?> toMap() => {
    'job': job,
    'stage': stage.name,
    'headline': headline,
    'subject': subject,
    'status': status,
    'line': line,
    'chip': chip,
    'percent': percent,
    // Permille, −1 while indeterminate (the channel's existing convention).
    'progress': progress == null ? -1 : (progress! * 1000).round(),
    'segments': [for (final s in segments) (s * 1000).round()],
    'part': part,
    'eta': eta?.inSeconds,
    'cover': cover,
    'outputs': outputs,
    'labels': labels.toMap(),
  };

  /// Same job, stage, headline, segments and cover: only the progress and
  /// the time left may differ.
  bool sameShape(VideoSurface other) =>
      other.job == job &&
      other.stage == stage &&
      other.headline == headline &&
      other.subject == subject &&
      other.cover == cover &&
      other.outputs == outputs &&
      other.labels == labels &&
      (other.progress == null) == (progress == null) &&
      listEquals(other.segments, segments);

  @override
  String toString() =>
      'VideoSurface($job ${stage.name} "$headline" "$subject" "$status" '
      '${progress?.toStringAsFixed(3)} $segments)';
}

/// The bar's segments: one per part, by frame count, with the recitation's
/// [preparingShare] at the start of the first. A single video is one
/// segment.
List<double> surfaceSegments(List<int>? partFrames, double preparingShare) {
  if (partFrames == null || partFrames.length < 2) return const [1];
  final total = partFrames.fold<int>(0, (a, b) => a + b);
  if (total <= 0) return const [1];
  final rest = 1 - preparingShare;
  return [
    for (final (i, f) in partFrames.indexed)
      (i == 0 ? preparingShare : 0) + rest * f / total,
  ];
}

/// The strings [VideoSurface] needs; `VideoJobTexts` implements them.
abstract interface class VideoSurfaceTexts {
  String get makingTitle;
  String get pausedTitle;
  String get doneTitle;
  String get failedTitle;
  String get waiting;
  String get preparing;
  String get estimating;
  String get finishing;
  String get pausedOpen;
  String get separator;
  String timeLeft(Duration d);
  String chip(Duration d);
  String percent(double progress);
  String partOf(int part, int parts);
  String parts(int count);
  VideoSurfaceLabels get labels;
}

/// What a throttle decided about a surface update.
enum VideoSurfaceSend {
  /// Send it now.
  now,

  /// Too soon after the last: send it when the gap is over, unless a newer
  /// one replaces it.
  later,

  /// Nothing a viewer would notice changed: drop it.
  drop,
}

/// Limits how often a surface is updated.
///
/// Stage, headline, segments or cover changing always go at once. The
/// progress and the time left (status, chip) wait [gap] since the last
/// update; progress alone must also move at least [minStep] (a new time
/// left is never dropped, only held). Platforms differ: the Android notification and the Dock take
/// about one update a second; the Live Activity far fewer (ActivityKit
/// budgets and coalesces updates).
class VideoSurfaceThrottle {
  VideoSurfaceThrottle({required this.gap, this.minStep = 0});

  final Duration gap;
  final double minStep;

  VideoSurface? _last;
  DateTime? _at;

  VideoSurface? get last => _last;

  /// Per platform: see the class comment.
  factory VideoSurfaceThrottle.forPlatform(TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.iOS => VideoSurfaceThrottle(
          gap: const Duration(seconds: 4),
          minStep: .02,
        ),
        TargetPlatform.windows => VideoSurfaceThrottle(
          gap: const Duration(milliseconds: 500),
        ),
        _ => VideoSurfaceThrottle(gap: const Duration(seconds: 1)),
      };

  /// Decides about [next] at [now] without recording it.
  VideoSurfaceSend decide(VideoSurface next, DateTime now) {
    final last = _last, at = _at;
    if (last == null || at == null || !last.sameShape(next)) {
      return VideoSurfaceSend.now;
    }
    final words = last.status != next.status || last.chip != next.chip;
    final a = last.progress, b = next.progress;
    if (!words) {
      if (a == b) return VideoSurfaceSend.drop;
      if (a != null && b != null && (b - a).abs() < minStep && b < 1) {
        return VideoSurfaceSend.drop;
      }
    }
    return now.difference(at) >= gap
        ? VideoSurfaceSend.now
        : VideoSurfaceSend.later;
  }

  /// Records that [s] was sent at [now].
  void sent(VideoSurface s, DateTime now) {
    _last = s;
    _at = now;
  }

  /// How long until a held update may go.
  Duration wait(DateTime now) {
    final at = _at;
    if (at == null) return Duration.zero;
    final left = gap - now.difference(at);
    return left.isNegative ? Duration.zero : left;
  }

  void reset() {
    _last = null;
    _at = null;
  }
}

/// The moment a film's cover (poster) is taken from: the first leaf fully
/// written, the card's message signed, or the loop's world in full.
double filmCoverTime(Film film) => switch (film) {
  CardFilm f => max(0, min(f.duration - .5, f.timing.signature + 2.4)),
  QuranFilm f when f.look.loop => min(2.4, f.duration / 2),
  QuranFilm f when f.look.recitation && f.passage.verses.isNotEmpty =>
    f.posterTime,
  QuranFilm f => min(
    f.duration - .5,
    f.base +
        max(
          1.0,
          (f.passage.verses.isEmpty ? 2.0 : f.passage.verses.first.seconds) *
              .78,
        ),
  ),
  _ => film.duration / 2,
};
