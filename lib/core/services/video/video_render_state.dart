import 'package:flutter/foundation.dart';

enum VideoJobPhase {
  queued,

  preparingAudio,

  rendering,

  paused,

  done,

  failed,

  cancelled;

  bool get finished => this == done || this == failed || this == cancelled;
}

enum VideoPauseReason {
  background,

  backgroundLimit,
}

enum VideoJobFailure {
  offline,

  audioDownload,

  audioUnreadable,

  unsupported,

  encoderUnavailable,

  encoderStalled,

  storage,

  codec,

  render,

  interrupted,

  unknown,
}

@immutable
class VideoJobState {
  const VideoJobState({
    required this.phase,
    this.clipsReady = 0,
    this.clipsTotal = 0,
    this.part = 0,
    this.parts = 1,
    this.frame = 0,
    this.frames = 0,
    this.opening = false,
    this.finishing = false,
    this.progress = 0,
    this.eta,
    this.pause,
    this.outputs = const [],
    this.failure,
    this.message,
    this.reciterId,
    this.reciterName,
  });

  const VideoJobState.queued() : this(phase: VideoJobPhase.queued);

  final VideoJobPhase phase;

  final int clipsReady, clipsTotal;

  final int part, parts;

  final int frame, frames;

  final bool opening;

  final bool finishing;

  final double progress;

  final Duration? eta;

  final VideoPauseReason? pause;

  final List<String> outputs;

  final VideoJobFailure? failure;

  final String? message;

  final String? reciterId, reciterName;

  bool get estimating => eta == null;

  VideoJobState copyWith({
    VideoJobPhase? phase,
    int? clipsReady,
    int? clipsTotal,
    int? part,
    int? parts,
    int? frame,
    int? frames,
    bool? opening,
    bool? finishing,
    double? progress,
    Duration? eta,
    bool clearEta = false,
    VideoPauseReason? pause,
    bool clearPause = false,
    List<String>? outputs,
    VideoJobFailure? failure,
    String? message,
    String? reciterId,
    String? reciterName,
  }) => VideoJobState(
    phase: phase ?? this.phase,
    clipsReady: clipsReady ?? this.clipsReady,
    clipsTotal: clipsTotal ?? this.clipsTotal,
    part: part ?? this.part,
    parts: parts ?? this.parts,
    frame: frame ?? this.frame,
    frames: frames ?? this.frames,
    opening: opening ?? this.opening,
    finishing:
        (finishing ?? this.finishing) &&
        (phase ?? this.phase) == VideoJobPhase.rendering,
    progress: progress ?? this.progress,
    eta: clearEta ? null : (eta ?? this.eta),
    pause: clearPause ? null : (pause ?? this.pause),
    outputs: outputs ?? this.outputs,
    failure: failure ?? this.failure,
    message: message ?? this.message,
    reciterId: reciterId ?? this.reciterId,
    reciterName: reciterName ?? this.reciterName,
  );

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'part': part,
    'parts': parts,
    'progress': progress,
    'outputs': outputs,
    if (failure != null) 'failure': failure!.name,
    if (message != null) 'message': message,
    if (reciterId != null) 'reciterId': reciterId,
    if (reciterName != null) 'reciterName': reciterName,
  };

  static VideoJobState fromJson(Map<String, Object?> json) {
    T? byName<T extends Enum>(List<T> values, Object? name) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return null;
    }

    return VideoJobState(
      phase:
          byName(VideoJobPhase.values, json['phase']) ?? VideoJobPhase.failed,
      part: (json['part'] as num?)?.toInt() ?? 0,
      parts: (json['parts'] as num?)?.toInt() ?? 1,
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      outputs: [for (final o in (json['outputs'] as List?) ?? const []) '$o'],
      failure: byName(VideoJobFailure.values, json['failure']),
      message: json['message'] as String?,
      reciterId: json['reciterId'] as String?,
      reciterName: json['reciterName'] as String?,
    );
  }

  @override
  String toString() =>
      'VideoJobState(${phase.name}'
      '${phase == VideoJobPhase.preparingAudio ? ' $clipsReady/$clipsTotal' : ''}'
      '${phase == VideoJobPhase.rendering || phase == VideoJobPhase.paused ? ' part ${part + 1}/$parts frame $frame/$frames${opening ? ' opening' : ''}${finishing ? ' finishing' : ''}' : ''}'
      ' ${(progress * 100).toStringAsFixed(1)}%'
      '${eta == null ? ' estimating' : ' eta ${eta!.inSeconds}s'}'
      '${pause == null ? '' : ' paused:${pause!.name}'}'
      '${failure == null ? '' : ' failure:${failure!.name}'})';
}
