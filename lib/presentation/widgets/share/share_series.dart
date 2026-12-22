// A share image series: measure → paginate → render, per format, cached.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/presentation/widgets/share/share_image_capture.dart';
import 'package:huda/presentation/widgets/share/share_image_saver.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:path_provider/path_provider.dart';
import 'styles/mushaf_style.dart';
import 'styles/quran_layout.dart';

/// The last format used for each kind of content, in the app's
/// preferences.
abstract final class ShareFormatMemory {
  /// Post everywhere except the prayer calendar, whose day sheet saves
  /// best as one tall Card.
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
      // Not remembering a format is harmless; the next share starts at
      // the default.
    }
  }
}

/// Persist style, mood and any pattern as a single variant ID.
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
      // A missing preference just restores the default next time.
    }
  }
}

/// A content laid out in one format: its resolved blocks, the text room
/// the style leaves and the pages.
class ShareSeriesLayout {
  const ShareSeriesLayout({
    required this.layout,
    required this.blocks,
    required this.room,
    this.background,
  });

  final ShareLayout layout;
  final List<ShareBlock> blocks;
  final Size room;
  final MemoryImage? background;

  ShareFormat get format => layout.format;
  int get count => layout.pages.length;
  bool get tooLong => layout.tooLong;
  double get pageHeight => layout.pageHeight;

  // Keep the decoded frame live through overlay insertion and rasterization,
  // even when the image cache evicted a previously measured page.
  Future<Uint8List> capture(
    BuildContext context,
    Future<Uint8List> Function() render,
  ) async {
    final image = background;
    if (image == null) return render();
    final stream = image.resolve(createLocalImageConfiguration(context));
    final ready = Completer<void>();
    final listener = ImageStreamListener((frame, _) {
      frame.dispose();
      if (!ready.isCompleted) ready.complete();
    }, onError: (error, stack) {
      if (!ready.isCompleted) ready.completeError(error, stack);
    });
    stream.addListener(listener);
    try {
      await ready.future;
      if (!context.mounted) throw const ShareSeriesStale();
      return await render();
    } finally {
      stream.removeListener(listener);
    }
  }

  /// Captures page [index] with what it paints from held (decoded print
  /// pages) for exactly as long as the capture takes.
  Future<Uint8List> capturePage(
    BuildContext context,
    ShareStyle style,
    ShareContent content,
    int index,
    Future<Uint8List> Function() render,
  ) async {
    final release = await style.holdPage(content, layout.pages[index]);
    try {
      if (!context.mounted) throw const ShareSeriesStale();
      return await capture(context, render);
    } finally {
      release();
    }
  }

