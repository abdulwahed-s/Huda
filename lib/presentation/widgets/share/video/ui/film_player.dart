import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/core/bootstrap/audio_service_ready.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_encoder.dart' show VideoClip;
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// What the studio lets hear: the film on the stage, or a sample of one
/// reciter. The app has a single player, so either one stops whatever was
/// playing before, and is stopped by whatever plays next.
class StudioAudio extends ChangeNotifier {
  StudioAudio({AudioPlayer? player, AudioCoordinator? coordinator})
    : _given = player,
      _givenCoordinator = coordinator;

  static const _owner = 'videoStudio';

  final AudioPlayer? _given;
  final AudioCoordinator? _givenCoordinator;
  AudioPlayer? get _player =>
      _given ??
      (getIt.isRegistered<AudioPlayer>() ? getIt<AudioPlayer>() : null);
  AudioCoordinator? get _coordinator =>
      _givenCoordinator ??
      (getIt.isRegistered<AudioCoordinator>()
          ? getIt<AudioCoordinator>()
          : null);

  List<VideoClip> _clips = const [];
  VoidCallback? _onLost;
  int _turn = 0;
  bool _disposed = false;

  /// The player is ours and has [clips] loaded.
  bool get ready => _clips.isNotEmpty;

  /// Loads [clips] without starting them. False when something else took the
  /// player meanwhile, or when it can't play them.
  Future<bool> load(
    List<VideoClip> clips, {
    required String title,
    required VoidCallback onLost,
  }) async {
    final player = _player, coordinator = _coordinator;
    if (clips.isEmpty || player == null || coordinator == null) return false;
    await release();
    final turn = ++_turn;
    coordinator
      ..register(_owner, _lost)
      ..requestAudio(_owner);
    _onLost = onLost;
    try {
      await audioServiceReady;
      if (turn != _turn) return false;
      await player.setVolume(1);
      await player.setLoopMode(LoopMode.off);
      await player.setAudioSource(
        // ignore: deprecated_member_use
        ConcatenatingAudioSource(
          children: [
            for (final (i, clip) in clips.indexed)
              AudioSource.file(
                clip.path,
                tag: MediaItem(id: '$_owner-$i', title: title),
              ),
          ],
        ),
      );
      if (turn != _turn) return false;
      _clips = clips;
      return true;
    } catch (e) {
      debugPrint('Studio sound: $e');
      if (turn == _turn) await release();
      return false;
    }
  }

  void play() {
    if (ready) unawaited(_player!.play().catchError((Object _) {}));
  }

  Future<void> pause() async {
    if (ready) await _player!.pause();
  }

  Future<void> mute(bool on) async {
    if (ready) await _player!.setVolume(on ? 0 : 1);
  }

  /// Where the listener is, in the clips' own time; null until the sound
  /// really runs.
  double? get heard {
    final player = _player;
    if (!ready || player == null || !player.playing) return null;
    if (player.processingState != ProcessingState.ready) return null;
    final position = player.position.inMicroseconds / 1e6;
    if (position <= 0) return null;
    return _clips[(player.currentIndex ?? 0).clamp(0, _clips.length - 1)].at +
        position;
  }

  /// Everything has been heard.
  bool get ended =>
      ready && _player?.processingState == ProcessingState.completed;

  /// How far the clip being heard is, 0 to 1.
  double get progress {
    final player = _player, whole = player?.duration?.inMicroseconds ?? 0;
    if (!ready || whole <= 0) return 0;
    return (player!.position.inMicroseconds / whole).clamp(0, 1);
  }

  void _lost() {
    _turn++;
    _clips = const [];
    final onLost = _onLost;
    _onLost = null;
    onLost?.call();
  }

  /// Stops, and gives the player back.
  Future<void> release() async {
    _turn++;
    _clips = const [];
    _onLost = null;
    final coordinator = _coordinator;
    if (coordinator == null || !coordinator.isOwner(_owner)) return;
    coordinator.release(_owner);
    try {
      await _player?.stop();
      await _player?.setVolume(1);
    } catch (_) {}
  }

  // ------------------------------------------------------ a reciter's sample

  String? _sample;
  bool _sampleLoading = false;

  /// Counts the taps, so that a slow recording can't answer an old one.
  int _asked = 0;
  Timer? _follow;

  /// The reciter being heard, or about to be.
  String? get sample => _sample;
  bool get sampleLoading => _sampleLoading;

