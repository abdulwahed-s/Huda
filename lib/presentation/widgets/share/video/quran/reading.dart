part of 'm8.dart';

/// One leaf's share of an ayah: the words written between [start] and
/// [stop], at Arabic [size] and translation size [english].
class Section {
  Section(
    this.verse,
    this.start,
    this.stop,
    this.ar,
    this.en,
    this.size,
    this.english,
  );
  final int verse;
  final double start, stop;
  final List<String> ar, en;
  final double size, english;

  /// One Arabic line with at most one translation line.
  bool get compact => ar.length == 1 && en.length <= 1;
}

/// A leaf of short ayat set as pairs: measured ink heights, a common scale
/// and the zoom that eases down as more pairs arrive.
class ShortLeaf {
  ShortLeaf(
    this.arabic,
    this.english,
    this.arY,
    this.enY,
    this.bottoms,
    this.zooms,
  );
  final double arabic, english;
  final List<double> arY, enY, bottoms, zooms;
}

extension M8Reading on QuranStage {
  /// Divides every ayah into leaves: up to four Arabic lines and five
  /// translation lines a leaf, or up to four single-line pairs. Long ayat
  /// are cut into equal word shares, both languages at once.
  Future<void> layoutReadings() async {
    leaves.clear();
    shortLeaves.clear();
    for (int j = 0; j < rows.length; j++) {
      final v = rows[j],
          a = v.ayah,
          ar = v.arabic.split(' '),
          text = v.translation?.trim() ?? '',
          en = text.isEmpty ? <String>[] : text.split(' ');
      final tFont = translationFont(text), tRtl = translationRtl(text);
      // Parallel editorial breaks for Ayat al-Kursi in the approved English.
      final kursiBreaks = [
        0,
        en.indexOf('To'),
        en.indexOf('He'),
        en.indexOf('Kursi') - 1,
        en.length,
      ];
      final kursi =
          passage.surah == 2 &&
          a == 255 &&
          ar.length == 50 &&
          kursiBreaks.every((x) => x >= 0) &&
          kursiBreaks[1] < kursiBreaks[2] &&
          kursiBreaks[2] < kursiBreaks[3];
      var count = kursi ? 4 : 1;
      for (; ; count++) {
        final ai = kursi
            ? [0, 12, 26, 40, 50]
            : [
                for (int q = 0; q <= count; q++)
                  (ar.length * q / count).round(),
              ];
        final ei = kursi
            ? kursiBreaks
            : [
                for (int q = 0; q <= count; q++)
                  (en.length * q / count).round(),
              ];
        final parts = <Section>[];
        for (int q = 0; q < count; q++) {
          String arab =
              ar.sublist(ai[q], ai[q + 1]).join(' ') +
              (q == count - 1 ? ' ﴿${arabicNumber(a)}﴾' : '');
          String eng = en.sublist(ei[q], ei[q + 1]).join(' ');
          var sz = 43.0, es = 23.0;
          while (sz > 32 && balanced(arab, sz, true).length > 3) {
            sz--;
          }
          while (sz > 30 && balanced(arab, sz, true).length > 4) {
            sz--;
          }
          while (es > 19 && balanced(eng, es, tRtl, 433, tFont).length > 4) {
            es--;
          }
          final aa = balanced(arab, sz, true),
              ee = balanced(eng, es, tRtl, 433, tFont);
          if (aa.length > 4 || ee.length > 5) break;
          double cue(int i) =>
              cues[j] +
              clips[j] * ar.take(i).join(' ').length / v.arabic.length;
          parts.add(Section(a, cue(ai[q]), cue(ai[q + 1]), aa, ee, sz, es));
        }
        if (parts.length != count) {
          if (kursi || count >= ar.length) {
            throw StateError('Ayah $a cannot be set');
          }
          continue;
        }
        for (final part in parts) {
          if (part.compact &&
              leaves.isNotEmpty &&
              leaves.last.every((x) => x.compact) &&
              leaves.last.length < 4) {
            leaves.last.add(part);
          } else {
            leaves.add([part]);
          }
        }
        break;
      }
    }
    for (int i = 0; i < leaves.length; i++) {
      final list = leaves[i];
      if (list.every((v) => v.compact)) {
        shortLeaves[i] = await fitShort(list);
      }
    }
  }

