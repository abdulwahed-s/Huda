import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:huda/core/quran/quran_display.dart';

enum ShareFormat {
  story(height: 640, safeTop: storyTopPx / 3, safeBottom: storyBottomPx / 3),

  post(height: 450),

  square(height: 360),

  card(height: 720, minHeight: 360);

  const ShareFormat({
    required this.height,
    this.minHeight,
    this.safeTop = 0,
    this.safeBottom = 0,
  });

  final double height;

  final double? minHeight;

  final double safeTop;
  final double safeBottom;

  static const double width = 360;
  static const double pixelRatio = 3;

  static const double storyTopPx = 250;
  static const double storyBottomPx = 400;

  bool get autoHeight => minHeight != null;

  Size pixels([double? pageHeight]) =>
      Size(width * pixelRatio, (pageHeight ?? height) * pixelRatio);

  static ShareFormat? byName(String? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

enum ShareTextRole {
  sacred,

  arabicProse,

  latinProse,
}

@immutable
class SizeRange {
  const SizeRange(this.min, this.max);

  const SizeRange.fixed(double size) : min = size, max = size;

  final double min;
  final double max;

  double at(double t) => min + (max - min) * t;

  @override
  bool operator ==(Object other) =>
      other is SizeRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);
}

abstract final class ShareTypeScale {
  static SizeRange of(ShareFormat format, ShareTextRole role) =>
      SizeRange(min(role), _max[(format, role)]!);

  static double min(ShareTextRole role) => switch (role) {
    ShareTextRole.sacred => 20,
    ShareTextRole.arabicProse => 17,
    ShareTextRole.latinProse => 14,
  };

  static const _max = {
    (ShareFormat.story, ShareTextRole.sacred): 36.0,
    (ShareFormat.story, ShareTextRole.arabicProse): 22.0,
    (ShareFormat.story, ShareTextRole.latinProse): 19.0,
    (ShareFormat.post, ShareTextRole.sacred): 34.0,
    (ShareFormat.post, ShareTextRole.arabicProse): 21.0,
    (ShareFormat.post, ShareTextRole.latinProse): 18.0,
    (ShareFormat.square, ShareTextRole.sacred): 32.0,
    (ShareFormat.square, ShareTextRole.arabicProse): 20.0,
    (ShareFormat.square, ShareTextRole.latinProse): 17.0,
    (ShareFormat.card, ShareTextRole.sacred): 34.0,
    (ShareFormat.card, ShareTextRole.arabicProse): 21.0,
    (ShareFormat.card, ShareTextRole.latinProse): 18.0,
  };

  static const double cardReading = 0.25;
}

@immutable
class ShareRun {
  const ShareRun(this.text, [this.style]);

  final String text;
  final TextStyle? style;
}

class ShareBlock {
  ShareBlock({
    required this.role,
    Locale? locale,
    required String text,
    required this.direction,
    required this.style,
    required this.range,
    this.runs,
    this.textAlign = TextAlign.center,
    this.endMark,
    this.breakBeforeLastWord = false,
    this.gapBefore = 0,
    this.keepWithNext = false,
    this.insetStart = 0,
    this.insetEnd = 0,
    this.noCutAt = const {},
  }) : locale = role == ShareTextRole.sacred ? const Locale('ar') : locale,
       text = runs == null ? text : runs.map((r) => r.text).join();

  final ShareTextRole role;

  final Locale? locale;

  final String text;
  final TextDirection direction;

  final TextStyle Function(double size) style;
  final SizeRange range;

  final List<ShareRun>? runs;
  final TextAlign textAlign;

  final double Function(double size)? endMark;
  final bool breakBeforeLastWord;

  final double gapBefore;

  final bool keepWithNext;

  final double insetStart;
  final double insetEnd;

  final Set<int> noCutAt;

  bool get arabicScript => role != ShareTextRole.latinProse;

