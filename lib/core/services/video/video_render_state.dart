import 'package:flutter/foundation.dart';

/// Where a render job is. A job moves forward only:
/// queued → preparingAudio → rendering (↔ paused) → done | failed | cancelled.
enum VideoJobPhase {
  /// Waiting for the job ahead of it (one job renders at a time).
  queued,

  /// Finding, downloading and measuring the recitation clips.
  preparingAudio,

  /// Painting and encoding frames. [VideoJobState.part] says which part;
  /// [VideoJobState.opening] is true while the encoder opens a part (on
  /// Windows that validates every clip and can take seconds).
  rendering,

  /// Rendering is waiting for Huda to come back to the front: iOS has no
  /// GPU in the background, or Android stopped painting (see
  /// [VideoJobState.pause]).
  paused,

  /// Every file is written: [VideoJobState.outputs].
  done,

  /// Stopped by an error: [VideoJobState.failure].
  failed,

  /// Stopped by the user. Partial files are deleted.
  cancelled;

  bool get finished => this == done || this == failed || this == cancelled;
}

/// Why a job is [VideoJobPhase.paused].
enum VideoPauseReason {
  /// Huda is in the background and the platform doesn't paint there (iOS
  /// always; Android if the engine stops rasterising).
  background,

  /// Android's foreground-service time allowance ran out (Android 14: the
  /// short service's ~3 min; Android 15+: mediaProcessing's 6 h a day).
  backgroundLimit,
}

/// Why a job failed. The UI explains each one in the reader's language.
enum VideoJobFailure {
  /// No connection while downloading recitation clips.
  offline,

  /// The server refused or lost a clip (HTTP error, truncated file).
  audioDownload,

  /// A clip couldn't be read or measured, or the encoder couldn't decode it.
  audioUnreadable,

  /// No video encoding on this device or platform (Linux, web, no H.264).
  unsupported,

  /// The platform encoder couldn't start (busy, out of instances).
  encoderUnavailable,

  /// The encoder stopped answering (a hung driver). The session was
  /// cancelled after [VideoRenderJobs.encoderTimeout] without progress.
  encoderStalled,

  /// Writing the file failed (usually no space).
  storage,

  /// The encoder or muxer failed mid-way.
  codec,

  /// Painting a frame failed.
  render,

  /// Huda was closed or killed while this job was queued or rendering.
  /// Reported on the next launch; never shown as done.
  interrupted,

  /// Anything else.
  unknown,
}

/// One immutable snapshot of a job, for the UI.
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

  /// Recitation clips found or downloaded and measured, of [clipsTotal].
  final int clipsReady, clipsTotal;

  /// The part being rendered, 0-based, of [parts] (1 when not split).
  final int part, parts;

  /// Frames written in the current part, of [frames].
  final int frame, frames;

  /// The encoder is opening the current part (Windows validates clips here).
  final bool opening;

  /// Every frame is in and the last file is being completed (a big one can
  /// take a while): no percentage and no time left to show.
  final bool finishing;

  /// The whole job, 0–1: audio is the first 5 %, frames the rest, weighted
  /// by each part's frame count.
  final double progress;

  /// Time left, measured on this device. Null while estimating: before the
  /// first frames after warm-up have been timed and no earlier job on this
  /// device gives a rate.
  final Duration? eta;

  /// Set while [phase] is paused.
  final VideoPauseReason? pause;

  /// The finished MP4 paths, one per part, in order. Complete only when
  /// [phase] is done; finished parts are listed while later ones render.
  final List<String> outputs;

  /// Set when [phase] is failed.
  final VideoJobFailure? failure;

  /// A technical detail for logs and bug reports; not for display.
  final String? message;

  /// The reciter actually used (after the Alafasy fallback), once known.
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
    // Only while rendering: any later phase ends it.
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
