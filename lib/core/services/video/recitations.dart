import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:huda/core/keys/files_host.dart';
import 'package:huda/presentation/widgets/share/video/engine/recited.dart'
    show WordTime;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'video_audio.dart';

/// When each word of a whole recitation is recited, packed by
/// `local/tools/video/timings/whole.py`: how many words are heard in each
/// ayah, the pause before each of them and its length in 25ths of a second,
/// and where the reciter goes back to say some words again.
class Recitation {
  /// Throws when [packed] isn't a complete one.
  factory Recitation.read(List<int> packed) =>
      Recitation.unpacked(Uint8List.fromList(gzip.decode(packed)));

  factory Recitation.unpacked(Uint8List bytes) {
    final pauses = Uint32List(ayat), lengths = Uint32List(ayat);
    int at = ayat;
    for (final row in [pauses, lengths]) {
      for (int a = 0; a < ayat; a++) {
        row[a] = at;
        for (int left = bytes[a]; left > 0; at++) {
          if (bytes[at] < 128) left--;
        }
      }
    }
    final back = <int, List<(int, int)>>{};
    for (int ayah = 0; at < bytes.length;) {
      final int more, place, words;
      (more, at) = _number(bytes, at);
      (place, at) = _number(bytes, at);
      (words, at) = _number(bytes, at);
      (back[ayah += more] ??= []).add((place, words));
    }
    return Recitation._(bytes, pauses, lengths, back);
  }
  Recitation._(this._bytes, this._pauses, this._lengths, this._back);

  static const ayat = 6236, _second = 25;
  final Uint8List _bytes;

  /// Where the numbers of each ayah begin.
  final Uint32List _pauses, _lengths;

  /// By ayah: after how many words he goes back, and by how many.
  final Map<int, List<(int, int)>> _back;

  /// The words in the order they are said; empty when that isn't known.
  List<WordTime> words(VideoAyah a) {
    final ayah = VideoAudioSource.globalAyah(a.surah, a.ayah) - 1;
    final back = _back[ayah] ?? const [], out = <WordTime>[];
    int pauses = _pauses[ayah], lengths = _lengths[ayah], time = 0, word = 0;
    for (int i = 0; i < _bytes[ayah]; i++) {
      for (final (place, words) in back) {
        if (place == i) word -= words;
      }
      final int pause, length;
      (pause, pauses) = _number(_bytes, pauses);
      (length, lengths) = _number(_bytes, lengths);
      final from = time + pause;
      time = from + length;
      out.add((word++, from / _second, time / _second));
    }
    return out;
  }

  /// The number that begins at [at], and where the next one does.
  static (int, int) _number(Uint8List bytes, int at) {
    int value = 0, shift = 0;
    while (bytes[at] >= 128) {
      value |= (bytes[at++] & 127) << shift;
      shift += 7;
    }
    return (value | bytes[at] << shift, at + 1);
  }
}

/// The whole recitations whose word times Huda has. One comes with the app;
/// another is fetched from the file host the first time it is wanted, about
/// 100 KB, and kept.
abstract final class Recitations {
  static const own = VideoReciter.alafasyId;

  /// Not packed: F-Droid builds no source that has a .gz in it.
  static const asset = 'assets/json/recitation_alafasy.dat';
  static const hosted = {
    'ar.husary',
    'ar.abdulbasitmurattal',
    'ar.abdurrahmaansudais',
    'ar.shaatree',
    'ar.hanirifai',
    'ar.saoodshuraym',
    'ar.mahermuaiqly',
    'ar.muhammadjibreel',
    'ar.abdullahbasfar',
    'ar.hudhaify',
    'ar.muhammadayyoub',
    'ar.ahmedajamy',
    'ar.parhizgar',
    'ar.ibrahimakhbar',
  };

  @visibleForTesting
  static Uri Function(String id) address = (id) =>
      Uri.parse('$hudaFilesUrl/quran/words/v1/$id.gz');
  @visibleForTesting
  static Future<Directory> Function() folder = () async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'recitations'),
  );
  @visibleForTesting
  static HttpClient Function() client = HttpClient.new;
  @visibleForTesting
  static Duration patience = const Duration(seconds: 10);
  @visibleForTesting
  static void forget() => _open.clear();

  /// Those that were read. Not their futures: whoever asks first may go away.
  static final _open = <String, Recitation>{};

  /// [id]'s, or null when Huda has none or can't get it now. Never throws.
  static Future<Recitation?> of(String id) async {
    if (_open[id] case final known?) return known;
    try {
      final Recitation? found;
      if (id == own) {
        found = Recitation.unpacked(
          Uint8List.sublistView(await rootBundle.load(asset)),
        );
      } else if (hosted.contains(id)) {
        final file = File(p.join((await folder()).path, '$id.v1.gz'));
        found = await _kept(file) ?? await _fetch(id, file).timeout(patience);
      } else {
        found = null;
      }
      if (found != null) _open[id] = found;
      return found;
    } catch (_) {
      return null;
    }
  }

  static Future<Recitation?> _kept(File file) async {
    if (!await file.exists()) return null;
    try {
      return Recitation.read(await file.readAsBytes());
    } catch (_) {
      await file.delete();
      return null;
    }
  }

  static Future<Recitation?> _fetch(String id, File file) async {
    final http = client()..connectionTimeout = patience;
    try {
      final response = await (await http.getUrl(address(id))).close();
      if (response.statusCode != HttpStatus.ok) return null;
      final bytes = BytesBuilder(copy: false);
      await for (final part in response) {
        bytes.add(part);
        if (bytes.length > 1 << 20) return null;
      }
      final packed = bytes.takeBytes(), read = Recitation.read(packed);
      try {
        await file.parent.create(recursive: true);
        final part = File('${file.path}.part');
        await part.writeAsBytes(packed, flush: true);
        await part.rename(file.path);
      } on FileSystemException {
        // No room to keep it: it is fetched again next time.
      }
      return read;
    } finally {
      http.close(force: true);
    }
  }
}
