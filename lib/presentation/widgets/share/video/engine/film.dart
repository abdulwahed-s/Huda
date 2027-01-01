import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'grain.dart';
import 'sketch.dart';

/// One recorded clip in a film's sound track. Phase 3 resolves [id] to a
/// file for the user's reciter. Clips are placed at [at] seconds; gaps and
/// the tail are silence.
class FilmAudioCue {
  const FilmAudioCue({
    required this.surah,
    required this.ayah,
    required this.at,
    required this.seconds,
  });
  final int surah, ayah;

  /// Start, seconds from the first frame.
  final double at;

  /// The measured clip length the picture was timed to.
  final double seconds;

  /// `surah:ayah`, the key phase 3 maps to an audio file.
  String get id => '$surah:$ayah';

  double get end => at + seconds;

  @override
  String toString() => 'FilmAudioCue($id @ $at + $seconds)';
}

/// The quiet sound of a painting's place, recorded in nature. Each is a small
/// loop in `assets/audio/`; some have a beginning that is heard only once,
/// when the film opens.
enum NatureSound {
  /// Water lapping at a quay.
  harbour,

  /// A blackbird in a garden, wind in its leaves.
  birds(opens: true),

  /// The same garden beside a stream.
  fountain(opens: true),

  /// Birds far away at the end of the day.
  evening(opens: true),

  /// A still, warm night.
  night,

  /// Water poured into a glass, then the night.
  pour(opens: true, then: night),

  /// Small waves at a shore by night.
  shore,

  /// Rain that ends beside a waterfall, then one bird.
  waterfall(opens: true),

  /// Wind over open land.
  plain,

  /// A small stream.
  stream,

  /// One wave after another on a beach.
  waves,

  /// Wind in the leaves of a tree.
  leaves,

  /// Rain on leaves.
  rain,

  /// Water at a lake's edge, and wind.
  lake,

  /// Wind high up.
  height,

  /// A page that is turned, then leaves at a window.
  page(opens: true, then: leaves);

  const NatureSound({this.opens = false, this.then});

  /// It has a beginning of its own.
  final bool opens;

  /// The sound whose loop follows that beginning, when it isn't its own.
  final NatureSound? then;

  String get loop => 'assets/audio/nature_${(then ?? this).name}.mp3';
  String? get opening => opens ? 'assets/audio/nature_${name}_first.mp3' : null;
}

/// Which sound a film's place has and where it may be heard: never while a
/// voice is.
class FilmNature {
  const FilmNature(this.sound, this.spans);
  final NatureSound sound;

  /// Film time without a voice.
  final List<(double, double)> spans;
}

/// A painted film: a duration, a sound plan and a picture for every time.
///
/// [prepare] must complete before [paint]. Films that stream large assets
/// (the Mushaf pages) also need [ensure] before painting a time, and free
/// what they no longer need there. Painting is synchronous and pure in `t`:
/// any frame can be painted in any order once [ensure] has completed.
abstract class Film {
  /// Seconds. Frames are `t = i / fps` for `i < (duration * fps).round()`.
  double get duration;

  /// Clips with their offsets. Empty for silent films.
  List<FilmAudioCue> get audio;

  /// The sound of its place, when it has one.
  FilmNature? get nature => null;

  /// Loads assets and bakes static layers at the output [width] (1080 is
  /// full quality; 720 bakes smaller).
  Future<void> prepare({int width = 1080});

  Future<void> ensure(double t) async {}

  /// Paints time [t] into a 9:16 [size] (any resolution).
  void paint(ui.Canvas canvas, ui.Size size, double t);

  void dispose();
}

/// The beginning of a film with its first [recordings] and then no more: what
/// is played of a long one before it is made. Every picture is the film's own.
class FilmOpening implements Film {
  FilmOpening(this.whole, int recordings)
    : audio = [...whole.audio.take(recordings)];
  final Film whole;

  @override
  final List<FilmAudioCue> audio;

  @override
  double get duration =>
      audio.length < whole.audio.length ? audio.last.end : whole.duration;

