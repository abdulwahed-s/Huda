import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart' show letFramesPass, pieceOfWork;
import 'package:huda/presentation/widgets/share/share_image_capture.dart';
import 'package:huda/presentation/widgets/share/share_image_saver.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:path_provider/path_provider.dart';
import 'styles/mushaf_style.dart';
import 'styles/print_style.dart';
import 'styles/quran_layout.dart';

abstract final class ShareFormatMemory {
  static ShareFormat fallback(ShareContentKind kind) =>
      kind == ShareContentKind.prayerCalendar
      ? ShareFormat.card
      : ShareFormat.post;

  static String key(ShareContentKind kind, [String? cardId]) =>
      'share_format_${kind.name}${cardId == null ? '' : '_$cardId'}';

  @visibleForTesting
  static CacheHelper? debugCache;

  static CacheHelper? get _cache {
    if (debugCache != null) return debugCache;
    if (!getIt.isRegistered<CacheHelper>()) return null;
    return getIt<CacheHelper>();
  }

  static ShareFormat read(ShareContentKind kind, {String? cardId, ShareFormat? initial}) {
    try {
      final saved = _cache?.getData(key: key(kind, cardId));
      return ShareFormat.byName(saved is String ? saved : null) ??
          initial ?? fallback(kind);
    } catch (_) {
      return initial ?? fallback(kind);
    }
  }

  static Future<void> write(ShareContentKind kind, ShareFormat format, {String? cardId}) async {
    try {
      await _cache?.saveData(key: key(kind, cardId), value: format.name);
    } catch (_) {
    }
  }
}

abstract final class ShareStyleMemory {
  static String key(ShareContentKind kind, [String? cardId]) =>
      'share_style_${kind.name}${cardId == null ? '' : '_$cardId'}';

