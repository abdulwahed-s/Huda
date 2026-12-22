import 'dart:math';
import 'dart:ui' as ui;

import '../engine/film.dart';
import 'm8.dart';
import 'passage.dart';

export 'm8.dart' show MushafSource, QuranLook, loopFits, loopSetting;
export 'passage.dart';

/// The three Quran films: a recitation in a painted world, the Mushaf
/// follow-along and the single-ayah loop.
///
/// Times follow the approved schedule: the first recording starts at 3.2 s
/// (recitation, after the cover opens), 1.2 s (Mushaf) or 0 (loop); the
/// film rests 6.2 s after the last ayah for the closing frame (1.2 s
/// without it), 1.25 s on the Mushaf, .85 s in a recited loop. A silent
/// loop is 12 s.
class QuranFilm extends Film implements SplittableFilm {
  QuranFilm._(
    this.look,
    this.passage, {
    this.labels = const QuranFilmLabels(),
    this.closingFrame = true,
    this.silent = false,
    this.mushaf,
    this.partIndex = 0,
    this.partCount = 1,
  });

  /// A recitation in [look] (High pass, Caravanserai or Sunflowers).
  factory QuranFilm.recitation({
    required QuranLook look,
    required QuranPassage passage,
    QuranFilmLabels labels = const QuranFilmLabels(),
    bool closingFrame = true,
  }) {
    assert(look.recitation);
    return QuranFilm._(
      look,
      passage,
      labels: labels,
      closingFrame: closingFrame,
    );
  }

  /// The printed page following the reciter, in Iznik or Damask.
  factory QuranFilm.mushaf({
    required QuranLook look,
    required QuranPassage passage,
    required MushafSource mushaf,
    QuranFilmLabels labels = const QuranFilmLabels(),
  }) {
    assert(look.mushaf);
    return QuranFilm._(look, passage, labels: labels, mushaf: mushaf);
  }

  /// One ayah under the rose fountain, seamless when repeated.
  factory QuranFilm.loop({
    required QuranVerse verse,
    required int surah,
    required String title,
    bool silent = false,
    QuranFilmLabels labels = const QuranFilmLabels(),
  }) => QuranFilm._(
    QuranLook.roseFountain,
    QuranPassage(surah: surah, title: title, verses: [verse]),
    labels: labels,
    silent: silent,
  );

  final QuranLook look;
  final QuranPassage passage;
  final QuranFilmLabels labels;
  final bool closingFrame, silent;
  final MushafSource? mushaf;
  final int partIndex, partCount;

  bool get continuation => partIndex > 0;

  /// When the first recording starts.
  double get base => look.recitation
      ? (continuation ? 1.2 : 3.2)
      : look.mushaf
      ? 1.2
      : 0;

  /// Rest after the last recording.
  double get tail => look.recitation
      ? (closingFrame ? 6.2 : 1.2)
      : look.mushaf
      ? 1.25
      : .85;

  double get _reading => passage.verses.fold(0.0, (a, v) => a + v.seconds);

  @override
  late final double duration = look.loop && silent
      ? 12
      : ((base + _reading + tail) * 30).ceil() / 30;

  @override
  late final List<FilmAudioCue> audio = silent
      ? const []
      : () {
          double at = base;
          return [
            for (final v in passage.verses)
              FilmAudioCue(
                surah: passage.surah,
                ayah: v.ayah,
                at: (at += v.seconds) - v.seconds,
                seconds: v.seconds,
              ),
          ];
        }();

  @override
  List<double> get ayahEnds => [for (final a in audio) a.end];

  /// Parts of about [target] seconds, each cut after a whole ayah. The
  /// loop is never split.
  @override
  List<FilmPart> planParts({double target = 60}) {
    if (look.loop) {
      return [
        FilmPart(index: 0, count: 1, first: 0, last: 0, duration: duration),
      ];
    }
    final clips = [for (final v in passage.verses) v.seconds];
    final parts = planFilmParts(
      clips,
      target: target,
      overhead: (i) => _overhead(i),
    );
    return [
      for (final p in parts)
        FilmPart(
          index: p.index,
          count: p.count,
          first: p.first,
          last: p.last,
          duration: _part(p).duration,
        ),
    ];
  }

  double _overhead(int index) =>
      (look.recitation ? (index > 0 ? 1.2 : 3.2) : base) + tail;

  QuranFilm _part(FilmPart part) => QuranFilm._(
    look,
    passage.slice(part.first, part.last),
    labels: labels,
    closingFrame: closingFrame,
    mushaf: mushaf,
    partIndex: part.index,
    partCount: part.count,
  );

  @override
  Film part(FilmPart part) => _part(part);

  late final QuranStage _stage = QuranStage(
    look: look,
    passage: passage,
    labels: labels,
    base: base,
    duration: duration,
    silent: silent,
    closingFrame: closingFrame,
    partIndex: partIndex,
    partCount: partCount,
    mushaf: mushaf,
  );

  /// End of the measured first leaf, just before the page turn.
  double get posterTime {
    if (_stage.leaves.isEmpty) return base + passage.verses.first.seconds;
    final first = _stage.leaves.first;
    final end = first.last.stop;
    return _stage.leaves.length == 1 ? end : end - 1e-9;
  }

  bool _prepared = false;
  double _quality = -1;

  @override
  Future<void> prepare({int width = 1080}) async {
    final quality = width / 1080;
    if (_prepared && quality == _quality) return;
    _stage.releasePages();
    _stage.disposeLayers();
    _stage.bakeQuality = quality;
    await _stage.loadAssets();
    await _stage.prepare();
    _prepared = true;
    _quality = quality;
  }

  /// Decodes the Mushaf pages around [t] (and frees the others).
  @override
  Future<void> ensure(double t) async {
    if (look.mushaf) await _stage.ensureBook(max(0, t));
  }

  @override
  void paint(ui.Canvas canvas, ui.Size size, double t) {
    assert(_prepared, 'prepare() first');
    _stage.paintFrame(canvas, size, t, _stage.paintFilm);
  }

  @override
  void dispose() => _stage.dispose();
}