  @override
  FilmNature? get nature => switch (whole.nature) {
    final nature? => FilmNature(nature.sound, [
      for (final (from, to) in nature.spans)
        if (from < duration) (from, to < duration ? to : duration),
    ]),
    null => null,
  };

  @override
  Future<void> prepare({int width = 1080}) => whole.prepare(width: width);

  @override
  Future<void> ensure(double t) => whole.ensure(t);

  @override
  void paint(ui.Canvas canvas, ui.Size size, double t) =>
      whole.paint(canvas, size, t);

  @override
  void dispose() => whole.dispose();
}

/// A film whose reading can be split at ayah ends (recitation and Mushaf).
abstract interface class SplittableFilm implements Film {
  /// Times (seconds from the first frame) where each ayah's recording ends.
  /// A part may only end at one of these.
  List<double> get ayahEnds;

  /// Groups the ayat into consecutive parts of about [target] seconds each,
  /// never cutting an ayah. Every part has its own opening (or a short
  /// continuation) and its own closing frame, so its real length includes
  /// those; [target] bounds that real length where the ayat allow.
  List<FilmPart> planParts({double target = 60});

  /// A film for one planned part, renderable on its own.
  Film part(FilmPart part);
}

/// Ayat `[first, last]` (indices into the passage, inclusive) of a split
/// film. [index] is 0-based out of [count].
class FilmPart {
  const FilmPart({
    required this.index,
    required this.count,
    required this.first,
    required this.last,
    required this.duration,
  });
  final int index, count, first, last;

  /// The part's real length with its opening and closing.
  final double duration;

  @override
  String toString() =>
      'FilmPart(${index + 1}/$count ayat $first..$last, ${duration.toStringAsFixed(2)} s)';
}

/// Groups clips back to back into parts. [overhead] gives a part's fixed
/// time around its reading (opening, closing) for a part index.
///
/// Uses as few parts as fit [target], then evens them out so the last part
/// is not a short remainder (an ayah longer than [target] gets its own
/// part).
List<FilmPart> planFilmParts(
  List<double> clips, {
  required double target,
  required double Function(int index) overhead,
}) {
  List<(int, int)> greedy(double cap) {
    final groups = <(int, int)>[];
    int start = 0;
    double sum = 0;
    for (int i = 0; i < clips.length; i++) {
      if (i > start && sum + clips[i] + overhead(groups.length) > cap) {
        groups.add((start, i - 1));
        start = i;
        sum = 0;
      }
      sum += clips[i];
    }
    groups.add((start, clips.length - 1));
    return groups;
  }

  var groups = greedy(target);
  if (groups.length > 1) {
    double low = 0, high = target;
    for (int k = 0; k < 40; k++) {
      final mid = (low + high) / 2;
      if (greedy(mid).length <= groups.length) {
        high = mid;
      } else {
        low = mid;
      }
    }
    groups = greedy(high);
  }
  return [
    for (final (i, (a, b)) in groups.indexed)
      FilmPart(
        index: i,
        count: groups.length,
        first: a,
        last: b,
        duration:
            overhead(i) + clips.sublist(a, b + 1).fold(0.0, (x, y) => x + y),
      ),
  ];
}

/// Shared, decoded assets: the Huda mark and the paper grain.
class FilmAssets {
  FilmAssets._();

  /// Overridable for tests that read the files directly.
  static Future<Uint8List> Function(String asset) load = (asset) async =>
      (await rootBundle.load(asset)).buffer.asUint8List();

  static Future<ui.Image>? _logo;

  /// `assets/images/huda.png` decoded at 160 px, tinted at draw time.
  static Future<ui.Image> logo() => _logo ??= () async {
    final codec = await ui.instantiateImageCodec(
      await load('assets/images/huda.png'),
      targetWidth: 160,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }();

  static Future<ui.Image> grain() => FilmGrain.texture();

  static Future<void> release() async {
    final logo = _logo;
    _logo = null;
    (await logo)?.dispose();
    await FilmGrain.release();
  }
}

/// A [Sketch] with the shared assets every film draws: the mark and grain.
abstract class FilmStage extends Sketch {
  FilmStage(super.palette);

