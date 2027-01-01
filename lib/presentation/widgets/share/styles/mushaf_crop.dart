import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:huda/core/quran/mushaf_pagination.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'classic/classic.dart' show lantern;
import 'palette.dart';

/// Source coordinates stay integral until the final canvas transform.
class PrintedRun {
  const PrintedRun(this.page, this.segment, this.ink, this.source);
  final int page;
  final MushafAyahSegment segment;
  final Rect ink;
  /// Padded tile in the decoded atlas. [ink] remains in pack coordinates.
  final Rect source;
  double get offset => ink.top - segment.rect.top;
}

// The decoder premultiplies the WebP before giving us straight RGBA.
// Recover the print swatch from one-level rounding near opaque strokes.
// Ignore antialiased blends outside that tolerance.
int _printSwatch(int rgb) {
  const original = [
    0x3e47e5,
    0xf30000,
    0xfe7a00,
    0x08b000,
    0x2eacfe,
    0xcd9d00,
    0xa3a4a4,
    0x9ea4a4,
    0x08ae00,
    0xb40000,
  ];
  for (final value in original) {
    if (((value >> 16) - (rgb >> 16)).abs() <= 1 &&
        (((value >> 8) & 255) - ((rgb >> 8) & 255)).abs() <= 1 &&
        ((value & 255) - (rgb & 255)).abs() <= 1) {
      return value;
    }
  }
  return rgb;
}