  /// Lets [reciter] be heard; a second call for the same one stops it.
  /// [find] brings the recording. False when it couldn't be played.
  Future<bool> toggleSample(
    String reciter,
    Future<List<VideoClip>> Function() find, {
    required String title,
  }) async {
    if (_sample == reciter) {
      stopSample();
      return true;
    }
    _sampleOver();
    final asked = _asked;
    bool current() => !_disposed && asked == _asked;
    _sample = reciter;
    _sampleLoading = true;
    _tell();
    try {
      await release();
      if (!current()) return true;
      final clips = await find();
      if (!current()) return true;
      final loaded = await load(clips, title: title, onLost: _sampleOver);
      if (!current()) return true;
      if (!loaded) {
        _sampleOver();
        return false;
      }
    } catch (e) {
      debugPrint('Reciter sample: $e');
      if (!current()) return true;
      _sampleOver();
      return false;
    }
    _sampleLoading = false;
    play();
    _follow = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (ended) return stopSample();
      _tell();
    });
    _tell();
    return true;
  }

  void _sampleOver() {
    _asked++;
    _follow?.cancel();
    _follow = null;
    _sample = null;
    _sampleLoading = false;
    _tell();
  }

  void stopSample() {
    if (_sample == null) return;
    _sampleOver();
    unawaited(release());
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _follow?.cancel();
    unawaited(release());
    _coordinator?.unregister(_owner);
    super.dispose();
  }
}

/// A film on the stage with its sound: the picture follows the voice. From
/// its first picture to its last, once.
class FilmPlayer extends ChangeNotifier {
  FilmPlayer({
    required TickerProvider vsync,
    required this.audio,
    required this.onEnd,
    this.width = 720,
    bool muted = false,
  }) : _muted = muted {
    _ticker = vsync.createTicker(_tick);
  }

  final StudioAudio audio;

  /// It is over, was stopped by another sound, or can't be shown.
  final VoidCallback onEnd;
  final int width;
  late final Ticker _ticker;

  /// Film time on the stage.
  final time = ValueNotifier<double>(0);

  Film? _film;

  /// The film, once it can be painted.
  Film? get film => _film;

  bool get playing => _ticker.isActive;

  bool _muted;
  bool get muted => _muted;
  set muted(bool value) {
    if (_muted == value) return;
    _muted = value;
    unawaited(audio.mute(value));
    notifyListeners();
  }

  double? _sound;
  bool _started = false, _ensuring = false, _over = false, _disposed = false;
  double _waited = 0;
  Duration _last = Duration.zero;

  /// Prepares what [load] brings, and starts.
  Future<void> start(
    Future<(Film, List<VideoClip>)> Function() load, {
    required String title,
  }) async {
    Film? film;
    try {
      final (found, clips) = await load();
      film = found;
      if (_over) return film.dispose();
      final (_, loaded) = await (
        film.prepare(width: width),
        audio.load(clips, title: title, onLost: onEnd),
      ).wait;
      _sound = loaded ? clips.first.at : null;
      if (_over) return film.dispose();
      await film.ensure(0);
      if (_over) return film.dispose();
      if (_sound != null && _muted) await audio.mute(true);
      _film = film;
      _go();
    } catch (e) {
      debugPrint('Video preview: $e');
      film?.dispose();
      if (!_over) onEnd();
    }
  }

  void _go() {
    _last = Duration.zero;
    if (_started) audio.play();
    unawaited(_ticker.start());
    notifyListeners();
  }

  void toggle() {
    if (_film == null || _over) return;
    if (!playing) return _go();
    _ticker.stop();
    unawaited(audio.pause());
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    final film = _film!;
    final step = min(.1, (elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    double t = time.value + step;
    if (_sound case final from? when !audio.ended) {
      if (!_started && t >= from) {
        _started = true;
        audio.play();
      }
      if (_started) {
        final heard = audio.heard;
        if (heard == null) {
          // The player is starting: the picture waits for the voice, but
          // never for long.
          _waited += step;
          if (_waited < 1.5) return;
        } else {
          _waited = 0;
          final late = heard - t;
          t = late.abs() > .4 ? heard : t + late * .15;
        }
      }
    }
    if (t >= film.duration) {
      _ticker.stop();
      return onEnd();
    }
    if (_ensuring) return;
    _ensuring = true;
    film
        .ensure(t)
        .then(
          (_) {
            if (!_over) time.value = t;
          },
          onError: (Object e) {
            if (_over) return;
            _ticker.stop();
            onEnd();
          },
        )
        .whenComplete(() {
          _ensuring = false;
          if (_disposed) film.dispose();
        });
  }

  /// Ends it at once, also while the app shows no frames. [dispose] follows
  /// when the stage has let go of the picture.
  void stop() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    unawaited(audio.release());
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    _ticker.dispose();
    time.dispose();
    // A pending ensure owns the layers until it returns.
    if (!_ensuring) _film?.dispose();
    super.dispose();
  }
}

/// The picture of a [FilmPlayer].
class FilmView extends StatelessWidget {
  const FilmView(this.player, {super.key});
  final FilmPlayer player;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _FilmPainter(player.film!, player.time),
      size: Size.infinite,
    ),
  );
}

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.film, this.time) : super(repaint: time);
  final Film film;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    film.paint(canvas, size, time.value);
  }

  @override
  bool shouldRepaint(_FilmPainter old) => old.film != film;
}
