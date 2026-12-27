import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Turns painted RGBA frames plus recitation clips into an H.264 + AAC MP4
/// with the platform's own encoders (0 MB added to the app):
///
/// - Android: MediaCodec + MediaMuxer (`android/.../video/`).
/// - iOS and macOS: AVAssetWriter (`HudaVideoEncoder.swift`, one file kept
///   byte-identical in `ios/Runner/` and `macos/Runner/`).
/// - Windows: Media Foundation (`windows/runner/`), same channel protocol.
/// - Linux and web: unsupported ([isSupported] is false and [open] throws a
///   [VideoEncoderException] with [VideoEncoderError.unsupported]).
///
/// Channel protocol (`com.aw.huda/video`, standard method codec):
/// - `isSupported` → `bool`.
/// - `open {outputPath, width, height, fps, duration, clips: [{path, at}],
///   resumable}` → `{id: int, frames: String, resumable: bool}`; `frames`
///   names the session's binary frame channel. `resumable` is asked for on
///   iOS ([ResumableVideoSession]).
/// - `finish {id}` → the output path, after the MP4 is complete.
/// - `resume {id}` → `int`, the frames a resumable session kept.
/// - `cancel {id}` → `null`; the partial file is deleted.
///
/// Frames go on the session's own channel with the binary codec: each
/// message is exactly one tightly packed RGBA frame, no header, so no
/// copy is made on the Dart side. The reply is one byte `0` once the native
/// side has taken the frame, or `1` followed by UTF-8 `code\nmessage` on
/// failure. A `null` reply means the session no longer exists.
abstract interface class VideoEncoder {
  /// The native encoder on Android, iOS and macOS; an always-unsupported
  /// encoder elsewhere.
  static VideoEncoder get platform => _platform ??= _isNativePlatform
      ? _ChannelVideoEncoder()
      : const _UnsupportedVideoEncoder();
  static VideoEncoder? _platform;

  /// Whether this device can write H.264 + AAC MP4 files.
  Future<bool> isSupported();

  /// Opens an MP4 writer. Audio clips are MP3/M4A files placed at
  /// [VideoClip.at] seconds (back to back for recitations); gaps and the
  /// tail are silence. When [clips] is empty the file gets a silent AAC
  /// track (WhatsApp rejects audio-less MP4s in some flows).
  Future<VideoSession> open({
    required String outputPath,
    required int width,
    required int height,
    required int fps,
    required double duration,
    List<VideoClip> clips = const [],
  });
}

/// One audio file placed on the film's timeline at [at] seconds.
final class VideoClip {
  const VideoClip(this.path, this.at);

  final String path;
  final double at;

  @override
  String toString() => 'VideoClip($path @ ${at}s)';
}

/// An open MP4 writer. Frames are added in order; frame `i` is shown at
/// `i / fps` seconds. Frames at or after `duration` are ignored.
abstract interface class VideoSession {
  /// One frame, tightly packed RGBA8888 (straight alpha, opaque),
  /// width*height*4 bytes. Returns when the native side has accepted the
  /// frame (backpressure).
  Future<void> addFrame(Uint8List rgba);

  /// Returns the output path once the MP4 is complete.
  Future<String> finish();

  /// Deletes the partial file.
  Future<void> cancel();
}

/// A session that keeps the frames already written when the platform takes
/// its writer away (iOS, with Huda in the background).
abstract interface class ResumableVideoSession implements VideoSession {
  /// After [addFrame] or [finish] failed: how many frames were kept. The
  /// next [addFrame] must be that frame; once all are in, [finish] again.
  Future<int> resume();
}

/// Why encoding failed. Native error codes map one to one.
enum VideoEncoderError {
  /// No video encoding on this platform or device (Linux, web, or no H.264
  /// encoder at this size).
  unsupported,

  /// A bad argument: odd or zero size, wrong frame length, negative offset.
  invalidArgument,

  /// The platform has an H.264/AAC encoder but it couldn't be started
  /// (busy, out of hardware instances, rejected the configuration).
  encoderUnavailable,

  /// An audio clip couldn't be read or decoded.
  audioUnreadable,

  /// The output file couldn't be created or written (no space, bad path).
  io,

  /// The encoder or muxer failed mid-way.
  codec,

  /// iOS took the writer away (Huda left the front). A
  /// [ResumableVideoSession] goes on from [ResumableVideoSession.resume].
  interrupted,

  /// The session was cancelled, finished or failed earlier and can't take
  /// more calls.
  closed,
}