  Future<ShortLeaf> fitShort(List<Section> list) async {
    final ar = [for (final v in list) await inkBounds(v.ar.single, true)];
    final en = [
      for (final v in list)
        v.en.isEmpty
            ? Rect.zero
            : await inkBounds(
                v.en.single,
                translationRtl(v.en.single),
                translationFont(v.en.single),
              ),
    ];
    final w = ar.map((r) => r.width).reduce(max);
    final W = en.map((r) => r.width).reduce(max);
    final n = list.length;
    var a = min(63.0, 426 / w), b = W == 0 ? 27.0 : min(27.0, 426 / W);
    final height =
        ar.map((r) => r.height * a).reduce((x, y) => x + y) +
        en.map((r) => r.height * b).reduce((x, y) => x + y);
    // The divider is the origin. Leave a clear line between translations
    // and the next ayah and room for the fold at both ends of the page.
    final gaps = 28 + 10 * n + 17 * (n - 1);
    final scale = min(1.0, (431 - gaps) / height);
    a *= scale;
    b *= scale;
    final extra = min(27.0, (431 - gaps - height * scale).abs() / (n + 1));
    final ay = <double>[], ey = <double>[], bottoms = <double>[];
    var y = 28 + extra;
    for (int j = 0; j < n; j++) {
      ay.add(y - ar[j].top * a);
      y += ar[j].height * a + 10 + extra * .35;
      ey.add(y - en[j].top * b);
      y += en[j].height * b;
      bottoms.add(y);
      y += 17 + extra * .65;
    }
    // Reclaim spare space while the first pairs are being written. Use
    // the widest visible line, including the number, as the other limit.
    final zooms = <double>[];
    double widest = 0;
    for (int i = 0; i < n; i++) {
      widest = max(widest, max(ar[i].width * a, en[i].width * b));
      zooms.add(
        min(min(1.31, 426 / widest), 1 + .32 * clamp(1 - bottoms[i] / 431)),
      );
    }
    return ShortLeaf(a, b, ay, ey, bottoms, zooms);
  }

  void drawShort(ShortLeaf leaf, List<Section> list) {
    // Make room around each cue, moving the whole setting as one.
    // Its centre stays put whether one pair or the whole page is visible.
    double extent = leaf.bottoms.first, zoom = leaf.zooms.first;
    for (int j = 1; j < list.length; j++) {
      final cue = list[j].start;
      final lead = min(1.05, (cue - list[j - 1].start) * .4);
      final settle = min(.82, (list[j].stop - cue) * .35);
      extent +=
          (leaf.bottoms[j] - leaf.bottoms[j - 1]) * e(cue - lead, cue + settle);
      zoom += (leaf.zooms[j] - leaf.zooms[j - 1]) * e(cue - lead, cue);
    }
    place(270, 684, zoom, 0, () {
      c.translate(-270, -extent / 2);
      const y = 0.0;
      divider(
        labels.reference(title, list.first.verse, list.last.verse),
        y,
        e(2.38, 3.15, t - list.first.start + base),
      );
      for (int j = 0; j < list.length; j++) {
        final v = list[j], q = u(v.start, v.stop);
        lines(
          v.ar,
          y + leaf.arY[j],
          60,
          leaf.arabic,
          FilmFonts.hafs,
          ink,
          q,
          rtl: true,
        );
        if (v.en.isEmpty) continue;
        lines(
          v.en,
          y + leaf.enY[j],
          32,
          leaf.english,
          translationFont(v.en.single),
          ink,
          u(.09, .79, q),
          rtl: translationRtl(v.en.single),
        );
      }
    });
  }

