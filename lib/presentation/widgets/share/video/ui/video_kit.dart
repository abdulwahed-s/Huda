import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';

import 'huda_slate.dart';

/// One tool under the stage: Verses (Names on a card), Reciter, Nature,
/// Options.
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

  /// Its sheet is open, or it is switched on (the stadium fills).
  final bool on;

  /// It switches something on and off instead of opening a sheet.
  final bool toggle;

  /// Off where it has no use; it keeps its place.
  final bool enabled;

  /// Said instead of [label], where the row only has room for a short word.
  final String? semantics;
}

/// The studio's tools on one row: icon above label in equal columns, the
/// icon in a soft stadium that fills with the chip colour while its sheet
/// is open. Four fit at 360 in every language; when a label can't fit its
/// column (large text) the row keeps one line and scrolls sideways.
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
                  // The lit stadium takes the lit text colour, never the
                  // default primary (owner M2: the icon must read).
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
        // Columns stay a calm width on wide sheets and three-tool rows.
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

/// Image | Video, at the end of the share sheet's title row.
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

/// A small chrome mark on the art: Preview / Play, the length, the parts.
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

  /// A lamp turns in place of the icon.
  final bool busy;

  /// What tapping it does, for screen readers, when [text] is only a time.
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

/// The film on the stage at 9:16, as large as the room allows, with its
/// marks along the bottom: [start] (Preview / Play) and [end] (parts,
/// length). The film itself can be tapped too ([onTap]).
class FilmStage extends StatelessWidget {
  const FilmStage({
    super.key,
    required this.child,
    this.start,
    this.end = const [],
    this.lift = 1,
    this.onTap,
    this.tapLabel,
  });
  final Widget child;
  final VoidCallback? onTap;

  /// What a tap on the film does, for screen readers; null where [start]
  /// already says and does the same.
  final String? tapLabel;
  final Widget? start;
  final List<Widget> end;
  final double lift;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(context.tokens.radius.sm);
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
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  if (lift > 0)
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: (dark ? .4 : .16) * lift,
                      ),
                      blurRadius: 20 * lift,
                      offset: Offset(0, 8 * lift),
                    ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    button: tapLabel == null ? null : true,
                    label: tapLabel,
                    onTap: tapLabel == null ? null : onTap,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: onTap,
                      child: ClipRRect(borderRadius: radius, child: child),
                    ),
                  ),
                  if (start != null || end.isNotEmpty)
                    PositionedDirectional(
                      bottom: 10,
                      start: 10,
                      end: 10,
                      // Marks on the art stay small with large text.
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
          ),
        );
      },
    );
  }
}

/// The app's Settings grammar: rows on one card, dividers between, and
/// an optional footer line under the card.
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

/// A compact segmented choice (Quality, part length, Recited | Silent).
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
          // Two lines where large text leaves too little room for one.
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

/// A one-line row that opens its own sheet (Verses and Reciter in the
/// wide side column).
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

/// While a film is made its poster is painted in: a warm sketch on paper
/// (pencil lines from the art itself and a faint wash), and colour washing
/// down over it with a soft, uneven watercolour front and a gilt glow.
/// [progress] 0 is the sketch alone (also a video that stopped), 1 the
/// finished colour.
class PaintedReveal extends StatefulWidget {
  const PaintedReveal({
    super.key,
    required this.image,
    required this.progress,
    this.dim = false,
  });
  final ui.Image? image;
  final double progress;
  final bool dim;

  @override
  State<PaintedReveal> createState() => _PaintedRevealState();
}

class _PaintedRevealState extends State<PaintedReveal> {
  PosterSketch? _sketch;
  (ui.Image, bool, bool)? _wanted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _draw();
  }

  @override
  void didUpdateWidget(PaintedReveal old) {
    super.didUpdateWidget(old);
    _draw();
  }

  Future<void> _draw() async {
    final image = widget.image;
    if (image == null) return;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final key = (image, dark, widget.dim);
    if (key == _wanted) return;
    _wanted = key;
    final sketch = await PosterSketch.of(image, dark: dark, dim: widget.dim);
    if (sketch == null) return;
    if (!mounted || key != _wanted) return sketch.dispose();
    setState(() {
      _sketch?.dispose();
      _sketch = sketch;
    });
  }

  @override
  void dispose() {
    _sketch?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tokens = context.tokens;
    final image = widget.image;
    if (image == null) return ColoredBox(color: PosterSketch.paper(dark));
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.dim ? 0 : widget.progress.clamp(0.0, 1.0)),
      duration: tokens.motion.of(context, tokens.motion.long),
      curve: Curves.easeOut,
      builder: (context, value, _) => CustomPaint(
        size: Size.infinite,
        painter: RevealPainter(
          image: image,
          sketch: _sketch?.image,
          progress: value,
          dark: dark,
          gilt: tokens.gilt,
        ),
      ),
    );
  }
}

