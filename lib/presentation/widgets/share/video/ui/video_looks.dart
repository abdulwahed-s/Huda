import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/share/video/quran/quran_film.dart';

import 'video_maker.dart';
import 'video_texts.dart';

/// A look by its small picture and its name.
class LookTile extends StatelessWidget {
  const LookTile({
    super.key,
    required this.maker,
    required this.look,
    required this.onChosen,
    required this.width,
  });
  final VideoMaker maker;
  final QuranLook look;
  final ValueChanged<QuranLook> onChosen;

  /// The picture's; the ring of the chosen one and its name need more.
  final double width;

  static const _ring = 4.5, _beside = 4.0, _under = 3.0;
  static double span(double width) => width + (_ring + _beside) * 2;

  static TextStyle _style(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium!.copyWith(height: 1.12);

  static (Object, double)? _measured;

  /// The text size that is asked for, and how wide the names of all looks are
  /// in it: each in two lines at most, with no word broken.
  static (double, double) _names(BuildContext context) {
    final l = AppLocalizations.of(context)!, style = _style(context);
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final key = (l.localeName, size, style.fontFamily);
    if (_measured case (final of, final wide) when of == key) {
      return (size, wide);
    }
    final line = TextPainter(textDirection: Directionality.of(context));
    double wide(Iterable<String> words) {
      line
        ..text = TextSpan(
          text: words.join(' '),
          style: style.copyWith(fontSize: size),
        )
        ..layout();
      return line.width;
    }

    double most = 0;
    for (final look in QuranLook.shown) {
      final words = videoLookName(l, look).split(' ');
      double best = wide(words);
      for (int i = 1; i < words.length; i++) {
        best = math.min(
          best,
          math.max(wide(words.take(i)), wide(words.skip(i))),
        );
      }
      most = math.max(most, best);
    }
    line.dispose();
    _measured = (key, most);
    return (size, most);
  }

  /// One size for all names, at which none is cut under pictures of [width].
  static double _size(BuildContext context, double width) {
    final (size, wide) = _names(context);
    return size * math.min(1, (span(width) - 2) / wide);
  }

  /// How wide the pictures are in a row: a little wider than they must be
  /// where the names need it.
  static double inRow(BuildContext context) =>
      (_names(context).$2 + 2 - span(0)).clamp(56, 84);

  static double height(BuildContext context, double width) =>
      width * 16 / 9 +
      _ring * 2 +
      _under +
      _size(context, width) * 1.12 * 2 +
      3;

  void _choose(BuildContext context) {
    HudaHaptics.selection(context);
    if (maker.available(look)) return onChosen(look);
    showHudaToast(
      context,
      message: AppLocalizations.of(context)!.videoNeedsMushaf,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final digits = VideoDigits.of(context);
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? tokens.gilt : theme.colorScheme.primary;
    final available = maker.available(look);
    final chosen = maker.options.look == look;
    final name = videoLookName(l, look);
    return SizedBox(
      width: span(width),
      child: Semantics(
        // No `button` flag: desktop engines rank it above checked state, so
        // macOS read a plain button with no selection.
        container: true,
        selected: chosen,
        checked: chosen,
        inMutuallyExclusiveGroup: true,
        onTap: () => _choose(context),
        label: name,
        hint: available ? null : l.videoNeedsMushaf,
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('video_look_${look.name}'),
          borderRadius: BorderRadius.circular(9),
          onTap: () => _choose(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: tokens.motion.of(context, tokens.motion.short),
                width: width + _ring * 2,
                padding: const EdgeInsets.all(_ring - 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: chosen ? accent : accent.withValues(alpha: 0),
                    width: 2,
                  ),
                ),
                child: available
                    ? VideoStill(
                        stillKey: (
                          'look',
                          look,
                          look.mushaf ? maker.mushaf?.pack : null,
                          (maker.subject as QuranVideoSubject).surah,
                          maker.lookAyah,
                          digits.system,
                          l.localeName,
                        ),
                        film: () => maker.lookFilm(l, digits, look),
                        time: (film) => (film as QuranFilm).page.still,
                        width: 192,
                        radius: 5,
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: AspectRatio(
                          aspectRatio: 9 / 16,
                          child: Image.asset(
                            'assets/images/video_mushaf.webp',
                            fit: BoxFit.cover,
                            opacity: const AlwaysStoppedAnimation(.45),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: _under),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: _style(context).copyWith(
                  fontSize: _size(context, width),
                  color: chosen
                      ? accent
                      : available
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every look in a row under the film, one tap each.
class LookStrip extends StatefulWidget {
  const LookStrip({super.key, required this.maker, required this.onChosen});
  final VideoMaker maker;
  final ValueChanged<QuranLook> onChosen;

  @override
  State<LookStrip> createState() => _LookStripState();
}

class _LookStripState extends State<LookStrip> {
  late double _width, _pitch;
  late final ScrollController _scroll = ScrollController();
  QuranLook? _seen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _width = LookTile.inRow(context);
    _pitch = LookTile.span(_width);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(jump: true));
  }

  @override
  void didUpdateWidget(LookStrip old) {
    super.didUpdateWidget(old);
    if (widget.maker.options.look != _seen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  /// Brings the chosen look into view, with a part of its neighbour.
  void _show({bool jump = false}) {
    if (!mounted || !_scroll.hasClients) return;
    final look = _seen = widget.maker.options.look;
    final i = QuranLook.shown.indexOf(look ?? QuranLook.shown.first);
    if (i < 0) return;
    final at = _scroll.position, start = i * _pitch;
    final least = start + _pitch * 1.6 - at.viewportDimension;
    final double target = at.pixels
        .clamp(least, math.max(start - _pitch * .6, least))
        .clamp(at.minScrollExtent, at.maxScrollExtent)
        .toDouble();
    if ((target - at.pixels).abs() < 1) return;
    final motion = context.tokens.motion;
    final time = motion.of(context, motion.medium);
    if (jump || time == Duration.zero) {
      _scroll.jumpTo(target);
    } else {
      unawaited(
        _scroll.animateTo(target, duration: time, curve: Curves.easeInOutCubic),
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LookTile.height(context, _width),
    child: ScrollConfiguration(
      // A mouse can drag it too.
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(dragDevices: {...PointerDeviceKind.values}, scrollbars: false),
      child: ListView.builder(
        key: const ValueKey('video_looks'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.tokens.space.sm),
        itemExtent: _pitch,
        itemCount: QuranLook.shown.length,
        itemBuilder: (context, i) => LookTile(
          maker: widget.maker,
          look: QuranLook.shown[i],
          width: _width,
          onChosen: widget.onChosen,
        ),
      ),
    ),
  );
}

/// Every look at once, for wide windows.
class LookGrid extends StatelessWidget {
  const LookGrid({super.key, required this.maker, required this.onChosen});
  final VideoMaker maker;
  final ValueChanged<QuranLook> onChosen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final extra = LookTile.span(0);
      final across = math.max(3, (box.maxWidth / (72 + extra)).floor());
      final width = math.min(96.0, box.maxWidth / across - extra);
      return Wrap(
        runSpacing: context.tokens.space.sm,
        children: [
          for (final look in QuranLook.shown)
            LookTile(
              maker: maker,
              look: look,
              width: width,
              onChosen: onChosen,
            ),
        ],
      );
    },
  );
}
