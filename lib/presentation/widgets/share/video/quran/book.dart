part of 'm8.dart';

/// An installed Mushaf pack: the page layout and the page images.
class MushafSource {
  MushafSource({
    required this.layout,
    required this.file,
    this.madani = true,
    this.tinted = true,
  });

  factory MushafSource.installed(MushafPackService service) => MushafSource(
    layout: service.layout!,
    file: service.pageFile,
    madani: service.pack != MushafPack.indopak,
    tinted: service.pack.tinted,
  );
  final MushafPackLayout layout;
  final File Function(int page) file;

  /// The KFGQPC Madani print, whose hand-checked gutters apply.
  final bool madani;

  /// An ink mask the film colours (the ayah lights up as it is recited).
  /// False: the Tajweed print, whose own colours stay as they are.
  final bool tinted;

  late final Map<(int, int), List<int>> _pages = () {
    final map = <(int, int), List<int>>{};
    final numbers = layout.pages.keys.toList()..sort();
    for (final n in numbers) {
      for (final r in layout.pages[n]!.ayahs) {
        final list = map.putIfAbsent((r.surah, r.ayah), () => []);
        if (!list.contains(n)) list.add(n);
      }
    }
    return map;
  }();

  /// Every page that prints part of the ayah.
  List<int> pagesOf(int surah, int ayah) => _pages[(surah, ayah)] ?? const [];
}

/// One ayah's printed lines on one page, with the time it is recited.
class Beat {
  Beat(this.page, this.marks, this.start, this.seconds);
  final int page;
  final List<Rect> marks;
  final double start, seconds;
}

const paperW = 442.0;

/// The Madani page's height at [paperW]; every edition is on this paper, so
/// the illumination frames them all alike.
const paperH = paperW * 2375 / 1260;

extension M8Book on QuranStage {
  /// The Madani print has its margins in the image. The IndoPak image is cut
  /// at the text and is shorter: it gets a margin on the paper.
  double get scalePage =>
      (mushaf!.madani ? paperW : paperW - 28) / pageWidth;
  double get left => (540 - paperW) / 2;
  double get top => (960 - paperH) / 2;

  /// Where the page image sits, centred on the paper.
  double get pageLeft => (540 - pageWidth * scalePage) / 2;
  double get pageTop => (960 - pageHeight * scalePage) / 2;
  double get pageWidth => mushaf!.layout.imageWidth.toDouble();
  double get pageHeight => mushaf!.layout.imageHeight.toDouble();

  /// Lays the passage out as beats. The Madani print ends every page on
  /// an ayah, so there it is one beat per ayah; elsewhere an ayah that
  /// crosses a page shares its time by printed width.
  Future<void> prepareBook() async {
    beats.clear();
    final source = mushaf!;
    for (int j = 0; j < rows.length; j++) {
      final v = rows[j];
      final pages = source.pagesOf(passage.surah, v.ayah);
      if (pages.isEmpty) throw StateError('Ayah ${v.ayah} is not in the pack');
      final groups = <int, List<Rect>>{};
      for (final n in pages) {
        groups[n] = _marks(n, v.ayah);
      }
      double width(List<Rect> r) => r.fold(0.0, (a, b) => a + b.width);
      final total = groups.values.fold(0.0, (a, b) => a + width(b));
      double at = cues[j];
      for (final n in pages) {
        final share = pages.length == 1
            ? clips[j]
            : clips[j] * width(groups[n]!) / total;
        beats.add(Beat(n, groups[n]!, at, share));
        at += share;
      }
    }
    await bake('binding', box(-36, -50, 612, 1060), binding, 2.15);
    await ensureBook(0);
  }

