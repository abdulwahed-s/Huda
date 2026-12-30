import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../share_pagination.dart';

/// The algorithm, seeds and pigment tables together define a cache version.
class EbruCache {
  EbruCache({this.directory = getApplicationSupportDirectory});
  static final instance = EbruCache();
  final Future<Directory> Function() directory;
  final _pending = <String, Future<Uint8List>>{};
  // Card heights share one disk slot per mood, even across cache instances.
  // Order reads, publication and pruning by request, not isolate completion.
  static final _cards = <String, Future<void>>{};
  static final _latestCard = <String, int>{};
  static const _version = 1;

  static Future<T> _ordered<T>(String mood, Future<T> Function() work) {
    final previous = _cards[mood] ?? Future<void>.value();
    final result = previous.then((_) => work());
    final done = result.then<void>((_) {}, onError: (Object _) {});
    _cards[mood] = done;
    done.then((_) {
      if (_cards[mood] == done) _cards.remove(mood);
    });
    return result;
  }

  String _key(String mood, ShareFormat format, int pixels) =>
      'v$_version-$mood-${format.name}-$pixels';

  Future<Uint8List> margin(
    String mood,
    ShareFormat format,
    double height, {
    bool retry = false,
  }) {
    final pixels = format.pixels(height).height.round();
    if (!_pigments.containsKey(mood) || pixels < 1080 || pixels > 2160) {
      throw ArgumentError(mood);
    }
    final name = _key(mood, format, pixels);
    if (format.autoHeight) {
      // A decode can fail after a different height has already been requested.
      // A late recovery may render, but may no longer replace that disk slot.
      if (retry && _latestCard[mood] != pixels) {
        return _render(null, mood, pixels);
      }
      _latestCard[mood] = pixels;
      return _ordered(mood, () => _read(name, mood, pixels));
    }
    return _pending.putIfAbsent(
      name,
      () => _read(name, mood, pixels).whenComplete(() {
        _pending.remove(name);
      }),
    );
  }

  Future<void> invalidate(String mood, ShareFormat format, double height) {
    if (!_pigments.containsKey(mood)) throw ArgumentError(mood);
    final name = _key(mood, format, format.pixels(height).height.round());
    Future<void> remove() async {
      try {
        await File('${(await directory()).path}/share_ebru/$name').delete();
      } catch (_) {
        // Already absent or storage unavailable.
      }
    }
    return format.autoHeight ? _ordered(mood, remove) : remove();
  }

  Future<Uint8List> _read(String name, String mood, int height) async {
    String? path;
    try {
      path = '${(await directory()).path}/share_ebru/$name';
    } catch (_) {
      // Storage is an optimisation. Export still works without a cache.
    }
    return _render(path, mood, height);
  }

  // Keep the cache, pending Futures and directory callback off the send port.
  static Future<Uint8List> _render(String? path, String mood, int height) =>
      Isolate.run(() => _cached(path, mood, height), debugName: 'Huda Ebru');

  static Uint8List _cached(String? path, String mood, int height) {
    if (path == null) return generate(mood, height);
    final file = File(path);
    try {
      if (file.existsSync()) {
        final data = file.readAsBytesSync();
        final png = Uint8List.sublistView(data, 32);
        if (sha256.convert(png) == Digest(data.sublist(0, 32))) return png;
      }
    } on FileSystemException {
      // Regenerate below.
    } on RangeError {
      // Incomplete cache entry.
    }
    final png = generate(mood, height);
    try {
      file.parent.createSync(recursive: true);
      final stage = file.parent.createTempSync('ebru-');
      try {
        final staging = File('${stage.path}/margin.partial');
        staging.writeAsBytesSync(
          (BytesBuilder()
                ..add(sha256.convert(png).bytes)
                ..add(png))
              .takeBytes(),
        );
        staging.renameSync(path);
      } finally {
        stage.deleteSync(recursive: true);
      }
      // Auto-height cards can have hundreds of heights. Keep the latest
      // one per mood in addition to the three fixed-size pages.
      if (file.uri.pathSegments.last.contains('-card-')) {
        // Names, not paths: Windows lists with its own separators.
        final name = p.basename(path);
        final prefix = name.substring(0, name.lastIndexOf('-') + 1);
        for (final old in file.parent.listSync().whereType<File>()) {
          final other = p.basename(old.path);
          if (other != name &&
              other.startsWith(prefix) &&
              !other.endsWith('.partial')) {
            old.deleteSync();
          }
        }
      }
    } on FileSystemException {
      // A full disk must not hide the finished margin.
    }
    return png;
  }

