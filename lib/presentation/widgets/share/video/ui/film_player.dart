import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/core/bootstrap/audio_service_ready.dart';
import 'package:huda/core/services/audio_coordinator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/video/video_encoder.dart' show VideoClip;
import 'package:huda/core/utils/memory_calm.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:huda/presentation/widgets/share/video/engine/grain.dart';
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

class FilmBeat extends HudaBeat {
  FilmBeat(super.onBeat) : super(every: _pace);

  static int? _kept;

  static int _pace() => _kept ?? _own(HudaBeat.hz);

  static int _own(double hz) => max(1, (hz / 30).round());

  @visibleForTesting
  static set pace(int? value) => _kept = value;

  @visibleForTesting
  static int fitting(double build, double raster, double hz, {required int now}) {
    final tick = 1000 / hz;
    int beat(double cost, double share) => (cost / (tick * share)).ceil().clamp(1, _own(hz));
    final needed = beat(max(build, raster), .9);
    return needed >= now ? needed : max(needed, min(now, beat(build + raster, .2)));
  }

  double _between = 0;

  void painted(Duration took) =>
      _between += (took.inMicroseconds / 1000 - _between) * .2;

  final _memory = MemoryCalm();

  @override
  void start() {
    if (!isActive) SchedulerBinding.instance.addTimingsCallback(_learn);
    _memory.hold();
    super.start();
  }

  @override
  void stop() {
    if (isActive) SchedulerBinding.instance.removeTimingsCallback(_learn);
    _memory.release();
    super.stop();
  }

  void _learn(List<FrameTiming> frames) {
    if (frames.length < 12) return;
    double most(Duration Function(FrameTiming f) part) {
      final took = [for (final f in frames) part(f).inMicroseconds / 1000]..sort();
      return took[took.length * 3 ~/ 4];
    }

    _kept = fitting(
      most((f) => f.buildDuration) + _between,
      most((f) => f.rasterDuration) + _between,
      HudaBeat.hz,
      now: _pace(),
    );
  }
}

class FilmPlayer extends ChangeNotifier {
  FilmPlayer({
    required this.audio,
    required this.onEnd,
    this.width = 720,
    this._muted = false,
  });

  final StudioAudio audio;

  final VoidCallback onEnd;
  final int width;
  late final _beat = FilmBeat(_tick);

  final time = ValueNotifier<double>(0);

  final seconds = ValueNotifier<int>(0);

  Film? _film;

  Film? get film => _film;

  bool get playing => _beat.isActive;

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
      GrainLight.open().then((light) => _light = light).ignore();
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
    _beat.start();
    notifyListeners();
  }

  void toggle() {
    if (_film == null || _over) return;
    if (!playing) return _go();
    _beat.stop();
    unawaited(audio.pause());
    notifyListeners();
  }

  GrainLight? _light;

  RenderFilm? _view;
  Timer? _soon;

  void _paintAhead(double t) {
    final next = t + _pace;
    if (_ensuring || next >= _film!.duration) return;
    _soon?.cancel();
    _soon = Timer(Duration.zero, () {
      if (_over || !playing || _ensuring) return;
      _ensure(next, () {
        final took = Stopwatch()..start();
        _view?.prepare(next);
        _beat.painted(took.elapsed);
      });
    });
  }

  double get _pace => FilmBeat._pace() / HudaBeat.hz;

  void _ensure(double t, VoidCallback then) {
    final film = _film!;
    _ensuring = true;
    film
        .ensure(t)
        .then(
          (_) {
            if (!_over) then();
          },
          onError: (Object e) {
            if (_over) return;
            _beat.stop();
            onEnd();
          },
        )
        .whenComplete(() {
          _ensuring = false;
          if (_disposed) film.dispose();
        });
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
      _beat.stop();
      return onEnd();
    }
    if (_ensuring) return;
    final ready = _view?.ready;
    _ensure(t, () {
      final near = ready != null && (ready - t).abs() < _pace;
      time.value = near ? ready : t;
      seconds.value = time.value.floor();
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_over && playing) _paintAhead(t);
      });
    });
  }

  void stop() {
    if (_over) return;
    _over = true;
    _soon?.cancel();
    _beat.stop();
    unawaited(audio.release());
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    time.dispose();
    seconds.dispose();
    if (!_ensuring) _film?.dispose();
    super.dispose();
  }
}

class FilmView extends LeafRenderObjectWidget {
  const FilmView(this.player, {super.key});
  final FilmPlayer player;

  @override
  RenderFilm createRenderObject(BuildContext context) =>
      RenderFilm(player, MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderFilm renderObject) =>
      renderObject
        ..player = player
        ..ratio = MediaQuery.devicePixelRatioOf(context);
}

class RenderFilm extends RenderBox {
  RenderFilm(this._player, this.ratio);

  double ratio;

  FilmPlayer _player;
  set player(FilmPlayer value) {
    if (value == _player) return;
    if (attached) _leave();
    _player = value;
    if (attached) _join();
    markNeedsPaint();
  }

  ({double t, ui.Image image, Rect area, GrainLayer? grain})? _next, _shown;

  double? get ready => _next?.t;

  void _join() {
    _player
      .._view = this
      ..time.addListener(markNeedsPaint);
  }

  void _leave() {
    if (_player._view == this) _player._view = null;
    if (!_player._disposed) _player.time.removeListener(markNeedsPaint);
    _forget();
  }

  void _forget() {
    if (_next?.grain != null || _shown?.grain != null) _player._light?.forget();
    _next?.image.dispose();
    _shown?.image.dispose();
    _next = _shown = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  void _film(Canvas canvas, double t, {bool bare = false}) {
    final film = _player.film!;
    canvas.clipRect(Offset.zero & size);
    (bare ? film.paintBare : film.paint)(canvas, size, t);
  }

  void prepare(double t) {
    if (!attached || !hasSize || size.isEmpty || kIsWeb) return;
    final at = localToGlobal(Offset.zero) * ratio;
    final left = at.dx.floorToDouble() - at.dx, top = at.dy.floorToDouble() - at.dy;
    final width = (size.width * ratio - left - .001).ceil();
    final height = (size.height * ratio - top - .001).ceil();
    final grain = _player._light == null ? null : _player.film!.grain;
    final recorder = ui.PictureRecorder();
    _film(
      Canvas(recorder)
        ..translate(-left, -top)
        ..scale(ratio),
      t,
      bare: grain != null,
    );
    final picture = recorder.endRecording();
    try {
      _next?.image.dispose();
      _next = (
        t: t,
        image: picture.toImageSync(width, height),
        area: Rect.fromLTWH(left, top, width.toDouble(), height.toDouble()),
        grain: grain,
      );
    } finally {
      picture.dispose();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final t = _player.time.value, canvas = context.canvas;
    if (_next?.t == t) {
      _shown?.image.dispose();
      _shown = _next;
      _next = null;
    }
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    if (_shown case final shown? when shown.t == t) {
      canvas.scale(1 / ratio);
      if (shown.grain case final grain?) {
        canvas.translate(shown.area.left, shown.area.top);
        _player._light!.draw(
          canvas,
          shown.image,
          -shown.area.topLeft & size * ratio,
          grain,
        );
      } else {
        canvas.drawImage(
          shown.image,
          shown.area.topLeft,
          Paint()..filterQuality = FilterQuality.low,
        );
      }
    } else {
      _film(canvas, t);
    }
    canvas.restore();
  }
}
