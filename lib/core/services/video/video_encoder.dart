import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract interface class VideoEncoder {
  static VideoEncoder get platform => _platform ??= _isNativePlatform
      ? _ChannelVideoEncoder()
      : const _UnsupportedVideoEncoder();
  static VideoEncoder? _platform;

  Future<bool> isSupported();

  Future<VideoSession> open({
    required String outputPath,
    required int width,
    required int height,
    required int fps,
    required double duration,
    List<VideoClip> clips = const [],
  });
}

final class VideoClip {
  const VideoClip(this.path, this.at);

  final String path;
  final double at;

  @override
  String toString() => 'VideoClip($path @ ${at}s)';
}

abstract interface class VideoSession {
  Future<void> addFrame(Uint8List rgba);

  Future<String> finish();

  Future<void> cancel();
}

abstract interface class Nv12VideoSession implements VideoSession {}

abstract interface class ResumableVideoSession implements VideoSession {
  Future<int> resume();
}

enum VideoEncoderError {
  unsupported,

  invalidArgument,

  encoderUnavailable,

  audioUnreadable,

  io,

  codec,

  interrupted,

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
        : defaultTargetPlatform == TargetPlatform.android
        ? _Nv12ChannelVideoSession.new
        : _ChannelVideoSession.new;
    return make(
      id: id,
      frames: BasicMessageChannel<ByteData>(frames, const BinaryCodec()),
      frameBytes: width * height * 4,
      frameLimit: (duration * fps - 1e-6).ceil(),
    );
  }
}

final class _Nv12ChannelVideoSession extends _ChannelVideoSession
    implements Nv12VideoSession {
  _Nv12ChannelVideoSession({
    required super.id,
    required super.frames,
    required super.frameBytes,
    required super.frameLimit,
  });

  @override
  bool _fits(int bytes) => bytes == frameBytes * 3 ~/ 8 || super._fits(bytes);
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

  static const _maxInFlight = 2;

  final int id;
  final BasicMessageChannel<ByteData> frames;
  final int frameBytes;
  final int frameLimit;

  final _inFlight = ListQueue<Future<void>>();
  int _sent = 0;
  bool _closed = false;

  bool _done = false;
  VideoEncoderException? _failure;

  bool _fits(int bytes) => bytes == frameBytes;

  @override
  Future<void> addFrame(Uint8List rgba) async {
    _throwIfUnusable();
    if (!_fits(rgba.lengthInBytes)) {
      throw VideoEncoderException(
        VideoEncoderError.invalidArgument,
        'A frame must be $frameBytes bytes, got ${rgba.lengthInBytes}.',
      );
    }
    if (_sent >= frameLimit) return;
    _sent++;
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
    final cancelled = _cancelNative();
    await _drain();
    await cancelled;
  }

  Future<void> _cancelNative() async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on PlatformException {
    } on MissingPluginException {
    }
  }
}
