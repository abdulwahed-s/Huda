import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/services/quran_audio_catalog.dart';
import 'package:path/path.dart' as p;

import 'audio_duration.dart';
import 'video_render_state.dart';

/// One ayah to recite.
typedef VideoAyah = ({int surah, int ayah});

/// The reciter a video uses (owner decision 4): the user's chosen reciter
/// when that edition has per-ayah recordings, otherwise Mishary Alafasy.
class VideoReciter {
  const VideoReciter._(this.id, this.name, {required this.fallback});

  static const alafasyId = 'ar.alafasy';

  /// Every recitation a video can carry, with its Arabic and its English
  /// name as the reader lists them, for as long as the reader hasn't loaded
  /// its own list.
  static const known = <String, (String, String)>{
    'ar.abdulbasitmurattal': ('عبد الباسط عبد الصمد المرتل', 'Abdul Basit'),
    'ar.abdullahbasfar': ('عبد الله بصفر', 'Abdullah Basfar'),
    'ar.abdurrahmaansudais': ('عبدالرحمن السديس', 'Abdurrahmaan As-Sudais'),
    'ar.abdulsamad': ('عبدالباسط عبدالصمد', 'Abdul Samad'),
    'ar.shaatree': ('أبو بكر الشاطري', 'Abu Bakr Ash-Shaatree'),
    'ar.ahmedajamy': ('أحمد بن علي العجمي', 'Ahmed ibn Ali al-Ajamy'),
    alafasyId: ('مشاري راشد العفاسي', 'Mishary Alafasy'),
    'ar.hanirifai': ('هاني الرفاعي', 'Hani Rifai'),
    'ar.husary': ('محمود خليل الحصري', 'Husary'),
    'ar.husarymujawwad': ('محمود خليل الحصري (المجود)', 'Husary (Mujawwad)'),
    'ar.hudhaify': ('علي بن عبدالرحمن الحذيفي', 'Hudhaify'),
    'ar.ibrahimakhbar': ('إبراهيم الأخضر', 'Ibrahim Akhdar'),
    'ar.mahermuaiqly': ('ماهر المعيقلي', 'Maher Al Muaiqly'),
    'ar.minshawimujawwad': (
      'محمد صديق المنشاوي (المجود)',
      'Minshawy (Mujawwad)',
    ),
    'ar.muhammadayyoub': ('محمد أيوب', 'Muhammad Ayyoub'),
    'ar.muhammadjibreel': ('محمد جبريل', 'Muhammad Jibreel'),
    'ar.saoodshuraym': ('سعود الشريم', 'Saood bin Ibraaheem Ash-Shuraym'),
    'ar.parhizgar': ('شهریار پرهیزگار', 'Parhizgar'),
    'ar.aymanswoaid': ('أيمن سويد', 'Ayman Sowaid'),
  };

  /// `ar.husary-2` is `ar.husary` at another bitrate.
  static String recitation(String id) => id.split('-').first;

  /// How slowly this edition recites, for lengths not measured yet: fitted
  /// to 57 ayat of each edition on the per-ayah CDN, short and long
  /// (`estimatedAyahSeconds`). Alternate bitrates share the edition's pace.
  double get estimatedPace => switch (recitation(id)) {
    'ar.saoodshuraym' => 1.75,
    'ar.abdurrahmaansudais' => 2.0,
    'ar.mahermuaiqly' => 2.1,
    'ar.shaatree' || 'ar.hanirifai' => 2.4,
    'ar.muhammadjibreel' => 2.5,
    'ar.ahmedajamy' => 2.6,
    'ar.alafasy' || 'ar.minshawimujawwad' || 'ar.parhizgar' => 2.7,
    'ar.abdullahbasfar' || 'ar.hudhaify' => 2.9,
    'ar.abdulbasitmurattal' => 2.95,
    'ar.muhammadayyoub' => 3.05,
    'ar.ibrahimakhbar' => 3.2,
    'ar.aymanswoaid' => 3.95,
    'ar.husary' => 4.3,
    'ar.abdulsamad' => 5.6,
    'ar.husarymujawwad' => 5.8,
    _ => 2.7,
  };

  /// The edition id (`ar.husary`), as in `QuranAudioCatalog`.
  final String id;

  /// The display name for the closing frame.
  final String name;

  /// True when [resolve] had to fall back to Alafasy.
  final bool fallback;

  /// Whether [id] has per-ayah recitation on the CDN. Translation audio
  /// editions (`en.walk`, `ur.khan`…) don't count: the films write Arabic
  /// paced to a recitation.
  static bool hasPerAyahAudio(String? id) =>
      id != null &&
      id.startsWith('ar.') &&
      QuranAudioCatalog.bitrates.containsKey(id);

  /// [id] and [name] as the reader shows them (`edition.Data.identifier`
  /// and `englishName`/`name`), or Alafasy. [language] picks Alafasy's
  /// name in Arabic or Latin script.
  static VideoReciter resolve(
    String? id, {
    String? name,
    String language = 'en',
  }) {
    if (hasPerAyahAudio(id)) {
      final shown = name?.trim();
      return VideoReciter._(
        id!,
        shown == null || shown.isEmpty ? _fallbackName(id, language) : shown,
        fallback: false,
      );
    }
    return VideoReciter._(
      alafasyId,
      _fallbackName(alafasyId, language),
      fallback: true,
    );
  }