  InlineSpan span(
    double size,
    int start,
    int end, {
    bool withMark = false,
    Widget? mark,
  }) {
    final children = <InlineSpan>[];
    final runs = this.runs;
    final style = this.style(size);
    if (runs == null) {
      var value = text.substring(start, end);
      if (withMark && breakBeforeLastWord) {
        final at = value.trimRight().lastIndexOf(' ');
        if (at > 0) value = value.replaceRange(at, at + 1, '\n');
      }
      children.add(
        TextSpan(text: quranDisplay(shareImageText(value), style.fontFamily)),
      );
    } else {
      var at = 0;
      for (final run in runs) {
        final from = math.max(start, at);
        final to = math.min(end, at + run.text.length);
        if (from < to) {
          children.add(
            TextSpan(
              text: quranDisplay(
                shareImageText(text.substring(from, to)),
                run.style?.fontFamily ?? style.fontFamily,
              ),
              style: run.style,
            ),
          );
        }
        at += run.text.length;
        if (at >= end) break;
      }
    }
    if (withMark) {
      children
        ..add(const TextSpan(text: '\u00a0'))
        ..add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: mark ?? const SizedBox.shrink(),
          ),
        );
    }
    return TextSpan(style: style, children: children);
  }
}

String shareImageText(String text) => text.contains('-')
    ? text.replaceAllMapped(_articleHyphen, (m) => '${m.group(0)}\u2060')
    : text;

final _articleHyphen = RegExp(
  r'(?<![\p{L}\p{M}])(?:[Aa][Ll]|[Aa][nrstdz]|[Aa]sh|[Aa]th|[Aa]dh)-'
  "(?=[\\p{L}‘’ʿʾ'])",
  unicode: true,
);

abstract final class ShareTextSplitter {
  static const levels = 3;

  static final _arabicStrong = RegExp('[۝*﴾.؛!؟ۗۘ][)\\]»"”’﴾]*\\s+|\\n\\s*');
  static final _arabicClause = RegExp('[،,:ۚۖ][)\\]»"]*\\s+');
  static final _latinStrong = RegExp('[.!?؟][)\\]"”’\']*\\s+|\\n\\s*');
  static final _latinClause = RegExp('([,;:—–]|\\s-)[)\\]"”’]*\\s+');
  static final _space = RegExp(r'\s+');

  static List<String> segments(
    String text, {
    required bool arabic,
    required int level,
  }) {
    final pattern = switch (level) {
      0 => arabic ? _arabicStrong : _latinStrong,
      1 => arabic ? _arabicClause : _latinClause,
      _ => _space,
    };
    final out = <String>[];
    var start = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.end <= start || m.end >= text.length) continue;
      if (level >= 2 && arabic && m.start > 0) {
        final before = text.codeUnitAt(m.start - 1);
        if (before == 0x06D9 || before == 0x06DB) continue;
      }
      out.add(text.substring(start, m.end));
      start = m.end;
    }
    out.add(text.substring(start));
    return out.where((s) => s.isNotEmpty).toList();
  }
}

@immutable
class ShareChunk {
  const ShareChunk({
    required this.block,
    required this.start,
    required this.end,
    required this.text,
    required this.continued,
    required this.continues,
    required this.height,
    required this.gap,
    required this.level,
  });

  final int block;

  final int start;
  final int end;
  final String text;

  final bool continued;

  final bool continues;

  final double height;

  final double gap;

  final int level;
}

class SharePage {
  SharePage(this.chunks);
  final List<ShareChunk> chunks;

  double get textHeight => chunks.fold(0.0, (h, c) => h + c.gap + c.height);
}

class ShareLayout {
  const ShareLayout({
    required this.format,
    required this.t,
    required this.sizes,
    required this.pages,
    required this.pageHeight,
    required this.maxPages,
  });

  final ShareFormat format;

  final double t;

  final List<double> sizes;
  final List<SharePage> pages;

  final double pageHeight;

  final int maxPages;

  bool get tooLong => pages.isEmpty || pages.length > maxPages;

  Size get pixels => format.pixels(pageHeight);
}

typedef ShareBreath = FutureOr<void> Function();

class SharePaginator {
  SharePaginator({
    required this.blocks,
    required this.textWidth,
    this.maxPages = 10,
  });

  final List<ShareBlock> blocks;

  final double textWidth;

  final int maxPages;

  final _cache = <(int, double, int, int, bool), double>{};
  int measurements = 0;

