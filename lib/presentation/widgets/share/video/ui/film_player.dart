import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/core/bootstrap/audio_service_ready.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_encoder.dart' show VideoClip;
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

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

  bool get ready => _clips.isNotEmpty;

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
      await player.setAudioSources([
        for (final (i, clip) in clips.indexed)
          AudioSource.file(
            clip.path,
            tag: MediaItem(id: '$_owner-$i', title: title),
          ),
      ]);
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

  double? get heard {
    final player = _player;
    if (!ready || player == null || !player.playing) return null;
    if (player.processingState != ProcessingState.ready) return null;
    final position = player.position.inMicroseconds / 1e6;
    if (position <= 0) return null;
    return _clips[(player.currentIndex ?? 0).clamp(0, _clips.length - 1)].at +
        position;
  }

  bool get ended =>
      ready && _player?.processingState == ProcessingState.completed;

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

  String? _sample;
  bool _sampleLoading = false;

  int _asked = 0;
  Timer? _follow;

  String? get sample => _sample;
  bool get sampleLoading => _sampleLoading;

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

class FilmPlayer extends ChangeNotifier {
  FilmPlayer({
    required TickerProvider vsync,
    required this.audio,
    required this.onEnd,
    this.width = 720,
    this._muted = false,
  }) {
    _ticker = vsync.createTicker(_tick);
  }

  final StudioAudio audio;

  final VoidCallback onEnd;
  final int width;
  late final Ticker _ticker;

  final time = ValueNotifier<double>(0);

  Film? _film;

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
    if (!_ensuring) _film?.dispose();
    super.dispose();
  }
}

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
