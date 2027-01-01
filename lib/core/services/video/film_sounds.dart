import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:huda/presentation/widgets/share/video/engine/film.dart';
import 'package:path/path.dart' as p;

import 'video_encoder.dart' show VideoClip;

/// A small recording that runs round without a seam, as MP3 frames.
///
/// Every frame carries its own volume, so a piece of any length with any
/// fades is made by repeating frames and lowering that number: nothing is
/// decoded, and the encoders and the player get a plain MP3. The loops are
/// made by `local/tools/video/sounds/build.py` (44.1 kHz mono MPEG-1 Layer
/// III, every frame standing alone).
class NatureLoop {
  NatureLoop(Uint8List loop, {Uint8List? opening})
    : _loop = _framesOf(loop),
      _opening = opening == null ? const [] : _framesOf(opening);

  /// The frames that go round, and those before them that are heard once.
  final List<Uint8List> _loop, _opening;

  static List<Uint8List> _framesOf(Uint8List bytes) {
    final out = <Uint8List>[];
    for (int i = 0; i + 4 <= bytes.length;) {
      final head = ByteData.sublistView(bytes, i).getUint32(0);
      final rate = _rates[head >> 12 & 15];
      if (head >> 16 != 0xfffb || head >> 6 & 3 != 3 || rate == 0) {
        throw FormatException('Not a nature loop', null, i);
      }
      final end = i + 144000 * rate ~/ 44100 + (head >> 9 & 1);
      out.add(Uint8List.sublistView(bytes, i, end));
      i = end;
    }
    return out;
  }

  /// kbps of MPEG-1 Layer III; 0 is not used here.
  static const _rates = [
    0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0, //
  ];

  /// Seconds of one frame, of one turn and of what comes before it.
  static const frame = 1152 / 44100;
  double get seconds => _loop.length * frame;
  double get opening => _opening.length * frame;

  /// Where the volume of a frame's two halves stands, in bits after its
  /// header, and what one step of it is.
  static const _volumes = [39, 98], _step = 1.505;

  /// [seconds] of the loop from its start, or from the [opening] before it, at
  /// [volume] (0 to 1) for each moment.
  Uint8List cut(
    double seconds,
    double Function(double t) volume, {
    bool opening = false,
  }) {
    final out = BytesBuilder(copy: false);
    final n = max(1, (seconds / frame).floor());
    final before = opening ? _opening.length : 0;
    for (int i = 0; i < n; i++) {
      final bytes = Uint8List.fromList(
        i < before ? _opening[i] : _loop[(i - before) % _loop.length],
      );
      for (final (half, at) in _volumes.indexed) {
        final v = volume((i + (half + .5) / 2) * frame).clamp(1e-9, 1.0);
        _lower(bytes, 32 + at, (-20 * log(v) / ln10 / _step).round());
      }
      out.add(bytes);
    }
    return out.takeBytes();
  }

  /// Lowers the eight-bit number at bit [at] by [steps].
  static void _lower(Uint8List frame, int at, int steps) {
    if (steps <= 0) return;
    final i = at >> 3, shift = 8 - (at & 7);
    final pair = frame[i] << 8 | frame[i + 1];
    final value = max(0, (pair >> shift & 255) - steps);
    final next = pair & ~(255 << shift) | value << shift;
    frame[i] = next >> 8;
    frame[i + 1] = next & 255;
  }
}

/// The sound of a film's place, cut to where no voice is heard.
abstract final class FilmSounds {
  static final _loops = <NatureSound, Future<NatureLoop>>{};

  static Future<NatureLoop> loop(NatureSound sound) =>
      _loops[sound] ??= () async {
        final opening = sound.opening;
        return NatureLoop(
          await FilmAssets.load(sound.loop),
          opening: opening == null ? null : await FilmAssets.load(opening),
        );
      }();

  /// Before a voice the place goes quiet in this many seconds, and it comes
  /// back slowly after one.
  static const _leaves = .6, _returns = 1.15, _ends = 1.0;

  /// The MP3 pieces of [film], each with its start in the film.
  static Future<List<(Uint8List, double)>> pieces(Film film) async {
    final nature = film.nature;
    if (nature == null) return const [];
    final source = await loop(nature.sound);
    final alone = film.audio.isEmpty;
    return [
      for (final (from, to) in nature.spans)
        () {
          final first = from <= 0, last = to >= film.duration;
          final start = first ? 0.0 : from - .05;
          final length = to - start - (last ? 0 : .02);
          double ease(double x) => .5 - .5 * cos(pi * x.clamp(0.0, 1.0));
          return (
            source.cut(
              length,
              (t) =>
                  // Beside a recitation it stays 4.5 dB lower than on its own.
                  (alone ? 1.0 : .596) *
                  ease(t / (first ? .06 : _returns)) *
                  ease((length - t) / (last ? _ends : _leaves)),
              opening: first,
            ),
            start,
          );
        }(),
    ];
  }

  /// Writes the pieces of [film] into [folder] as `<name>-<i>.mp3`.
  static Future<List<VideoClip>> write(
    Film film,
    Directory folder,
    String name,
  ) async => [
    for (final (i, (bytes, at)) in (await pieces(film)).indexed)
      VideoClip(
        (await File(
          p.join(folder.path, '$name-$i.mp3'),
        ).writeAsBytes(bytes, flush: true)).path,
        at,
      ),
  ];
}
