import 'dart:async';
import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../../../../core/quran/surah_data.dart' as data;
import '../../engine/ink.dart';
import '../../engine/lettering.dart';
import '../../engine/mesh.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../mushaf_source.dart';
import '../printed_page.dart';
import '../quran_page.dart';

/// An ayah as far as it is printed on one page.
class _Part {
  _Part(this.place, this.lines, this.from, this.until, this._ink);

  /// Its place in the passage.
  final int place;
  final List<Rect> lines;
  final Path Function() _ink;
  late final Path ink = _ink();

  /// Film time.
  final double from, until;

  /// The voice on each of its lines, when the times of its words are known.
  List<VoiceLight>? light;

  /// When the voice comes to a line, and when it leaves it.
  (double, double) timeOf(int line) {
    if (light case final light?) {
      final visits = light[line].visits;
      return (visits.first.$1, visits.last.$2);
    }
    double wide(int n) => lines.take(n).fold(0, (sum, r) => sum + r.width);
    final all = wide(lines.length), long = until - from;
    return (from + long * wide(line) / all, from + long * wide(line + 1) / all);
  }
}

/// The time spent on one page.
class _Stay {
  _Stay(this.page, this.parts);
  final PrintedPage page;
  final List<_Part> parts;
  double get from => parts.first.from;
  double get until => parts.last.until;

  /// The passage's own ink on this page.
  late final Path ink = parts.fold(
    Path(),
    (all, part) => Path.combine(PathOperation.union, all, part.ink),
  );

  /// How the view lies on the page as the voice comes and as it leaves, and
  /// when it moves down in between.
  late double high, low;
  (double, double) down = (0, 0);
}

/// From one page to the next.
class _Turn {
  _Turn(this.from, this.to, this.start, this.end);
  final _Stay from, to;
  final double start, end;

  /// Two facing pages lie side by side; otherwise the leaf is turned.
  bool get across => from.page.right;
}

/// The printed Mushaf held close: the page is as wide as the phone, the
/// passage is clear and the rest of the page quiet, with light along the line.
/// The view goes down the page with the reciter and over to the facing page,
/// and the leaf turns where it does in the book.
class MushafPage extends QuranScene {
  MushafPage(QuranWords text, this.source)
    : super(
        text,
        const FilmPalette(
          gold: 0xb07a35,
          gleam: 0xfff0c8,
          ink: 0x201a14,
          accent: 0x9a3c1c,
          sheet: [0xfffaec, 0xf6ead2, 0xdcc6a0],
          night: false,
        ),
      );
  final MushafSource source;

  @override
  double get tail => 2.4;

  // -------------------------------------------------- the pages and the time

  late final List<_Stay> _stays = _lay();
  late final List<_Turn> _turns = [
    for (int i = 1; i < _stays.length; i++) _turnOf(_stays[i - 1], _stays[i]),
  ];

  /// Room over the first line of a page and under its last one, for the
  /// reference; the page itself ends a little further out.
  static const _first = 184.0, _last = 704.0, _gap = 17.6;
  static const _head = 154.0, _foot = 176.0;

  List<_Stay> _lay() {
    final stays = <_Stay>[];
    double clock = lead;
    for (final (place, ayah) in text.ayat.indexed) {
      final pages = source.pagesOf(text.surah, ayah.number);
      if (pages.isEmpty) {
        throw StateError('Ayah ${ayah.number} is not in the Mushaf');
      }
      final printed = [
        for (final n in pages)
          stays.isNotEmpty && stays.last.page.number == n
              ? stays.last.page
              : PrintedPage(source, n),
      ];
      final lines = [
        for (final page in printed) page.linesOf(text.surah, ayah.number),
      ];
      final wide = [
        for (final l in lines) l.fold(0.0, (sum, r) => sum + r.width),
      ];
      final all = wide.fold(0.0, (a, b) => a + b);
      // When he begins and ends inside the recording.
      final from = clock + (ayah.timed ? ayah.words.first.$2 : .1);
      final until =
          clock + (ayah.timed ? ayah.words.last.$3 : ayah.seconds - .35);
      double at = from;
      for (final (i, page) in printed.indexed) {
        // Where an ayah goes on overleaf, its time is shared by its length.
        final to = at + (until - from) * wide[i] / all;
        if (stays.isEmpty || !identical(stays.last.page, page)) {
          stays.add(_Stay(page, []));
        }
        stays.last.parts.add(
          _Part(
            place,
            lines[i],
            at,
            to,
            () => page.inkOf(text.surah, ayah.number),
          ),
        );
        at = to;
      }
      clock += ayah.seconds;
    }
    stays.forEach(_look);
    return stays;
  }

