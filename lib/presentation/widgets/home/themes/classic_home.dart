import 'package:material_ui/material_ui.dart';
import 'package:huda/presentation/widgets/home/catalog/home_feature_catalog.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_content.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_stage.dart';

class ClassicHome extends StatelessWidget {
  const ClassicHome({
    super.key,
    required this.tools,
    required this.more,
    required this.actions,
  });

  final List<HomeFeatureDefinition> tools;
  final List<HomeFeatureDefinition> more;
  final HomeActions actions;

  @override
  Widget build(BuildContext context) {
    HomeGallery gallery({int skip = 0, int? take}) => HomeGallery(
      tools: tools,
      more: more,
      actions: actions,
      skip: skip,
      take: take,
    );
    // Above the fold: two rows of tools, or one under a special day.
    Widget split(Widget Function(int count) gallery) {
      Widget sized(int rows) => LayoutBuilder(
        builder: (context, box) => gallery(
          HomeGrid.columnsFor(context, box.maxWidth, spansFold: false) * rows,
        ),
      );
      final two = sized(2), one = sized(1);
      final day = HomeDayStage.of(context);
      if (day == null) return two;
      return ValueListenableBuilder(
        valueListenable: day,
        builder: (context, moment, _) => moment == null ? two : one,
      );
    }

    return HomeLanding(
      body: KeyedSubtree(
        key: const ValueKey('classic-home'),
        child: gallery(),
      ),
      tabletop: (
        top: split((count) => gallery(take: count)),
        bottom: split((count) => gallery(skip: count)),
      ),
    );
  }
}
