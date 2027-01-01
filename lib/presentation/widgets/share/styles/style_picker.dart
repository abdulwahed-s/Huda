import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

import '../share_image_capture.dart';
import '../share_pagination.dart';
import '../share_series.dart';
import '../share_style.dart';
import 'screen.dart';
import 'catalogue.dart';
import 'day_style.dart';
import 'palette.dart';
import 'print_style.dart';

class ShareStylePicker extends StatefulWidget {
  const ShareStylePicker({
    super.key,
    required this.content,
    required this.selected,
    required this.format,
    required this.captureContext,
    required this.onChanged,
    required this.resolve,
    required this.fontRevision,
    this.notice,
    this.heading = true,
  });
  final ShareContent content;
  final ShareStyle selected;
  final ShareFormat format;
  final BuildContext captureContext;
  final ValueChanged<ShareStyle>? onChanged;
  final ShareStyle Function(ShareStyle) resolve;
  final int fontRevision;
  final String? notice;

  /// Whether the picker names itself; off where its sheet already does.
  final bool heading;

  @override
  State<ShareStylePicker> createState() => _ShareStylePickerState();
}

class _ShareStylePickerState extends State<ShareStylePicker> {
  final _cache = <(String, ShareFormat), Future<Uint8List?>>{};
  final _pending = <(String, ShareFormat), BuildContext>{};
  bool _initialized = false;
  final _last = <String, ShareStyle>{};
  late final ScrollController _scroll;
  int _revision = 0;
  late Future<void> _queue;
  final _start = Completer<void>();
  late final Timer _entrance;

  @override
  void initState() {
    super.initState();
    _queue = _start.future;
    _entrance = Timer(const Duration(milliseconds: 450), _start.complete);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final scale = (MediaQuery.textScalerOf(context).scale(12) / 12).clamp(1, 3);
    final i = ShareCatalogue.fitting(
      widget.content,
    ).indexWhere((d) => d.contains(widget.selected));
    _scroll = ScrollController(
      initialScrollOffset: i > 0 ? (i - .5) * 108.0 * scale : 0,
    );
  }

  @override
  void didUpdateWidget(ShareStylePicker old) {
    super.didUpdateWidget(old);
    final changed = old.content.cacheKey != widget.content.cacheKey ||
        old.fontRevision != widget.fontRevision;
    if (changed || old.format != widget.format) {
      _revision++;
      _cache.removeWhere((key, _) => changed || _pending.containsKey(key));
      _pending.clear();
      // Visible tiles in the new format can start even when an old raster
      // is still finishing. Completed rasters survive a format round trip.
      _queue = _start.future;
    }
  }

  @override
  void dispose() {
    _entrance.cancel();
    _scroll.dispose();
    super.dispose();
  }