  /// Over to the facing page while he is on his last word, or the leaf turned
  /// once he has finished it.
  _Turn _turnOf(_Stay from, _Stay to) {
    final start = from.until + (from.page.right ? -.3 : .06);
    return _Turn(
      from,
      to,
      start,
      max(start + 1.7, min(to.from + .3, start + 2.3)),
    );
  }

  /// Chooses how the view lies on a page: with the reference over its first
  /// line, or under its last. When the passage is longer than either shows,
  /// it moves down once, while the voice is on the lines that both show.
  void _look(_Stay stay) {
    final page = stay.page;
    final high = _first - page.top, low = _last - _gap - page.bottom;
    final lines = [
      for (final part in stay.parts)
        for (int i = 0; i < part.lines.length; i++)
          (part.lines[i], part.timeOf(i)),
    ];
    final top = lines.first.$1.top, bottom = lines.last.$1.bottom;
    double off(double view) => ((top + bottom) / 2 + view - 440).abs();
    final sees = [
      // The whole of a short page fits under its reference.
      if (page.top + low < 30 && bottom + high <= 930) high,
      if (top + low >= 30) low,
    ]..sort((a, b) => off(a).compareTo(off(b)));
    if (sees.isNotEmpty) {
      stay.high = stay.low = sees.first;
      return;
    }
    stay
      ..high = high
      ..low = low;
    final both = [
      for (final (line, time) in lines)
        if (line.top + low >= 34 && line.bottom + high <= 926) time,
    ];
    final from = both.first.$1, until = both.last.$2;
    final long = ((until - from) * .85).clamp(3.0, 20.0);
    final middle = (from + until) / 2;
    stay.down = (middle - long / 2, middle + long / 2);
  }

  /// The pages, when they turn, and when the voice is on each line, for tests.
  @visibleForTesting
  List<
    ({int page, double from, double until, List<(Rect, double, double)> lines})
  >
  get plan => [
    for (final (i, s) in _stays.indexed)
      (
        page: s.page.number,
        from: i == 0 ? 0 : _turns[i - 1].end,
        until: i == _turns.length ? duration : _turns[i].start,
        lines: [
          for (final part in s.parts)
            for (int l = 0; l < part.lines.length; l++)
              (part.lines[l], part.timeOf(l).$1, part.timeOf(l).$2),
        ],
      ),
  ];

  /// How far a page is moved down in the picture at [time], for tests.
  @visibleForTesting
  double viewAt(double time) => _viewOf(_stayAt(time), time);

  double _viewOf(_Stay stay, double time) => stay.high == stay.low
      ? stay.low
      : mix(stay.high, stay.low, e(stay.down.$1, stay.down.$2, time));

  _Turn? _turnAt(double time) {
    for (final turn in _turns) {
      if (time > turn.start && time < turn.end) return turn;
    }
    return null;
  }

  _Stay _stayAt(double time) {
    int i = 0;
    while (i < _turns.length && time >= _turns[i].end) {
      i++;
    }
    return _stays[i];
  }

  // -------------------------------------------------------- what is prepared

  /// The printed pages that are in view, or soon will be.
  final _prints = <int, ui.Image>{};