  List<Rect> _marks(int n, int ayah) {
    final page = mushaf!.layout.pages[n]!;
    // Merge each printed marker with its line. Source coordinates, never
    // scaled estimates.
    final seg = <Rect>[];
    for (final r in page.ayahs) {
      if (r.surah != passage.surah || r.ayah != ayah) continue;
      double x = r.rect.left,
          y = r.rect.top,
          X = r.rect.right,
          Y = r.rect.bottom;
      for (final b in page.markers) {
        if (b.surah == r.surah &&
            b.ayah == r.ayah &&
            (b.rect.top - y).abs() < 7) {
          x = min(x, b.rect.left);
        }
      }
      if (mushaf!.madani && pageWidth == 1260) {
        // Optically verified gutters (the 152 medallion projects into the
        // layout box).
        if (n == 23 && r.line == 14 && r.ayah == 153) X = 488;
        if (n == 604 && r.line == 3 && r.ayah == 3) X = 456;
        if (n == 604 && r.line == 3 && r.ayah == 1) x = 803;
        if (n == 604 && r.line == 3 && r.ayah == 2) {
          x = 456;
          X = 803;
        }
        if (n == 24 && r.line == 3) X = 1228;
        if (n == 24 && r.line == 2 && r.ayah == 154) x = 851;
        if (n == 24 && r.line == 2 && r.ayah == 155) X = 851;
      }
      seg.add(Rect.fromLTRB(x, y, X, Y));
    }
    return seg;
  }

  /// The beat on screen at [time], and the one turning away under it.
  (int, int?) beatsAt(double time) {
    final frame = (time * 30).round();
    int i = 0;
    while (i + 1 < beats.length && frame >= (beats[i + 1].start * 30).round()) {
      i++;
    }
    for (int k = 1; k < beats.length; k++) {
      if (beats[k].page == beats[k - 1].page) continue;
      final boundary = (beats[k].start * 30).round() / 30;
      if ((time - boundary).abs() < .72) return (k, k - 1);
    }
    return (i, null);
  }