/// The approved Midnight palette. Choose a lightness on the same HSL ray,
/// including a small quantization search for the closest 8-bit hue. The
/// target allows a local background luminance up to .054.
Color liftedTajweed(Color source) {
  if (source.toARGB32() == 0xff000000) return lantern.first.ink;
  final hsl = HSLColor.fromColor(source);
  final target = hsl.saturation < .06
      ? .48
      : source.r > .86 && source.g == 0 && source.b == 0
      ? .51
      : .422;
  if (source.computeLuminance() >= target) return source;
  Color rgb(double l) =>
      Color(hsl.withLightness(min(1, l)).toColor().toARGB32());
  var lo = hsl.lightness, hi = 1.0;
  for (int i = 0; i < 16; i++) {
    final mid = (lo + hi) / 2;
    if (rgb(mid).computeLuminance() < target) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  var best = rgb(hi);
  var score = double.infinity;
  for (int i = 0; i < 80; i++) {
    final c = rgb(hi + i * .0002);
    final delta = (HSLColor.fromColor(c).hue - hsl.hue).abs();
    final cost = min(delta, 360 - delta) + .3 * c.computeLuminance();
    if (cost < score) {
      score = cost;
      best = c;
    }
  }
  return best;
}

/// A decoded print page: its number, and whether its colours are lifted
/// for a dark mood.
typedef MushafPlateKey = (int, bool);

/// The print pages a painted share page needs, kept decoded until
/// [release]. Paint once [isReady].
class MushafHold {
  MushafHold._(this._crops, this.keys);
  final MushafCrops _crops;
  final Set<MushafPlateKey> keys;
  late final Future<void> ready;
  bool _released = false;

  /// Every page is decoded (and stays so until [release]).
  bool get isReady =>
      !_released && keys.every((k) => _crops._plates.containsKey(k));

  void release() {
    if (_released) return;
    _released = true;
    _crops._unpin(keys);
  }
}

/// One reader pack, owned by a single open sheet. Bounds are shared by
/// counts, previews and exports. Monochrome packs share a mask across moods.
///
/// Memory stays bounded for any range, up to a whole surah:
/// - the printed geometry of each page (its runs, a few kB) is scanned once
///   and kept for the pack's layout, across sheets;
/// - decoded print pages (about 10 MB each) live in a small LRU of
///   [maxPlates] pages. Pages a painted share page needs are pinned by a
///   [MushafHold] and never evicted while held; everything else goes as
///   soon as the LRU is full.
class MushafCrops {
  MushafCrops(this.pack, this.layout, this.file, {this.maxPlates = 4});
  factory MushafCrops.installed(MushafPackService service) =>
      MushafCrops(service.pack, service.layout!, service.pageFile);
  final MushafPack pack;
  final MushafPackLayout layout;
  final File Function(int page) file;

  /// Decoded print pages kept when nothing pins them.
  final int maxPlates;
  MushafPagination get book => pack == MushafPack.indopak
      ? MushafPagination.indopak
      : MushafPagination.madani;
  int pitch(int page) => pack == MushafPack.indopak
      ? 133
      : page <= 2
      ? 169
      : 153;
  int pageOf(int surah, int ayah) => book.pageOf(surah, ayah);
  int pages(int surah, int a, int b) => pageOf(surah, b) - pageOf(surah, a) + 1;

  // The scan of a page is the same in every mood: only the lifted colours
  // differ, and those live in the decoded image.
  static final _geometry = Expando<Map<int, List<PrintedRun>>>();
  Map<int, List<PrintedRun>> get _runs => _geometry[layout] ??= {};

  /// Least recently used first.
  final _plates = <MushafPlateKey, ui.Image>{};
  final _pins = <MushafPlateKey, int>{};
  Future<void> _queue = Future.value();
  bool _closed = false;

  int get imageBytes =>
      _plates.values.fold(0, (n, p) => n + p.width * p.height * 4);

  /// The most decoded bytes held at once (for tests and budgets).
  int peakImageBytes = 0;

  /// The most decoded pages held at once.
  int peakPlates = 0;
  int decodes = 0;
  MushafPlateKey _key(int page, Palette m) => (page, !pack.tinted && m.dark);
  ui.Image? image(int page, Palette m) => _plates[_key(page, m)];

  /// The printed runs of [a]–[b] in [surah], over as many pages as the
  /// range covers. Pages not scanned yet are decoded one at a time; only
  /// the first few stay decoded (the preview starts there).
  Future<List<PrintedRun>> select(int surah, int a, int b, Palette m) {
    final result = _serial(() async {
      final first = pageOf(surah, a), last = pageOf(surah, b);
      final selected = <PrintedRun>[];
      for (var n = first; n <= last; n++) {
        if (_closed) throw StateError('Closed Mushaf sheet');
        final key = _key(n, m);
        final runs =
            _runs[n] ?? await _load(key, keep: n - first < maxPlates);
        selected.addAll(
          runs.where(
            (r) =>
                r.segment.surah == surah &&
                r.segment.ayah >= a &&
                r.segment.ayah <= b,
          ),
        );
      }
      if (selected.map((r) => r.segment.ayah).toSet().length != b - a + 1) {
        throw StateError('Incomplete Mushaf selection');
      }
      return selected;
    });
    return result;
  }

  /// Keeps [pages] decoded in mood [m] until the hold is released.
  MushafHold hold(Iterable<int> pages, Palette m) {
    final keys = {for (final n in pages) _key(n, m)};
    final hold = MushafHold._(this, keys);
    for (final k in keys) {
      _pins[k] = (_pins[k] ?? 0) + 1;
      if (_plates.containsKey(k)) _touch(k);
    }
    hold.ready = keys.every(_plates.containsKey)
        ? Future.value()
        : _serial(() async {
            for (final k in keys) {
              if (_closed) throw StateError('Closed Mushaf sheet');
              if (hold._released) return;
              if (!_plates.containsKey(k)) await _load(k, keep: true);
            }
          });
    return hold;
  }

  /// Trims the decoded pages to the LRU's size. (Kept for the sheet: a
  /// settled range no longer needs anything beyond what is held.)
  void retain(int surah, int a, int b) => _trim();

  void dispose() {
    _closed = true;
    for (final p in _plates.values) {
      p.dispose();
    }
    _plates.clear();
    _pins.clear();
  }

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  void _touch(MushafPlateKey key) {
    final image = _plates.remove(key);
    if (image != null) _plates[key] = image;
  }

  void _unpin(Set<MushafPlateKey> keys) {
    for (final k in keys) {
      final n = (_pins[k] ?? 1) - 1;
      if (n <= 0) {
        _pins.remove(k);
      } else {
        _pins[k] = n;
      }
    }
    _trim();
  }

  void _trim() {
    while (_plates.length > maxPlates) {
      final victim = _plates.keys
          .where((k) => !_pins.containsKey(k))
          .firstOrNull;
      if (victim == null) return;
      _plates.remove(victim)!.dispose();
    }
  }

  /// Decodes and scans one page: its runs always, its image when [keep].
  Future<List<PrintedRun>> _load(MushafPlateKey key, {required bool keep}) async {
    final (n, lift) = key;
    decodes++;
    final codec = await ui.instantiateImageCodec(await file(n).readAsBytes());
    late final ui.Image src;
    try {
      src = (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
    final ({List<PrintedRun> runs, Uint8List pixels, int width, int height})
    data;
    try {
      if (src.width != layout.imageWidth || src.height != layout.imageHeight) {
        throw StateError('Mushaf dimensions');
      }
      final bytes = (await src.toByteData(
        format: lift
            ? ui.ImageByteFormat.rawStraightRgba
            : ui.ImageByteFormat.rawRgba,
      ))!;
      data = await _scan(
        n,
        layout.pages[n]!,
        pack,
        pitch(n),
        src.width,
        src.height,
        bytes,
        lift,
      );
    } finally {
      src.dispose();
    }
    _runs[n] ??= data.runs;
    final runs = _runs[n]!;
    if (!keep || _closed) return runs;
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      data.pixels,
      data.width,
      data.height,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    final image = await ready.future;
    if (_closed) {
      image.dispose();
      throw StateError('Closed Mushaf sheet');
    }
    _plates.remove(key)?.dispose();
    _plates[key] = image;
    _trim();
    final bytes = imageBytes;
    if (bytes > peakImageBytes) peakImageBytes = bytes;
    if (_plates.length > peakPlates) peakPlates = _plates.length;
    return runs;
  }
}

// Keep the isolate closure free of engine objects and sheet references.
Future<({List<PrintedRun> runs, Uint8List pixels, int width, int height})> _scan(
  int page,
  MushafPageLayout layout,
  MushafPack pack,
  int pitch,
  int w,
  int h,
  ByteData bytes,
  bool lift,
) {
  final transfer = TransferableTypedData.fromList([bytes]);
  return Isolate.run(() {
    final rgba = transfer.materialize().asUint8List();
    final rows = List.filled(h, 0);
    int inkPixels = 0;
    for (int y = 0, p = 3; y < h; y++) {
      int sum = 0;
      for (int x = 0; x < w; x++, p += 4) {
        sum += rgba[p];
        if (rgba[p] != 0) inkPixels++;
      }
      rows[y] = sum;
    }
    int boundary(int y) {
      if (y >= h) return h;
      var best = max(0, y);
      for (int i = max(0, y - 24); i < min(h, y + 25); i++) {
        if (rows[i] < rows[best] ||
            (rows[i] == rows[best] && (i - y).abs() < (best - y).abs())) {
          best = i;
        }
      }
      return best;
    }

    // A shared seam per line pair. Only search when there is no clear
    // horizontal gap. A one-pixel step keeps adjacent masks complementary.
    final seams = <int, List<int>>{};
    List<int> seam(int nominal) => seams.putIfAbsent(nominal, () {
      final center = boundary(nominal);
      if (center == h || rows[center] == 0) return List.filled(w, center);
      final low = max(0, nominal - 44), high = min(h - 1, nominal + 44);
      final n = high - low + 1;
      final back = Uint8List(w * n);
      var costs = Int32List(n);
      var next = Int32List(n);
      for (int x = 0; x < w; x++) {
        for (int i = 0; i < n; i++) {
          var j = i;
          if (i > 0 && costs[i - 1] < costs[j]) j = i - 1;
          if (i + 1 < n && costs[i + 1] < costs[j]) j = i + 1;
          back[x * n + i] = j;
          final y = low + i;
          final a = rgba[(y * w + x) * 4 + 3];
          next[i] = costs[j] + (a == 0 ? 0 : 100000 + a * 32) +
              (y - nominal).abs();
        }
        final swap = costs;
        costs = next;
        next = swap;
      }
      var i = costs.indexOf(costs.reduce(min));
      final path = List.filled(w, 0);
      for (int x = w - 1; x >= 0; x--) {
        path[x] = low + i;
        i = back[x * n + i];
      }
      return path;
    });

    final owner = Uint16List(w * h);
    final segments = <MushafAyahSegment>[];
    final result = <PrintedRun>[];
    final colors = <int, int>{};
    final markers = {for (final m in layout.markers) (m.surah, m.ayah): m.rect};
    final lines = <int, List<MushafAyahSegment>>{};
    for (final s in layout.ayahs) {
      (lines[s.line] ??= []).add(s);
    }
    for (final line in lines.values) {
      final upper = seam(line.first.rect.top.round());
      final lower = seam(line.first.line == 15 ? h :
          lines[line.first.line + 1]?.first.rect.top.round() ??
              line.first.rect.top.round() + pitch);
      final top = upper.reduce(min), bottom = lower.reduce(max);
      final cols = List.filled(w, 0);
      for (int y = top; y < bottom; y++) {
        for (int x = 0, p = (y * w) * 4 + 3; x < w; x++, p += 4) {
          if (y >= upper[x] && y < lower[x]) cols[x] += rgba[p];
        }
      }
      // Layout boxes are hit targets. The V4 ornament can be shifted
      // left by a space. Match both sides at its widest latitude, where
      // neighbouring vowel marks cannot obscure the gutter.
      int ornament(Rect mark) {
        final indo = pack == MushafPack.indopak;
        final x = mark.left.round();
        if (indo) return x + 6;
        final width = (mark.width * .87).round().clamp(60, 71);
        final mid = mark.bottom.round() - width;
        // A clear column on each side gives an exact answer. Narrower
        // settings near the end of the book also have narrower ornaments.
        for (int i = max(1, x - 24); i < min(w - 1, x + 15); i++) {
          if ((i - x - 7).abs() > 5 && (i - x + 19).abs() > 4) continue;
          if (cols[i - 1] != 0 || cols[i] == 0) continue;
          int end = i;
          while (end < w && cols[end] != 0) {
            end++;
          }
          if ((end - i - width).abs() <= 2) return i;
        }
        int best = x + 7, score = -10000000;
        for (int i = max(4, x - 32); i <= min(w - width - 5, x + 18); i++) {
          // The two space advances in V4 are 26 source pixels apart.
          if (page > 2 && (i - x - 7).abs() > 3 && (i - x + 19).abs() > 3) {
            continue;
          }
          int weight = 0;
          for (int y = mid - 4; y <= mid + 4; y++) {
            for (int k = 0; k < 4; k++) {
              int alpha(int xx) => rgba[(y * w + xx) * 4 + 3];
              weight +=
                  alpha(i + k) +
                  alpha(i + width - 1 - k) -
                  alpha(i - 1 - k) -
                  alpha(i + width + k);
            }
          }
          if (weight > score) {
            best = i;
            score = weight;
          }
        }
        return best;
      }

      // A neighbouring diacritic can overhang the point of a rosette.
      // Only in those rows, trace a continuous minimum-ink seam. Both
      // neighbours use the very same boundary, including on separate cards.
      List<int> gutter(int x) {
        final length = bottom - top;
        for (int i = x - 1; i >= max(0, x - 13); i--) {
          if (cols[i] == 0) return List.filled(length, i);
        }
        final lo = max(0, x - 23), hi = min(w - 1, x + 21), count = hi - lo + 1;
        final from = Uint8List(count * length);
        var cost = List.filled(count, 0);
        for (int y = 0; y < length; y++) {
          final next = List.filled(count, 0);
          for (int i = 0; i < count; i++) {
            var prev = i;
            if (i > 0 && cost[i - 1] < cost[prev]) prev = i - 1;
            if (i + 1 < count && cost[i + 1] < cost[prev]) prev = i + 1;
            from[y * count + i] = prev;
            final alpha = rgba[((top + y) * w + lo + i) * 4 + 3];
            next[i] = cost[prev] + alpha * 1024 + (lo + i - x + 4).abs();
          }
          cost = next;
        }
        int i = cost.indexOf(cost.reduce(min));
        final path = List.filled(length, 0);
        for (int y = length - 1; y >= 0; y--) {
          path[y] = lo + i;
          i = from[y * count + i];
        }
        return path;
      }

      var right = List.filled(bottom - top, w);
      for (final (index, s) in line.indexed) {
        final marker = markers[(s.surah, s.ayah)];
        final marked =
            marker != null &&
            marker.top < s.rect.bottom - 4 &&
            marker.bottom > s.rect.top + 4;
        final start = marked ? ornament(marker) : s.rect.left.round();
        final left = index == line.length - 1
            ? List.filled(bottom - top, 0)
            : gutter(start);
        segments.add(s);
        for (int y = top; y < bottom; y++) {
          for (int x = left[y - top]; x < right[y - top]; x++) {
            if (y >= upper[x] && y < lower[x]) {
              owner[y * w + x] = segments.length;
            }
          }
        }
        right = left;
      }
    }
    // At a corner even a transparent one-pixel seam may run diagonally
    // through touching ink. Assign the entire component to its majority
    // side. The same flood identifies the printed rosette's silhouette
    // from the mint paper within it, including its black number.
    final seen = Uint8List(w * h);
    final queue = Int32List(inkPixels);
    final bounds = List.generate(segments.length, (_) => [w, h, 0, 0]);
    final votes = List.filled(segments.length + 1, 0);
    for (int i = 0; i < w * h; i++) {
      if (seen[i] != 0 || rgba[i * 4 + 3] == 0 || owner[i] == 0) continue;
      var end = 1, best = 0;
      var rosette = false;
      queue[0] = i;
      seen[i] = 1;
      for (var head = 0; head < end; head++) {
        final j = queue[head], id = owner[j], p = j * 4;
        if (id != 0 && ++votes[id] > votes[best]) best = id;
        if (lift && rgba[p] == 215 && rgba[p + 1] == 232 && rgba[p + 2] == 215) {
          rosette = true;
        }
        final col = j % w;
        for (int row = j - w; row <= j + w; row += w) {
          if (row < 0 || row >= w * h) continue;
          final last = col == w - 1 ? row : row + 1;
          for (int k = col == 0 ? row : row - 1; k <= last; k++) {
            if (seen[k] != 0 || rgba[k * 4 + 3] == 0) continue;
            seen[k] = 1;
            queue[end++] = k;
          }
        }
      }
      final box = bounds[best - 1];
      for (int q = 0; q < end; q++) {
        final j = queue[q], p = j * 4, x = j % w, y = j ~/ w;
        votes[owner[j]] = 0;
        owner[j] = best;
        box[0] = min(box[0], x);
        box[1] = min(box[1], y);
        box[2] = max(box[2], x + 1);
        box[3] = max(box[3], y + 1);
        if (lift) {
          final key = rgba[p] << 16 | rgba[p + 1] << 8 | rgba[p + 2];
          final c = rosette ? key : colors.putIfAbsent(
            key,
            () => liftedTajweed(Color(0xff000000 | _printSwatch(key))).toARGB32(),
          );
          final a = rgba[p + 3];
          for (int d = 0; d < 3; d++) {
            rgba[p + d] = (((c >> (16 - d * 8)) & 255) * a + 127) ~/ 255;
          }
        }
      }
    }

    // Only owned ink enters a tile. Filtering and shadows therefore see
    // transparent padding even where adjacent source rectangles overlap.
    int x = 0, y = 0, width = 0, height = 0;
    for (final (i, s) in segments.indexed) {
      final box = bounds[i];
      if (box[2] <= box[0]) throw StateError('Empty Mushaf segment');
      if (i > 0 && segments[i - 1].line != s.line) {
        y = height;
        x = 0;
      }
      final ink = Rect.fromLTRB(
        box[0] - 2.0, box[1] - 2.0, box[2] + 2.0, box[3] + 2.0,
      );
      final tile = Rect.fromLTWH(x.toDouble(), y.toDouble(), ink.width, ink.height);
      result.add(PrintedRun(page, s, ink, tile));
      x += ink.width.toInt();
      width = max(width, x);
      height = max(height, tile.bottom.toInt());
    }
    final pixels = Uint8List(width * height * 4);
    final atlas = pixels.buffer.asUint32List(), src = rgba.buffer.asUint32List();
    for (final (i, r) in result.indexed) {
      final box = bounds[i];
      for (int y = box[1]; y < box[3]; y++) {
        int pos = (r.source.top.toInt() + 2 + y - box[1]) * width +
            r.source.left.toInt() + 2;
        for (int j = y * w + box[0]; j < y * w + box[2]; j++, pos++) {
          if (owner[j] == i + 1) atlas[pos] = src[j];
        }
      }
    }
    return (runs: result, pixels: pixels, width: width, height: height);
  });
}
