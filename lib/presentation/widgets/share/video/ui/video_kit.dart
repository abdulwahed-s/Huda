import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:huda/core/utils/in_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_still.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/share/video/engine/film_turn.dart';

import 'huda_slate.dart';

class VideoTool {
  const VideoTool(
    this.id,
    this.label,
    this.icon, {
    this.on = false,
    this.toggle = false,
    this.enabled = true,
    this.semantics,
  });
  final String id, label;
  final IconData icon;

  final bool on;

  final bool toggle;

  final bool enabled;

  final String? semantics;
}

class ToolRow extends StatelessWidget {
  const ToolRow({super.key, required this.tools, required this.onTap});
  final List<VideoTool> tools;
  final ValueChanged<VideoTool>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final style = theme.textTheme.labelMedium!;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double width(String v) => (TextPainter(
      text: TextSpan(text: v, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout()).width;

    Widget tool(VideoTool t) {
      final fill = t.on
          ? (theme.chipTheme.selectedColor ?? tokens.lit)
          : scheme.surfaceContainerHigh;
      final onTap = t.enabled ? this.onTap : null;
      final quiet = t.enabled ? 1.0 : .38;
      return Semantics(
        button: !t.toggle,
        enabled: t.enabled,
        toggled: t.toggle ? t.on : null,
        selected: t.toggle ? null : t.on,
        label: t.semantics,
        excludeSemantics: t.semantics != null,
        onTap: t.semantics == null || onTap == null ? null : () => onTap(t),
        child: InkWell(
          key: ValueKey('video_tool_${t.id}'),
          onTap: onTap == null
              ? null
              : () {
                  HudaHaptics.selection(context);
                  onTap(t);
                },
          borderRadius: BorderRadius.circular(tokens.radius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: tokens.motion.of(context, tokens.motion.short),
                  width: 56,
                  height: 32,
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: fill,
                  ),
                  child: Icon(
                    t.icon,
                    size: 20,
                    color: (t.on ? tokens.onChrome : scheme.onSurface)
                        .withValues(alpha: quiet),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.label,
                  maxLines: 1,
                  softWrap: false,
                  style: style.copyWith(
                    color: (t.on ? scheme.onSurface : scheme.onSurfaceVariant)
                        .withValues(alpha: quiet),
                    fontWeight: t.on ? FontWeight.w700 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final column = (box.maxWidth / tools.length).clamp(0.0, 96.0);
        final need = tools.map((t) => width(t.label)).reduce(math.max) + 12;
        if (need <= column) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final t in tools) SizedBox(width: column, child: tool(t)),
            ],
          );
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final t in tools)
                  SizedBox(width: math.max(64, need), child: tool(t)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ShareModeSwitch extends StatelessWidget {
  const ShareModeSwitch({
    super.key,
    required this.video,
    required this.onChanged,
    required this.image,
    required this.film,
  });
  final bool video;
  final ValueChanged<bool>? onChanged;
  final String image, film;

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
    key: const ValueKey('share_mode'),
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    segments: [
      ButtonSegment(
        value: false,
        label: Text(image, maxLines: 1, softWrap: false),
        icon: const Icon(Icons.image_outlined, size: 18),
      ),
      ButtonSegment(
        value: true,
        label: Text(film, maxLines: 1, softWrap: false),
        icon: HudaSlate(size: 18, closed: video),
      ),
    ],
    selected: {video},
    onSelectionChanged: onChanged == null
        ? null
        : (v) {
            HudaHaptics.selection(context);
            onChanged!(v.first);
          },
  );
}

class StagePill extends StatelessWidget {
  const StagePill({
    super.key,
    required this.text,
    this.icon,
    this.onTap,
    this.tabular = false,
    this.busy = false,
    this.label,
    this.toggled,
  });
  final IconData? icon;
  final String text;
  final VoidCallback? onTap;
  final bool tabular;

  final bool busy;

  final String? label;
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final shape = StadiumBorder(
      side: BorderSide(color: tokens.gilt.withValues(alpha: .35)),
    );
    final body = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(icon == null ? 10 : 6, 4, 10, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            SizedBox.square(
              dimension: 18,
              child: busy
                  ? Center(child: HudaLampSpinner(size: 13, color: tokens.gilt))
                  : Icon(icon, size: 18, color: tokens.gilt),
            ),
            const SizedBox(width: 2),
          ],
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.labelMedium?.copyWith(
                color: tokens.onChrome,
                fontFeatures: tabular
                    ? const [FontFeature.tabularFigures()]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
    return Material(
      color: tokens.chrome.withValues(alpha: .78),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? body
          : Semantics(
              container: true,
              button: toggled == null,
              toggled: toggled,
              label: label ?? text,
              value: label == null ? null : text,
              onTap: onTap,
              excludeSemantics: true,
              child: InkWell(
                onTap: () {
                  HudaHaptics.selection(context);
                  onTap!();
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 32),
                  child: body,
                ),
              ),
            ),
    );
  }
}

class FilmStage extends StatelessWidget {
  const FilmStage({
    super.key,
    required this.child,
    this.start,
    this.end = const [],
    this.lift = 1,
    this.clips = true,
    this.onTap,
    this.tapLabel,
  });
  final Widget child;

  final bool clips;
  final VoidCallback? onTap;

  final String? tapLabel;
  final Widget? start;
  final List<Widget> end;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final corner = context.tokens.radius.sm;
    final radius = BorderRadius.circular(corner);
    return LayoutBuilder(
      builder: (context, box) {
        var h = box.maxHeight, w = h * 9 / 16;
        if (w > box.maxWidth || !h.isFinite) {
          w = box.maxWidth;
          h = w * 16 / 9;
        }
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                if (lift > 0)
                  HudaStill(
                    bleed: 44 * lift,
                    hidden: (Offset.zero & Size(w, h)).deflate(corner),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: (dark ? .4 : .16) * lift,
                            ),
                            blurRadius: 20 * lift,
                            offset: Offset(0, 8 * lift),
                          ),
                        ],
                      ),
                    ),
                  ),
                Semantics(
                  button: tapLabel == null ? null : true,
                  label: tapLabel,
                  onTap: tapLabel == null ? null : onTap,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: onTap,
                    child: clips
                      ? ClipRRect(borderRadius: radius, child: child)
                      : child,
                  ),
                ),
                if (start != null || end.isNotEmpty)
                  PositionedDirectional(
                    bottom: 10,
                    start: 10,
                    end: 10,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: OverflowBar(
                        alignment: start == null
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.spaceBetween,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: 6,
                        overflowSpacing: 4,
                        children: [
                          ?start,
                          if (end.isNotEmpty)
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 6,
                              runSpacing: 4,
                              children: end,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class SettingsCard extends StatelessWidget {
  const SettingsCard(this.children, {super.key, this.footer});
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final space = context.tokens.space;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        HudaCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                children[i],
              ],
            ],
          ),
        ),
        if (footer case final footer?)
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              space.xxs,
              space.xs,
              space.xxs,
              0,
            ),
            child: Text(
              footer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class VideoSegments<T> extends StatelessWidget {
  const VideoSegments({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity(horizontal: -2, vertical: -2),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    segments: [
      for (final (i, v) in values.indexed)
        ButtonSegment(
          value: v,
          label: Text(labels[i], maxLines: 2, textAlign: TextAlign.center),
        ),
    ],
    selected: {selected},
    onSelectionChanged: onChanged == null
        ? null
        : (v) {
            HudaHaptics.selection(context);
            onChanged!(v.first);
          },
  );
}

class VideoDisclosure extends StatelessWidget {
  const VideoDisclosure({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: tokens.radius.control,
        side: BorderSide(
          color: scheme.outlineVariant,
          width: tokens.stroke.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(tokens.space.sm),
          child: Row(
            children: [
              Icon(icon, color: scheme.onSurface),
              SizedBox(width: tokens.space.sm),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Icon(
                rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: scheme.onSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PaintedReveal extends StatefulWidget {
  const PaintedReveal({
    super.key,
    required this.image,
    required this.progress,
    this.dim = false,
    this.corner = 0,
  });
  final ui.Image? image;
  final double progress;
  final bool dim;

  final double corner;

  @override
  State<PaintedReveal> createState() => _PaintedRevealState();
}

class _PaintedRevealState extends State<PaintedReveal>
    with SingleTickerProviderStateMixin {
  ({ui.Image image, PosterSketch? sketch, RevealPlates plates, bool dark})? _ready;
  (ui.Image, bool, bool)? _wanted;
  late final _shown = AnimationController(vsync: this, value: _target);

  double get _target => widget.dim ? 0 : widget.progress.clamp(0.0, 1.0);

  void _go() {
    final target = _target, away = (target - _shown.value).abs();
    if (away == 0) return;
    if (away < .04 && !_shown.isAnimating) {
      _shown.value = target;
      return;
    }
    final motion = context.tokens.motion;
    _shown.animateTo(
      target,
      duration: motion.of(context, motion.long),
      curve: Curves.easeOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draw();
  }

  @override
  void didUpdateWidget(PaintedReveal old) {
    super.didUpdateWidget(old);
    _draw();
    if (old.progress != widget.progress || old.dim != widget.dim) _go();
  }

  Future<void> _draw() async {
    final image = widget.image;
    if (image == null) return;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final key = (image, dark, widget.dim);
    if (key == _wanted) return;
    _wanted = key;
    final own = image.clone(), plates = RevealPlates();
    final sketch = await PosterSketch.of(own, dark: dark, dim: widget.dim);
    bool wanted() => mounted && key == _wanted;
    final next = (image: own, sketch: sketch, plates: plates, dark: dark);
    if (mounted && wanted()) {
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize) await _painter(next).prepare(box.size, wanted);
    }
    if (!wanted()) return _drop(next);
    setState(() {
      _drop(_ready);
      _ready = next;
    });
  }

  static void _drop(
    ({ui.Image image, PosterSketch? sketch, RevealPlates plates, bool dark})? old,
  ) {
    old?.image.dispose();
    old?.sketch?.dispose();
    old?.plates.dispose();
  }

  RevealPainter _painter(
    ({ui.Image image, PosterSketch? sketch, RevealPlates plates, bool dark}) of,
  ) => RevealPainter.of(
    _shown,
    image: of.image,
    sketch: of.sketch?.image,
    dark: of.dark,
    gilt: context.tokens.gilt,
    corner: widget.corner,
    plates: of.plates..ratio = MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void dispose() {
    _shown.dispose();
    _drop(_ready);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _ready;
    if (widget.image == null || ready == null) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: PosterSketch.paper(dark),
          borderRadius: BorderRadius.circular(widget.corner),
        ),
        child: const SizedBox.expand(),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _painter(ready)),
    );
  }
}

class PosterSketch {
  PosterSketch._(this.image);
  final ui.Image image;
  void dispose() => image.dispose();

  static Color paper(bool dark) =>
      dark ? const Color(0xff1f2427) : const Color(0xfff4ecdc);

  static Future<PosterSketch?> of(
    ui.Image image, {
    required bool dark,
    bool dim = false,
  }) async {
    final int w, h;
    final ByteData? data;
    try {
      w = image.width;
      h = image.height;
      data = await image.toByteData();
    } catch (_) {
      return null;
    }
    if (data == null) return null;
    final rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final out = kIsWeb
        ? pixels(rgba, w, h, dark: dark, dim: dim)
        : await _away(rgba, w, h, dark, dim);
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(out, w, h, ui.PixelFormat.rgba8888, done.complete);
    return PosterSketch._(await done.future);
  }

  static Future<Uint8List> _away(
    Uint8List rgba,
    int w,
    int h,
    bool dark,
    bool dim,
  ) {
    final handed = TransferableTypedData.fromList([rgba]);
    return inBackground(
      () => pixels(handed.materialize().asUint8List(), w, h, dark: dark, dim: dim),
    );
  }

  @visibleForTesting
  static Uint8List pixels(
    Uint8List rgba,
    int w,
    int h, {
    required bool dark,
    bool dim = false,
  }) {
    final gray = Float32List(w * h);
    for (var i = 0, j = 0; i < gray.length; i++, j += 4) {
      gray[i] = .3 * rgba[j] + .59 * rgba[j + 1] + .11 * rgba[j + 2];
    }
    final shift = w / 560, whole = shift.floor(), part = shift - whole;
    double at(int x, int y) =>
        gray[(y < 0 ? 0 : y) * w + (x < 0 ? 0 : x)];
    final ground = paper(dark);
    final base = [ground.r * 255, ground.g * 255, ground.b * 255];
    final wash = dark ? (dim ? .55 : .7) : (dim ? .62 : .72);
    final tone = dark ? const [.32, .32, .30] : const [.5, .47, .42];
    final lift = dark ? const [6.0, 8.0, 9.0] : const [128.0, 120.0, 104.0];
    final k = dim ? 2.4 : 2.8;
    final ink = dark ? const [.9, .86, .78] : const [.55, .62, .72];
    final out = Uint8List(w * h * 4);
    for (var y = 0, i = 0; y < h; y++) {
      final y1 = y - whole, y0 = y1 - 1;
      for (var x = 0; x < w; x++, i++) {
        final x1 = x - whole, x0 = x1 - 1;
        final moved =
            (at(x1, y1) * (1 - part) + at(x0, y1) * part) * (1 - part) +
            (at(x1, y0) * (1 - part) + at(x0, y0) * part) * part;
        final line = (gray[i] - moved).abs();
        for (var c = 0; c < 3; c++) {
          final p = base[c];
          final art = math.min(255.0, gray[i] * tone[c] + lift[c]) / 255;
          final mark = math.min(255.0, k * ink[c] * line) / 255;
          final washed = p + ((dark ? (255 - p) * art : p * (art - 1)) * wash);
          final v = dark
              ? washed + (255 - washed) * mark
              : washed * (1 - mark);
          out[i * 4 + c] = v.round().clamp(0, 255);
        }
        out[i * 4 + 3] = 255;
      }
    }
    return out;
  }
}

class RevealPlates {
  double ratio = 1;
  ui.Image? _paper, _whole, _mask, _line;
  Object? _paperKey, _wholeKey, _edgeKey;

  @visibleForTesting
  List<ui.Image?> get kept => [_paper, _mask, _line, _whole];

  void dispose() {
    for (final image in [_paper, _whole, _mask, _line]) {
      image?.dispose();
    }
    _paper = _whole = _mask = _line = null;
    _paperKey = _wholeKey = _edgeKey = null;
  }

  ui.Image _image(Size size, void Function(Canvas) paint) =>
      _drawn(size, paint, (picture, w, h) => picture.toImageSync(w, h));

  Future<ui.Image> _imageAhead(Size size, void Function(Canvas) paint) =>
      FilmTurn.take(() => _drawn(size, paint, (picture, w, h) => picture.toImage(w, h)));

  T _drawn<T>(
    Size size,
    void Function(Canvas) paint,
    T Function(ui.Picture picture, int width, int height) draw,
  ) {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder)..scale(ratio));
    final picture = recorder.endRecording();
    try {
      return draw(
        picture,
        math.max(1, (size.width * ratio).round()),
        math.max(1, (size.height * ratio).round()),
      );
    } finally {
      picture.dispose();
    }
  }
}

class RevealPainter extends CustomPainter {
  RevealPainter({
    required this.image,
    required this.sketch,
    required double progress,
    required this.dark,
    required this.gilt,
    this.corner = 0,
    this.plates,
  }) : _shown = AlwaysStoppedAnimation(progress);

  RevealPainter.of(
    this._shown, {
    required this.image,
    required this.sketch,
    required this.dark,
    required this.gilt,
    this.corner = 0,
    this.plates,
  }) : super(repaint: _shown);
  final ui.Image image;

  final ui.Image? sketch;
  final Animation<double> _shown;
  double get progress => _shown.value;
  final bool dark;
  final Color gilt;
  final double corner;
  final RevealPlates? plates;

  void _draw(Canvas canvas, Size size, Paint p, [ui.Image? other]) =>
      canvas.drawImageRect(
        other ?? image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Offset.zero & size,
        p..filterQuality = FilterQuality.medium,
      );

  void _paper(Canvas canvas, Size size) {
    final sketch = this.sketch;
    if (sketch == null) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = PosterSketch.paper(dark),
      );
    } else {
      _draw(canvas, size, Paint(), sketch);
    }

    final rnd = math.Random(11);
    final grain = Paint()
      ..color = (dark ? Colors.white : const Color(0xff5a4630)).withValues(
        alpha: .05,
      );
    final dots = (size.width * size.height / 90).round();
    for (var i = 0; i < dots; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        rnd.nextDouble() * .7 + .2,
        grain,
      );
    }
  }

  static double _front(Size size, double x) =>
      size.height *
      .02 *
      (.55 * math.sin(x / size.width * math.pi * 2 * 1.3 + .7) +
          .3 * math.sin(x / size.width * math.pi * 2 * 3.1 + 2.1) +
          .15 * math.sin(x / size.width * math.pi * 2 * 7.3));

  void _mask(Canvas canvas, Size size, double e) {
    final w = size.width, h = size.height;
    double front(double x, double drop) => e + drop + _front(size, x);
    Path region(double drop) {
      final p = Path()
        ..moveTo(0, 0)
        ..lineTo(w, 0);
      for (var x = w; x >= 0; x -= 3) {
        p.lineTo(x, front(x, drop));
      }
      return p..close();
    }

    final blooms = math.Random(5);
    final mask = Paint()
      ..color = Colors.white
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .012);
    canvas.drawPath(region(0), mask);
    for (var i = 0; i < 9; i++) {
      final x = w * (i + .3 + blooms.nextDouble() * .5) / 9;
      final r = h * (.012 + blooms.nextDouble() * .022);
      canvas.drawCircle(
        Offset(x, front(x, r * (.2 + blooms.nextDouble() * .7))),
        r,
        mask,
      );
    }
    canvas.drawPath(
      region(h * .035),
      Paint()
        ..color = Colors.white.withValues(alpha: .38)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .02),
    );
  }

  void _line(Canvas canvas, Size size, double e) {
    final w = size.width, h = size.height;
    final edge = Path()..moveTo(0, e + _front(size, 0));
    for (var x = 0.0; x <= w; x += 3) {
      edge.lineTo(x, e + _front(size, x));
    }
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .012
        ..color = gilt.withValues(alpha: dark ? .32 : .26)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .012),
    );
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = gilt.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .6),
    );
  }

  Object _paperKey(Size size) => (image, sketch, dark, size, plates!.ratio);
  Object _edgeKey(Size size) => (size, dark, gilt, plates!.ratio);

  static double _reach(Size size) => size.height * .14;
  static double _top(Size size) => size.height * .06;
  static double _at(Size size) => _top(size) + _reach(size) + 4;
  static Size _sheet(Size size) => Size(size.width, _at(size) + _reach(size));

  void _passed(Canvas c, Size size, ui.Image paper, ui.Image mask) {
    final dst = Offset.zero & size, w = size.width, top = _top(size);
    final k = mask.height / _sheet(size).height, wide = mask.width.toDouble();
    Rect from(double a, double b) => Rect.fromLTRB(0, a * k, wide, b * k);
    _plate(c, paper, Offset.zero & paper.size, dst);
    c.saveLayer(dst, Paint());
    _plate(c, mask, from(0, top), Rect.fromLTRB(0, 0, w, top));
    _plate(c, mask, from(top + 1, top + 2), Rect.fromLTRB(0, top, w, size.height));
    _draw(c, size, Paint()..blendMode = BlendMode.srcIn);
    c.restore();
  }

  Future<void> prepare(Size size, bool Function() wanted) async {
    final plates = this.plates;
    if (plates == null || kIsWeb || size.isEmpty) return;
    final paperKey = _paperKey(size), edgeKey = _edgeKey(size);
    final made = <ui.Image>[];
    for (final (area, paint) in <(Size, void Function(Canvas))>[
      (size, (c) => _paper(c, size)),
      (_sheet(size), (c) => _mask(c, size, _at(size))),
      (_sheet(size), (c) => _line(c, size, _at(size))),
      (size, (c) => _passed(c, size, made[0], made[1])),
    ]) {
      if (!wanted()) {
        for (final image in made) {
          image.dispose();
        }
        return;
      }
      made.add(await plates._imageAhead(area, paint));
    }
    plates
      ..dispose()
      .._paper = made[0]
      .._mask = made[1]
      .._line = made[2]
      .._whole = made[3]
      .._paperKey = paperKey
      .._edgeKey = edgeKey
      .._wholeKey = (paperKey, edgeKey);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (corner <= 0) return _reveal(canvas, size);
    final w = size.width, h = size.height, r = math.min(corner.ceilToDouble(), h / 2);
    final round = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner));
    for (final (from, to) in [(0.0, r), (r, h - r), (h - r, h)]) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, from, w, to), doAntiAlias: false);
      if (from == 0 || to == h) canvas.clipRRect(round);
      _reveal(canvas, size);
      canvas.restore();
    }
  }

  void _reveal(Canvas canvas, Size size) {
    if (progress >= 1) return _draw(canvas, size, Paint());

    final dst = Offset.zero & size;
    final w = size.width, h = size.height, plates = this.plates;
    final kept = plates != null && !kIsWeb;
    if (kept) {
      final key = _paperKey(size);
      if (plates._paperKey != key) {
        plates._paper?.dispose();
        plates._paper = plates._image(size, (c) => _paper(c, size));
        plates._paperKey = key;
      }
    }

    final e = h * progress;
    final reach = _reach(size), top = _top(size);
    if (!kept || e < top / 2) {
      if (kept) {
        _plate(canvas, plates._paper!, Offset.zero & plates._paper!.size, dst);
      } else {
        _paper(canvas, size);
      }
      if (progress <= 0) return;
      canvas.saveLayer(
        Rect.fromLTRB(0, 0, w, math.min(h, e + reach)),
        Paint(),
      );
      _mask(canvas, size, e);
      _draw(canvas, size, Paint()..blendMode = BlendMode.srcIn);
      canvas.restore();
      _line(canvas, size, e);
      return;
    }

    final at = _at(size), sheet = _sheet(size), key = _edgeKey(size);
    if (plates._edgeKey != key) {
      plates._mask?.dispose();
      plates._line?.dispose();
      plates
        .._mask = plates._image(sheet, (c) => _mask(c, size, at))
        .._line = plates._image(sheet, (c) => _line(c, size, at))
        .._edgeKey = key;
    }
    final paper = plates._paper!, mask = plates._mask!, line = plates._line!;
    final k = mask.height / sheet.height, wide = mask.width.toDouble();
    Rect from(double a, double b) => Rect.fromLTRB(0, a * k, wide, b * k);
    Rect part(ui.Image image, double a, double b) => Rect.fromLTRB(
      0,
      a / h * image.height,
      image.width.toDouble(),
      b / h * image.height,
    );
    final a = math.max(0.0, e - reach), b = math.min(h, e + reach);
    void revealed(Rect area) => canvas.drawImageRect(
      image,
      part(image, area.top, area.bottom),
      area,
      Paint()
        ..isAntiAlias = false
        ..blendMode = BlendMode.srcIn
        ..filterQuality = FilterQuality.medium,
    );
    final edge = Rect.fromLTRB(0, a, w, b);
    void slide(ui.Image image) =>
        _plate(canvas, image, from(at - e + a, at - e + b), edge);

    if (e < reach + top) {
      final area = Rect.fromLTRB(0, 0, w, b), middle = wide / 2;
      _plate(canvas, paper, Offset.zero & paper.size, dst);
      canvas.saveLayer(area, Paint());
      if (a > 0) {
        _plate(
          canvas,
          mask,
          from(top + 1, top + 2),
          Rect.fromLTRB(0, 0, w, a),
        );
      }
      slide(mask);
      canvas.drawImageRect(
        mask,
        Rect.fromLTRB(middle, 0, middle + 1, top * k),
        Rect.fromLTRB(0, 0, w, top),
        Paint()
          ..isAntiAlias = false
          ..blendMode = BlendMode.dstIn
          ..filterQuality = FilterQuality.low,
      );
      revealed(area);
      canvas.restore();
      return slide(line);
    }

    final whole = (plates._paperKey, plates._edgeKey);
    if (plates._wholeKey != whole) {
      plates._whole?.dispose();
      plates._whole = plates._image(size, (c) => _passed(c, size, paper, mask));
      plates._wholeKey = whole;
    }

    final done = plates._whole!;
    _plate(canvas, done, part(done, 0, a), Rect.fromLTRB(0, 0, w, a));
    _plate(canvas, paper, part(paper, a, h), Rect.fromLTRB(0, a, w, h));
    canvas.saveLayer(edge, Paint());
    slide(mask);
    revealed(edge);
    canvas.restore();
    slide(line);
  }

  static void _plate(Canvas canvas, ui.Image image, Rect from, Rect to) =>
      canvas.drawImageRect(
        image,
        from,
        to,
        Paint()
          ..isAntiAlias = false
          ..filterQuality = FilterQuality.low,
      );

  @override
  bool shouldRepaint(RevealPainter old) =>
      old.image != image ||
      old.sketch != sketch ||
      old.progress != progress ||
      old.dark != dark ||
      old.gilt != gilt ||
      old.corner != corner ||
      old.plates != plates;
}

extension on ui.Image {
  Size get size => Size(width.toDouble(), height.toDouble());
}
