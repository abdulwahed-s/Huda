import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';

/// What the picker knows about one format's series.
enum ShareFormatStatus { unknown, ready, tooLong, failed }

/// The share format picker: Story, Post, Square and Card, each drawn at
/// its own aspect ratio. Lantern: the chosen format is lit (chrome), the
/// others are quiet outlined tiles. A tile can show its image count.
class ShareFormatPicker extends StatelessWidget {
  const ShareFormatPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.counts = const {},
    this.status = const {},
    this.formats = ShareFormat.values,
  });

  final ShareFormat value;
  final ValueChanged<ShareFormat>? onChanged;

  /// Image count per format, once known.
  final Map<ShareFormat, int> counts;
  final Map<ShareFormat, ShareFormatStatus> status;
  final List<ShareFormat> formats;

  static String label(AppLocalizations l10n, ShareFormat format) =>
      switch (format) {
        ShareFormat.story => l10n.shareFormatStory,
        ShareFormat.post => l10n.shareFormatPost,
        ShareFormat.square => l10n.shareFormatSquare,
        ShareFormat.card => l10n.shareFormatCard,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    Widget tile(ShareFormat format) => _FormatTile(
      key: ValueKey('share_format_${format.name}'),
      format: format,
      label: label(l10n, format),
      detail: _detail(context, format),
      selected: format == value,
      onTap: onChanged == null
          ? null
          : () {
              if (format == value) return;
              HudaHaptics.selection(context);
              onChanged!(format);
            },
    );
    Widget row(List<ShareFormat> formats) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < formats.length; i++) ...[
            if (i > 0) SizedBox(width: space.xs),
            Expanded(child: tile(formats[i])),
          ],
        ],
      ),
    );
    return Semantics(
      container: true,
      label: l10n.shareFormat,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Too narrow for a row of tiles that can show "5 images": two
          // rows of two (the side column on tablets and desktops).
          final perTile =
              (constraints.maxWidth - space.xs * (formats.length - 1)) /
              formats.length;
          final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
          if (perTile >= minTileWidth * scale || formats.length < 4) {
            return row(formats);
          }
          final half = (formats.length + 1) ~/ 2;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(formats.sublist(0, half)),
              SizedBox(height: space.xs),
              row(formats.sublist(half)),
            ],
          );
        },
      ),
    );
  }

  /// The narrowest tile that still fits its detail line.
  static const minTileWidth = 76.0;

  String? _detail(BuildContext context, ShareFormat format) {
    final l10n = AppLocalizations.of(context)!;
    return switch (status[format]) {
      ShareFormatStatus.tooLong => l10n.shareTooLong,
      ShareFormatStatus.failed => l10n.shareFormatFailed,
      ShareFormatStatus.ready when counts[format] != null =>
        context.hudaFormat.localize(l10n.shareImageCount(counts[format]!)),
      _ => null,
    };
  }
}

class _FormatTile extends StatelessWidget {
  const _FormatTile({
    super.key,
    required this.format,
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final ShareFormat format;
  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final motion = tokens.motion;
    final change = motion.of(context, motion.short);
    final radius = BorderRadius.circular(tokens.radius.md);
    final ink = selected ? tokens.onChrome : scheme.onSurface;
    final muted = selected ? tokens.onChromeMuted : scheme.onSurfaceVariant;
    final detail = this.detail;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: detail == null ? label : '$label, $detail',
      excludeSemantics: true,
      child: HudaPressable(
        enabled: onTap != null,
        child: AnimatedContainer(
          duration: change,
          curve: motion.standard,
          decoration: BoxDecoration(
            color: selected ? tokens.lit : Colors.transparent,
            borderRadius: radius,
            border: Border.all(color: selected ? tokens.lit : scheme.outline),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 26,
                        child: Center(
                          child: CustomPaint(
                            size: _glyphSize(format),
                            painter: _FormatGlyphPainter(
                              color: ink,
                              auto: format.autoHeight,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: ink,
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: change,
                        // A rapid style change can repeat a count while its
                        // previous appearance is still fading away.
                        transitionBuilder: _fadeCount,
                        child: detail == null
                            ? const SizedBox(height: 2)
                            : Padding(
                                key: ValueKey(detail),
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  detail,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: muted,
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
        ),
      ),
    );
  }

  static Widget _fadeCount(Widget child, Animation<double> animation) =>
      FadeTransition(key: ObjectKey(animation), opacity: animation, child: child);

  /// The glyph at the format's own aspect ratio, 26 tall at most.
  static Size _glyphSize(ShareFormat format) => switch (format) {
    ShareFormat.story => const Size(26 * 9 / 16, 26),
    ShareFormat.post => const Size(22 * 4 / 5, 22),
    ShareFormat.square => const Size(18, 18),
    ShareFormat.card => const Size(13, 26),
  };
}

/// A page outline at the format's aspect. The Card's open, dashed foot says
/// "as tall as it needs".
class _FormatGlyphPainter extends CustomPainter {
  const _FormatGlyphPainter({required this.color, required this.auto});

  final Color color;
  final bool auto;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;
    final rect = (Offset.zero & size).deflate(0.75);
    final r = const Radius.circular(2);
    if (!auto) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, r), paint);
      return;
    }
    final solid = rect.top + rect.height * 0.62;
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, solid)
        ..lineTo(rect.left, rect.top + 2)
        ..arcToPoint(Offset(rect.left + 2, rect.top), radius: r)
        ..lineTo(rect.right - 2, rect.top)
        ..arcToPoint(Offset(rect.right, rect.top + 2), radius: r)
        ..lineTo(rect.right, solid),
      paint,
    );
    for (var y = solid + 2.5; y < rect.bottom; y += 4) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.left, y + 1.5), paint);
      canvas.drawLine(
        Offset(rect.right, y),
        Offset(rect.right, y + 1.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_FormatGlyphPainter old) =>
      old.color != color || old.auto != auto;
}