  double measure(
    int block,
    double size,
    int start,
    int end, {
    bool last = false,
  }) {
    final b = blocks[block];
    final mark = last ? b.endMark?.call(size) : null;
    final key = (block, size, start, end, mark != null);
    final hit = _cache[key];
    if (hit != null) return hit;
    measurements++;
    final painter = TextPainter(
      text: b.span(size, start, end, withMark: mark != null),
      locale: b.locale,
      textAlign: b.textAlign,
      textDirection: b.direction,
      textScaler: TextScaler.noScaling,
    );
    if (mark != null) {
      painter.setPlaceholderDimensions([
        PlaceholderDimensions(
          size: Size.square(mark),
          alignment: PlaceholderAlignment.middle,
        ),
      ]);
    }
    painter.layout(maxWidth: _width(b));
    final h = painter.height;
    painter.dispose();
    return _cache[key] = h;
  }

  double _width(ShareBlock b) =>
      math.max(1, textWidth - b.insetStart - b.insetEnd);

  Future<ShareLayout> layout(
    ShareFormat format,
    double room, {
    double maxT = 1,
    ShareBreath? breath,
  }) async {
    final steps = [
      for (var i = 20; i >= 0; i--)
        if (i / 20 <= maxT + 1e-9) i / 20,
    ];
    final tried = <({double t, List<SharePage> pages})>[];
    for (final t in steps) {
      final pages = await _tryPages(t, room, breath: breath);
      if (pages != null) tried.add((t: t, pages: pages));
    }
    if (tried.isEmpty) {
      return ShareLayout(
        format: format,
        t: 0,
        sizes: _sizes(0),
        pages: const [],
        pageHeight: format.height,
        maxPages: maxPages,
      );
    }
    final fewest = tried.map((e) => e.pages.length).reduce(math.min);
    final byCount = tried.where((e) => e.pages.length == fewest);
    final leastSplit = byCount.map((e) => heroSplits(e.pages)).reduce(math.min);
    final best = byCount
        .where((e) => heroSplits(e.pages) == leastSplit)
        .reduce((a, b) => a.t >= b.t ? a : b);
    final balanced = await _tryPages(
      best.t,
      room,
      balance: true,
      breath: breath,
    );
    final pages =
        balanced != null &&
            balanced.length == best.pages.length &&
            heroSplits(balanced) <= heroSplits(best.pages) &&
            !weakerCuts(balanced, best.pages)
        ? balanced
        : best.pages;
    return ShareLayout(
      format: format,
      t: best.t,
      sizes: _sizes(best.t),
      pages: pages,
      pageHeight: format.height,
      maxPages: maxPages,
    );
  }

  static bool weakerCuts(List<SharePage> a, List<SharePage> b) {
    (int, int) weak(List<SharePage> pages) {
      var words = 0, clauses = 0;
      for (final c in pages.expand((p) => p.chunks)) {
        if (!c.continues) continue;
        if (c.level >= 2) words++;
        if (c.level == 1) clauses++;
      }
      return (words, clauses);
    }

    final (aw, ac) = weak(a);
    final (bw, bc) = weak(b);
    return aw > bw || (aw == bw && ac > bc);
  }

  int heroSplits(List<SharePage> pages) => pages
      .expand((p) => p.chunks)
      .where((c) => blocks[c.block].role == ShareTextRole.sacred && c.continues)
      .length;

  Future<ShareLayout> layoutCard(double chrome, {ShareBreath? breath}) async {
    const format = ShareFormat.card;
    final minHeight = format.minHeight!;
    final square = minHeight - chrome;
    final cap = format.height - chrome;
    final reading = (ShareTypeScale.cardReading * 20).round();
    for (var i = 20; i >= reading; i--) {
      final t = i / 20;
      final pages = await _tryPages(t, square, breath: breath);
      if (pages != null && pages.length == 1) {
        return _card(t, pages, minHeight);
      }
    }
    for (var i = reading; i >= 0; i--) {
      final t = i / 20;
      final pages = await _tryPages(t, cap, breath: breath);
      if (pages != null && pages.length == 1) {
        final h = chrome + pages.single.textHeight;
        return _card(t, pages, h.clamp(minHeight, format.height));
      }
    }
    final paged = await layout(
      format,
      cap,
      maxT: ShareTypeScale.cardReading,
      breath: breath,
    );
    if (paged.pages.isEmpty) return paged;
    final tallest = paged.pages
        .map((p) => chrome + p.textHeight)
        .reduce(math.max);
    return ShareLayout(
      format: format,
      t: paged.t,
      sizes: paged.sizes,
      pages: paged.pages,
      pageHeight: tallest.clamp(minHeight, format.height).ceilToDouble(),
      maxPages: maxPages,
    );
  }

