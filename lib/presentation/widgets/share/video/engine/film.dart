import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'grain.dart';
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

  Future<void> loadAssets() async {
    logo = await FilmAssets.logo();
    texture = await FilmAssets.grain();
  }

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
  void dispose() => scene.disposeLayers();
}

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

  Future<Uint8List> frame(int i) => render(time(i));

  Future<Uint8List> render(double t) async {
    await film.ensure(t);
    return readPrepared(t);
  }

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

  Stream<Uint8List> frames({int from = 0, int? to}) async* {
    for (int i = from; i < (to ?? count); i++) {
      yield await frame(i);
    }
  }
}