  late ui.Image logo, texture;

  /// Grain strength in soft light over the finished frame.
  double get grainOpacity => .67;

  Future<void> loadAssets() async {
    logo = await FilmAssets.logo();
    texture = await FilmAssets.grain();
  }

  /// Paints the 540 × 960 composition then the grain, scaled to [size].
  void paintFrame(
    ui.Canvas canvas,
    ui.Size size,
    double time,
    void Function() f,
  ) {
    canvas.save();
    canvas.scale(size.width / leafWidth, size.height / leafHeight);
    begin(canvas, time);
    f();
    c.drawImageRect(
      texture,
      const ui.Rect.fromLTWH(0, 0, 1080, 1920),
      box(0, 0, leafWidth, leafHeight),
      ui.Paint()
        ..color = color(0xffffff, grainOpacity)
        ..filterQuality = ui.FilterQuality.low
        ..blendMode = ui.BlendMode.softLight,
    );
    canvas.restore();
  }
}

/// A painting with its own length, words and sound: the body of a
/// [SceneFilm].
abstract class FilmScene extends FilmStage {
  FilmScene(super.palette);

  double get duration;
  List<FilmAudioCue> get audio => const [];
  FilmNature? get nature => null;

  /// Bakes the still layers and sets the words.
  Future<void> prepare();

  /// Works out what the picture at [time] needs beyond them, for a painting
  /// that can't be painted at once.
  Future<void> ensure(double time) async {}
  void paintScene();

  /// Lighter than the older films: these paintings have their own texture.
  @override
  double get grainOpacity => .42;
}

/// A [FilmScene] as a film. Its first picture is the one a chat shows, so it
/// is complete from the start.
class SceneFilm extends Film {
  SceneFilm(this.scene);
  final FilmScene scene;

  double _baked = 0;

  @override
  double get duration => scene.duration;
  @override
  List<FilmAudioCue> get audio => scene.audio;
  @override
  FilmNature? get nature => scene.nature;

  @override
  Future<void> prepare({int width = 1080}) async {
    if (_baked == width / 1080) return;
    scene
      ..disposeLayers()
      ..bakeQuality = width / 1080;
    await scene.loadAssets();
    await scene.prepare();
    _baked = scene.bakeQuality;
  }

  @override
  Future<void> ensure(double t) => scene.ensure(t);

  @override
  void paint(ui.Canvas canvas, ui.Size size, double t) {
    assert(_baked > 0, 'prepare() first');
    scene.paintFrame(canvas, size, t, scene.paintScene);
  }

  @override
  void dispose() => scene.disposeLayers();
}

/// Renders a film's frames as tightly packed straight RGBA8888.
class FilmFrames {
  FilmFrames(
    this.film, {
    required this.width,
    required this.height,
    this.fps = 30,
  });
  final Film film;
  final int width, height, fps;

  int get count => (film.duration * fps).round();

  double time(int i) => i / fps;

  /// One frame, `width * height * 4` bytes.
  Future<Uint8List> frame(int i) => render(time(i));

  Future<Uint8List> render(double t) async {
    await film.ensure(t);
    return readPrepared(t);
  }

  /// Only raster and readback may be retried. Page loading mutates the
  /// Mushaf cache and must finish exactly once before any attempt.
  Future<Uint8List> readPrepared(double t) async {
    final image = await _picture(t);
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  /// The frame at [t] as an image (for previews and PNG proofs).
  Future<ui.Image> picture(double t) async {
    await film.ensure(t);
    return _picture(t);
  }

  Future<ui.Image> _picture(double t) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    film.paint(canvas, ui.Size(width.toDouble(), height.toDouble()), t);
    final pic = recorder.endRecording();
    try {
      return await pic.toImage(width, height);
    } finally {
      pic.dispose();
    }
  }

  /// Every frame in order, [from] inclusive to [to] exclusive.
  Stream<Uint8List> frames({int from = 0, int? to}) async* {
    for (int i = from; i < (to ?? count); i++) {
      yield await frame(i);
    }
  }
}