  @override
  Future<void> prepare() async {
    await Future.wait([
      bakePixels(this, 'paper', box(0, -1400, 540, 1412), 1, 71, _paper),
      bakePixels(this, 'stand', box(0, -100, 540, 180), 1, 71, _stand),
      // Slow daylight across the page.
      bakePixels(this, 'day', box(-120, -60, 780, 1080), .25, 9, _day),
    ]);
    await ensure(0);
  }

  @override
  Future<void> ensure(double time) async {
    final stay = _stayAt(time), i = _stays.indexOf(stay);
    final turn = i < _turns.length && time > _turns[i].start - 4
        ? _turns[i]
        : null;
    // Pages that only pass by are read small.
    final want = {
      stay.page.number: 1.0,
      if (turn != null) ...{
        if (!turn.across)
          for (final n in [turn.from.page.number - 1, turn.to.page.number + 1])
            if (source.layout.pages.containsKey(n)) n: .5,
        turn.to.page.number: 1.0,
      },
    };
    for (final n in [..._prints.keys]) {
      final size = want[n];
      if (size == null || _prints[n]!.width < _wide(size)) {
        _prints.remove(n)!.dispose();
      }
    }
    for (final MapEntry(key: n, value: size) in want.entries) {
      if (!_prints.containsKey(n)) await _read(n, _wide(size));
    }
    for (final s in [stay, ?turn?.to]) {
      await _find(s);
    }
    if (turn == null || turn.across) return _dropLeaf();
    if (!layers.containsKey('leaf front')) {
      // The leaf that turns, as it is seen before and after.
      final saved = t;
      Future<void> side(String id, _Stay stay, double time) {
        t = time;
        return bake(
          id,
          box(0, 0, leafWidth, leafHeight),
          () => _book([(stay.page, stay, 0)], _viewOf(stay, time)),
        );
      }

      final front = side('leaf front', turn.from, turn.start);
      final back = side('leaf back', turn.to, turn.end);
      t = saved;
      await Future.wait([front, back]);
      for (final id in ['leaf front', 'leaf back']) {
        _leaf[id] = ImageShader(
          layers[id]!,
          TileMode.clamp,
          TileMode.clamp,
          _same,
          filterQuality: FilterQuality.low,
        );
      }
    }
  }

  int _wide(double size) => (source.layout.imageWidth * size).round();

  final _leaf = <String, Shader>{};

  void _dropLeaf() {
    for (final id in _leaf.keys) {
      dropLayer(id);
    }
    _leaf.clear();
  }

