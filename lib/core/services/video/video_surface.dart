import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';

import 'video_render_state.dart';

enum VideoSurfaceStage {
  waiting,

  preparing,

  making,

  paused,

  done,
  failed,
  cancelled;

  bool get active => index <= paused.index;
}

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

  final String headline;

  final String subject;

  final String status;

  final String line;

  final String chip;

  final String percent;

  final double? progress;

  final List<double> segments;

  final int part;

  final Duration? eta;

  final String? cover;

  final int outputs;

  final VideoSurfaceLabels labels;

  bool get split => segments.length > 1;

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

  Map<String, Object?> toMap() => {
    'job': job,
    'stage': stage.name,
    'headline': headline,
    'subject': subject,
    'status': status,
    'line': line,
    'chip': chip,
    'percent': percent,
    'progress': progress == null ? -1 : (progress! * 1000).round(),
    'segments': [for (final s in segments) (s * 1000).round()],
    'part': part,
    'eta': eta?.inSeconds,
    'cover': cover,
    'outputs': outputs,
    'labels': labels.toMap(),
  };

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

enum VideoSurfaceSend {
  now,

  later,

  drop,
}

class VideoSurfaceThrottle {
  VideoSurfaceThrottle({required this.gap, this.minStep = 0});

  final Duration gap;
  final double minStep;

  VideoSurface? _last;
  DateTime? _at;

  VideoSurface? get last => _last;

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

  void sent(VideoSurface s, DateTime now) {
    _last = s;
    _at = now;
  }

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

double filmCoverTime(Film film) => film is SceneFilm ? 0 : film.duration / 2;
