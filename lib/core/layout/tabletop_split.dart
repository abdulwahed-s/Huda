import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/fold.dart';

class TabletopSplit extends StatelessWidget {
  const TabletopSplit({super.key, required this.top, required this.bottom});

  final Widget top;
  final Widget bottom;

  static bool applies(BuildContext context) => FoldInfo.of(context).isTabletop;

  @override
  Widget build(BuildContext context) {
    final fold = FoldInfo.of(context);
    final media = MediaQuery.of(context);
    final width = media.size.width;
    MediaQueryData half(double height, {required bool upper}) => media.copyWith(
      size: Size(width, height),
      padding: upper
          ? media.padding.copyWith(bottom: 0)
          : media.padding.copyWith(top: 0),
      viewPadding: upper
          ? media.viewPadding.copyWith(bottom: 0)
          : media.viewPadding.copyWith(top: 0),
      displayFeatures: const [],
    );
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          SizedBox(
            height: fold.start,
            child: MediaQuery(data: half(fold.start, upper: true), child: top),
          ),
          SizedBox(height: fold.end - fold.start),
          Expanded(
            child: MediaQuery(
              data: half(media.size.height - fold.end, upper: false),
              child: bottom,
            ),
          ),
        ],
      ),
    );
  }
}
