// Share formats and the pagination engine.
//
// Pure layout code: every height comes from a real TextPainter layout of
// the exact TextStyle the page paints, never from character counts. It
// knows nothing about themes, widgets on the page or platforms, so it is
// unit-tested on its own (local/test/lib/presentation/widgets/share/).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:huda/core/quran/quran_display.dart';

// ------------------------------------------------------------------ formats

/// An export format. Sizes are logical; [pixelRatio] turns them into exact
/// output pixels (360 × 3 = 1080).
enum ShareFormat {
  /// 1080×1920. Text stays out of the top 250 px and the bottom 400 px,
  /// which Instagram and WhatsApp cover (see `ld/work/…-sharing/`).
  story(height: 640, safeTop: storyTopPx / 3, safeBottom: storyBottomPx / 3),

  /// 1080×1350.
  post(height: 450),

  /// 1080×1080.
  square(height: 360),

  /// Auto height for saving: 1080×1080 up to the 1:2 cap (1080×2160). Past
  /// the cap it paginates into a series that shares one height.
  card(height: 720, minHeight: 360);

  const ShareFormat({
    required this.height,
    this.minHeight,
    this.safeTop = 0,
    this.safeBottom = 0,
  });

  /// The fixed logical height, or for [card] the cap.
  final double height;

  /// Only [card]: the auto height never goes below this (a square).
  final double? minHeight;

  /// Logical insets that text stays clear of (the Story overlay zones).
  final double safeTop;
  final double safeBottom;

  static const double width = 360;
  static const double pixelRatio = 3;

  /// Story overlay zones in output pixels: Instagram's and WhatsApp's
  /// progress bar and name at the top, the reply bar and caption at the
  /// bottom.
  static const double storyTopPx = 250;
  static const double storyBottomPx = 400;

  bool get autoHeight => minHeight != null;

  /// Output pixels for a page of logical [pageHeight].
  Size pixels([double? pageHeight]) =>
      Size(width * pixelRatio, (pageHeight ?? height) * pixelRatio);

