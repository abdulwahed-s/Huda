import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/video/video_render_jobs.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_art.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_texts.dart';

/// The finished videos not yet seen, to open one after another.
Future<void> showReadyVideos(
  BuildContext context,
  List<VideoJob> videos, {
  required Future<void> Function(String id) open,
}) => showHudaSheet<void>(
  context: context,
  title: AppLocalizations.of(context)!.lightReadyVideos,
  hug: true,
  builder: (_) => ReadyVideos(videos: videos, open: open),
);

class ReadyVideos extends StatelessWidget {
  const ReadyVideos({super.key, required this.videos, required this.open});
  final List<VideoJob> videos;
  final Future<void> Function(String id) open;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final v in videos)
        _Row(
          key: ValueKey(v.id),
          video: v,
          onTap: () {
            HudaHaptics.selection(context);
            unawaited(open(v.id));
          },
        ),
      SizedBox(height: context.tokens.space.md),
    ],
  );
}

class _Row extends StatefulWidget {
  const _Row({super.key, required this.video, required this.onTap});
  final VideoJob video;
  final VoidCallback onTap;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  late final VideoJobArt _art = VideoJobArt.of(widget.video)
    ..addListener(_painted);

  void _painted() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _art.ensure(
      AppLocalizations.of(context)!,
      VideoDigits.of(context),
      widget.video,
    );
  }

  @override
  void dispose() {
    _art
      ..removeListener(_painted)
      ..releaseIfUnused();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final poster = _art.poster, theme = Theme.of(context);
    return HudaContentRow(
      title: VideoDigits.of(context).text(widget.video.title),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 45,
          height: 80,
          child: poster == null
              ? ColoredBox(color: theme.colorScheme.surfaceContainerHigh)
              : RawImage(image: poster, fit: BoxFit.cover),
        ),
      ),
      onTap: widget.onTap,
    );
  }
}
