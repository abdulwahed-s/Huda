import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:huda/presentation/widgets/design/huda_beat.dart' show letFramesPass;

import 'grain.dart';
import 'nv12.dart';
import 'picture_area.dart';
import 'sketch.dart';

class FilmAudioCue {
  const FilmAudioCue({
    required this.surah,
    required this.ayah,
    required this.at,
    required this.seconds,
  });
  final int surah, ayah;

  final double at;

  final double seconds;

  String get id => '$surah:$ayah';

  double get end => at + seconds;

  @override
  String toString() => 'FilmAudioCue($id @ $at + $seconds)';
}

enum NatureSound {
  harbour,

  birds(opens: true),

  fountain(opens: true),

  evening(opens: true),

  night,

  pour(opens: true, then: night),

  shore,

  waterfall(opens: true),

  plain,

  stream,

  waves,

  leaves,

  rain,

  lake,

  height,

  page(opens: true, then: leaves);

  const NatureSound({this.opens = false, this.then});

  final bool opens;

  final NatureSound? then;

  String get loop => 'assets/audio/nature_${(then ?? this).name}.mp3';
  String? get opening => opens ? 'assets/audio/nature_${name}_first.mp3' : null;
}

class FilmNature {
  const FilmNature(this.sound, this.spans);
  final NatureSound sound;

  final List<(double, double)> spans;
}

abstract class Film {
  double get duration;

  List<FilmAudioCue> get audio;

  FilmNature? get nature => null;

  Future<void> prepare({int width = 1080});

  Future<void> ensure(double t) async {}

  void paint(ui.Canvas canvas, ui.Size size, double t);

  GrainLayer? get grain => null;
  void paintBare(ui.Canvas canvas, ui.Size size, double t) =>
      paint(canvas, size, t);

  void dispose();
}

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
  GrainLayer? get grain => whole.grain;
  @override
  void paintBare(ui.Canvas canvas, ui.Size size, double t) =>
      whole.paintBare(canvas, size, t);

  @override
  void dispose() => whole.dispose();
}

abstract interface class SplittableFilm implements Film {
  List<double> get ayahEnds;

  List<FilmPart> planParts({double target = 60});

  Film part(FilmPart part);
}

class FilmPart {
  const FilmPart({
    required this.index,
    required this.count,
    required this.first,
    required this.last,
    required this.duration,
  });
  final int index, count, first, last;

  final double duration;

  @override
  String toString() =>
      'FilmPart(${index + 1}/$count ayat $first..$last, ${duration.toStringAsFixed(2)} s)';
}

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

class FilmAssets {
  FilmAssets._();

  static Future<Uint8List> Function(String asset) load = (asset) async =>
      (await rootBundle.load(asset)).buffer.asUint8List();

  static Future<ui.Image>? _logo;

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

abstract class FilmStage extends Sketch {
  FilmStage(super.palette);

  late ui.Image logo, texture;

  double get grainOpacity => .67;
  GrainLayer get grainLayer => (texture: texture, strength: grainOpacity);

  Future<void> loadAssets() async {
    logo = await FilmAssets.logo();
    texture = await FilmAssets.grain();
    await letFramesPass();
  }

  void paintFrame(
    ui.Canvas canvas,
    ui.Size size,
    double time,
    void Function() f, {
    bool bare = false,
  }) {
    canvas.save();
    canvas.scale(size.width / leafWidth, size.height / leafHeight);
    begin(canvas, time);
    f();
    if (!bare) GrainLight.paintOn(c, box(0, 0, leafWidth, leafHeight), grainLayer);
    canvas.restore();
  }
}

abstract class FilmScene extends FilmStage {
  FilmScene(super.palette);

  double get duration;
  List<FilmAudioCue> get audio => const [];
  FilmNature? get nature => null;

  Future<void> prepare();

  Future<void> ensure(double time) async {}
  void paintScene();

  @override
  double get grainOpacity => .42;
}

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
  GrainLayer? get grain => _baked > 0 ? scene.grainLayer : null;

  @override
  void paintBare(ui.Canvas canvas, ui.Size size, double t) =>
      scene.paintFrame(canvas, size, t, scene.paintScene, bare: true);

  @override
  void dispose() => scene.disposeLayers();
}

class FilmFrames {
  FilmFrames(
    this.film, {
    required this.width,
    required this.height,
    this.fps = 30,
    this.packer,
  });
  final Film film;

  final Nv12Packer? packer;
  final int width, height, fps;

  int get count => (film.duration * fps).round();