  /// One page, exactly `360 × pageHeight` logical.
  Widget page(ShareStyle style, ShareContent content, int index) =>
      SharePageFrame(
        style: style,
        height: layout.pageHeight,
        child: Builder(
          builder: (context) => DecoratedBox(
            decoration: BoxDecoration(
              image: background == null
                  ? null
                  : DecorationImage(image: background!, fit: BoxFit.fill),
            ),
            child: style.page(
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
        ),
      );
}

/// How many images a series may have. A Quran range (up to a whole surah,
/// owner decision 7) splits into as many as it needs; the bound only stops
/// a runaway. Everything else keeps the owner's 10.
int shareSeriesLimit(ShareContent content) =>
    content is QuranShareContent ? quranSeriesLimit : 10;

/// A runaway guard for Quran series: Al-Baqarah with its translation in
/// the Story format is a few hundred images.
const quranSeriesLimit = 2000;

/// Resolves [content]'s blocks in [style], measures the style's text room
/// in [format] (one off-screen layout in [context]'s themes) and paginates.
Future<ShareSeriesLayout> measureShareSeries({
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
        // A series' chrome (the page mark) is always reserved.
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
  if (countOnly || result.tooLong) return result;
  final art = style.background(format, result.pageHeight);
  if (art == null) return result;
  var image = await art;
  for (var attempt = 0; ; attempt++) {
    if (!context.mounted) throw const ShareSeriesStale();
    Object? failure;
    StackTrace? trace;
    await precacheImage(image, context, onError: (error, stack) {
      failure = error;
      trace = stack;
    });
    if (failure == null) break;
    await image.evict();
    await style.invalidateBackground(format, result.pageHeight);
    if (attempt == 1) {
      Error.throwWithStackTrace(failure!, trace ?? StackTrace.current);
    }
    if (!context.mounted) throw const ShareSeriesStale();
    image = await style.background(format, result.pageHeight, retry: true)!;
  }
  return ShareSeriesLayout(
    layout: result.layout,
    blocks: resolved,
    room: measured,
    background: image,
  );
}

/// Paginates resolved [blocks] in a measured [room].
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

/// A [ShareBreath] that gives frames a turn every [budget] of work, so a
/// long search never janks the sheet.
ShareBreath shareFrameBreath([
  Duration budget = const Duration(milliseconds: 6),
]) {
  final watch = Stopwatch()..start();
  // Synchronous (no future, no microtask) while the budget lasts, so the
  // engine can call it after every step for free.
  return () {
    if (watch.elapsed < budget) return null;
    return Future<void>.delayed(Duration.zero).then((_) => watch.reset());
  };
}

/// The result of saving a series: one honest answer for all its pages.
@immutable
class ShareSeriesSaveResult {
  const ShareSeriesSaveResult(this.result, {this.saved = 0, this.total = 0});

  final ShareImageSaveResult result;
  final int saved;
  final int total;

  /// Some pages were saved and some weren't.
  bool get partial => saved > 0 && saved < total;
}

/// Measures, paginates and renders one content in one style, per format.
/// Caches every layout and the last few PNGs, drops them when the content
/// changes, and renders one page per frame.
///
/// Memory stays bounded for any number of pages (a whole surah is a few
/// hundred images): at most [pngWindow] rendered pages stay in memory, the
/// least recently used go first, and sharing and saving stream the pages
/// (rendered one at a time, written to a file or saved, then dropped).
class ShareSeries extends ChangeNotifier {
  ShareSeries({
    required BuildContext context,
    required this.style,
    required ShareContent content,
    int? maxPages,
    this.pngWindow = 6,
  }) : _context = context,
       _content = content,
       maxPages = maxPages ?? shareSeriesLimit(content);

  final BuildContext _context;
  final ShareStyle style;
  final int maxPages;

  /// Rendered pages kept in memory (about 1 MB each).
  final int pngWindow;

  /// For tests: where shared pages are written (else the temp folder).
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

  /// Pages already saved by a save that stopped part-way, so "Try again"
  /// saves only the rest (cleared when a save completes, or the content
  /// changes).
  final _savedPages = <(ShareFormat, int)>{};

  /// The finished layout of [format], if it is ready.
  ShareSeriesLayout? layoutOf(ShareFormat format) => _ready[format];

  ShareSeriesLayout? countOf(ShareFormat format) =>
      _ready[format] ?? _counts[format];

  /// Measuring or paginating [format] failed.
  bool failed(ShareFormat format) => _failed.contains(format);

  /// How many pages of [format] are rendered.
  int renderedCount(ShareFormat format) =>
      _rendered.where((r) => r.$1 == format).length;

  /// Replaces the content; drops every cache when it really changed.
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

  /// Drops the rendered PNGs of every format but [format] (about 1 MB a
  /// page); their layouts stay, so the picker keeps its counts.
  void keepPngsOf(ShareFormat format) {
    _pngs.removeWhere((key, _) => key.$1 != format);
    _rendered.removeWhere((key) => key.$1 != format);
  }

  /// Forgets a failure so the next call tries again.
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
      breath: shareFrameBreath(),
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

  /// The PNG of one page.
  Future<Uint8List> page(ShareFormat format, int index) async {
    final generation = _generation;
    final series = await layout(format);
    if (generation != _generation) throw const ShareSeriesStale();
    if (series.tooLong) throw const ShareSeriesTooLong();
    final key = (format, index);
    final cached = _pngs.remove(key);
    if (cached != null) {
      _pngs[key] = cached; // most recently used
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

  /// Drops the least recently used rendered pages beyond [pngWindow]
  /// (never one still rendering).
  void _evict() {
    final done = _pngs.keys.where(_rendered.contains).toList();
    for (var i = 0; i < done.length - pngWindow; i++) {
      _pngs.remove(done[i]);
      _rendered.remove(done[i]);
    }
  }

  /// Rendered pages in memory now (for tests and budgets).
  int get pngsInMemory => _rendered.length;

  /// Every page of [format] in order, rendered one per frame and handed
  /// to [use] one at a time, so no more than [pngWindow] are ever held.
  Future<void> _each(
    ShareFormat format,
    Future<void> Function(int index, int count, Uint8List png) use, {
    bool Function()? cancelled,
    void Function(int done, int total)? onProgress,
    bool Function(int index)? skip,
  }) async {
    // One generation throughout: a content change mid-way is stale, never
    // a mix of old and new pages.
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

  /// Every page of [format] written to a file, ready to share: rendered one
  /// at a time, so a series of hundreds never sits in memory. The files of
  /// recent shares may still be in use by the receiving app.
  Future<List<String>> files(
    ShareFormat format, {
    required String fileName,
    bool Function()? cancelled,
    void Function(int done, int total)? onProgress,
  }) async {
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
      // Cleanup is best effort. Each export has its own directory.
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
        // A later sweep can retry cleanup.
      }
      rethrow;
    }
  }

  /// Every page of [format] as bytes. Holds the whole series in memory, so
  /// only for short series (copying one page, tests).
  Future<List<Uint8List>> pages(
    ShareFormat format, {
    void Function(int done, int total)? onProgress,
  }) async {
    final out = <Uint8List>[];
    await _each(format, (_, _, png) async => out.add(png),
        onProgress: onProgress);
    return out;
  }

  /// File names for a series: `base.png`, or `base-1of3.png` and so on.
  static List<String> fileNames(String base, int count) => [
    for (var i = 0; i < count; i++)
      count == 1 ? base : '$base-${i + 1}of$count',
  ];

  /// Saves every page of [format] through [ShareImageSaver], one result
  /// for the series. After a save that stopped part-way, only the pages
  /// that weren't saved are tried again.
  ///
  /// Throws [ShareSeriesStale] when the content changed meanwhile, and
  /// [ShareSeriesTooLong] when the format can't take it as images.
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
        // After a save that stopped part-way, only the rest is rendered.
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

  /// Pages of [format] a part-way save already wrote.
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

/// The content changed (or the sheet closed) while rendering.
class ShareSeriesStale implements Exception {
  const ShareSeriesStale();
}

/// The content is too long for images in this format.
class ShareSeriesTooLong implements Exception {
  const ShareSeriesTooLong();
}

class ShareSeriesCancelled implements Exception {
  const ShareSeriesCancelled();
}