  static const _pigments = {
    'rose': [
      0xf9ddc7,
      0xa33150,
      0xd66570,
      0xffc4a5,
      0x72364a,
      0xffead5,
      0xd9a24b,
      0x5a7770,
    ],
    'turquoise': [
      0xccede1,
      0x045663,
      0x0e9198,
      0x6bc6b5,
      0x163458,
      0xf7efd8,
      0xc29945,
      0x287591,
    ],
    'saffron': [
      0xfff0c7,
      0xa73b24,
      0xe79925,
      0xf8bd4b,
      0x703332,
      0xfff8df,
      0xb58639,
      0x3a7b78,
    ],
    'peacock': [
      0x083545,
      0x103d63,
      0x206079,
      0x098887,
      0x152143,
      0x85c7bb,
      0xe5b664,
      0x2a2444,
    ],
  };

  static Uint8List generate(String mood, int height) {
    const width = 1080, band = 68; // Paper starts at 22 logical px, plus bleed.
    final palette = _pigments[mood]!;
    final random = Random(334 + _pigments.keys.toList().indexOf(mood));
    final drops = List.generate(188, (i) {
      final x = random.nextDouble() * (width + 280) - 140;
      final y = random.nextDouble() * (height + 280) - 140;
      final radius = i < 65
          ? 8 + 31 * random.nextDouble()
          : 54 + 74 * random.nextDouble();
      final t = random.nextDouble();
      final base = t < .28
          ? 1
          : t < .54
          ? 2
          : t < .79
          ? 3
          : t < .92
          ? 4
          : 7;
      return (x, y, radius * radius, [base, 5, base, 6, 4, 3, 5, 2]);
    });
    final rows = Uint8List(height * (1 + width * 3));
    for (var row = 0; row < height; row++) {
      for (var col = 0; col < width; col++) {
        if (col == band && row >= band && row < height - band) {
          col = width - band;
        }
        var x = col.toDouble(), y = row.toDouble();
        x += 13 * sin(y / 94 + x / 57);
        y += 36 * sin(x / 162 + y / 83) + 17 * sin(x / 54);
        if (mood != 'saffron') {
          final phase =
              2 *
              pi *
              (x + 26 * sin(y / 131) + 10 * sin(y / 51)) /
              (mood == 'rose' ? 92 : 74);
          y += 83 * sin(phase) + 24 * sin(2 * phase + .25);
          x += 16 * sin(y / 58) + 6 * sin(y / 25);
        }
        x += 16 * sin(y / 102 + x / 150);
        x += 1.1 * sin(y / 7 + x / 11);
        y += 1.8 * cos(x / 9 + y / 8);
        var color = palette.first;
        // Undo each drop's area-preserving displacement in reverse order.
        for (final (cx, cy, r2, layers) in drops) {
          final dx = x - cx, dy = y - cy, d2 = dx * dx + dy * dy;
          if (d2 <= r2) {
            var ring = 0;
            for (final f in const [.96, .89, .84, .81, .76, .59, .56]) {
              if (d2 >= r2 * f * f) break;
              ring++;
            }
            color = palette[layers[ring]];
            break;
          }
          final scale = sqrt(1 - r2 / d2);
          x = cx + dx * scale;
          y = cy + dy * scale;
        }
        final noise = random.nextInt(7) + random.nextInt(7) - 6;
        final start = row * (1 + width * 3) + 1 + col * 3;
        for (var i = 0; i < 3; i++) {
          rows[start + i] = (((color >> (16 - i * 8)) & 255) + noise).clamp(
            0,
            255,
          );
        }
      }
    }
    // RGB, filter 0. The unpainted centre compresses to a few KB.
    Uint8List word(int n) =>
        (ByteData(4)..setUint32(0, n)).buffer.asUint8List();
    final png = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
    void chunk(String type, List<int> data) {
      final bytes =
          (BytesBuilder()
                ..add(type.codeUnits)
                ..add(data))
              .takeBytes();
      png
        ..add(word(data.length))
        ..add(bytes)
        ..add(word(getCrc32(bytes)));
    }

    chunk('IHDR', [...word(width), ...word(height), 8, 2, 0, 0, 0]);
    chunk('IDAT', ZLibCodec(level: 2).encode(rows));
    chunk('IEND', []);
    return png.takeBytes();
  }
}