  static String _fallbackName(String id, String language) {
    final arabicScript = language == 'ar' || language == 'ur';
    final names = known[recitation(id)];
    if (names != null) return arabicScript ? names.$1 : names.$2;
    // `ar.newreciter-2` → `Newreciter`: better than nothing.
    final base = id.split('.').last.split('-').first;
    return base.isEmpty ? id : base[0].toUpperCase() + base.substring(1);
  }

  @override
  String toString() =>
      'VideoReciter($id, $name${fallback ? ', fallback' : ''})';
}

/// Why the clips couldn't be prepared.
class VideoAudioException implements Exception {
  const VideoAudioException(this.failure, [this.message]);
  final VideoJobFailure failure;
  final String? message;
  @override
  String toString() => 'VideoAudioException(${failure.name}: $message)';
}

/// A clip ready for the encoder: its file and measured length.
class VideoAudioClip {
  const VideoAudioClip(this.ayah, this.path, this.seconds);
  final VideoAyah ayah;
  final String path;
  final double seconds;

  String get id => '${ayah.surah}:${ayah.ayah}';
}

/// Finds, downloads and measures per-ayah recitation.
///
/// - Reuses the reader's own downloads first
///   (`<documents>/quran_audio/surah_<s>/ayah_<a>_<reciter>.mp3`, written by
///   `AudioCubit`), so ayat the user saved for offline listening need no
///   network.
/// - Otherwise downloads into its own cache
///   (`<cache>/audio/<reciter>/<global ayah>.mp3`), kept between jobs and
///   never listed as a reader download.
/// - Every clip is measured in Dart ([AudioDuration]) before painting; a
///   cached clip that doesn't parse is deleted and fetched again once.
class VideoAudioSource {
  VideoAudioSource({
    required this.cache,
    this.documents,
    HttpClient Function()? client,
    this.connections = 4,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? HttpClient.new;

  /// The video audio cache directory.
  final Directory cache;

  /// The app documents directory (the reader's downloads), if available.
  final Directory? documents;

  final HttpClient Function() _client;
  final int connections;
  final Duration timeout;

  static List<int>? _starts;

  /// 1–6236, as the CDN numbers ayat.
  static int globalAyah(int surah, int ayah) {
    final starts = _starts ??= () {
      final list = List<int>.filled(115, 0);
      for (var s = 1; s <= 114; s++) {
        list[s] = (s == 1 ? 0 : list[s - 1] + quran.getVerseCount(s - 1));
      }
      return list;
    }();
    return starts[surah] + ayah;
  }

  static String? url(String reciter, VideoAyah a) =>
      QuranAudioCatalog.ayahUrl(reciter, globalAyah(a.surah, a.ayah));

  File _readerDownload(String reciter, VideoAyah a) => File(
    p.join(
      documents!.path,
      'quran_audio',
      'surah_${a.surah}',
      'ayah_${a.ayah}_$reciter.mp3',
    ),
  );

  File cached(String reciter, VideoAyah a) => File(
    p.join(cache.path, 'audio', reciter, '${globalAyah(a.surah, a.ayah)}.mp3'),
  );

  /// Recordings that run on into the next ayah, and the second by which their
  /// own is over: a film must not end on the start of another. Found by
  /// measuring every recording of the cards' ayat (`local/tools/video/timings/`).
  static const _over = {
    'ar.parhizgar 80:39': 3.95,
    'ar.hudhaify 17:24': 9.85,
    'ar.husarymujawwad 3:31': 34.4,
    'ar.husarymujawwad 4:36': 86.0,
    'ar.husarymujawwad 65:3': 46.2,
  };

  static double? _overAt(String reciter, VideoAyah a) =>
      _over['${VideoReciter.recitation(reciter)} ${a.surah}:${a.ayah}'];

  /// Reads local recordings in the same priority order as the render, without
  /// fetching audio or modifying a file while another job may be using it.
  Future<double?> cachedSeconds(String reciter, VideoAyah ayah) async {
    final own = documents == null ? null : _readerDownload(reciter, ayah);
    final seconds =
        (own == null ? null : await _measure(own)) ??
        await _measure(cached(reciter, ayah));
    final over = _overAt(reciter, ayah);
    return seconds == null || over == null ? seconds : min(seconds, over);
  }

  /// Clips for [ayat] (in order) by [reciter]. [progress] gets (ready,
  /// total) after each clip. [cancelled] is polled between steps.
  Future<List<VideoAudioClip>> prepare(
    String reciter,
    List<VideoAyah> ayat, {
    void Function(int ready, int total)? progress,
    bool Function()? cancelled,
  }) async {
    final results = List<VideoAudioClip?>.filled(ayat.length, null);
    var ready = 0;
    var next = 0;
    VideoAudioException? failure;
    final client = _client()..connectionTimeout = timeout;

    Future<void> worker() async {
      while (failure == null && next < ayat.length) {
        if (cancelled?.call() ?? false) return;
        final index = next++;
        try {
          results[index] = await _clip(client, reciter, ayat[index]);
        } on VideoAudioException catch (e) {
          failure ??= e;
          return;
        }
        ready++;
        progress?.call(ready, ayat.length);
      }
    }

    try {
      await Future.wait([
        for (var i = 0; i < connections && i < ayat.length; i++) worker(),
      ]);
    } finally {
      client.close(force: true);
    }
    final error = failure;
    if (error != null) throw error;
    if (cancelled?.call() ?? false) return const [];
    return [for (final r in results) r!];
  }

  Future<VideoAudioClip> _clip(
    HttpClient client,
    String reciter,
    VideoAyah a,
  ) async {
    final clip = await _whole(client, reciter, a);
    final over = _overAt(reciter, a);
    final file = File(p.setExtension(cached(reciter, a).path, '.ayah.mp3'));
    final part = File('${file.path}.part');
    try {
      final whole = await File(clip.path).readAsBytes();
      final bytes = over != null && clip.seconds > over
          ? AudioDuration.until(whole, over)
          : AudioDuration.mended(whole);
      if (bytes == null) return clip;
      await file.parent.create(recursive: true);
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
      final seconds = AudioDuration.of(bytes);
      return seconds == null ? clip : VideoAudioClip(a, file.path, seconds);
    } on FileSystemException {
      return clip;
    }
  }

  /// The recording as it was published.
  Future<VideoAudioClip> _whole(
    HttpClient client,
    String reciter,
    VideoAyah a,
  ) async {
    if (documents != null) {
      final own = _readerDownload(reciter, a);
      if (await own.exists()) {
        final seconds = await _measure(own);
        if (seconds != null) return VideoAudioClip(a, own.path, seconds);
        // A damaged reader download: use our own copy instead.
      }
    }
    final file = cached(reciter, a);
    if (await file.exists()) {
      final seconds = await _measure(file);
      if (seconds != null) return VideoAudioClip(a, file.path, seconds);
      await _delete(file);
    }
    final source = url(reciter, a);
    if (source == null) {
      throw VideoAudioException(
        VideoJobFailure.audioDownload,
        'No per-ayah audio for $reciter ${a.surah}:${a.ayah}.',
      );
    }
    await _download(client, Uri.parse(source), file);
    final seconds = await _measure(file);
    if (seconds == null) {
      await _delete(file);
      throw VideoAudioException(
        VideoJobFailure.audioUnreadable,
        '$source is not a readable MP3.',
      );
    }
    return VideoAudioClip(a, file.path, seconds);
  }

  Future<double?> _measure(File file) async {
    try {
      return AudioDuration.of(await file.readAsBytes());
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _download(HttpClient client, Uri uri, File file) async {
    final part = File('${file.path}.part');
    try {
      await file.parent.create(recursive: true);
      final request = await client.getUrl(uri).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.timeout(timeout).drain<void>().catchError((_) {});
        throw VideoAudioException(
          VideoJobFailure.audioDownload,
          'HTTP ${response.statusCode} for $uri',
        );
      }
      final sink = part.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.timeout(timeout)) {
          received += chunk.length;
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      final expected = response.contentLength;
      if (expected > 0 && received != expected) {
        throw VideoAudioException(
          VideoJobFailure.audioDownload,
          'Got $received of $expected bytes for $uri',
        );
      }
      await part.rename(file.path);
    } on VideoAudioException {
      await _delete(part);
      rethrow;
    } on SocketException catch (e) {
      await _delete(part);
      throw VideoAudioException(VideoJobFailure.offline, '$e');
    } on TimeoutException catch (e) {
      await _delete(part);
      throw VideoAudioException(VideoJobFailure.offline, '$e');
    } on HandshakeException catch (e) {
      await _delete(part);
      throw VideoAudioException(VideoJobFailure.offline, '$e');
    } on HttpException catch (e) {
      await _delete(part);
      throw VideoAudioException(VideoJobFailure.audioDownload, '$e');
    } on FileSystemException catch (e) {
      await _delete(part);
      throw VideoAudioException(VideoJobFailure.storage, '$e');
    }
  }

  static Future<void> _delete(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } on FileSystemException {
      // Gone already.
    }
  }

  /// Keeps the download cache under [maxBytes], oldest first.
  Future<void> trim({int maxBytes = 150 * 1024 * 1024}) async {
    final root = Directory(p.join(cache.path, 'audio'));
    if (!await root.exists()) return;
    final files = <(File, FileStat)>[];
    await for (final e in root.list(recursive: true)) {
      if (e is! File) continue;
      if (e.path.endsWith('.part')) {
        await _delete(e);
      } else {
        files.add((e, await e.stat()));
      }
    }
    var total = files.fold<int>(0, (a, f) => a + f.$2.size);
    if (total <= maxBytes) return;
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    for (final (file, stat) in files) {
      if (total <= maxBytes) break;
      await _delete(file);
      total -= stat.size;
    }
  }

  /// For tests: measure bytes the way [prepare] does.
  static double? measureBytes(Uint8List bytes) => AudioDuration.of(bytes);
}