  ShareLayout _card(double t, List<SharePage> pages, double height) =>
      ShareLayout(
        format: ShareFormat.card,
        t: t,
        sizes: _sizes(t),
        pages: pages,
        pageHeight: height.ceilToDouble(),
        maxPages: maxPages,
      );

  List<double> _sizes(double t) => [for (final b in blocks) _snap(b, t)];

  static double _snap(ShareBlock b, double t) =>
      (b.range.at(t) * 2).floorToDouble() / 2;

  double _line(ShareBlock b, double size) {
    final style = b.style(size);
    return (style.fontSize ?? size) * (style.height ?? 1.2);
  }

  Future<List<SharePage>?> _tryPages(
    double t,
    double room, {
    bool balance = false,
    ShareBreath? breath,
  }) async {
    try {
      return await _pages(t, room, balance: balance, breath: breath);
    } on StateError {
      return null;
    }
  }

  static int _skipSpace(String text, int at) {
    while (at < text.length && text.codeUnitAt(at) <= 32) {
      at++;
    }
    return at;
  }

  static int _trimEnd(String text, int start, int end) {
    while (end > start && text.codeUnitAt(end - 1) <= 32) {
      end--;
    }
    return end;
  }

  static const _thin = 0.4;

  Future<List<SharePage>> _pages(
    double t,
    double room, {
    bool balance = false,
    ShareBreath? breath,
  }) async {
    final sizes = _sizes(t);
    final pages = <SharePage>[SharePage([])];
    final used = <double>[0];
    void newPage() {
      pages.add(SharePage([]));
      used.add(0);
    }

    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final size = sizes[i];
      final text = b.text;
      var pos = _skipSpace(text, 0);
      final end = _trimEnd(text, pos, text.length);
      var continued = false;
      while (pos < end) {
        final turn = breath?.call();
        if (turn is Future) await turn;
        if (pages.length > maxPages + 1) return pages;
        final page = pages.last;
        final gap = page.chunks.isEmpty ? 0.0 : b.gapBefore;
        final avail = room - used.last - gap;
        final whole = measure(i, size, pos, end, last: true);
        if (whole <= avail) {
          if (b.keepWithNext &&
              !continued &&
              page.chunks.isNotEmpty &&
              i + 1 < blocks.length) {
            final next = blocks[i + 1];
            final nextWhole = measure(
              i + 1,
              sizes[i + 1],
              0,
              next.text.length,
              last: true,
            );
            final nextMin = math.min(nextWhole, 2 * _line(next, sizes[i + 1]));
            if (whole + next.gapBefore + nextMin > avail &&
                gap + whole + next.gapBefore + nextMin <= room) {
              newPage();
              continue;
            }
          }
          page.chunks.add(
            ShareChunk(
              block: i,
              start: pos,
              end: end,
              text: text.substring(pos, end),
              continued: continued,
              continues: false,
              height: whole,
              gap: gap,
              level: -1,
            ),
          );
          used.last += gap + whole;
          break;
        }
        if (b.role == ShareTextRole.sacred &&
            page.chunks.isNotEmpty &&
            whole <= room) {
          newPage();
          continue;
        }
        var fit = _fitPrefix(
          i,
          size,
          pos,
          end,
          avail,
          page.chunks.isEmpty,
          room,
        );
        if (balance && page.chunks.isEmpty && fit != null) {
          final n = (whole / room).ceil();
          final line = _line(b, size);
          final perPage = ((whole / line).round() / n).ceil();
          final even = math.min(avail, perPage * line + line / 4);
          if (even < fit.height) {
            final shared = _fitPrefix(i, size, pos, end, even, true, room);
            if (shared != null && shared.level <= fit.level) fit = shared;
          }
        }
        if (fit == null) {
          if (page.chunks.isEmpty) {
            throw StateError('A single word does not fit the page');
          }
          newPage();
          continue;
        }
        if (!continued &&
            page.chunks.isEmpty &&
            pages.length > 1 &&
            fit.height < room * _thin) {
          final before = pages[pages.length - 2];
          final beforeAvail = room - used[used.length - 2] - b.gapBefore;
          final there = beforeAvail <= 0
              ? null
              : _fitPrefix(i, size, pos, end, beforeAvail, true, room);
          if (there != null &&
              there.end >= fit.end &&
              there.level <= math.max(fit.level, 0)) {
            final cut = _trimEnd(text, pos, there.end);
            before.chunks.add(
              ShareChunk(
                block: i,
                start: pos,
                end: cut,
                text: text.substring(pos, cut),
                continued: false,
                continues: true,
                height: there.height,
                gap: b.gapBefore,
                level: there.level,
              ),
            );
            used[used.length - 2] += b.gapBefore + there.height;
            pos = _skipSpace(text, there.end);
            continued = true;
            continue;
          }
        }
        final cut = _trimEnd(text, pos, fit.end);
        page.chunks.add(
          ShareChunk(
            block: i,
            start: pos,
            end: cut,
            text: text.substring(pos, cut),
            continued: continued,
            continues: true,
            height: fit.height,
            gap: gap,
            level: fit.level,
          ),
        );
        used.last += gap + fit.height;
        pos = _skipSpace(text, fit.end);
        continued = true;
        newPage();
      }
    }
    if (pages.last.chunks.isEmpty && pages.length > 1) pages.removeLast();
    return pages;
  }

  List<int> _bounds(ShareBlock b, int start, int scopeEnd, int level) {
    final text = b.text;
    final segs = ShareTextSplitter.segments(
      text.substring(start, scopeEnd),
      arabic: b.arabicScript,
      level: level,
    );
    final bounds = <int>[];
    var at = start;
    for (final s in segs) {
      at += s.length;
      if (at < scopeEnd && b.noCutAt.contains(_trimEnd(text, start, at))) {
        continue;
      }
      bounds.add(at);
    }
    if (bounds.isEmpty || bounds.last != scopeEnd) bounds.add(scopeEnd);
    return bounds;
  }

  (int, double) _largest(
    int block,
    double size,
    int start,
    List<int> bounds,
    int hi,
    double avail,
  ) {
    final text = blocks[block].text;
    var lo = 0;
    var k = -1;
    var kHeight = 0.0;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final cut = _trimEnd(text, start, bounds[mid]);
      final h = measure(block, size, start, cut);
      if (h <= avail) {
        k = mid;
        kHeight = h;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return (k, kHeight);
  }

  ({int end, double height, int level})? _fitPrefix(
    int block,
    double size,
    int start,
    int end,
    double avail,
    bool emptyPage,
    double room,
  ) {
    final b = blocks[block];
    final text = b.text;
    var scopeEnd = end;
    for (var l = 0; l < ShareTextSplitter.levels; l++) {
      final bounds = _bounds(b, start, scopeEnd, l);
      final hi = bounds.length - (scopeEnd == end ? 2 : 1);
      final (k, kHeight) = _largest(block, size, start, bounds, hi, avail);
      if (k >= 0) {
        var result = (end: bounds[k], height: kHeight, level: l);
        if (emptyPage &&
            kHeight < avail * 0.5 &&
            k + 1 < bounds.length &&
            l + 1 < ShareTextSplitter.levels) {
          final next = bounds[k + 1];
          final from = _skipSpace(text, bounds[k]);
          final nextHeight = measure(
            block,
            size,
            from,
            _trimEnd(text, from, next),
          );
          if (nextHeight > room) {
            for (var m = l + 1; m < ShareTextSplitter.levels; m++) {
              final inner = _bounds(b, bounds[k], next, m);
              final (j, jHeight) = _largest(
                block,
                size,
                start,
                inner,
                inner.length - 2,
                avail,
              );
              if (j >= 0) {
                result = (end: inner[j], height: jHeight, level: m);
                break;
              }
            }
          }
        }
        return result;
      }
      if (!emptyPage) return null;
      if (bounds.isEmpty) return null;
      scopeEnd = bounds.first;
    }
    return null;
  }
}