  static String? read(ShareContentKind kind, {String? cardId}) {
    try {
      return ShareFormatMemory._cache?.getData(key: key(kind, cardId)) as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(ShareContentKind kind, ShareStyle style, {String? cardId}) async {
    try {
      await ShareFormatMemory._cache?.saveData(key: key(kind, cardId), value: style.id);
    } catch (_) {
    }
  }
}

class ShareSeriesLayout {
  const ShareSeriesLayout({
    required this.layout,
    required this.blocks,
    required this.room,
    this.used,
  });

  final ShareLayout layout;
  final List<ShareBlock> blocks;
  final Size room;

  final ShareStyle? used;

  ShareFormat get format => layout.format;
  int get count => layout.pages.length;
  bool get tooLong => layout.tooLong;
  double get pageHeight => layout.pageHeight;

  Future<T> capturePage<T>(
    BuildContext context,
    ShareStyle style,
    ShareContent content,
    int index,
    Future<T> Function() render,
  ) async {
    final release = await style.holdPage(content, layout.pages[index]);
    try {
      if (!context.mounted) throw const ShareSeriesStale();
      return await render();
    } finally {
      release();
    }
  }

  Widget page(ShareStyle asked, ShareContent content, int index) =>
      _page(used ?? asked, content, index);

  Widget _page(ShareStyle style, ShareContent content, int index) =>
      SharePageFrame(
        style: style,
        height: layout.pageHeight,
        child: Builder(
          builder: (context) => style.page(
            context,
            SharePageSpec(
              format: layout.format,
              height: layout.pageHeight,
              content: content,
              index: index,
              count: count,
            ),
            ShareTextColumn(
              style: style,
              content: content,
              page: layout.pages[index],
              blocks: blocks,
              sizes: layout.sizes,
            ),
          ),
        ),
      );
}

int shareSeriesLimit(ShareContent content) =>
    content is QuranShareContent ? quranSeriesLimit : 10;

const quranSeriesLimit = 2000;

Future<ShareSeriesLayout> measureShareSeries({
  required BuildContext context,
  required ShareStyle style,
  required ShareContent content,
  required ShareFormat format,
  int? maxPages,
  ShareBreath? breath,
  bool countOnly = false,
}) async {
  final series = await _measure(
    context: context,
    style: style,
    content: content,
    format: format,
    maxPages: maxPages,
    breath: breath,
    countOnly: countOnly,
  );
  if (!countOnly && !series.tooLong && context.mounted) {
    await (series.used ?? style).prepare(
      context,
      SharePageSpec(format: format, height: series.pageHeight, content: content, count: series.count),
    );
  }
  return series;
}

Future<ShareSeriesLayout> _measure({
  required BuildContext context,
  required ShareStyle style,
  required ShareContent content,
  required ShareFormat format,
  int? maxPages,
  ShareBreath? breath,
  bool countOnly = false,
}) async {
  final limit = maxPages ?? shareSeriesLimit(content);
  Size? room;
  List<ShareBlock>? blocks;
  final probe = SharePageFrame(
    style: style,
    height: format.height,
    child: Builder(
      builder: (context) {
        blocks = [
          for (var i = 0; i < content.texts.length; i++)
            style.block(context, format, content, i),
        ];
        return style.page(
          context,
          SharePageSpec(
            format: format,
            height: format.height,
            content: content,
            count: 2,
          ),
          ShareRoomProbe(onRoom: (size) => room = size),
        );
      },
    ),
  );
  await ShareImageCapture.layoutOffstage(
    context: context,
    child: probe,
    size: Size(ShareFormat.width, format.height),
  );
  final measured = room;
  final resolved = blocks;
  if (measured == null || resolved == null) {
    throw StateError('The share page could not be measured');
  }
  final result = content is QuranShareContent &&
          (content.range || style is MushafStyle)
      ? ShareSeriesLayout(
          layout: await paginateAyat(
            content, style, format, resolved, measured, limit, breath,
          ),
          blocks: resolved,
          room: measured,
        )
      : await paginateShareSeries(
          blocks: resolved,
          room: measured,
          format: format,
          maxPages: limit,
          breath: breath,
        );
  if (style is PrintStyle && style.reach == null) {
    Future<ShareSeriesLayout> as(PrintStyle other) async {
      if (!context.mounted) throw const ShareSeriesStale();
      final s = await _measure(
        context: context,
        style: other,
        content: content,
        format: format,
        maxPages: maxPages,
        breath: breath,
        countOnly: countOnly,
      );
      return ShareSeriesLayout(layout: s.layout, blocks: s.blocks, room: s.room, used: other);
    }

    var best = result;
    final less = result.count > 1 || result.tooLong ? style.closer(format, content) : null;
    if (less != null) {
      final other = await as(less);
      if (!other.tooLong && (result.tooLong || other.count < result.count)) best = other;
    }
    if (best.count == 1 && !best.tooLong) {
      for (final more in style.openers(format, content, tried: less != null)) {
        final other = await as(more);
        final sizes = best.layout.sizes;
        if (other.count == 1 && !other.tooLong && other.layout.sizes.indexed.every((e) => e.$2 >= sizes[e.$1])) return other;
      }
    }
    if (!identical(best, result)) return best;
  }
  if (countOnly || content is! CardShareContent || result.count != 1 || result.tooLong) return result;
  return ShareSeriesLayout(layout: result.layout, blocks: await evenShareBlocks(result, breath: breath), room: measured);
}

Future<ShareSeriesLayout> paginateShareSeries({
  required List<ShareBlock> blocks,
  required Size room,
  required ShareFormat format,
  int maxPages = 10,
  ShareBreath? breath,
}) async {
  final engine = SharePaginator(
    blocks: blocks,
    textWidth: room.width,
    maxPages: maxPages,
  );
  final layout = format.autoHeight
      ? await engine.layoutCard(format.height - room.height, breath: breath)
      : await engine.layout(format, room.height, breath: breath);
  return ShareSeriesLayout(layout: layout, blocks: blocks, room: room);
}

ShareBreath shareFrameBreath({Duration? budget, bool Function()? wanted}) {
  final watch = Stopwatch()..start();
  return () {
    if (watch.elapsed < (budget ?? pieceOfWork)) return null;
    return letFramesPass().then((_) {
      if (wanted?.call() == false) throw const ShareSeriesStale();
      watch.reset();
    });
  };
}

Future<List<ShareBlock>> evenShareBlocks(ShareSeriesLayout s, {double under = .4, ShareBreath? breath}) async => [
  for (final (i, b) in s.blocks.indexed) await _even(b, s.layout.sizes[i], s.room.width, under, breath),
];

final _pause = RegExp(r'[،؛,;:.…؟?!—﴾٠-٩]\s*$');

Future<ShareBlock> _even(ShareBlock b, double size, double room, double under, ShareBreath? breath) async {
  if (b.runs != null || b.endMark != null || b.textAlign != TextAlign.center && b.textAlign != TextAlign.start) return b;
  final wide = room - b.insetStart - b.insetEnd;
  final p = TextPainter(text: b.span(size, 0, b.text.length), locale: b.locale, textAlign: b.textAlign, textDirection: b.direction, textScaler: TextScaler.noScaling);
  try {
    return await _evened(b, p, wide, under, breath);
  } finally {
    p.dispose();
  }
}

Future<ShareBlock> _evened(ShareBlock b, TextPainter p, double wide, double under, ShareBreath? breath) async {
  List<double> at(double w) {
    p.layout(maxWidth: w);
    return [for (final l in p.computeLineMetrics()) l.width];
  }
  List<String> broken() {
    final all = p.text!.toPlainText(), out = <String>[];
    var o = 0;
    while (o < all.length) {
      final r = p.getLineBoundary(TextPosition(offset: o));
      if (r.end <= o) break;
      out.add(all.substring(o, r.end).trim());
      o = r.end + (r.end < all.length && all[r.end] == '\n' ? 1 : 0);
    }
    return out;
  }

  final lines = at(wide), most = lines.reduce((a, b) => a > b ? a : b);
  final left = lines.last < most * under;
  if (lines.length < 2 || !left && (lines.length > 2 || _pause.hasMatch(broken().first))) {
    return b;
  }
  final asSet = broken(), tall = p.height;
  var best = double.negativeInfinity, width = wide, w = most - .1;
  var first = lines.last >= most * .25 && b.text.trim().split(' ').last.length < asSet.last.length;
  if (first) w = wide;
  while (w > wide * .4) {
    if (breath?.call() case final pause?) await pause;
    final now = at(w);
    if (now.length > lines.length || p.height > tall + .01) break;
    final widest = now.reduce((a, b) => a > b ? a : b), rows = broken();
    if ((first || now.last >= widest * .5) && (left || _pause.hasMatch(rows.first))) {
      final score = [for (final r in rows.take(rows.length - 1)) if (_pause.hasMatch(r)) 1.0].length - [for (final r in rows.skip(1)) if (r.startsWith('—')) 1.0].length - (widest - now.last).abs() / widest * .4 - widest / wide * .1;
      if (score > best) {
        best = score;
        width = w;
      }
    }
    first = false;
    w = widest - .1;
  }
  if (best == double.negativeInfinity || width == wide) return b;
  final spare = wide - width, before = b.textAlign == TextAlign.center ? spare / 2 : 0.0;
  return ShareBlock(
    role: b.role, locale: b.locale, text: b.text, direction: b.direction, style: b.style, range: b.range,
    textAlign: b.textAlign, breakBeforeLastWord: b.breakBeforeLastWord, gapBefore: b.gapBefore,
    keepWithNext: b.keepWithNext, insetStart: b.insetStart + before, insetEnd: b.insetEnd + spare - before, noCutAt: b.noCutAt,
  );
}

@immutable
class ShareSeriesSaveResult {
  const ShareSeriesSaveResult(this.result, {this.saved = 0, this.total = 0});

  final ShareImageSaveResult result;
  final int saved;
  final int total;

  bool get partial => saved > 0 && saved < total;
}

class ShareSeries extends ChangeNotifier {
  ShareSeries({
    required this._context,
    required this.style,
    required ShareContent content,
    int? maxPages,
    this.pngWindow = 6,
  }) : _content = content,
       maxPages = maxPages ?? shareSeriesLimit(content);

  final BuildContext _context;
  final ShareStyle style;
  final int maxPages;

  final int pngWindow;

  @visibleForTesting
  static Future<Directory> Function()? debugDirectory;
  ShareContent _content;
  ShareContent get content => _content;

  int _generation = 0;
  bool _disposed = false;
  final _layouts = <ShareFormat, Future<ShareSeriesLayout>>{};
  final _ready = <ShareFormat, ShareSeriesLayout>{};
  final _counts = <ShareFormat, ShareSeriesLayout>{};
  final _failed = <ShareFormat>{};
  final _pngs = <(ShareFormat, int), Future<Uint8List>>{};
  final _rendered = <(ShareFormat, int)>{};

  final _savedPages = <(ShareFormat, int)>{};

  ShareSeriesLayout? layoutOf(ShareFormat format) => _ready[format];

  ShareSeriesLayout? countOf(ShareFormat format) =>
      _ready[format] ?? _counts[format];

  bool failed(ShareFormat format) => _failed.contains(format);

  int renderedCount(ShareFormat format) =>
      _rendered.where((r) => r.$1 == format).length;

  void update(ShareContent content) {
    if (content.cacheKey == _content.cacheKey) {
      _content = content;
      return;
    }
    _content = content;
    _generation++;
    _layouts.clear();
    _ready.clear();
    _counts.clear();
    _failed.clear();
    _pngs.clear();
    _rendered.clear();
    _savedPages.clear();
    _notify();
  }

  void keepPngsOf(ShareFormat format) {
    _pngs.removeWhere((key, _) => key.$1 != format);
    _rendered.removeWhere((key) => key.$1 != format);
  }

  void retry(ShareFormat format) {
    _failed.remove(format);
    _layouts.remove(format);
    _pngs.removeWhere((key, _) => key.$1 == format);
    _rendered.removeWhere((key) => key.$1 == format);
    _notify();
  }

  Future<ShareSeriesLayout> layout(
    ShareFormat format, {
    bool countOnly = false,
  }) {
    final cached = _layouts[format];
    if (cached != null) return cached;
    if (countOnly && _counts.containsKey(format)) {
      return Future.value(_counts[format]);
    }
    final generation = _generation;
    final future = measureShareSeries(
      context: _context,
      style: style,
      content: _content,
      format: format,
      maxPages: maxPages,
      breath: shareFrameBreath(
        wanted: () => generation == _generation && _context.mounted,
      ),
      countOnly: countOnly,
    );
    if (!countOnly) _layouts[format] = future;
    future.then<void>(
      (value) {
        if (generation != _generation) return;
        if (countOnly && _layouts.containsKey(format)) return;
        (countOnly ? _counts : _ready)[format] = value;
        if (!countOnly) _failed.remove(format);
        _notify();
      },
      onError: (Object _) {
        if (generation != _generation) return;
        if (countOnly && _layouts.containsKey(format)) return;
        _layouts.remove(format);
        _failed.add(format);
        _notify();
      },
    );
    return future;
  }

  Future<Uint8List> page(ShareFormat format, int index) async {
    final generation = _generation;
    final series = await layout(format);
    if (generation != _generation) throw const ShareSeriesStale();
    if (series.tooLong) throw const ShareSeriesTooLong();
    final key = (format, index);
    final cached = _pngs.remove(key);
    if (cached != null) {
      _pngs[key] = cached;
      return cached;
    }
    if (!_context.mounted) throw const ShareSeriesStale();
    final content = _content;
    final future = series.capturePage(
      _context,
      style,
      content,
      index,
      () => ShareImageCapture.capturePage(
        context: _context,
        page: series.page(style, content, index),
        size: Size(ShareFormat.width, series.pageHeight),
      ),
    );
    _pngs[key] = future;
    future.then<void>(
      (_) {
        if (generation != _generation) return;
        if (!_pngs.containsKey(key)) return;
        _rendered.add(key);
        _evict();
        _notify();
      },
      onError: (Object _) {
        if (generation == _generation) _pngs.remove(key);
      },
    );
    return future;
  }

  void _evict() {
    final done = _pngs.keys.where(_rendered.contains).toList();
    for (var i = 0; i < done.length - pngWindow; i++) {
      _pngs.remove(done[i]);
      _rendered.remove(done[i]);
    }
  }

  int get pngsInMemory => _rendered.length;

  Future<void> _each(
    ShareFormat format,
    Future<void> Function(int index, int count, Uint8List png) use, {
    bool Function()? cancelled,
    void Function(int done, int total)? onProgress,
    bool Function(int index)? skip,
  }) async {
    final generation = _generation;
    final series = await layout(format);
    if (generation != _generation) throw const ShareSeriesStale();
    if (series.tooLong) throw const ShareSeriesTooLong();
    for (var i = 0; i < series.count; i++) {
      if (cancelled?.call() ?? false) throw const ShareSeriesCancelled();
      onProgress?.call(i, series.count);
      if (generation != _generation) throw const ShareSeriesStale();
      if (skip?.call(i) ?? false) continue;
      final png = await page(format, i);
      if (generation != _generation) throw const ShareSeriesStale();
      if (cancelled?.call() ?? false) throw const ShareSeriesCancelled();
      await use(i, series.count, png);
      if (cancelled?.call() ?? false) throw const ShareSeriesCancelled();
    }
    if (generation != _generation) throw const ShareSeriesStale();
    onProgress?.call(series.count, series.count);
  }

  static bool _dropped = false;

  static Future<void> _dropOldPaper() async {
    if (_dropped) return;
    _dropped = true;
    try {
      final old = Directory('${(await getApplicationSupportDirectory()).path}/share_ebru');
      if (await old.exists()) await old.delete(recursive: true);
    } catch (_) {
    }
  }

  Future<List<String>> files(
    ShareFormat format, {
    required String fileName,
    bool Function()? cancelled,
    void Function(int done, int total)? onProgress,
  }) async {
    unawaited(_dropOldPaper());
    final base = await (debugDirectory ?? getTemporaryDirectory)();
    final folder = Directory('${base.path}/huda_share_series');
    await folder.create(recursive: true);
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 1));
      await for (final old in folder.list(followLinks: false)) {
        if (old is Directory && (await old.stat()).modified.isBefore(cutoff)) {
          await old.delete(recursive: true);
        }
      }
    } on FileSystemException {
    }
    final run = await folder.createTemp('share-');
    final paths = <String>[];
    try {
      await _each(format, (i, count, png) async {
        final name = fileNames(fileName, count)[i];
        final file = File('${run.path}/$name.png');
        await file.writeAsBytes(png, flush: true);
        paths.add(file.path);
      }, onProgress: onProgress, cancelled: cancelled);
      return paths;
    } catch (_) {
      try {
        await run.delete(recursive: true);
      } on FileSystemException {
      }
      rethrow;
    }
  }

  Future<List<Uint8List>> pages(
    ShareFormat format, {
    void Function(int done, int total)? onProgress,
  }) async {
    final out = <Uint8List>[];
    await _each(format, (_, _, png) async => out.add(png),
        onProgress: onProgress);
    return out;
  }

  static List<String> fileNames(String base, int count) => [
    for (var i = 0; i < count; i++)
      count == 1 ? base : '$base-${i + 1}of$count',
  ];

  Future<ShareSeriesSaveResult> save(
    ShareFormat format, {
    required String fileName,
    bool Function()? cancelled,
    void Function(int done, int total)? onProgress,
  }) async {
    final generation = _generation;
    var total = 0;
    ShareImageSaveResult? stopped;
    try {
      await _each(
        format,
        (i, count, png) async {
          total = count;
          if (stopped != null) return;
          final result = await ShareImageSaver.save(
            png,
            name: fileNames(fileName, count)[i],
          );
          if (generation != _generation) throw const ShareSeriesStale();
          if (result != ShareImageSaveResult.saved) {
            stopped = result;
            return;
          }
          _savedPages.add((format, i));
        },
        onProgress: onProgress,
        cancelled: cancelled,
        skip: (i) => stopped != null || _savedPages.contains((format, i)),
      );
    } on ShareSeriesStale {
      rethrow;
    } on ShareSeriesCancelled {
      rethrow;
    } on ShareSeriesTooLong {
      rethrow;
    } catch (_) {
      final saved = _savedPages.where((p) => p.$1 == format).length;
      return ShareSeriesSaveResult(
        ShareImageSaveResult.failed,
        saved: saved,
        total: total,
      );
    }
    if (generation != _generation) throw const ShareSeriesStale();
    total = layoutOf(format)?.count ?? total;
    if (stopped case final result?) {
      final saved = _savedPages.where((p) => p.$1 == format).length;
      return ShareSeriesSaveResult(
        saved == 0 ? result : ShareImageSaveResult.failed,
        saved: saved,
        total: total,
      );
    }
    _savedPages.removeWhere((p) => p.$1 == format);
    return ShareSeriesSaveResult(
      ShareImageSaveResult.saved,
      saved: total,
      total: total,
    );
  }

  int savedPagesOf(ShareFormat format) =>
      _savedPages.where((p) => p.$1 == format).length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}

class ShareSeriesStale implements Exception {
  const ShareSeriesStale();
}

class ShareSeriesTooLong implements Exception {
  const ShareSeriesTooLong();
}

class ShareSeriesCancelled implements Exception {
  const ShareSeriesCancelled();
}