  static ShareFormat? byName(String? name) {
    for (final f in values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

// ------------------------------------------------------------ text roles

/// What a block of text is, which sets its minimum size and how it splits.
enum ShareTextRole {
  /// Ayah or dhikr: the hero. Never below its minimum; kept whole when a
  /// page can hold it.
  sacred,

  /// Prose in Arabic script: tafsir, an Arabic or Urdu translation.
  arabicProse,

  /// Prose in Latin (or another left-to-right) script.
  latinProse,
}

/// Minimum and maximum font sizes (logical px at 360 wide) for one block.
@immutable
class SizeRange {
  const SizeRange(this.min, this.max);

  /// A size that never scales (labels, headings).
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

/// The type ranges. Minimums are the owner's reading floors, the same in
/// every format: every format is 1080 px wide and fills a phone's width, so
/// a floor that reads well in one reads the same in all. Formats differ
/// only in how large short text may grow.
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

  /// The Card format's comfortable reading size, used while the card can
  /// still grow (it shrinks toward the minimum only at the 1:2 cap).
  static const double cardReading = 0.25;
}

/// A styled stretch of a block's text (bold, a narrator's name…). The
/// style is merged over the block's own style.
@immutable
class ShareRun {
  const ShareRun(this.text, [this.style]);

  final String text;
  final TextStyle? style;
}

/// One block of content in reading order, with everything the engine needs
/// to measure it exactly as the page paints it.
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

  // Hafs uses different joining lookups for Urdu. Measure and paint Arabic
  // originals in Arabic, without changing the locale of the translation.
  final Locale? locale;

  /// The plain text (the runs joined, when there are runs).
  final String text;
  final TextDirection direction;

  /// The fully resolved style at a font size (the one the page paints).
  final TextStyle Function(double size) style;
  final SizeRange range;

  /// Optional styled runs; their texts join to [text].
  final List<ShareRun>? runs;
  final TextAlign textAlign;

  /// The side of a square mark painted inline after the block's last word
  /// (the ayah-end rosette), as a function of the font size.
  final double Function(double size)? endMark;
  final bool breakBeforeLastWord;

  /// Space above the block when another block precedes it on the page
  /// (the style paints its divider inside it).
  final double gapBefore;

  /// Never end a page on this block alone (a heading or a label).
  final bool keepWithNext;

  /// Horizontal room the block gives up (a list marker, a narrower
  /// question column).
  final double insetStart;
  final double insetEnd;

  /// Offsets in [text] where a page may not end (after a bold lead such as
  /// "3. Understand what you say.", which keeps with its sentence).
  final Set<int> noCutAt;

  bool get arabicScript => role != ShareTextRole.latinProse;

  /// The span for `text[start, end)` at [size], with [mark] (or an empty
  /// placeholder when measuring) after the last word.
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

/// Text as the image paints it: an Arabic article joined to its name by a
/// hyphen ("al-Bukhari", "Ar-Ra‘d", "ash-Shams") never breaks across lines.
/// A word joiner (U+2060, invisible) follows the hyphen; offsets into the
/// block's text are unaffected because only painted spans carry it.
String shareImageText(String text) => text.contains('-')
    ? text.replaceAllMapped(_articleHyphen, (m) => '${m.group(0)}\u2060')
    : text;

final _articleHyphen = RegExp(
  r'(?<![\p{L}\p{M}])(?:[Aa][Ll]|[Aa][nrstdz]|[Aa]sh|[Aa]th|[Aa]dh)-'
  "(?=[\\p{L}‘’ʿʾ'])",
  unicode: true,
);

// ------------------------------------------------------------ boundaries

/// Split points, strongest first. Each level returns segments whose
/// concatenation is exactly the input, so nothing is ever lost or
/// reordered, and a split never falls inside a word.
abstract final class ShareTextSplitter {
  static const levels = 3;

  // Arabic: ayah ends (۝, the "*" Hisn al-Muslim uses between ayat, ﴾),
  // full stops (. ؛ ! ؟), the Quran's stop marks where a stop is preferred
  // or required (ۗ qala, ۘ lazim), and line breaks.
  static final _arabicStrong = RegExp('[۝*﴾.؛!؟ۗۘ][)\\]»"”’﴾]*\\s+|\\n\\s*');
  // Arabic clauses: commas, colons and the permitted stops ۚ (jim) and
  // ۖ (sala). Never ۙ (la: do not stop) or ۛ (the paired dots).
  static final _arabicClause = RegExp('[،,:ۚۖ][)\\]»"]*\\s+');
  // Latin sentence ends, with trailing quotes or brackets, and line breaks.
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
      // A word cut never follows ۙ (do not stop) or ۛ (paired dots).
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

// ------------------------------------------------------------ layout result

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

  /// Index into the input blocks.
  final int block;

  /// The chunk is `blocks[block].text.substring(start, end)`.
  final int start;
  final int end;
  final String text;

  /// The block started on an earlier page.
  final bool continued;

  /// The block goes on to the next page.
  final bool continues;

  /// The measured text height.
  final double height;

  /// The space above it on its page (0 for a page's first chunk).
  final double gap;

  /// The boundary level this chunk ends on when it [continues]
  /// (0 sentence or ayah, 1 clause, 2 word).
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

  /// Where between the minimum (0) and maximum (1) sizes the text sits.
  final double t;

  /// Font size per block.
  final List<double> sizes;
  final List<SharePage> pages;

  /// The logical page height (fixed formats: the format height; Card: the
  /// auto height, the same for every page of a series).
  final double pageHeight;

  /// The series limit this layout was made under.
  final int maxPages;

  /// More pages than a series may have (or a word wider than the page):
  /// the format can't take this content as images.
  bool get tooLong => pages.isEmpty || pages.length > maxPages;

  Size get pixels => format.pixels(pageHeight);
}

// --------------------------------------------------------------- engine

/// Called after every engine step. Returning a future (a frame's turn)
/// pauses the work; returning null continues synchronously.
typedef ShareBreath = FutureOr<void> Function();

class SharePaginator {
  SharePaginator({
    required this.blocks,
    required this.textWidth,
    this.maxPages = 10,
  });

  final List<ShareBlock> blocks;

  /// The text column's width (logical).
  final double textWidth;

  /// Owner decision: at most 10 images in a series.
  final int maxPages;

  final _cache = <(int, double, int, int, bool), double>{};
  int measurements = 0;

  /// The painted height of `blocks[block].text[start, end)` at [size].
  /// [last] adds the block's end mark (only its final chunk carries it).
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

  /// Lays out the blocks for a fixed [room] (text height per page).
  ///
  /// The choice, in order:
  /// 1. the fewest pages;
  /// 2. the fewest splits of the hero (ayah or dhikr), so it stays whole
  ///    whenever some size at or above the minimum allows it;
  /// 3. the largest sizes that still meet 1 and 2.
  /// Split blocks are then balanced (see [_pages]) when that costs no page,
  /// no hero split and no weaker cut.
  ///
  /// [breath] is called often during the work; when it returns a future
  /// the engine waits for it (a frame's turn), so no single step holds the
  /// frame for long.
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

  /// Whether [a] cuts at weaker boundaries than [b]: more word cuts, or as
  /// many word cuts and more clause cuts.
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

  /// How many extra pages the hero (sacred) blocks spill onto.
  int heroSplits(List<SharePage> pages) => pages
      .expand((p) => p.chunks)
      .where((c) => blocks[c.block].role == ShareTextRole.sacred && c.continues)
      .length;

  /// The Card format: auto height between a square and the 1:2 cap.
  /// [chrome] is the page's height minus its text room.
  Future<ShareLayout> layoutCard(double chrome, {ShareBreath? breath}) async {
    const format = ShareFormat.card;
    final minHeight = format.minHeight!;
    final square = minHeight - chrome;
    final cap = format.height - chrome;
    final reading = (ShareTypeScale.cardReading * 20).round();
    // 1. A square, as large as it fits.
    for (var i = 20; i >= reading; i--) {
      final t = i / 20;
      final pages = await _tryPages(t, square, breath: breath);
      if (pages != null && pages.length == 1) {
        return _card(t, pages, minHeight);
      }
    }
    // 2. Grow at the reading size, then shrink toward the minimum, up to
    //    the cap.
    for (var i = reading; i >= 0; i--) {
      final t = i / 20;
      final pages = await _tryPages(t, cap, breath: breath);
      if (pages != null && pages.length == 1) {
        final h = chrome + pages.single.textHeight;
        return _card(t, pages, h.clamp(minHeight, format.height));
      }
    }
    // 3. Paginate at the cap, at no more than the reading size (growing
    //    the type would only make every page of the series taller). The
    //    series shares one height, the tallest page's natural height, so
    //    the images match without dead space; shorter pages centre their
    //    text.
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

  /// A short first piece: under this share of a page, a block's opening
  /// chunk tries to fill its page or join the page before.
  static const _thin = 0.4;

  /// Greedy placement in reading order.
  ///
  /// With [balance], a block that has to spread over n fresh pages is cut
  /// against an even share in whole lines, so its chunks come out balanced
  /// instead of full, full, stub; a balanced cut is used only when it is as
  /// strong as the greedy cut for that page. A block that starts part-way
  /// down a page fills that page first.
  ///
  /// A thin opening chunk of a block that starts on a fresh page joins the
  /// previous page when it fits there, so it never takes a page alone when
  /// it could share one.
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
        if (pages.length > maxPages + 1) return pages; // runaway guard
        final page = pages.last;
        final gap = page.chunks.isEmpty ? 0.0 : b.gapBefore;
        final avail = room - used.last - gap;
        final whole = measure(i, size, pos, end, last: true);
        if (whole <= avail) {
          // A heading or label never ends a page on its own.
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
        // The hero stays whole when a fresh page can hold it.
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
          // An even share in whole lines, recomputed on every page from
          // what is left (10 lines over 3 pages: 4, 3, 3).
          final perPage = ((whole / line).round() / n).ceil();
          final even = math.min(avail, perPage * line + line / 4);
          if (even < fit.height) {
            final shared = _fitPrefix(i, size, pos, end, even, true, room);
            // Never trade a stronger boundary for an even page.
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
        // A thin opening chunk on a fresh page joins the page before when
        // the same cut (or a longer one at as strong a boundary) fits there.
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

  /// The boundaries of `text[start, scopeEnd)` at [level], as offsets after
  /// each segment, without the ones the block forbids.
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

  /// The largest k with `text[start, bounds[k])` fitting [avail] among
  /// `bounds[0..hi]`, or -1.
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

  /// The longest prefix of `text[start, end)` that fits [avail], cut at the
  /// strongest boundary available. On a page that already holds text, only
  /// sentence (or ayah) boundaries are used: starting a new page beats a
  /// weak cut. On an empty page, a thin strong cut followed by a segment
  /// taller than a whole page ([room]) cuts into that segment instead, so
  /// the page fills (the segment has to be cut somewhere anyway).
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
      // The prefix is always strictly shorter than the block's rest, so its
      // last chunk (which carries the end mark) is never placed as a
      // continuation.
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
            // Fill the page from inside the oversized next segment.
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
      // Nothing fits at this level on an empty page: refine the first
      // segment at the next level.
      if (bounds.isEmpty) return null;
      scopeEnd = bounds.first;
    }
    return null;
  }
}
