import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/share/video/engine/film.dart';

import 'video_maker.dart';
import 'video_texts.dart';

/// A job's pictures: its poster and, when split, each part's, painted
/// from the film the job makes using its measured ayah boundaries.
/// New jobs keep a frozen copy of their maker. Restored jobs rebuild one
/// from their recipe and fall back to the small cover the job painted.
class VideoJobArt extends ChangeNotifier {
  VideoJobArt._(this.maker, this._cover);

  static final _byJob = <String, VideoJobArt>{};

  /// Keeps [maker]'s look for [job] (the studio may change or close).
  static void remember(VideoJob job, VideoMaker maker) {
    _byJob[job.id] = VideoJobArt._(maker.snapshot(), null);
  }

  /// A retry made [to] from [from]: same pictures.
  static void move(String from, String to) {
    final art = _byJob.remove(from);
    if (art != null) _byJob[to] = art;
  }

  /// [job]'s pictures (painted on first use). A video finished before the
  /// films were painted anew keeps the cover it was made with.
  static VideoJobArt of(VideoJob job) => _byJob[job.id] ??= VideoJobArt._(
    job.value.phase == VideoJobPhase.done &&
            job.recipe?['v'] != VideoRecipes.version
        ? null
        : VideoRecipes.maker(job.recipe)?.snapshot(),
    job.cover,
  );

  @visibleForTesting
  static void clear() {
    for (final art in _byJob.values) {
      art.releaseIfUnused();
    }
    _byJob.clear();
  }

  int _generation = 0;

  /// Keep the recipe for reopening, but release image handles off screen.
  void releaseIfUnused() {
    if (hasListeners) return;
    _generation++;
    _poster?.dispose();
    _poster = null;
    _clearParts();
    _posterStarted = false;
  }

  void _clearParts() {
    for (final image in _parts ?? const <ui.Image>[]) {
      image.dispose();
    }
    _parts = null;
    _partSeconds = null;
    _partsFor = null;
  }

  /// A frozen copy of the studio that started the job (null when it
  /// can't be rebuilt).
  final VideoMaker? maker;
  final String? _cover;

  ui.Image? _poster;
  List<ui.Image>? _parts;
  List<double>? _partSeconds;
  bool _posterStarted = false;
  (int, List<FilmPart>?)? _partsFor;

  /// The poster, once painted.
  ui.Image? get poster => _poster;

  /// Each planned part's poster, when the plan matches the job's parts.
  List<ui.Image>? get parts => _parts;

  /// Each planned part's length in seconds (estimated before the job
  /// measures them), when the plan matches.
  List<double>? get partSeconds => _partSeconds;

  /// Older records without measured boundaries still use a preview plan.
  void ensure(AppLocalizations l, VideoDigits digits, VideoJob job) {
    if (!_posterStarted) {
      _posterStarted = true;
      unawaited(_paintPoster(l, digits));
    }
    final state = job.value;
    final count = state.phase == VideoJobPhase.done
        ? state.outputs.length
        : state.parts;
    final measured = job.partPlan;
    final key = (count, measured);
    if (count > 1 && _partsFor != key && maker != null) {
      _clearParts();
      _partsFor = key;
      unawaited(_paintParts(l, digits, count, measured));
    }
  }

  Future<void> _paintPoster(AppLocalizations l, VideoDigits digits) async {
    final maker = this.maker;
    final generation = _generation;
    ui.Image? poster;
    try {
      if (maker != null) {
        await maker.settled;
        poster = await VideoStill.paint((
          'job-poster',
          maker.recipe().toString(),
          digits.system,
        ), () => maker.firstFilm(l, digits));
      } else if (_cover != null && await File(_cover).exists()) {
        final bytes = await File(_cover).readAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          poster = (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      }
      if (generation != _generation) {
        poster?.dispose();
        return;
      }
      _poster = poster;
      notifyListeners();
    } catch (e) {
      debugPrint('Video poster: $e');
    }
  }

  Future<void> _paintParts(
    AppLocalizations l,
    VideoDigits digits,
    int count,
    List<FilmPart>? measured,
  ) async {
    final maker = this.maker!;
    final generation = _generation;
    final images = <ui.Image>[];
    Film? source;
    try {
      await maker.settled;
      final film = source = maker.film(l, digits);
      if (film is! SplittableFilm) return;
      final plan =
          measured ??
          film.planParts(target: maker.options.splitSeconds.toDouble());
      if (plan.length != count) return;
      for (final p in plan) {
        if (generation != _generation || _partsFor != (count, measured)) return;
        images.add(
          await VideoStill.paint(
            (
              'job-part',
              maker.recipe().toString(),
              digits.system,
              p.index,
              p.count,
              p.first,
              p.last,
            ),
            () => film.part(p),
            width: 270,
          ),
        );
      }
      if (generation != _generation || _partsFor != (count, measured)) return;
      _parts = images;
      _partSeconds = [for (final p in plan) p.duration];
      notifyListeners();
    } catch (e) {
      debugPrint('Video part posters: $e');
    } finally {
      source?.dispose();
      if (!identical(_parts, images)) {
        for (final image in images) {
          image.dispose();
        }
      }
    }
  }
}

/// An MP4's length in seconds, from its `mvhd` box (read without loading
/// the file). Null when it can't be read.
Future<double?> mp4Seconds(String path) async {
  RandomAccessFile? file;
  try {
    file = await File(path).open();
    final length = await file.length();
    var at = 0;
    while (at + 8 <= length) {
      await file.setPosition(at);
      final head = await file.read(16);
      if (head.length < 8) return null;
      final view = ByteData.sublistView(head);
      var size = view.getUint32(0);
      var header = 8;
      if (size == 1 && head.length >= 16) {
        size = view.getUint64(8);
        header = 16;
      } else if (size == 0) {
        size = length - at;
      }
      if (size < header) return null;
      if (String.fromCharCodes(head.sublist(4, 8)) == 'moov') {
        await file.setPosition(at + header);
        return _mvhd(await file.read(size - header));
      }
      at += size;
    }
  } catch (_) {
    return null;
  } finally {
    await file?.close();
  }
  return null;
}

double? _mvhd(Uint8List moov) {
  final view = ByteData.sublistView(moov);
  var at = 0;
  while (at + 8 <= moov.length) {
    final size = view.getUint32(at);
    if (size < 8) return null;
    if (String.fromCharCodes(moov.sublist(at + 4, at + 8)) == 'mvhd') {
      final body = at + 12; // size, type, version + flags
      if (moov[at + 8] == 1) {
        final scale = view.getUint32(body + 16);
        final duration = view.getUint64(body + 20);
        return scale == 0 ? null : duration / scale;
      }
      final scale = view.getUint32(body + 8);
      final duration = view.getUint32(body + 12);
      return scale == 0 ? null : duration / scale;
    }
    at += size;
  }
  return null;
}
