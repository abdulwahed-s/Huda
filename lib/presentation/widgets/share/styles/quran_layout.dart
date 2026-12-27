import 'dart:math';
import 'package:flutter/widgets.dart';
import '../share_style.dart';
import '../share_pagination.dart';
import 'mushaf_crop.dart';
import 'mushaf_style.dart';

/// A printed row can contain parts of several ayat. Keep their relative
/// horizontal positions; move only the row as a unit.
class MushafLines {
  MushafLines(List<PrintedRun> runs, int pitch) {
    for (final run in runs) {
      if (rows.isEmpty ||
          rows.last.first.page != run.page ||
          rows.last.first.segment.line != run.segment.line) {
        rows.add([]);
      }
      rows.last.add(run);
    }
    double low(List<PrintedRun> r) => r.map((e) => e.offset).reduce(min);
    double high(List<PrintedRun> r) =>
        r.map((e) => e.offset + e.ink.height).reduce(max);
    start = low(rows.first);
    end = high(rows.last);
    scale = min(
      1.58,
      918 / rows.map((r) => r.first.ink.right - r.last.ink.left).reduce(max),
    );
    spacing = pitch.toDouble();
    minPitch = .9 * pitch;
    for (int i = 1; i < rows.length; i++) {
      minPitch = max(minPitch, high(rows[i - 1]) - low(rows[i]) + 2);
    }
    minPitch = min(spacing, minPitch);
  }
  final rows = <List<PrintedRun>>[];
  late final double start, end;
  late double scale, spacing, minPitch;
  double get height => (spacing * (rows.length - 1) + end - start) * scale / 3;
  bool fit(double room) {
    if (scale < .72) return false;
    if (height <= room) return true;
    if (rows.length > 1) {
      spacing = ((room * 3 / scale - end + start) / (rows.length - 1)).clamp(
        minPitch,
        spacing,
      );
    }
    if (height > room && room > 0) scale *= room / height;
    return scale >= .72 && height <= room + .001;
  }
}

class AyahPage extends SharePage {
  AyahPage(super.chunks, this.first, this.last, this.lines);
  final int first, last;
  final MushafLines? lines;
  @override
  double get textHeight => super.textHeight + (lines?.height ?? 0);
}