  // Queue only visible tiles. One probe and a small raster at a time, with
  // the same page geometry and line breaks as a full export.
  Future<Uint8List?> _thumbnail(BuildContext tile, ShareStyle choice) {
    final format = widget.format;
    final key = (choice.id, format);
    if (_pending.containsKey(key)) _pending[key] = tile;
    return _cache.putIfAbsent(key, () {
      _pending[key] = tile;
      final version = _revision;
      bool valid() =>
          mounted &&
          version == _revision &&
          _pending[key]?.mounted == true &&
          widget.captureContext.mounted;
      final result = _queue.then((_) async {
        if (!mounted || !valid()) return null;
        final style = widget.resolve(choice);
        final screen = widget.captureContext;
        if (!screen.mounted) return null;
        if (style is PrayerDayStyle) {
          return ShareImageCapture.capturePng(
            context: screen,
            card: style.card(widget.content as PrayerDayContent, format),
            width: ShareFormat.width,
            pixelRatio: .5,
          );
        }
        final layout = await measureShareSeries(
          context: screen,
          style: style,
          content: widget.content,
          format: format,
          // A format change can put a range over the export budget. Its
          // first page still makes a valid thumbnail while the user trims.
          maxPages: widget.content is QuranShareContent
              ? (widget.content as QuranShareContent).length * 2 + 10
              : 10,
          breath: shareFrameBreath(const Duration(milliseconds: 3)),
        );
        if (!screen.mounted || !valid() || layout.tooLong) return null;
        final page = layout.page(style, widget.content, 0);
        return layout.capturePage(
          screen,
          style,
          widget.content,
          0,
          () => ShareImageCapture.capturePng(
            context: screen,
            card: page,
            width: ShareFormat.width,
            pixelRatio: .5,
          ),
        );
      });
      void finish(Uint8List? bytes) {
        if (version != _revision) return;
        _pending.remove(key);
        if (bytes == null) _cache.remove(key);
      }
      _queue = result.then<void>(finish, onError: (Object _) => finish(null));
      return result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), tokens = context.tokens;
    final l = AppLocalizations.of(context)!;
    final entries = ShareCatalogue.fitting(widget.content);
    final current = entries.firstWhere((d) => d.contains(widget.selected));
    _last[current.key] = widget.selected;
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final label = theme.textTheme.labelMedium!.copyWith(height: 1.3);
    final radius = BorderRadius.circular(tokens.radius.md);
    final enabled = widget.onChanged != null;
    void select(ShareStyle s) {
      if (s.id == widget.selected.id) return;
      HudaHaptics.selection(context);
      widget.onChanged?.call(s);
    }

    final selected = widget.selected;
    final lattice = selected is PrintStyle && selected.design == Design.mashrabiya
        ? selected
        : null;
    Widget chip(
      String key,
      String title,
      ShareStyle variant,
      Widget swatch, {
      bool fillCell = false,
    }) {
      final active = variant.id == selected.id;
      final caption = Text(
        title,
        style: label.copyWith(
          color: active ? tokens.onChrome : theme.colorScheme.onSurface,
        ),
      );
      return ChoiceChip(
        key: ValueKey(key),
        selected: active,
        onSelected: enabled ? (_) => select(variant) : null,
        label: fillCell
            ? Align(alignment: AlignmentDirectional.centerStart, child: caption)
            : caption,
        showCheckmark: false,
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? tokens.lit
              : theme.colorScheme.surface,
        ),
        side: BorderSide(
          color: active ? tokens.gilt : theme.colorScheme.outlineVariant,
        ),
        labelPadding: const EdgeInsetsDirectional.only(start: 5, end: 3),
        avatar: swatch,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.heading)
              Text(l.shareStyle, style: theme.textTheme.labelLarge),
            if (widget.notice case final notice?) ...[
              if (widget.heading) SizedBox(width: tokens.space.sm),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    notice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: tokens.space.xs),
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(
            context,
          ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          child: SizedBox(
            height: 74 + 38 * scale,
            child: ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              scrollCacheExtent: const ScrollCacheExtent.pixels(0),
              itemCount: entries.length,
              itemExtent: 108 * scale.clamp(1, 3),
              itemBuilder: (context, i) {
                final entry = entries[i], active = entry == current;
                final variant = _last[entry.key] ?? entry.variants.first;
                final name = entry.label(l);
                return Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: tokens.space.xs,
                    bottom: 4,
                  ),
                  child: Semantics(
                    selected: active,
                    button: true,
                    label: name,
                    child: Material(
                      color: active ? tokens.lit : theme.colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: BorderSide(
                          color: active
                              ? tokens.gilt
                              : theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: InkWell(
                        key: ValueKey('share_style_${entry.key}'),
                        borderRadius: radius,
                        onTap: enabled ? () => select(variant) : null,
                        child: ExcludeSemantics(
                          child: Column(
                            children: [
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 54,
                                child: Builder(
                                  key: ValueKey((variant.id, _revision)),
                                  builder: (tile) => FutureBuilder<Uint8List?>(
                                    future: _thumbnail(tile, variant),
                                    builder: (context, snapshot) {
                                      final bytes = snapshot.data;
                                      if (bytes != null) {
                                        return Image.memory(
                                          bytes,
                                          height: 54,
                                          fit: BoxFit.contain,
                                        );
                                      }
                                      return Icon(
                                        Icons.image_outlined,
                                        color: active
                                            ? tokens.onChromeMuted
                                            : theme.colorScheme.onSurfaceVariant,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: Text(
                                      name,
                                      textAlign: TextAlign.center,
                                      style: label.copyWith(
                                        color: active
                                            ? tokens.onChrome
                                            : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (current.variants.length > 1)
          Wrap(
            spacing: tokens.space.sm,
            children: [
              for (final variant in current.variants)
                if (ShareDesign.mood(variant) case final m?
                    when lattice == null ||
                        (variant as PrintStyle).pattern == lattice.pattern)
                  chip(
                    'share_mood_${m.id}',
                    m.label(l),
                    variant,
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [m.base, if (selected case PrintStyle(:final design)) design.drop(m) else m.glaze],
                          // Cloth and paper keep a clean edge: blended, the
                          // dark ones all turn the same grey.
                          stops: selected is PrintStyle && selected.craft != null ? const [.6, .62] : null,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: m.gold),
                      ),
                      child: const SizedBox.square(dimension: 16),
                    ),
                  ),
            ],
          ),
        if (lattice != null) ...[
          SizedBox(height: tokens.space.xs),
          Text(l.sharePattern, style: theme.textTheme.labelLarge),
          LayoutBuilder(
            builder: (context, bounds) {
              final gap = tokens.space.sm;
              final room = bounds.maxWidth / scale;
              final columns = room >= 570 ? 4 : room >= 284 ? 2 : 1;
              final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                children: [
                  for (final pattern in LatticePattern.values)
                    SizedBox(
                      width: width,
                      child: chip(
                        'share_pattern_${pattern.name}',
                        pattern.label(l),
                        PrintStyle(lattice.design, lattice.mood, pattern: pattern),
                        CustomPaint(
                          size: const Size.square(24),
                          painter: LatticeTile(pattern, lattice.mood),
                        ),
                        fillCell: true,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}