  Future<void> _read(int page, int width) async {
    final codec = await ui.instantiateImageCodec(
      await source.file(page).readAsBytes(),
      targetWidth: width,
    );
    try {
      _prints[page] = (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  /// Finds the words of the passage on a printed page.
  Future<void> _find(_Stay stay) async {
    if (!source.madani) return;
    final parts = [
      for (final part in stay.parts)
        if (part.light == null && text.ayat[part.place].timed) part,
    ];
    if (parts.isEmpty) return;
    final image = _prints[stay.page.number]!;
    final bytes = (await image.toByteData())!.buffer.asUint8List();
    for (final part in parts) {
      final ayah = text.ayat[part.place];
      final start = part.from - ayah.words.first.$2;
      part.light = stay.page.lightOf(this, text.surah, ayah, [
        for (final (word, from, to) in ayah.words)
          (word, start + from, start + to),
      ], bytes);
    }
    if (stay.high != stay.low) _look(stay);
  }

  @override
  void disposeLayers() {
    super.disposeLayers();
    _leaf.clear();
    for (final image in _prints.values) {
      image.dispose();
    }
    _prints.clear();
  }

  static (Rgb, double) _paper(Noise n, double x, double y) {
    final fibre =
        (n.fbm(x * .22, y * .045, 3) - .5) * .030 +
        (n.fbm(x * .010, y * .010, 3) - .5) * .05;
    final v = const Rgb(
      .992,
      .965,
      .902,
    ).mix(const Rgb(.945, .886, .776), smooth(-820, 80, y) * .55);
    // The paper turns away into the spine.
    final g = smooth(430, 556, x), edge = smooth(46, -14, x);
    return (v * (1 + fibre - .30 * g * g - .05 * edge), 1);
  }

  /// Walnut, across the grain.
  static (Rgb, double) _stand(Noise n, double x, double y) {
    final v = n.fbm(x * .006, y * .11, 4), g = n.fbm(x * .02, y * .55, 2);
    final k = Rgb.hex(
      0x7a4b2a,
    ).mix(Rgb.hex(0x3b2113), smooth(.3, .75, v * .7 + g * .3));
    return (k * (.62 + .55 * smooth(-90, 80, y)), 1);
  }

  static (Rgb, double) _day(Noise n, double x, double y) {
    final d = (x * .62 + y * .42) / 90;
    return (
      const Rgb(1, .93, .76),
      .34 * smooth(.30, .70, n.fbm(d, (x - y) * .0022, 3)),
    );
  }

  // ------------------------------------------------------------ the picture

  @override
  void paintScene() {
    if (_turnAt(t) case final turn?) {
      final f = s(u(turn.start, turn.end));
      if (turn.across) {
        _book([
          (turn.from.page, turn.from, 540 * f),
          (turn.to.page, turn.to, 540 * f - 540),
        ], mix(_viewOf(turn.from, turn.start), _viewOf(turn.to, turn.end), f));
      } else {
        _turnLeaf(turn);
      }
    } else {
      final stay = _stayAt(t);
      _book([(stay.page, stay, 0)], _viewOf(stay, t));
    }
    // The leaf before this one has just been turned: its shadow leaves.
    final k = u(0, 1.15);
    if (k < 1) {
      final x = mix(70, 760, s(k));
      const shade = 0x3a2a18;
      rect(
        0,
        0,
        540,
        960,
        grad(x - 150, 0, x + 80, 70, [shade, shade, shade], [0, .6, 1], [
          0,
          .30 * (1 - s(k)),
          0,
        ]),
      );
    }
  }

  /// The open book under the view: pages by their place across it, and how far
  /// up they are pushed.
  void _book(List<(PrintedPage, _Stay?, double)> pages, double view) {
    void each(void Function(PrintedPage, _Stay?) f) {
      for (final (page, stay, x) in pages) {
        if (x <= -540 || x >= 540) continue;
        group(() {
          c.translate(x, view);
          c.clipRect(box(0, -400, 540, 2000), doAntiAlias: false);
          f(page, stay);
        });
      }
    }

    each((page, _) {
      _outward(page, () {
        c.translate(0, page.bottom + _gap + _foot);
        layer('paper');
      });
    });
    group(() {
      c.translate(26 * sin(t * .11), 12 * sin(t * .09 + 1));
      layer('day');
    });
    each((page, stay) {
      _print(page, stay);
      _furniture(page, stay);
      _outward(page, () {
        group(() {
          c.translate(0, page.bottom + _gap + _foot);
          _edge();
        });
        c.translate(0, page.top - _head);
        c.scale(1, -1);
        _edge();
      });
    });
  }

  /// Draws a page as if its spine were on the right.
  void _outward(PrintedPage page, void Function() f) => group(() {
    if (page.right) {
      c.translate(540, 0);
      c.scale(-1, 1);
    }
    f();
  });

  /// Where the paper ends: the leaves lying under it, and the stand.
  void _edge() {
    String curve(double y, double k) =>
        'Q 120 ${y - 3} 270 ${y + 1} Q 400 ${y + 5 - k * .4} 550 $y';
    group(() {
      c.clipPath(d('M -10 0 ${curve(0, 0)} L 550 90 L -10 90 Z'));
      layer('stand');
      rect(
        0,
        -4,
        540,
        60,
        grad(0, 12, 0, 52, [0x140a04, 0x140a04], null, [.72, 0]),
      );
      for (int i = 5; i >= 1; i--) {
        final y = i * 3.1;
        path(
          d(
            'M -10 -9 L 550 -9 L 550 $y Q 400 ${y + 5 - i * .4} 270 ${y + 1} '
            'Q 120 ${y - 3} -10 $y Z',
          ),
          blend(0xe9d9b8, 0xb79f76, i / 5),
        );
        path(d('M -10 $y ${curve(y, i * 1.0)}'), 0x7d633d, .7, .55);
      }
    });
    path(d('M -10 0 ${curve(0, 0)}'), 0x9a8158, .8, .8);
  }

  static const _quiet = .24, _waiting = .46, _brown = 0x2a1d12;

  void _print(PrintedPage page, _Stay? stay) {
    final image = _prints[page.number];
    if (image == null) return;
    void ink(double a) => c.drawImageRect(
      image,
      box(0, 0, image.width.toDouble(), image.height.toDouble()),
      box(
        page.left,
        0,
        source.layout.imageWidth * page.scale,
        source.layout.imageHeight * page.scale,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = color(0xffffff, a)
        // The Tajweed print keeps its own colours.
        ..colorFilter = source.tinted
            ? ColorFilter.mode(color(_brown), BlendMode.srcIn)
            : null,
    );
    void only(Path where, double a) => group(() {
      c.clipPath(where, doAntiAlias: false);
      ink(a);
    });
    // A surah that begins with the passage has its heading and its basmala.
    final opens = stay != null && text.ayat.first.number == 1;
    for (final (surah, area) in page.banners) {
      _heading(surah, area, opens && surah == text.surah ? .9 : .32);
    }
    if (stay == null) return ink(_quiet);
    final clear = memo(('clear', page.number), () {
      if (!opens) return stay.ink;
      Path all = stay.ink;
      for (final (surah, area) in page.banners) {
        if (surah != text.surah) continue;
        final basmala = Rect.fromLTRB(
          0,
          area.bottom,
          540,
          stay.parts.first.lines.first.top,
        );
        if (basmala.height > 20) {
          all = Path.combine(
            PathOperation.union,
            all,
            Path()..addRect(basmala),
          );
        }
      }
      return all;
    });
    for (final part in stay.parts) {
      _light(part);
    }
    only(
      memo(
        ('rest', page.number),
        () => Path.combine(
          PathOperation.difference,
          Path()..addRect(box(-10, -10, 560, 1200)),
          clear,
        ),
      ),
      _quiet,
    );
    final timed = stay.parts.every((part) => part.light != null);
    if (timed || text.ayat.length == 1) return only(clear, 1);
    // Without the times of the words, the ayah he recites is the clear one.
    final waiting = <_Part>[];
    double all = 1;
    for (final part in stay.parts) {
      final on = max(_on(part), _rest);
      if (on < .004) {
        waiting.add(part);
      } else {
        only(part.ink, mix(_waiting, 1, on));
      }
      all = min(all, on);
    }
    if (waiting.isNotEmpty) {
      only(
        memo(
          ('waiting', page.number, waiting.map((part) => part.place).join(' ')),
          () => waiting.fold(
            Path(),
            (sum, part) => Path.combine(PathOperation.union, sum, part.ink),
          ),
        ),
        _waiting,
      );
    }
    if (opens) {
      only(
        memo((
          'opening',
          page.number,
        ), () => Path.combine(PathOperation.difference, clear, stay.ink)),
        mix(_waiting, 1, _rest),
      );
    }
  }

  /// Before the voice and after it, all of the passage is clear.
  double get _rest =>
      max(1 - e(lead - .5, lead + .2), e(clipsEnd + .1, clipsEnd + .9));

  /// How much the voice is on an ayah whose words have no times.
  double _on(_Part part) =>
      e(part.from - .45, part.from + .15) *
      (1 - e(part.until + .1, part.until + .7));

  /// Light on the paper, under the ink.
  void _light(_Part part) {
    if (part.light case final light?) {
      for (final (i, line) in part.lines.indexed) {
        final visits = light[i].visits;
        if (t < visits.first.$1 - 1 || t > visits.last.$2 + 1) continue;
        final (x, half, on) = light[i].at(
          t,
          inside: 6,
          more: 14,
          least: 40,
          most: 110,
        );
        if (on < .004) continue;
        group(() {
          c.translate(x, line.center.dy);
          c.scale(1, .40);
          final z = half + 46;
          dot(
            0,
            0,
            z,
            radial(
              0,
              0,
              z,
              [0xffc25a, 0xffc861, 0xffd27a, 0xffd27a],
              [.62 * on, .42 * on, .14 * on, 0],
            ),
          );
        });
      }
      return;
    }
    final on = _on(part);
    if (on < .004) return;
    for (final line in part.lines) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            line.left - 2,
            line.top + 9,
            line.right + 2,
            line.bottom - 9,
          ),
          const Radius.circular(20),
        ),
        brush(0xffc861, 0, .34 * on)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
  }

  /// A surah's name in the space that the print leaves for it.
  void _heading(int surah, Rect area, double a) {
    veil(area.inflate(8), a, () {
      group(() {
        c.translate(270, area.center.dy);
        const line = 0x8a6432;
        const frame =
            'M -236 0 Q -222 -3 -216 -20 L -92 -20 Q -80 -20 -74 -24 L 74 -24 '
            'Q 80 -20 92 -20 L 216 -20 Q 222 -3 236 0 Q 222 3 216 20 L 92 20 '
            'Q 80 20 74 24 L -74 24 Q -80 20 -92 20 L -216 20 Q -222 3 -236 0 Z';
        path(frame, 0xf3e2bd, 0, .75);
        path(frame, line, 1.3);
        place(0, 0, .972, 0, () => path(frame, line, .7, .7), .86);
        for (final side in [-1.0, 1.0]) {
          place(side * 154, 0, side, 0, () {
            // One stem with two leaves on each side of the name.
            path('M -46 0 C -20 -15 8 14 40 0', line, 1.1);
            for (final (x, y, r) in [(-22.0, -5.0, -.5), (12.0, 5.0, 2.6)]) {
              place(x, y, 1, r, () {
                path('M 0 0 Q 7 -9 17 -6 Q 12 3 0 0 Z', line, 0, .8);
              });
            }
            path(star(5.4, 8, .62).shift(p(46, 0)), line);
          }, 1);
        }
        say(
          data.surah[surah - 1]['arabicName'].toString(),
          0,
          1,
          25,
          170,
          colour: 0x3a2814,
          face: FilmFonts.bold,
          height: 1.2,
        );
      });
    });
  }

  /// The ends of the page: its number, the reference signed with the Huda
  /// mark, and at the end who recited.
  void _furniture(PrintedPage page, _Stay? stay) {
    final low = page.bottom + _gap, top = page.top;
    void rules(double y, double way) {
      line(40, y, 500, y, 0x9c7a48, .9, .6);
      line(40, y + 3.5 * way, 500, y + 3.5 * way, 0x9c7a48, .5, .45);
    }

    rules(low + 21, 1);
    say(
      arabicNumber(page.number),
      270,
      low + 46,
      23,
      200,
      colour: 0x5f4526,
      face: FilmFonts.bold,
      height: 1.2,
    );
    rules(top - 24, -1);
    if (stay == null) return;
    final arabic = arabicScript(text.reference);
    final end = e(clipsEnd - .1, clipsEnd + .7);
    // One that stays in view all the while; both only where the view moves
    // from the first to the last.
    final moves = stay.high != stay.low, above = stay.high == _first - top;
    for (final y in [
      if (moves || !above) low + 116,
      if (moves || above) top - 94,
    ]) {
      signedLine(
        text.reference,
        y,
        arabic ? 23.5 : 22,
        0x4a3620,
        rtl: text.rtl,
      );
      if (end <= 0 || text.recitedBy.isEmpty) continue;
      say(
        text.recitedBy,
        270,
        y + 34 + (1 - end) * 5,
        oneLine(text.recitedBy, arabic ? 22 : 20, 480),
        520,
        colour: 0x4a3620,
        a: end * .92,
        height: 1.2,
      );
    }
  }

  // --------------------------------------------------------- the leaf turns

  static const _far = 1900.0, _slices = 49, _rows = 9;
  static final _same = Float64List(16)
    ..[0] = 1
    ..[5] = 1
    ..[10] = 1
    ..[15] = 1;

  /// The left leaf rises at its free edge, goes over, and comes down on the
  /// right with the next page on its back; the view goes with it.
  void _turnLeaf(_Turn turn) {
    final q = u(turn.start, turn.end), f = s(q);
    final spine = 540 * (1 - f), view = _viewOf(turn.from, turn.start);
    PrintedPage? page(int n) => source.layout.pages.containsKey(n)
        ? memo(('page', n), () => PrintedPage(source, n))
        : null;
    // The leaves under it and beside it.
    final under = page(turn.to.page.number + 1);
    final beside = page(turn.from.page.number - 1);
    _book([
      if (under != null) (under, null, spine - 540),
      if (beside != null) (beside, null, spine),
    ], view);
    // The free edge goes ahead of the paper near the spine.
    final near = pi * s(clamp((q - .16) / .84)), free = pi * s(clamp(q / .84));
    final along = Float64List(_slices), up = Float64List(_slices);
    int bend = _slices;
    double x = 0, z = 0;
    const step = 540 / (_slices - 1);
    double angle(int i) => mix(near, free, i / (_slices - 1));
    for (int i = 0; i < _slices; i++) {
      along[i] = spine + x;
      up[i] = z;
      if (angle(i) > pi / 2 && bend == _slices) bend = i;
      final a = mix(angle(i), angle(min(i + 1, _slices - 1)), .5);
      x -= cos(a) * step;
      z += sin(a) * step;
    }
    double seen(double at, double height, double centre) =>
        centre + (at - centre) * _far / (_far - height);
    // Its shadow: first on the page under it, then on the one it falls on.
    final edge = seen(along.last, up.last, 270), high = sin(pi * q);
    void shadow(double x, double way, double a) => rect(
      way < 0 ? min(0, spine) : spine,
      0,
      way < 0 ? max(0, spine) : 540,
      960,
      grad(
        x,
        0,
        x + way * (70 + 130 * high),
        0,
        [0x2a1a0c, 0x2a1a0c],
        null,
        [.44 * a, 0],
      ),
    );
    shadow(min(edge, spine), -1, 1 - f * f);
    shadow(max(edge, spine), 1, sqrt(f) * s(clamp((1 - q) * 5)));
    void side(String id, int from, int to, double top, double bottom) {
      if (to - from < 1) return;
      final front = id == 'leaf front';
      final k = layers[id]!.width / 540;
      final mesh = Mesh(to - from + 1, _rows);
      for (int i = from; i <= to; i++) {
        final a = angle(i), away = i * step;
        // Less light the more it stands up; a little warmth comes through.
        final v = 1 - (front ? .34 : .44) * pow(sin(a), 1.4);
        final tone = Rgb(v, v * .985, v * .955).argb();
        for (int r = 0; r < _rows; r++) {
          final y = mix(top, bottom, r / (_rows - 1));
          mesh.put(
            i - from,
            r,
            seen(along[i], up[i], 270),
            seen(y, up[i], 480),
            tone,
          );
          final o = (r * mesh.cols + i - from) * 2;
          mesh.uv[o] = (front ? 540 - away : away) * k;
          mesh.uv[o + 1] = y * k;
        }
      }
      mesh.draw(c, _leaf[id]);
    }

    // From the spine outwards: what is further out lies over the rest.
    final rim = turn.from.page.bottom + _gap + _foot + view - 2;
    side('leaf front', 0, min(bend, _slices - 1), 0, min(960, rim));
    side('leaf back', bend, _slices - 1, 0, 960);
  }
}