  /// The tinted Huda mark.
  void huda(double x, double y, double z) {
    place(x, y, z, 0, () {
      c.drawImageRect(
        logo,
        box(0, 0, 160, 160),
        box(-33, -33, 66, 66),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            color(night ? gleam : enamel),
            BlendMode.srcIn,
          ),
      );
    });
  }

  /// The closing frame: surah, range, reciter and the mark.
  void colophon() {
    final a = t - cues.last;
    write(
      title,
      270,
      555,
      51,
      416,
      arabicScript(title) ? FilmFonts.regular : FilmFonts.italic,
      ink,
      e(1.7, 3.02, a),
      rtl: arabicScript(title),
    );
    divider(labels.range(passage.first, passage.last), 634, e(2.72, 3.62, a));
    if (partCount > 1) {
      write(
        labels.part(partIndex, partCount),
        270,
        667,
        17,
        300,
        FilmFonts.regular,
        accent,
        e(2.9, 3.7, a),
      );
    }
    write(
      labels.recitedBy,
      270,
      710,
      21,
      350,
      FilmFonts.regular,
      accent,
      e(3.2, 3.94, a),
      rtl: arabicScript(labels.recitedBy),
    );
    write(
      labels.reciter,
      270,
      761,
      34,
      400,
      FilmFonts.regular,
      ink,
      e(3.6, 4.75, a),
      rtl: arabicScript(labels.reciter),
    );
    huda(270, 852, e(4.35, 5.31, a));
  }

  void leafText(int i) {
    if (i == leaves.length) {
      colophon();
      return;
    }
    final list = leaves[i];
    final short = shortLeaves[i];
    if (short != null) {
      drawShort(short, list);
      return;
    }
    final v = list.single,
        q = u(
          v.start + (i > 0 ? min(.88, (v.stop - v.start) * .2) : 0),
          v.stop,
        );
    double step = v.size * 1.57, sp = v.english * 1.4;
    // Without a translation the Arabic and its divider are centred alone.
    double height = v.en.isEmpty
        ? step * (v.ar.length - 1) + 73
        : step * (v.ar.length - 1) + sp * (v.en.length - 1) + 134;
    double top = 685 - height * .5;
    double ruleY = top + step * (v.ar.length - 1) + 73;
    lines(v.ar, top, step, v.size, FilmFonts.hafs, ink, q, rtl: true);
    divider(labels.reference(title, v.verse), ruleY, e(0, .115, q));
    if (v.en.isEmpty) return;
    final text = v.en.join(' ');
    lines(
      v.en,
      ruleY + 61,
      sp,
      v.english,
      translationFont(text),
      ink,
      u(.055, .81, q),
      rtl: translationRtl(text),
    );
  }

  /// The paper curl over the lower leaf (or the whole page, [down]).
  void turnLeaf(
    double q,
    double y,
    double bottom,
    void Function() old, {
    bool down = false,
  }) {
    final f = s(q), curl = sin(pi * f);
    if (f <= 0) {
      old();
      return;
    }
    if (f >= 1) return;
    final h = bottom - y;
    group(() {
      if (down) {
        c.translate(540, 0);
        c.rotate(pi / 2);
      }
      final len = down ? 540.0 : h, w = down ? h : 540.0;
      final x = (down ? y : 0) + f * w;
      c.translate(x, down ? 0 : y);
      c.skew(-.104 * curl, 0);
      c.translate(len * .052 * curl, 0);
      group(() {
        c.clipRect(box(0, -10, w + 90, len + 20), doAntiAlias: false);
        c.translate(-len * .052 * curl, 0);
        c.skew(.104 * curl, 0);
        c.translate(-x, down ? 0 : -y);
        if (down) {
          c.rotate(-pi / 2);
          c.translate(-540, 0);
        }
        old();
      });
      c.scale(curl, 1);
      final fold = Path()
        ..moveTo(-1, 0)
        ..quadraticBezierTo(54, -7, 97, 10)
        ..cubicTo(77, len * .32, 68, len * .7, 85, len - 9)
        ..quadraticBezierTo(32, len + 4, -1, len)
        ..close();
      shade(fold, 10, 5, 10, .45);
      path(
        fold,
        grad(0, 0, 87, 0, [
          sheet[2],
          sheet[1],
          night ? blend(sheet[0], gleam, .3) : sheet[0],
          sheet[1],
          sheet[2],
        ]),
      );
      path(fold, gold, .82);
      for (double x in [6, 10, 50]) {
        line(x, 2, x, len - 2, gold, .8);
      }
      for (int j = 0; j < 10; j++) {
        place(30, (j + .5) * len / 10, .8, 0, () {
          jewel(14);
        });
      }
    });
  }

  void reading() {
    // The first leaf appears .9 s before its recording (under the cover).
    if (t < base - .9) return;
    int i = 0;
    while (i < leaves.length - 1 && t >= leaves[i + 1].first.start) {
      i++;
    }
    if (closingFrame && t > cues.last + .8) i = leaves.length;
    if (i == 0) {
      leafText(0);
      return;
    }
    final closing = i == leaves.length;
    final q = closing
        ? u(cues.last + .8, cues.last + 2.18)
        : u(
            0,
            min(1.04, (leaves[i].first.stop - leaves[i].first.start) * .24),
            t - leaves[i].first.start,
          );
    leafText(i);
    turnLeaf(q, 444, 914, () {
      c.clipRect(box(16, 443, 508, 472));
      layer('paper');
      leafText(i - 1);
    });
  }
}