/// Content is ordered as Arabic ayat, then their numbered translations.
/// Fill a leaf with whole pairs, placing Arabic before meaning on each
/// leaf. A single long pair may use separate Arabic and translation leaves.
Future<ShareLayout> paginateAyat(
  QuranShareContent c,
  ShareStyle style,
  ShareFormat format,
  List<ShareBlock> blocks,
  Size room,
  int maxPages,
  ShareBreath? breath,
) async {
  final crops = c.crops;
  final printed = style is MushafStyle;
  final runs = printed
      ? await crops!.select(c.surah, c.ayah, c.last, style.mood)
      : <PrintedRun>[];
  final engine = SharePaginator(blocks: blocks, textWidth: room.width);
  final sizes = [
    for (final b in blocks)
      switch (b.role) {
        ShareTextRole.sacred => 20.0,
        ShareTextRole.arabicProse => 17.0,
        ShareTextRole.latinProse =>
          printed ? (runs.length <= 2 && !c.range ? 18.0 : 15.0) : 14.5,
      },
  ];
  // Flutter can break before a placeholder even after NBSP. Resolve the
  // break here, once per verse, before measuring the actual page chunks.
  if (!printed) {
    for (var i = 0; i < c.length; i++) {
      final b = blocks[i];
      final side = b.endMark?.call(sizes[i]);
      if (side == null) continue;
      final painter =
          TextPainter(
              text: b.span(sizes[i], 0, b.text.length, withMark: true),
              locale: b.locale,
              textDirection: b.direction,
              textAlign: b.textAlign,
            )
            ..setPlaceholderDimensions([
              PlaceholderDimensions(
                size: Size.square(side),
                alignment: PlaceholderAlignment.middle,
              ),
            ])
            ..layout(maxWidth: room.width);
      final mark = painter.inlinePlaceholderBoxes!.single.toRect();
      final end = b.text.trimRight().length;
      final word = painter.getBoxesForSelection(
        TextSelection(
          baseOffset: b.text.trimRight().lastIndexOf(' ') + 1,
          extentOffset: end,
        ),
      );
      painter.dispose();
      if (word.isNotEmpty && word.last.bottom <= mark.top) {
        blocks[i] = ShareBlock(
          role: b.role,
          text: b.text,
          direction: b.direction,
          style: b.style,
          range: b.range,
          endMark: b.endMark,
          textAlign: b.textAlign,
          breakBeforeLastWord: true,
        );
      }
    }
  }
  final translated =
      c.texts.length > c.length &&
      c.texts[c.length].kind == ShareTextKind.translation;
  final pages = <AyahPage>[];
  final short = printed && !c.range &&
      runs.map((r) => (r.page, r.segment.line)).toSet().length <= 2;
  AyahPage? leaf(int a, int b, {bool ink = true, bool meaning = true}) {
    final parts = <ShareChunk>[];
    double used = 0;
    void add(int i, double gap) {
      final text = blocks[i].text;
      final h = engine.measure(i, sizes[i], 0, text.length, last: true);
      parts.add(
        ShareChunk(
          block: i,
          start: 0,
          end: text.length,
          text: text,
          continued: false,
          continues: false,
          height: h,
          gap: gap,
          level: -1,
        ),
      );
      used += gap + h;
    }

    MushafLines? lines;
    if (ink) {
      if (printed) {
        final selection = runs
            .where(
              (r) =>
                  r.segment.ayah >= c.ayah + a && r.segment.ayah <= c.ayah + b,
            )
            .toList();
        lines = MushafLines(selection, crops!.pitch(selection.first.page));
      } else {
        for (int i = a; i <= b; i++) {
          add(i, i == a ? 0 : 6);
        }
      }
    }
    if (meaning && translated) {
      for (int i = a; i <= b; i++) {
        add(
          c.length + i,
          i != a
              ? 1
              : !ink
              ? 0
              : short && format != ShareFormat.story
              ? 38
              : 27,
        );
      }
    }
    final available = printed && format != ShareFormat.story
        ? format.height - style.chrome(short && ink && format != ShareFormat.square)
        : room.height;
    if (used > available || lines != null && !lines.fit(available - used)) {
      return null;
    }
    return AyahPage(parts, c.ayah + a, c.ayah + b, lines);
  }

  /// One text block too long for a page of its own, split over pages at
  /// sentence, clause or word breaks (as a single shared ayah is), at no
  /// more than the range's size.
  Future<List<AyahPage>?> split(int i, int ayah) async {
    final b = blocks[i];
    var maxT = 0.0;
    for (var k = 20; k >= 0; k--) {
      if (b.range.at(k / 20) <= sizes[i] + 1e-9) {
        maxT = k / 20;
        break;
      }
    }
    final textRoom = style is MushafStyle && format != ShareFormat.story
        ? format.height - style.chrome(false)
        : room.height;
    final prose = await SharePaginator(
      blocks: [b],
      textWidth: room.width,
      maxPages: maxPages,
    ).layout(format, textRoom, maxT: maxT, breath: breath);
    if (prose.tooLong) return null;
    sizes[i] = prose.sizes.first;
    return [
      for (final p in prose.pages)
        AyahPage(
          [
            for (final part in p.chunks)
              ShareChunk(
                block: i,
                start: part.start,
                end: part.end,
                text: part.text,
                continued: part.continued,
                continues: part.continues,
                height: part.height,
                gap: part.gap,
                level: part.level,
              ),
          ],
          ayah,
          ayah,
          null,
        ),
    ];
  }

  /// One printed ayah too tall for a page: its printed lines over pages,
  /// as many whole lines on each as fit.
  List<AyahPage>? rows(int a) {
    final ayah = c.ayah + a;
    final lines = MushafLines(
      runs.where((r) => r.segment.ayah == ayah).toList(),
      crops!.pitch(runs.firstWhere((r) => r.segment.ayah == ayah).page),
    ).rows;
    final available = format != ShareFormat.story
        ? format.height - (style as MushafStyle).chrome(false)
        : room.height;
    final out = <AyahPage>[];
    for (var start = 0; start < lines.length;) {
      MushafLines? best;
      var next = start;
      for (var end = start; end < lines.length; end++) {
        final selection = [for (final row in lines.sublist(start, end + 1)) ...row];
        final candidate = MushafLines(
          selection,
          crops.pitch(selection.first.page),
        );
        if (!candidate.fit(available)) break;
        best = candidate;
        next = end + 1;
      }
      if (best == null) return null;
      out.add(AyahPage(const [], ayah, ayah, best));
      start = next;
    }
    return out;
  }

  bool failed = false;
  for (int a = 0; a < c.length && pages.length <= maxPages;) {
    AyahPage? best;
    for (int b = a; b < c.length; b++) {
      final pause = breath?.call();
      if (pause != null) await pause;
      final candidate = leaf(a, b);
      if (candidate == null) break;
      best = candidate;
    }
    if (best != null) {
      pages.add(best);
      a = best.last - c.ayah + 1;
    } else {
      // The ayah alone, then its meaning alone; either one too long for a
      // page continues on the next.
      final arabic = leaf(a, a, meaning: false);
      final ink = arabic != null
          ? [arabic]
          : printed
          ? rows(a)
          : await split(a, c.ayah + a);
      final meaning = !translated
          ? const <AyahPage>[]
          : switch (leaf(a, a, ink: false)) {
              final page? => [page],
              null => await split(c.length + a, c.ayah + a),
            };
      if (ink == null || meaning == null) {
        failed = true;
        break;
      }
      pages
        ..addAll(ink)
        ..addAll(meaning);
      a++;
    }
  }
  // Tafsir is offered for one ayah only. Keep ordinary prose pagination
  // for the commentary; the printed verse itself is never split.
  if (!failed && c.texts.last.kind == ShareTextKind.tafsir) {
    final i = blocks.length - 1;
    final prose = await SharePaginator(
      blocks: [blocks[i]],
      textWidth: room.width,
      maxPages: maxPages,
    ).layout(format, room.height, breath: breath);
    if (prose.tooLong) {
      failed = true;
    } else {
      sizes[i] = prose.sizes.first;
      for (final p in prose.pages) {
        pages.add(
          AyahPage(
            [
              for (final part in p.chunks)
                ShareChunk(
                  block: i,
                  start: part.start,
                  end: part.end,
                  text: part.text,
                  continued: part.continued,
                  continues: part.continues,
                  height: part.height,
                  gap: part.gap,
                  level: part.level,
                ),
            ],
            c.ayah,
            c.ayah,
            null,
          ),
        );
      }
    }
  }
  double height = format.height;
  if (!failed && format.autoHeight && pages.isNotEmpty) {
    height = pages.map((p) {
      final chrome = printed
          ? style.chrome(!c.range && p.lines != null && p.lines!.rows.length <= 2)
          : format.height - room.height;
      return p.textHeight + chrome;
    }).reduce(max)
        .ceilToDouble()
        .clamp(360, 720);
  }
  return ShareLayout(
    format: format,
    t: 0,
    sizes: sizes,
    pages: failed ? const [] : pages,
    pageHeight: height,
    maxPages: maxPages,
  );
}