final class VideoEncoderException implements Exception {
  const VideoEncoderException(this.error, [this.message]);

  final VideoEncoderError error;
  final String? message;

  static VideoEncoderError errorFromCode(String code) => switch (code) {
    'unsupported' => VideoEncoderError.unsupported,
    'invalid_argument' => VideoEncoderError.invalidArgument,
    'encoder_unavailable' => VideoEncoderError.encoderUnavailable,
    'audio_unreadable' => VideoEncoderError.audioUnreadable,
    'io' => VideoEncoderError.io,
    'closed' => VideoEncoderError.closed,
    'interrupted' => VideoEncoderError.interrupted,
    _ => VideoEncoderError.codec,
  };

  @override
  String toString() =>
      'VideoEncoderException(${error.name}${message == null ? '' : ': $message'})';
}

bool get _isNativePlatform =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };

final class _UnsupportedVideoEncoder implements VideoEncoder {
  const _UnsupportedVideoEncoder();

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<VideoSession> open({
    required String outputPath,
    required int width,
    required int height,
    required int fps,
    required double duration,
    List<VideoClip> clips = const [],
  }) => Future.error(
    const VideoEncoderException(
      VideoEncoderError.unsupported,
      'Video encoding is not available on this platform.',
    ),
  );
}

const _channel = MethodChannel('com.aw.huda/video');

VideoEncoderException _mapPlatformException(PlatformException e) =>
    VideoEncoderException(
      VideoEncoderException.errorFromCode(e.code),
      e.message,
    );

final class _ChannelVideoEncoder implements VideoEncoder {
  bool? _supported;