  /// Keeps only the pages around [time] decoded and their papers baked:
  /// a whole surah streams through two or three pages at a time.
  Future<void> ensureBook(double time) async {
    final (i, prior) = beatsAt(time);
    final want = <int>{beats[i].page};
    if (prior != null) want.add(beats[prior].page);
    // Read ahead to the next page so the turn never waits.
    for (int k = i + 1; k < beats.length; k++) {
      if (beats[k].page != beats[i].page) {
        if (beats[k].start - time < 4) want.add(beats[k].page);
        break;
      }
    }
    for (final n in plates.keys.toList()) {
      if (want.contains(n)) continue;
      plates.remove(n)!.dispose();
      dropLayer('paper$n');
    }
    for (final n in want) {
      if (plates.containsKey(n)) continue;
      final codec = await ui.instantiateImageCodec(
        await mushaf!.file(n).readAsBytes(),
      );
      try {
        plates[n] = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      final saved = t;
      t = 0;
      await bake('paper$n', box(0, 0, 540, 960), () {
        illuminatedPage(n);
      }, 2.2);
      t = saved;
    }
  }

  void tulip() {
    const shape =
        'M 0 6 C -15 2 -8 -10 -15 -19 Q -9 -18 -6 -12 Q -6 -20 1 -25 Q 0 -15 6 -12 Q 10 -20 14 -20 C 9 -12 15 1 0 6';
    outline(
      shape,
      grad(-10, 1, 13, -14, [0x67133f, 0xe92727, 0xfa7547, 0x98122d]),
      0xffdf95,
      1,
    );
    path(
      'M -11 -15 Q -3 -10 0 4 Q 2 -8 6 -13 M -1 -1 Q -5 -14 0 -20 M 2 2 Q 8 -3 9 -10',
      0xffedb3,
      .89,
    );
    path('M -9 0 L 0 9 L 9 0 Q 2 5 -9 0', 0x79cbb7);
  }

  void peony() {
    for (int j = 0; j < 3; j++) {
      for (int i = 0; i < 8; i++) {
        place(0, 0, 1 - j * .23, tau * (i + .5 * j) / 8, () {
          outline(
            'M 0 0 Q -11 -8 -7 -16 Q -9 -20 -2 -20 Q 1 -24 5 -19 Q 9 -17 6 -13 Q 8 -6 0 0',
            grad(0, 0, 1, -21, [0x67183e, 0xc35170, 0xffbea7, 0xfff0cc]),
            0x662240,
            .58,
          );
          path('M -2 -6 L -4 -17 M 1 -6 L 3 -17', 0xad4768, .69, .71);
        });
      }
    }
    dot(0, 0, 5.4, 0x8c372d);
    for (int j = 0; j < 9; j++) {
      dot(3.7 * cos(tau * j / 9), 3.7 * sin(tau * j / 9), 1.28, gleam);
    }
  }

  void binding() {
    rect(
      -38,
      -51,
      616,
      1065,
      radial(
        270,
        480,
        599,
        night ? [0x723c53, 0x512039, 0x160d24] : [0x065da0, 0x084581, 0x071937],
      ),
    );
    for (int i = 0; i < 14; i++) {
      for (int j = 0; j < 24; j++) {
        place(i * 46.0 - 24, j * 46.0 - 22, 1, 0, () {
          path(star(27, 8, .75), gold, .66, .52);
          path(star(18, 8, .59), gleam, .6, .39);
          path('M -24 0 L 0 -24 L 24 0 L 0 24 Z', gleam, .61, .28);
          dot(0, 0, 4.5, gold, .46);
        });
      }
    }
  }

  void arabesque(double span) {
    final vine = Path()
      ..moveTo(0, 0)
      ..cubicTo(span * .27, 38, span * .68, -37, span, 0);
    path(vine, gold, 1.95);
    path(vine, gleam, .72);
    final m = vine.computeMetrics().first;
    for (int j = 1; j < 10; j++) {
      final pt = m.getTangentForOffset(m.length * j / 10)!;
      place(pt.position.dx, pt.position.dy, 1, -pt.angle, () {
        if (j == 5) {
          place(0, 0, .56, 0, () {
            jewel(16);
          });
        } else {
          place(0, 0, 1, (j.isEven ? pi : 0) + .84, () {
            blade(12, night ? 0x8c6c75 : 0x08615c, night ? 0xffe4b9 : 0x74dfcc);
          });
        }
      });
    }
    path('M 6 5 C 18 30 43 15 33 1 Q 28 -3 25 4 Q 25 9 29 7', gleam, .91);
  }

  void bloomBook(double r, double phase) {
    place(
      0,
      0,
      r * (1 + .038 * sin(.88 * t + phase)),
      .08 * sin(.79 * t + phase),
      () {
        if (night) {
          peony();
        } else {
          tulip();
        }
      },
    );
  }

  void illuminatedPage(int page) {
    final sh = Path()..addRect(box(8, 10, 524, 940));
    shade(sh, 1, 3, 7, .87);
    rect(
      8,
      10,
      524,
      940,
      grad(
        0,
        0,
        540,
        960,
        night ? [0x2f122c, 0x6b2c48, 0x20132c] : [0x0f2560, 0x0b6194, 0x0f245c],
      ),
    );
    for (double k in [0, 3, 6]) {
      rule(
        8 + k,
        10 + k,
        524 - 2 * k,
        940 - 2 * k,
        gilt(0, 0, 540, 960),
        k == 3 ? 2 : .8,
      );
    }
    for (int i = 0; i < 2; i++) {
      place(i == 0 ? 0 : 540, i == 0 ? 0 : 960, 1, i * pi, () {
        for (int k = 0; k < 108; k++) {
          place(43, 64 + k * 7.7, 1, 0, () {
            path('M 0 -4 Q -4 0 0 4 Q 4 0 0 -4', gleam, .59);
            dot(0, 0, 1.1, gold);
          });
        }
        for (int k = 0; k < 58; k++) {
          place(50 + k * 7.7, 59, 1, pi / 2, () {
            path('M 0 -4 Q -4 0 0 4 Q 4 0 0 -4', gleam, .59);
            dot(0, 0, 1.1, gold);
          });
        }
      });
    }
    for (int j = 0; j < 2; j++) {
      // Continuous illumination with space reserved for each flower.
      place(j == 0 ? 0 : 540, j == 0 ? 0 : 960, 1, j * pi, () {
        for (int i = 0; i < 9; i++) {
          place(28, 76 + i * 89.7, .74, pi / 2, () {
            arabesque(121.2);
          });
        }
        mirror(() {
          for (int i = 0; i < 2; i++) {
            place(36 + 73.0 * i, 35, .61, 0, () {
              arabesque(112);
            });
          }
          place(32, 36, 1, pi / 4, () {
            outline(star(21, 8, .77), gilt(-16, -17, 14, 13), gleam, .6);
            path(star(18, 8, .67), enamel);
          });
        });
      });
    }
    rect(left - 6, top - 6, paperW + 12, paperH + 12, gilt(0, 123, 402, 710));
    rect(
      left - 3.5,
      top - 3.5,
      paperW + 7,
      paperH + 7,
      night ? 0x8e5268 : 0x154275,
    );
    // Tajweed colours are printed for light paper, in the night look too.
    final paper = mushaf!.tinted ? sheet : _sheet[QuranLook.iznik.index];
    rect(left, top, paperW, paperH, radial(259, 399, 566, paper));
    rule(left, top, paperW, paperH, gleam, 1.7);
    rule(left + 2, top + 2, paperW - 4, paperH - 4, gold, .74);
    for (int j = 0; j < 2; j++) {
      double y = j == 0 ? 36 : 924;
      place(270, y, 1, 0, () {
        const capsule =
            'M -93 0 Q -78 -3 -74 -15 Q -39 -13 -22 -15 Q 0 -25 22 -15 Q 42 -13 74 -15 Q 78 -3 93 0 Q 78 3 74 15 Q 42 13 22 15 Q 0 25 -22 15 Q -38 13 -74 15 Q -78 3 -93 0 Z';
        outline(capsule, gilt(-93, -15, 93, 15), gold, 1.2);
        place(0, 0, .935, 0, () {
          outline(capsule, night ? 0x35152b : 0x0b2f53, gleam, .86);
        }, .855);
        write(
          j == 0
              ? (night
                    ? labels.reciter
                    : labels.reference(title, passage.first, passage.last))
              : labels.page(page),
          0,
          0,
          17.5,
          132,
          'Ab',
          gleam,
          1,
        );
      });
    }
    for (final r in mushaf!.layout.pages[page]!.banners) {
      final y = pageTop + r.rect.center.dy * scalePage;
      place(270, y, 1, 0, () {
        const band =
            'M -199 0 Q -184 -2 -178 -17 L -87 -17 Q -72 -16 -64 -21 L 64 -21 Q 72 -16 87 -17 L 178 -17 Q 184 -2 199 0 Q 184 2 178 17 L 87 17 Q 72 16 64 21 L -64 21 Q -72 16 -87 17 L -178 17 Q -184 2 -199 0 Z';
        outline(
          band,
          grad(0, -22, 0, 22, [0x692e4d, 0x471b3f, 0x6a2c4b]),
          gilt(-168, -16, 133, 17),
          1.55,
        );
        mirror(() {
          place(-174, 0, .71, 0, () {
            arabesque(117);
          });
          place(-153, 0, .375, 0, peony);
          place(-104, 0, .375, 0, peony);
          place(-79, 0, .76, 0, () {
            jewel(11);
          });
        }, 0);
        final name = labels.surahName(r.surah);
        write(
          name,
          0,
          0,
          23,
          123,
          arabicScript(name) ? 'Am' : 'Ab',
          0xffe9bf,
          1,
          rtl: arabicScript(name),
        );
      });
    }
  }

  void plate(int i, bool lit) {
    final page = beats[i].page;
    layer('paper$page');
    for (int j = 0; j < 2; j++) {
      place(j == 0 ? 0 : 540, j == 0 ? 0 : 960, 1, j * pi, () {
        for (int k = 0; k < 10; k++) {
          place(
            28,
            76 + k * 89.7,
            1,
            (k.isEven ? -.19 : .19) + (k.isEven ? 0 : pi),
            () {
              bloomBook(night ? .48 : .65, k * .7);
            },
          );
        }
        mirror(() {
          place(32, 36, .56, 0, () {
            if (night) {
              peony();
            } else {
              floret(22);
            }
          });
          for (int k = 0; k < 2; k++) {
            place(107 + 55.0 * k, 39, 1, .48, () {
              bloomBook(night ? .62 : .8, k * 2);
            });
          }
        });
      });
    }
    place(pageLeft, pageTop, scalePage, 0, () {
      final src = plates[page]!;
      final tinted = mushaf!.tinted;
      void stamp(int k) => c.drawImage(
        src,
        Offset.zero,
        Paint()
          ..filterQuality = FilterQuality.low
          ..colorFilter = tinted
              ? ColorFilter.mode(color(k), BlendMode.srcIn)
              : null,
      );
      if (!lit) {
        stamp(ink);
        return;
      }
      final maskPath = Path();
      for (final r in beats[i].marks) {
        maskPath.addRect(r);
        final wash = RRect.fromRectAndRadius(
          r.inflate(3),
          const Radius.circular(28),
        );
        c.drawRRect(
          wash,
          // On Tajweed the light alone marks the ayah: a little more of it.
          brush(
            night && tinted ? 0xd46b49 : 0xffb72a,
            0,
            !tinted
                ? .38
                : night
                ? .23
                : .28,
          )..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
      }
      if (!tinted) {
        stamp(ink);
        return;
      }
      group(() {
        for (final r in beats[i].marks) {
          c.clipRect(r, clipOp: ClipOp.difference, doAntiAlias: false);
        }
        stamp(night ? 0xecdacb : 0x28333e);
      });
      group(() {
        c.clipPath(maskPath, doAntiAlias: false);
        stamp(night ? 0xffe174 : 0x98201b);
      });
    });
  }

  void pageView(int i, bool lit) {
    final beat = beats[i], before = i == 0 ? null : beats[i - 1];
    final same = before != null && before.page == beat.page;
    final cy = pageHeight / 2, cx = pageWidth / 2;
    final a = beat.marks.first, b = beat.marks.last;
    final f = clamp((t - beat.start) / beat.seconds);
    final startY = (a.center.dy - cy) / cy, endY = (b.center.dy - cy) / cy;
    final from = same ? (before.marks.last.center.dy - cy) / cy : startY;
    final priorX = same ? (before.marks.last.center.dx - cx) / cx : 0.0;
    final y = mix(from, mix(startY, endY, s(f)), e(0, .22, f)),
        x = mix(priorX, (a.center.dx - cx) / cx, e(0, .46, f));
    final q = e(0, 1.92);
    final z = .952 + .036 * q + .006 * sin(t * .31);
    place(270 - 4 * x, 480 - y * 8 * q + 1.8 * sin(t * .27), z, 0, () {
      c.translate(-270, -480);
      plate(i, lit);
    });
  }

  void book() {
    layer('binding');
    final frame = (t * 30).round();
    final lit =
        frame >= (cues.first * 30).round() && frame < (cues.last * 30).round();
    final (i, prior) = beatsAt(t);
    if (prior != null) {
      final boundary = (beats[i].start * 30).round() / 30;
      final current = (beats[i].start * 30).round() <= frame;
      pageView(i, current);
      turnLeaf(u(boundary - .72, boundary + .72), 0, 960, () {
        layer('binding');
        pageView(prior, !current);
      }, down: true);
      return;
    }
    pageView(i, lit);
  }
}