  double time(int i) => i / fps;

  Future<Uint8List> frame(int i) => render(time(i));

  Future<Uint8List> render(double t) async {
    await film.ensure(t);
    return readPrepared(t);
  }

  bool ahead = false;

  int pieces = 1;

  Future<void> Function([double needs])? pace;

  double piecing = 0;

  static double _most(double before, double took) =>
      took > before ? took : before + (took - before) * .1;

  (int, Future<ui.Image>)? _next;

  void drop() {
    final next = _next;
    _next = null;
    next?.$2.then((image) => image.dispose(), onError: (Object _) {});
  }

  GrainLayer? get _grain => packer?.grains ?? false ? film.grain : null;

  Future<ui.Image> _packed(Nv12Packer packer, double t) async {
    final grain = _grain, image = await _picture(t, bare: grain != null);
    try {
      return await packer.pack(image, grain: grain);
    } finally {
      image.dispose();
    }
  }

  Future<Uint8List> _readPacked(Nv12Packer packer, double t) async {
    final i = (t * fps).round();
    final ui.Image image;
    if (_next case (final next, final painted) when next == i) {
      _next = null;
      image = await painted;
    } else {
      drop();
      image = await _packed(packer, t);
    }
    try {
      if (ahead && i + 1 < count) {
        final then = time(i + 1);
        _next = (
          i + 1,
          () async {
            await pace?.call();
            await film.ensure(then);
            return _packed(packer, then);
          }(),
        );
      }
      return await packer.read(image);
    } finally {
      image.dispose();
    }
  }

  late final _whole = Uint8List(width * height * 3 ~/ 2);
  int _reading = 0;

  Future<Uint8List> _readPieces(Nv12Packer packer, double t) async {
    drop();
    final grain = _grain, bytes = _whole, mine = ++_reading;
    final painted = _painted(t, bare: grain != null);
    try {
      await _eachPiece(packer, painted, grain, bytes, () => mine == _reading);
    } finally {
      painted.dispose();
    }
    return bytes;
  }

  Future<void> _eachPiece(
    Nv12Packer packer,
    ui.Picture painted,
    GrainLayer? grain,
    Uint8List bytes,
    bool Function() wanted,
  ) async {
    final pieces = this.pieces;
    for (var i = 0; i < pieces; i++) {
      final top = height * i ~/ pieces & ~1;
      final end = i == pieces - 1 ? height : height * (i + 1) ~/ pieces & ~1;
      await pace?.call(piecing);
      final watch = Stopwatch()..start();
      final image = await pictureArea(
        painted,
        ui.Rect.fromLTRB(
          0,
          top.toDouble(),
          width.toDouble(),
          end.toDouble(),
        ),
      );
      final ui.Image packed;
      try {
        packed = await packer.pack(image, grain: grain, top: top, of: height);
      } finally {
        image.dispose();
      }
      try {
        final piece = await packer.read(packed);
        piecing = _most(piecing, watch.elapsedMicroseconds / 1000);
        if (!wanted()) return;
        final luma = width * (end - top);
        bytes
          ..setRange(width * top, width * end, piece)
          ..setRange(
            width * height + width * top ~/ 2,
            width * height + width * end ~/ 2,
            piece,
            luma,
          );
      } finally {
        packed.dispose();
      }
    }
  }

  Future<Uint8List> readPrepared(double t) async {
    if (packer case final packer?) {
      final whole = pieces <= 1 || _next?.$1 == (t * fps).round();
      return whole ? _readPacked(packer, t) : _readPieces(packer, t);
    }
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

  Future<ui.Image> picture(double t) async {
    await film.ensure(t);
    return _picture(t);
  }

  double painting = 0;

  ui.Picture _painted(double t, {bool bare = false}) {
    final watch = Stopwatch()..start();
    final recorder = ui.PictureRecorder();
    (bare ? film.paintBare : film.paint)(
      ui.Canvas(recorder),
      ui.Size(width.toDouble(), height.toDouble()),
      t,
    );
    final picture = recorder.endRecording();
    painting = _most(painting, watch.elapsedMicroseconds / 1000);
    return picture;
  }

  Future<ui.Image> _picture(double t, {bool bare = false}) async {
    final pic = _painted(t, bare: bare);
    try {
      return await pic.toImage(width, height);
    } finally {
      pic.dispose();
    }
  }

  Stream<Uint8List> frames({int from = 0, int? to}) async* {
    for (int i = from; i < (to ?? count); i++) {
      yield await frame(i);
    }
  }
}