  @override
  Future<bool> isSupported() async {
    final known = _supported;
    if (known != null) return known;
    try {
      return _supported =
          await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on MissingPluginException {
      // An engine without the channel (for example a background isolate
      // whose host didn't register it). Not cached: a later engine may.
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<VideoSession> open({
    required String outputPath,
    required int width,
    required int height,
    required int fps,
    required double duration,
    List<VideoClip> clips = const [],
  }) async {
    if (width <= 0 || height <= 0 || width.isOdd || height.isOdd) {
      throw VideoEncoderException(
        VideoEncoderError.invalidArgument,
        'Size must be positive and even: ${width}x$height.',
      );
    }
    if (fps <= 0 || fps > 120) {
      throw VideoEncoderException(
        VideoEncoderError.invalidArgument,
        'Bad frame rate: $fps.',
      );
    }
    if (!(duration > 0) || !duration.isFinite) {
      throw VideoEncoderException(
        VideoEncoderError.invalidArgument,
        'Bad duration: $duration.',
      );
    }
    for (final clip in clips) {
      if (!(clip.at >= 0) || !clip.at.isFinite || clip.path.isEmpty) {
        throw VideoEncoderException(
          VideoEncoderError.invalidArgument,
          'Bad clip: $clip.',
        );
      }
    }
    final Map<String, Object?>? reply;
    try {
      reply = await _channel.invokeMapMethod<String, Object?>('open', {
        'outputPath': outputPath,
        'width': width,
        'height': height,
        'fps': fps,
        'duration': duration,
        'clips': [
          for (final clip in clips) {'path': clip.path, 'at': clip.at},
        ],
        if (defaultTargetPlatform == TargetPlatform.iOS) 'resumable': true,
      });
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    } on MissingPluginException {
      throw const VideoEncoderException(
        VideoEncoderError.unsupported,
        'The video channel is not registered in this engine.',
      );
    }
    final id = reply?['id'];
    final frames = reply?['frames'];
    if (id is! int || frames is! String) {
      throw const VideoEncoderException(
        VideoEncoderError.codec,
        'The native encoder returned no session.',
      );
    }
    final make = reply?['resumable'] == true
        ? _ResumableChannelVideoSession.new
        : _ChannelVideoSession.new;
    return make(
      id: id,
      frames: BasicMessageChannel<ByteData>(frames, const BinaryCodec()),
      frameBytes: width * height * 4,
      // Frame i is shown at i / fps; frames at or after [duration] are
      // ignored. The epsilon keeps 10.0 s at 30 fps at exactly 300 frames.
      frameLimit: (duration * fps - 1e-6).ceil(),
    );
  }
}

final class _ResumableChannelVideoSession extends _ChannelVideoSession
    implements ResumableVideoSession {
  _ResumableChannelVideoSession({
    required super.id,
    required super.frames,
    required super.frameBytes,
    required super.frameLimit,
  });

  @override
  Future<int> resume() async {
    if (_done) {
      throw const VideoEncoderException(
        VideoEncoderError.closed,
        'The session was already finished or cancelled.',
      );
    }
    // Every frame sent has been answered before the count is taken.
    await _drain();
    final int? kept;
    try {
      kept = await _channel.invokeMethod<int>('resume', {'id': id});
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
    if (kept == null || kept < 0 || kept > _sent) {
      throw VideoEncoderException(
        VideoEncoderError.codec,
        'Bad resume count: $kept of $_sent.',
      );
    }
    _failure = null;
    _closed = false;
    _sent = kept;
    return kept;
  }
}

base class _ChannelVideoSession implements VideoSession {
  _ChannelVideoSession({
    required this.id,
    required this.frames,
    required this.frameBytes,
    required this.frameLimit,
  });

  /// Frames sent but not yet taken by the native side. Two lets Dart paint
  /// frame n+1 while the native side converts frame n, and bounds memory at
  /// two frames in the engine's queue.
  static const _maxInFlight = 2;

  final int id;
  final BasicMessageChannel<ByteData> frames;
  final int frameBytes;
  final int frameLimit;

  final _inFlight = ListQueue<Future<void>>();
  int _sent = 0;
  bool _closed = false;

  /// Finished successfully or cancelled: nothing left to clean up.
  bool _done = false;
  VideoEncoderException? _failure;

  @override
  Future<void> addFrame(Uint8List rgba) async {
    _throwIfUnusable();
    if (rgba.lengthInBytes != frameBytes) {
      throw VideoEncoderException(
        VideoEncoderError.invalidArgument,
        'A frame must be $frameBytes bytes, got ${rgba.lengthInBytes}.',
      );
    }
    if (_sent >= frameLimit) return;
    _sent++;
    // A view, not a copy: the engine copies the bytes once into the
    // platform message.
    final data = rgba.buffer.asByteData(rgba.offsetInBytes, rgba.lengthInBytes);
    _inFlight.add(_send(data));
    while (_inFlight.length >= _maxInFlight) {
      await _inFlight.removeFirst();
    }
    _throwIfUnusable();
  }

  Future<void> _send(ByteData data) async {
    final ByteData? reply;
    try {
      reply = await frames.send(data);
    } on Object catch (e) {
      _failure ??= VideoEncoderException(VideoEncoderError.codec, '$e');
      return;
    }
    if (reply == null || reply.lengthInBytes == 0) {
      _failure ??= const VideoEncoderException(
        VideoEncoderError.closed,
        'The native session is gone.',
      );
      return;
    }
    if (reply.getUint8(0) == 0) return;
    final text = utf8.decode(
      reply.buffer.asUint8List(
        reply.offsetInBytes + 1,
        reply.lengthInBytes - 1,
      ),
      allowMalformed: true,
    );
    final split = text.indexOf('\n');
    final code = split < 0 ? text : text.substring(0, split);
    final message = split < 0 ? null : text.substring(split + 1);
    _failure ??= VideoEncoderException(
      VideoEncoderException.errorFromCode(code),
      message,
    );
  }

  Future<void> _drain() async {
    while (_inFlight.isNotEmpty) {
      await _inFlight.removeFirst();
    }
  }

  void _throwIfUnusable() {
    final failure = _failure;
    if (failure != null) throw failure;
    if (_closed) {
      throw const VideoEncoderException(
        VideoEncoderError.closed,
        'The session was already finished or cancelled.',
      );
    }
  }

  @override
  Future<String> finish() async {
    _throwIfUnusable();
    _closed = true;
    await _drain();
    final failure = _failure;
    if (failure != null) {
      // The native side already deleted the partial file and closed the
      // session; cancel is a harmless no-op that makes sure of it. A
      // resumable one still holds its frames.
      if (this is! ResumableVideoSession) unawaited(_cancelNative());
      throw failure;
    }
    try {
      final path = await _channel.invokeMethod<String>('finish', {'id': id});
      if (path == null) {
        throw const VideoEncoderException(
          VideoEncoderError.codec,
          'The native encoder returned no file.',
        );
      }
      _done = true;
      return path;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  @override
  Future<void> cancel() async {
    if (_done) return;
    _done = true;
    _closed = true;
    // The native side stops at the next frame boundary; in-flight frames
    // are answered quickly once it's cancelled.
    final cancelled = _cancelNative();
    await _drain();
    await cancelled;
  }

  Future<void> _cancelNative() async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on PlatformException {
      // Unknown session: nothing left to delete.
    } on MissingPluginException {
      // Engine torn down.
    }
  }
}