/// The poster as a pencil sketch on paper: a faint warm wash of its values,
/// and lines where it differs from itself shifted a hair.
///
/// It is computed once, not blended while painting: blend modes that read
/// the canvas back (difference, multiply, screen) apply twice along the seam
/// of a rectangle's two triangles on some phone GPUs (seen on a Mali), which
/// drew a line from corner to corner.
class PosterSketch {
  PosterSketch._(this.image);
  final ui.Image image;
  void dispose() => image.dispose();

  static Color paper(bool dark) =>
      dark ? const Color(0xff1f2427) : const Color(0xfff4ecdc);

  /// Null when the image was closed before it was read.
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
    final out = pixels(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      w,
      h,
      dark: dark,
      dim: dim,
    );
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(out, w, h, ui.PixelFormat.rgba8888, done.complete);
    return PosterSketch._(await done.future);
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
    final lift = dark ? const [6, 8, 9] : const [128, 120, 104];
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
          final art = math.min(255, gray[i] * tone[c] + lift[c]) / 255;
          final mark = math.min(255, k * ink[c] * line) / 255;
          // Screened on dark paper, multiplied on light.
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

class RevealPainter extends CustomPainter {
  RevealPainter({
    required this.image,
    required this.sketch,
    required this.progress,
    required this.dark,
    required this.gilt,
  });
  final ui.Image image;

  /// Null for the moment it is being drawn: the paper alone.
  final ui.Image? sketch;
  final double progress;
  final bool dark;
  final Color gilt;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final dst = Offset.zero & size;
    final from = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    void draw(Paint p, [ui.Image? other]) => canvas.drawImageRect(
      other ?? image,
      from,
      dst,
      p..filterQuality = FilterQuality.medium,
    );

    if (progress >= 1) {
      draw(Paint());
      return;
    }

    final sketch = this.sketch;
    if (sketch == null) {
      canvas.drawRect(dst, Paint()..color = PosterSketch.paper(dark));
    } else {
      draw(Paint(), sketch);
    }

    // Paper grain (seeded: the same on every frame).
    final rnd = math.Random(11);
    final grain = Paint()
      ..color = (dark ? Colors.white : const Color(0xff5a4630)).withValues(
        alpha: .05,
      );
    final dots = (size.width * size.height / 90).round();
    final points = <Offset>[];
    final radii = <double>[];
    for (var i = 0; i < dots; i++) {
      points.add(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
      );
      radii.add(rnd.nextDouble() * .7 + .2);
    }
    for (var i = 0; i < dots; i++) {
      canvas.drawCircle(points[i], radii[i], grain);
    }

    if (progress <= 0) return;

    // Colour washes down: an uneven front, blooms bleeding past it, and a
    // second, paler front still wet below.
    final w = size.width, h = size.height;
    final e = h * progress;
    final amp = h * .02;
    double front(double x, double drop) =>
        e +
        drop +
        amp *
            (.55 * math.sin(x / w * math.pi * 2 * 1.3 + .7) +
                .3 * math.sin(x / w * math.pi * 2 * 3.1 + 2.1) +
                .15 * math.sin(x / w * math.pi * 2 * 7.3));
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
    canvas.saveLayer(dst, Paint());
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
    draw(Paint()..blendMode = BlendMode.srcIn);
    canvas.restore();

    // A soft gilt glow along the wet edge.
    final edge = Path()..moveTo(0, front(0, 0));
    for (var x = 0.0; x <= w; x += 3) {
      edge.lineTo(x, front(x, 0));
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

  @override
  bool shouldRepaint(RevealPainter old) =>
      old.image != image ||
      old.sketch != sketch ||
      old.progress != progress ||
      old.dark != dark ||
      old.gilt != gilt;
}
